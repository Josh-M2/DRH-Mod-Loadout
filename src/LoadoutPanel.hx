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
import openfl.ui.Keyboard;
import town.InventoryTownSubState;
import uI.equipPicker.HeroWithEquipPicker;

class LoadoutPanel {
	static inline final WIDTH = 500;
	static inline final HEIGHT = 434;
	static inline final CARD_HEIGHT = 102;
	static inline final TEXT = 0xF7FAFF;
	static inline final SOFT_TEXT = 0xBFCDDF;
	static inline final ACTIVE = 0x9FE5B7;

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
	var editing:TextField;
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
		title = text(panel, "Loadout", 16, 12, WIDTH - 32, 30, 23, TEXT, true);
		panel.addChild(content);
		status = text(panel, "", 16, HEIGHT - 43, WIDTH - 32, 38, 14, SOFT_TEXT);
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
		if (id != shownHero) {
			viewVersion++;
			clearEditing();
			status.text = equipMessage(id);
			dirty = true;
		}
		if (dirty && editing == null) render(id);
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
		clearEditing();
		panel.visible = false;
		content.removeChildren();
		shownHero = 0;
	}

	function render(heroId:UInt):Void {
		dirty = false;
		shownHero = heroId;
		content.removeChildren();
		var account = context.state.account;
		if (account == null) return;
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
		var accountId = Std.string(account.id);
		for (set in 0...3) drawCard(accountId, heroId, set, current, owned);
		if (store.readError != null) status.text = store.readError;
	}

	function drawCard(accountId:String, heroId:UInt, set:Int, current:Array<Null<SavedWeapon>>, owned:haxe.ds.StringMap<Weapon>):Void {
		var preset = store.get(accountId, Std.string(heroId), set);
		var equipped = preset != null && PresetStore.matches(preset.weapons, current);
		var card = new Sprite();
		fill(card, WIDTH - 24, CARD_HEIGHT, 0x263547, 9);
		card.x = 12;
		card.y = 49 + set * (CARD_HEIGHT + 8);
		content.addChild(card);
		text(card, preset == null ? PresetStore.label(set) : preset.name, 10, 7, 225, 27, 17, TEXT, true);
		if (equipped) text(card, "Equipped", 403, 10, 69, 24, 14, ACTIVE);
		if (store.readError == null && !equipper.busy) {
			if (preset != null) {
				button(card, "Rename", 238, 6, 62, function() rename(accountId, heroId, set, preset));
				if (!equipped) button(card, "Equip", 403, 6, 62, function() equip(heroId, preset));
			}
			button(card, preset == null ? "Save" : "Overwrite", 307, 6, 84, function() save(accountId, heroId, set));
		}
		if (preset == null) {
			text(card, "No weapons saved", 10, 44, 257, 25, 16, SOFT_TEXT);
			return;
		}
		for (slot in 0...PresetStore.SLOT_COUNT) drawSlot(card, slot, preset.weapons[slot], current, owned);
	}

	function drawSlot(card:Sprite, slot:Int, saved:Null<SavedWeapon>, current:Array<Null<SavedWeapon>>,
			owned:haxe.ds.StringMap<Weapon>):Void {
		var x = 11 + 155 * slot;
		text(card, 'Slot ${slot + 1}', x, 34, 120, 22, 13, SOFT_TEXT);
		if (saved == null) {
			text(card, "Empty", x, 57, 131, 22, 15, SOFT_TEXT);
			return;
		}
		var weapon = owned.get(saved.uid);
		if (weapon == null) {
			text(card, saved.name, x, 54, 131, 23, 14, SOFT_TEXT);
			text(card, "Missing", x, 77, 131, 20, 13, 0xFFC689);
			return;
		}
		var icon = weapon.createIcon(32);
		icon.x = x;
		icon.y = 57;
		card.addChild(icon);
		var wornHere = weapon.slot >= 0 && weapon.slot < current.length ? current[weapon.slot] : null;
		var otherHero = weapon.slot >= 0 && (wornHere == null || wornHere.uid != saved.uid);
		var name = text(card, weapon.name == "" ? saved.name : weapon.name, x + 39, 54, 108, otherHero ? 23 : 44, 14, TEXT);
		if (otherHero) {
			text(card, "On another hero", x + 39, 77, 108, 20, 13, 0xFFC689);
		} else {
			name.multiline = true;
			name.wordWrap = true;
		}
	}

	function save(accountId:String, heroId:UInt, set:Int):Void {
		if (equipper.busy) return;
		var account = checkedAccount(accountId, heroId);
		if (account == null) return;
		var hero = findHero(account.inventory.heroes, heroId);
		if (hero == null) return;
		try {
			store.save(accountId, Std.string(heroId), set, snapshot(hero));
			lastEquipPreset = null;
			status.text = 'Saved current weapons to ${PresetStore.label(set)}.';
			render(heroId);
		} catch (error:Dynamic) {
			showError(error);
		}
	}

	function rename(accountId:String, heroId:UInt, set:Int, preset:SavedPreset):Void {
		if (equipper.busy) return;
		if (checkedAccount(accountId, heroId) == null) return;
		content.removeChildren();
		status.text = "";
		text(content, 'Rename ${PresetStore.label(set)}', 16, 60, WIDTH - 32, 29, 19, TEXT, true);
		var field = text(content, preset.name, 16, 99, WIDTH - 32, 34, 20, TEXT);
		field.type = TextFieldType.INPUT;
		field.background = true;
		field.backgroundColor = 0x263547;
		field.selectable = true;
		field.mouseEnabled = true;
		field.maxChars = PresetStore.NAME_LIMIT;
		editing = field;
		var submit = function() {
			if (checkedAccount(accountId, heroId) == null) return;
			try {
				store.rename(accountId, Std.string(heroId), set, field.text);
				lastEquipPreset = null;
				clearEditing();
				status.text = '${PresetStore.label(set)} renamed.';
				render(heroId);
			} catch (error:Dynamic) {
				showError(error);
			}
		};
		var cancel = function() {
			clearEditing();
			status.text = "";
			render(heroId);
		};
		button(content, "Save name", 16, 147, 93, submit);
		button(content, "Cancel", 117, 147, 73, cancel);
		field.addEventListener(KeyboardEvent.KEY_DOWN, function(event:KeyboardEvent) {
			event.stopPropagation();
			if (event.keyCode == Keyboard.ENTER) submit();
			if (event.keyCode == Keyboard.ESCAPE) cancel();
		});
		if (field.stage != null) field.stage.focus = field;
		field.setSelection(0, field.text.length);
	}

	function clearEditing():Void {
		if (editing != null && editing.stage != null && editing.stage.focus == editing) editing.stage.focus = null;
		editing = null;
	}

	function checkedAccount(accountId:String, heroId:UInt):Null<Account> {
		var account = context.state.account;
		if (account == null || Std.string(account.id) != accountId || selectedHeroId() != heroId) {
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
			bold:Bool = false):TextField {
		var field = new TextField();
		field.defaultTextFormat = new TextFormat("_sans", size, color, bold);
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

	static function button(parent:Sprite, label:String, x:Float, y:Float, width:Float, action:Void->Void):Sprite {
		var control = new Sprite();
		control.buttonMode = true;
		fill(control, width, 28, 0x405872, 6);
		control.x = x;
		control.y = y;
		control.addEventListener(MouseEvent.CLICK, function(_:MouseEvent) action());
		parent.addChild(control);
		text(control, label, 5, 4, width - 8, 22, 13, TEXT, true);
		return control;
	}
}
