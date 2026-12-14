package mods.loadout;

import account.DBInventoryInfo;
import account.ItemInfo;
import brain.stateMachine.State;
import brain.stateMachine.StateMachine;
import mods.api.Context;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.text.TextField;
import openfl.text.TextFormat;
import town.InventoryTownSubState;
import uI.inventory.UIInventory;

class WeaponProbe {
	static inline final WIDTH = 404;
	static inline final HEIGHT = 152;

	final context:Context;
	final panel:Sprite = new Sprite();
	final status:TextField;
	var town:InventoryTownSubState;
	var inventoryVisit:Int = 0;
	var busy:Bool = false;

	public function new(context:Context) {
		this.context = context;
		panel.visible = false;
		panel.graphics.beginFill(0x18212D, 0.96);
		panel.graphics.drawRoundRect(0, 0, WIDTH, HEIGHT, 12);
		panel.graphics.endFill();
		text("Loadout test", 14, 8, 376, 26, 19);
		text("Equip selected weapon from storage", 14, 38, 376, 23, 16);
		button("Slot 1", 14, 64, 84, function() equipFromStorage(0));
		button("Slot 2", 104, 64, 84, function() equipFromStorage(1));
		button("Slot 3", 194, 64, 84, function() equipFromStorage(2));
		button("Swap 1 and 2", 284, 64, 106, swapOccupiedSlots);
		status = text("Select a weapon in the storage grid or swap the first two slots.", 14, 99, 376, 47, 15);
		status.wordWrap = true;

		context.core.onStateEnter(function(_:StateMachine, state:State) {
			if (Std.isOfType(state, InventoryTownSubState)) {
				town = cast state;
				inventoryVisit++;
			}
		});
		context.core.onStateExit(function(_:StateMachine, state:State) {
			if (state == town) {
				town = null;
				inventoryVisit++;
				panel.visible = false;
			}
		});
		context.overlay.addChild(panel);
		context.overlay.addEventListener(Event.EXIT_FRAME, updateVisibility);
	}

	public function dispose():Void {
		context.overlay.removeEventListener(Event.EXIT_FRAME, updateVisibility);
		if (panel.parent != null) panel.parent.removeChild(panel);
	}

	function updateVisibility(_:Event):Void {
		var visible = activeInventory() != null;
		if (!visible && panel.visible) inventoryVisit++;
		if (visible && !panel.visible) {
			panel.x = Math.max(12, context.viewWidth - WIDTH - 28);
			panel.y = Math.max(12, context.viewHeight - HEIGHT - 84);
		}
		panel.visible = visible;
	}

	function activeInventory():Null<UIInventory> {
		if (town == null || !context.state.inTown) return null;
		var inventory = @:privateAccess town.mUIInventory;
		if (inventory == null || inventory.root == null || inventory.root.stage == null) return null;
		var tab = @:privateAccess inventory.mCurrentTab;
		var picker = @:privateAccess inventory.mHeroWithEquipPicker;
		return tab == "WEAPON" && picker != null ? inventory : null;
	}

	function equipFromStorage(slot:UInt):Void {
		var inventory = activeInventory();
		if (busy || inventory == null) return;
		var picker = @:privateAccess inventory.mHeroWithEquipPicker;
		var hero = picker.currentlySelectedAvatarInfo;
		var selection = @:privateAccess inventory.mSelectedItemInfo;
		var selected = Std.downcast(selection, ItemInfo);
		if (hero == null || selected == null) {
			finish("Select an owned hero and a weapon in storage.");
			return;
		}
		var weapon = weaponById(liveItems(), selected.databaseId);
		if (weapon == null || weapon.avatarId != 0) {
			finish("Select a weapon in the storage grid.");
			return;
		}

		busy = true;
		status.text = 'Equipping slot ${slot + 1}...';
		move(inventory, inventoryVisit, hero.id, weapon.databaseId, slot, "Equip", function() {
			finish('Equip verified in slot ${slot + 1}.');
		});
	}

	function swapOccupiedSlots():Void {
		var inventory = activeInventory();
		if (busy || inventory == null) return;
		var picker = @:privateAccess inventory.mHeroWithEquipPicker;
		var hero = picker.currentlySelectedAvatarInfo;
		if (hero == null) {
			finish("Select an owned hero.");
			return;
		}

		var items = liveItems();
		var first:UInt = 0;
		var second:UInt = 0;
		for (weapon in items.getEquipedItemsOnAvatar(hero.id)) {
			if (weapon.avatarSlot == 0) first = weapon.databaseId;
			if (weapon.avatarSlot == 1) second = weapon.databaseId;
		}
		if (first == 0 || second == 0) {
			finish("Equip a weapon in both slot 1 and slot 2 first.");
			return;
		}
		var visit = inventoryVisit;
		var heroId = hero.id;
		busy = true;
		status.text = "Swapping slots 1 and 2...";
		// The native drag swap moves slot 2 into slot 1, then restores the displaced weapon into slot 2.
		move(inventory, visit, heroId, second, 0, "Swap step 1", function() {
			var displaced = weaponById(liveItems(), first);
			if (displaced != null) {
				var location = displaced.avatarId == 0 ? "in storage" : 'equipped in slot ${displaced.avatarSlot + 1}';
				context.log('After step 1, weapon $first is $location.');
			}
			move(inventory, visit, heroId, first, 1, "Swap step 2 (slot 1 already changed)", function() {
				var nowInFirst = weaponById(liveItems(), second);
				finish(nowInFirst != null && nowInFirst.avatarId == heroId && nowInFirst.avatarSlot == 0
					? "Swap verified in slots 1 and 2."
					: "Swap stopped. Check the current weapons in slots 1 and 2.");
			});
		});
	}

	function move(inventory:UIInventory, visit:Int, heroId:UInt, weaponId:UInt, slot:UInt, label:String, done:Void->Void):Void {
		if (visit != inventoryVisit || inventory != activeInventory()) {
			finish('$label stopped because the Weapons tab changed.');
			return;
		}
		var picker = @:privateAccess inventory.mHeroWithEquipPicker;
		var hero = picker.currentlySelectedAvatarInfo;
		if (hero == null || hero.id != heroId) {
			finish('$label stopped because the selected hero changed.');
			return;
		}
		var items = liveItems();
		var weapon = weaponById(items, weaponId);
		if (weapon == null || weapon.gmWeaponItem == null || (weapon.avatarId != 0 && weapon.avatarId != heroId)
			|| !items.canThisAvatarEquipThisItem(hero, weapon)) {
			finish('$label stopped. The selected hero cannot equip that weapon.');
			return;
		}
		if (weapon.avatarId == heroId && weapon.avatarSlot == slot) {
			context.log('$label: weapon $weaponId is already in slot ${slot + 1}.');
			done();
			return;
		}

		context.log('$label requested for weapon $weaponId in slot ${slot + 1}.');
		picker.equipItemOnCurrentAvatar(weapon, slot, function() {
			var refreshed = weaponById(liveItems(), weaponId);
			if (refreshed == null || refreshed.avatarId != heroId || refreshed.avatarSlot != slot) {
				finish('$label could not verify slot ${slot + 1}. Check the current equipment.');
				return;
			}
			context.log('$label verified weapon $weaponId in slot ${slot + 1}.');
			done();
		}, function() {
			finish('$label was rejected by the game. Check the current equipment.');
		});
	}

	function liveItems():DBInventoryInfo {
		return context.core.facade.dbAccountInfo.inventoryInfo;
	}

	static function weaponById(items:DBInventoryInfo, id:UInt):Null<ItemInfo> {
		return Std.downcast(items.items.itemFor(id), ItemInfo);
	}

	function finish(message:String):Void {
		busy = false;
		status.text = message;
		context.log(message);
	}

	function text(value:String, x:Float, y:Float, width:Float, height:Float, size:Int):TextField {
		var field = new TextField();
		field.defaultTextFormat = new TextFormat("_sans", size, 0xFFFFFF);
		field.text = value;
		field.selectable = false;
		field.mouseEnabled = false;
		field.x = x;
		field.y = y;
		field.width = width;
		field.height = height;
		panel.addChild(field);
		return field;
	}

	function button(label:String, x:Float, y:Float, width:Float, action:Void->Void):Void {
		var control = new Sprite();
		control.buttonMode = true;
		control.graphics.beginFill(0x344A63);
		control.graphics.drawRoundRect(0, 0, width, 28, 6);
		control.graphics.endFill();
		control.x = x;
		control.y = y;
		control.addEventListener(MouseEvent.CLICK, function(_:MouseEvent) action());
		panel.addChild(control);
		text(label, x + 7, y + 3, width - 12, 24, 15);
	}
}
