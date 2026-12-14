package mods.loadout;

import brain.event.EventComponent;
import brain.stateMachine.State;
import brain.stateMachine.StateMachine;
import events.DBAccountResponseEvent;
import mods.api.Context;
import mods.api.account.Account;
import mods.api.account.OwnedHero;
import mods.api.account.Weapon;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.KeyboardEvent;
import openfl.events.MouseEvent;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;
import openfl.ui.Keyboard;
import town.InventoryTownSubState;
import uI.equipPicker.HeroWithEquipPicker;

class LoadoutPanel {
	static inline final WIDTH = 500;
	static inline final HEIGHT = 434;
	static inline final CARD_HEIGHT = 109;
	static inline final TEXT = 0xF5F8FC;
	static inline final SOFT_TEXT = 0xCFDAE8;
	static inline final ACTIVE = 0xB3EAC1;
	static inline final CAUTION = 0xFFD2A3;
	static inline final PRIMARY = 0x2868A5;
	static inline final SECONDARY = 0x354A60;
	static inline final REPLACE = 0x8B382D;

	final context:Context;
	final store:PresetStore;
	final equipper:LoadoutEquip;
	final panel = new Sprite();
	final content = new Sprite();
	final toggle:Sprite;
	final title:TextField;
	final status:TextField;
	var town:InventoryTownSubState;
	var accountEvents:EventComponent;
	var shownHero:UInt = 0;
	var shownAccount:Null<String>;
	var editor:Sprite;
	var nameInput:TextField;
	var dirty = true;
	var viewVersion = 0;
	var lastEquipPreset:SavedPreset;
	var lastEquipMessage = "";

	public function new(context:Context) {
		this.context = context;
		store = new PresetStore(context.data);
		equipper = new LoadoutEquip(context);
		panel.visible = false;
		fill(panel, WIDTH, HEIGHT, 0x17222F, 14);
		title = text(panel, "Loadout", 16, 9, WIDTH - 32, 32, 24, TEXT, true);
		panel.addChild(content);
		status = text(panel, "", 16, HEIGHT - 48, WIDTH - 32, 43, 15, SOFT_TEXT);
		status.multiline = true;
		status.wordWrap = true;
		context.overlay.addChild(panel);
		toggle = button(context.overlay, "Loadout", 0, 0, 104, togglePanel);
		toggle.visible = false;

		context.core.onStateEnter(function(_:StateMachine, state:State) {
			if (Std.isOfType(state, InventoryTownSubState)) town = cast state;
		});
		context.core.onStateExit(function(_:StateMachine, state:State) {
			if (state == town) {
				town = null;
				toggle.visible = false;
				closePanel();
			}
		});
		context.overlay.addEventListener(Event.EXIT_FRAME, update);
	}

	public function ready():Void {
		accountEvents = new EventComponent(context.core.facade);
		accountEvents.addListener("DB_ACCOUNT_INFO_RESPONSE", function(_:DBAccountResponseEvent) { dirty = true; });
	}

	public function dispose():Void {
		closePanel();
		context.overlay.removeEventListener(Event.EXIT_FRAME, update);
		if (panel.parent != null) panel.parent.removeChild(panel);
		if (toggle.parent != null) toggle.parent.removeChild(toggle);
		if (accountEvents != null) accountEvents.destroy();
	}

	function update(_:Event):Void {
		var id = selectedHeroId();
		if (id == 0) {
			toggle.visible = false;
			if (panel.visible) closePanel();
			return;
		}
		if (!toggle.visible) {
			place();
			toggle.visible = true;
		}
		if (!panel.visible) return;
		var account = context.state.account;
		var accountId = account == null ? null : Std.string(account.id);
		if (id != shownHero || accountId != shownAccount) {
			viewVersion++;
			clearEditor();
			status.text = equipMessage(id);
			dirty = true;
		}
		if (dirty && editor == null) render(id);
	}

	function selectedHeroId():UInt {
		var picker = selectedPicker();
		var hero = picker == null ? null : picker.currentlySelectedAvatarInfo;
		return hero == null ? 0 : hero.id;
	}

	function selectedPicker():Null<HeroWithEquipPicker> {
		if (town == null || !context.state.inTown) return null;
		var inventory = @:privateAccess town.mUIInventory;
		if (inventory == null || inventory.root == null || inventory.root.stage == null) return null;
		var tab = @:privateAccess inventory.mCurrentTab;
		var picker = @:privateAccess inventory.mHeroWithEquipPicker;
		return tab == "WEAPON" ? picker : null;
	}

	function place():Void {
		toggle.x = Math.max(12, context.viewWidth - 132);
		toggle.y = Math.max(12, context.viewHeight - 90);
		panel.x = Math.max(12, context.viewWidth - WIDTH - 28);
		panel.y = Math.max(12, toggle.y - HEIGHT - 8);
	}

	function togglePanel():Void {
		if (panel.visible) {
			closePanel();
			return;
		}
		var id = selectedHeroId();
		if (id == 0) return;
		store.reload();
		status.text = equipMessage(id);
		panel.visible = true;
		render(id);
	}

	function closePanel():Void {
		viewVersion++;
		clearEditor();
		panel.visible = false;
		content.removeChildren();
		shownHero = 0;
		shownAccount = null;
	}

	function render(heroId:UInt):Void {
		dirty = false;
		shownHero = heroId;
		content.removeChildren();
		var account = context.state.account;
		shownAccount = account == null ? null : Std.string(account.id);
		if (account == null) {
			title.text = "Loadout";
			status.text = "Waiting for inventory.";
			return;
		}
		var inventory = account.inventory;
		var heroes = inventory.heroes;
		var hero = findHero(heroes, heroId);
		if (hero == null) {
			title.text = "Loadout";
			status.text = "No owned hero selected.";
			return;
		}

		title.text = hero.className + " loadouts";
		var current = snapshot(hero);
		var owned = new haxe.ds.StringMap<Weapon>();
		for (weapon in inventory.weapons) owned.set(Std.string(weapon.uid), weapon);
		for (character in heroes) {
			for (weapon in character.weapons) owned.set(Std.string(weapon.uid), weapon);
		}
		for (set in 0...3) drawCard(shownAccount, heroId, set, current, owned);
		if (store.readError != null) status.text = store.readError;
	}

	function drawCard(accountId:String, heroId:UInt, set:Int, current:Array<Null<SavedWeapon>>, owned:haxe.ds.StringMap<Weapon>):Void {
		var preset = store.get(accountId, Std.string(heroId), set);
		var equipped = preset != null && PresetStore.matches(preset.weapons, current);
		var card = new Sprite();
		fill(card, WIDTH - 24, CARD_HEIGHT, 0x243447, 9);
		card.x = 12;
		card.y = 45 + set * (CARD_HEIGHT + 5);
		content.addChild(card);
		var label = PresetStore.label(set);
		var canEdit = store.readError == null && !equipper.busy;
		fitText(text(card, preset == null ? label : preset.name, 11, 6, 260, 29, 18, TEXT, true), 1);
		if (preset == null) {
			text(card, "No weapons saved", 11, 47, 250, 27, 16, SOFT_TEXT);
			if (canEdit) button(card, "Save current", 347, 6, 117, function() save(accountId, heroId, set, null, null), PRIMARY);
			return;
		}
		if (canEdit) {
			button(card, "Edit preset", 278, 6, 94, function() editPreset(accountId, heroId, set, preset));
			if (!equipped) button(card, "Equip", 386, 6, 78, function() equip(heroId, preset), PRIMARY);
		}
		if (equipped) text(card, "Equipped", 386, 10, 78, 23, 14, ACTIVE, true, true);
		for (slot in 0...PresetStore.SLOT_COUNT) drawSlot(card, slot, preset.weapons[slot], current, owned);
	}

	function drawSlot(card:Sprite, slot:Int, saved:Null<SavedWeapon>, current:Array<Null<SavedWeapon>>,
			owned:haxe.ds.StringMap<Weapon>):Void {
		var x = 11 + 155 * slot;
		text(card, 'Slot ${slot + 1}', x, 36, 140, 20, 13, SOFT_TEXT, true);
		if (saved == null) {
			text(card, "Empty", x, 55, 139, 24, 15, SOFT_TEXT);
			return;
		}
		var weapon = owned.get(saved.uid);
		var nameX = x;
		var name = saved.name;
		var note = "Missing";
		if (weapon != null) {
			var icon = weapon.createIcon(32);
			icon.x = x;
			icon.y = 58;
			card.addChild(icon);
			nameX += 37;
			if (weapon.name != "") name = weapon.name;
			var wornHere = weapon.slot >= 0 && weapon.slot < current.length ? current[weapon.slot] : null;
			note = weapon.slot >= 0 && (wornHere == null || wornHere.uid != saved.uid) ? "On another hero" : "";
		}
		wrappedText(card, name, nameX, 54, 144 - (nameX - x), 38, 15, TEXT);
		if (note != "") text(card, note, nameX, 90, 144 - (nameX - x), 18, 12, CAUTION);
	}

	function save(accountId:String, heroId:UInt, set:Int, expected:Null<SavedPreset>, preview:Null<Array<Null<SavedWeapon>>>):Void {
		if (equipper.busy) return;
		var account = checkedAccount(accountId, heroId);
		if (account == null) return;
		var hero = findHero(account.inventory.heroes, heroId);
		if (hero == null) return;
		var current = snapshot(hero);
		if (preview != null && !PresetStore.matches(preview, current)) {
			confirmReplace(accountId, heroId, set, expected);
			status.text = "Your equipped weapons changed. Review the new list before replacing this preset.";
			return;
		}
		try {
			store.save(accountId, Std.string(heroId), set, current, expected);
			lastEquipPreset = null;
			var name = expected == null ? PresetStore.label(set) : expected.name;
			finishEdit(heroId, 'Saved current weapons to $name.');
		} catch (error:Dynamic) {
			showError(error);
		}
	}

	function editPreset(accountId:String, heroId:UInt, set:Int, preset:SavedPreset):Void {
		if (equipper.busy) return;
		if (checkedAccount(accountId, heroId) == null) return;
		var page = openEditor();
		text(page, 'Edit ${PresetStore.label(set)}', 24, 59, WIDTH - 48, 30, 21, TEXT, true);
		text(page, "Preset name", 24, 99, WIDTH - 48, 23, 15, SOFT_TEXT, true);
		var field = text(page, preset.name, 24, 124, WIDTH - 48, 34, 19, TEXT);
		field.type = TextFieldType.INPUT;
		field.background = true;
		field.backgroundColor = 0x263547;
		field.selectable = true;
		field.mouseEnabled = true;
		field.maxChars = PresetStore.NAME_LIMIT;
		nameInput = field;
		var submit = function() {
			if (editor != page || checkedAccount(accountId, heroId) == null) return;
			try {
				store.rename(accountId, Std.string(heroId), set, field.text);
				lastEquipPreset = null;
				finishEdit(heroId, '${PresetStore.label(set)} renamed.');
			} catch (error:Dynamic) {
				showError(error);
			}
		};
		var cancel = function() {
			if (editor == page && checkedAccount(accountId, heroId) != null) finishEdit(heroId, "");
		};
		button(page, "Save name", 24, 174, 102, submit, PRIMARY);
		button(page, "Back", 138, 174, 78, cancel);
		text(page, "Saved weapons", 24, 251, WIDTH - 48, 25, 17, TEXT, true);
		text(page, "Use your currently equipped weapons for this preset.", 24, 280, WIDTH - 48, 25, 15, SOFT_TEXT);
		button(page, "Replace saved weapons…", 24, 316, 203, function() {
			if (editor == page) confirmReplace(accountId, heroId, set, preset);
		});
		field.addEventListener(KeyboardEvent.KEY_DOWN, function(event:KeyboardEvent) {
			event.stopPropagation();
			if (event.keyCode == Keyboard.ENTER) submit();
			if (event.keyCode == Keyboard.ESCAPE) cancel();
		});
		if (field.stage != null) field.stage.focus = field;
		field.setSelection(0, field.text.length);
	}

	function confirmReplace(accountId:String, heroId:UInt, set:Int, preset:SavedPreset):Void {
		if (equipper.busy) return;
		var account = checkedAccount(accountId, heroId);
		if (account == null) return;
		var hero = findHero(account.inventory.heroes, heroId);
		if (hero == null) return;
		var current = snapshot(hero);
		var page = openEditor();
		text(page, "Replace saved weapons?", 24, 59, WIDTH - 48, 30, 21, TEXT, true);
		wrappedText(page, 'Replace the weapons in “${preset.name}” with the equipped weapons below.',
			24, 99, WIDTH - 48, 44, 16, SOFT_TEXT);
		for (slot in 0...PresetStore.SLOT_COUNT) {
			var y = 158 + slot * 46;
			var weapon = current[slot];
			text(page, 'Slot ${slot + 1}', 24, y + 1, 59, 24, 14, SOFT_TEXT, true);
			wrappedText(page, weapon == null ? "Empty" : weapon.name, 91, y, WIDTH - 115, 41, 16, TEXT);
		}
		button(page, "Cancel", 24, 316, 91, function() {
			if (editor == page && checkedAccount(accountId, heroId) != null) finishEdit(heroId, "");
		});
		button(page, "Replace weapons", 325, 316, 151, function() {
			if (editor == page) save(accountId, heroId, set, preset, current);
		}, REPLACE);
	}

	function openEditor():Sprite {
		clearEditor();
		content.removeChildren();
		status.text = "";
		editor = new Sprite();
		content.addChild(editor);
		return editor;
	}

	function finishEdit(heroId:UInt, message:String):Void {
		clearEditor();
		status.text = message;
		render(heroId);
	}

	function clearEditor():Void {
		if (nameInput != null && nameInput.stage != null && nameInput.stage.focus == nameInput) nameInput.stage.focus = null;
		nameInput = null;
		editor = null;
	}

	function checkedAccount(accountId:String, heroId:UInt):Null<Account> {
		var account = context.state.account;
		if (!panel.visible || account == null || Std.string(account.id) != accountId || selectedHeroId() != heroId) {
			dirty = true;
			return null;
		}
		return account;
	}

	function equip(heroId:UInt, preset:SavedPreset):Void {
		if (equipper.busy || !panel.visible || checkedAccount(preset.accountId, heroId) == null) return;
		var picker = selectedPicker();
		if (picker == null) return;
		var visit = viewVersion;
		lastEquipPreset = null;
		status.text = 'Equipping ${preset.name}…';
		dirty = true;
		equipper.start(picker, heroId, preset, function() {
			return panel.visible && visit == viewVersion && selectedPicker() == picker && selectedHeroId() == heroId;
		}, function(message:String) {
			lastEquipPreset = preset;
			lastEquipMessage = message;
			if (panel.visible && shownHero == heroId) status.text = message;
			dirty = true;
		});
	}

	function equipMessage(heroId:UInt):String {
		var account = context.state.account;
		if (lastEquipPreset == null || account == null || lastEquipPreset.accountId != Std.string(account.id) || lastEquipPreset.heroId != Std.string(heroId))
			return "";
		return lastEquipMessage;
	}

	function showError(error:Dynamic):Void {
		context.log('Preset error: $error');
		status.text = Std.isOfType(error, String) ? Std.string(error) : "Could not save this loadout.";
	}

	static function findHero(heroes:Array<OwnedHero>, id:UInt):Null<OwnedHero> {
		for (hero in heroes) if (hero.id == id) return hero;
		return null;
	}

	static function snapshot(hero:OwnedHero):Array<Null<SavedWeapon>> {
		var slots:Array<Null<SavedWeapon>> = [null, null, null];
		for (weapon in hero.weapons) {
			if (weapon.slot < 0 || weapon.slot >= slots.length || weapon.uid == 0) continue;
			var name = weapon.name == "" ? 'Weapon ${weapon.id}' : weapon.name;
			slots[weapon.slot] = new SavedWeapon(Std.string(weapon.uid), name);
		}
		return slots;
	}

	static function fill(sprite:Sprite, width:Float, height:Float, color:Int, radius:Float):Void {
		sprite.graphics.beginFill(color);
		sprite.graphics.drawRoundRect(0, 0, width, height, radius);
		sprite.graphics.endFill();
	}

	static function text(parent:Sprite, value:String, x:Float, y:Float, width:Float, height:Float, size:Int, color:Int,
			bold:Bool = false, centered:Bool = false):TextField {
		var field = new TextField();
		var format = new TextFormat("_sans", size, color, bold);
		if (centered) format.align = TextFormatAlign.CENTER;
		field.defaultTextFormat = format;
		field.text = value;
		field.selectable = false;
		field.mouseEnabled = false;
		field.x = x;
		field.y = y;
		field.width = width;
		field.height = height;
		parent.addChild(field);
		return field;
	}

	static function wrappedText(parent:Sprite, value:String, x:Float, y:Float, width:Float, height:Float, size:Int, color:Int):Void {
		var field = text(parent, value, x, y, width, height, size, color);
		field.multiline = true;
		field.wordWrap = true;
		fitText(field, 2);
	}

	static function fitText(field:TextField, maxLines:Int):Void {
		var value = field.text;
		var length = value.length;
		while (length > 0 && (field.numLines > maxLines || field.textWidth > field.width - 4)) {
			length--;
			field.text = value.substr(0, length) + "…";
		}
	}

	static function button(parent:Sprite, label:String, x:Float, y:Float, width:Float, action:Void->Void,
			color:Int = SECONDARY):Sprite {
		var control = new Sprite();
		control.buttonMode = true;
		fill(control, width, 30, color, 6);
		control.x = x;
		control.y = y;
		control.addEventListener(MouseEvent.CLICK, function(_:MouseEvent) action());
		parent.addChild(control);
		text(control, label, 3, 5, width - 6, 22, 14, TEXT, true, true);
		return control;
	}
}
