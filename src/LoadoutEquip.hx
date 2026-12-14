package mods.loadout;

import account.AvatarInfo;
import account.DBInventoryInfo;
import account.ItemInfo;
import haxe.ds.StringMap;
import mods.api.Context;
import uI.equipPicker.HeroWithEquipPicker;

class LoadoutEquip {
	public var busy(get, never):Bool;
	final context:Context;
	var active:EquipRun;

	public function new(context:Context) {
		this.context = context;
	}

	function get_busy():Bool {
		return active != null;
	}

	public function start(picker:HeroWithEquipPicker, heroId:UInt, preset:SavedPreset, inView:Void->Bool, report:String->Void):Void {
		if (busy) return;
		var current = readSlots(preset.accountId, heroId);
		if (current == null || !inView()) {
			report("Could not read the selected hero's weapon slots.");
			return;
		}
		active = new EquipRun(picker, heroId, preset, current, inView, report);
		advance(active);
	}

	function advance(run:EquipRun):Void {
		try {
			advanceChecked(run);
		} catch (error:Dynamic) {
			context.log('Loadout inventory error: $error');
			if (active == run) stop(run, "Could not read the live inventory for the next move.");
		}
	}

	function advanceChecked(run:EquipRun):Void {
		if (!run.inView()) {
			stop(run, "The selected hero or Weapons tab changed.");
			return;
		}
		var hero = run.picker.currentlySelectedAvatarInfo;
		var items = liveItems(run.preset.accountId);
		var current = items == null ? null : slots(items, run.heroId);
		if (hero == null || hero.id != run.heroId || current == null) {
			stop(run, "Could not read the selected hero's weapon slots.");
			return;
		}
		if (EquipPlanner.matches(current, run.wanted)) {
			finish(run, 'Equipped ${run.preset.name}.');
			return;
		}

		var weapons = new StringMap<ItemInfo>();
		for (entry in items.items.toArray()) {
			var weapon = Std.downcast(entry, ItemInfo);
			if (weapon != null) weapons.set(Std.string(weapon.databaseId), weapon);
		}
		var problem = validate(run, hero, items, current, weapons);
		if (problem != null) {
			stop(run, problem);
			return;
		}
		var free = Std.int(items.storageLimitWeapon) - Std.int(items.unequippedWeaponCount);
		var plan = EquipPlanner.shortest(current, run.wanted, free);
		if (plan == null) {
			stop(run, "This preset needs more free weapon storage.");
			return;
		}
		var step = plan[0];
		var target = run.wanted[step.slot];
		var weapon = weapons.get(target == null ? current[step.slot] : target);
		if (weapon == null) {
			stop(run, 'Could not find the weapon for slot ${step.slot + 1}.');
			return;
		}
		request(run, step, weapon, target == null);
	}

	function request(run:EquipRun, step:EquipStep, weapon:ItemInfo, unequip:Bool):Void {
		var responded = false;
		var success = function() {
			if (responded || active != run) return;
			responded = true;
			var refreshed = readSlots(run.preset.accountId, run.heroId);
			if (refreshed == null || !EquipPlanner.matches(refreshed, step.after)) {
				stop(run, 'Could not verify the move for slot ${step.slot + 1}.');
				return;
			}
			advance(run);
		};
		var failure = function() {
			if (responded || active != run) return;
			responded = true;
			stop(run, 'The game rejected the move for slot ${step.slot + 1}.');
		};
		try {
			if (unequip) run.picker.unequipItem(weapon, success, failure);
			else run.picker.equipItemOnCurrentAvatar(weapon, step.slot, success, failure);
		} catch (error:Dynamic) {
			context.log('Weapon move error: $error');
			if (!responded && active == run) {
				stop(run, 'Could not submit the move for slot ${step.slot + 1}.');
			}
		}
	}

	static function validate(run:EquipRun, hero:AvatarInfo, items:DBInventoryInfo, current:Array<Null<String>>,
			weapons:StringMap<ItemInfo>):Null<String> {
		for (slot in 0...run.wanted.length) {
			var id = run.wanted[slot];
			if (id == null) continue;
			var saved = run.preset.weapons[slot];
			if (run.wanted.indexOf(id) != slot) return 'Slot ${slot + 1} repeats the same weapon.';
			var weapon = weapons.get(id);
			if (weapon == null) return 'Slot ${slot + 1}: ${saved.name} is missing.';
			if (weapon.avatarId != 0 && weapon.avatarId != run.heroId) return 'Slot ${slot + 1}: ${saved.name} is on another hero.';
			if (current[slot] != id && (weapon.gmWeaponItem == null || !items.canThisAvatarEquipThisItem(hero, weapon)))
				return 'Slot ${slot + 1}: the hero cannot equip ${saved.name}.';
		}
		return null;
	}

	function liveItems(accountId:String):Null<DBInventoryInfo> {
		var account = context.state.account;
		var facade = context.core.facade;
		if (account == null || Std.string(account.id) != accountId || facade == null || facade.dbAccountInfo == null) return null;
		return facade.dbAccountInfo.inventoryInfo;
	}

	function readSlots(accountId:String, heroId:UInt):Null<Array<Null<String>>> {
		try {
			var items = liveItems(accountId);
			return items == null ? null : slots(items, heroId);
		} catch (error:Dynamic) {
			context.log('Loadout slot read error: $error');
			return null;
		}
	}

	static function slots(items:DBInventoryInfo, heroId:UInt):Null<Array<Null<String>>> {
		var result:Array<Null<String>> = [null, null, null];
		for (weapon in items.getEquipedItemsOnAvatar(heroId)) {
			var slot = weapon.avatarSlot;
			var id = Std.string(weapon.databaseId);
			if (slot >= result.length || result[slot] != null || result.indexOf(id) >= 0) return null;
			result[slot] = id;
		}
		return result;
	}

	function stop(run:EquipRun, reason:String):Void {
		var current = readSlots(run.preset.accountId, run.heroId);
		var summary = "Check the hero's current slots.";
		if (current != null) {
			var changed:Array<String> = [];
			for (slot in 0...current.length) {
				if (current[slot] != run.start[slot]) changed.push(Std.string(slot + 1));
			}
			summary = changed.length == 0 ? "No slots changed." : 'Changed slots: ${changed.join(", ")}. Check the current gear.';
		}
		finish(run, '$reason $summary');
	}

	function finish(run:EquipRun, message:String):Void {
		active = null;
		context.log(message);
		run.report(message);
	}
}

private class EquipRun {
	public final picker:HeroWithEquipPicker;
	public final heroId:UInt;
	public final preset:SavedPreset;
	public final start:Array<Null<String>>;
	public final wanted:Array<Null<String>> = [];
	public final inView:Void->Bool;
	public final report:String->Void;

	public function new(picker:HeroWithEquipPicker, heroId:UInt, preset:SavedPreset, start:Array<Null<String>>, inView:Void->Bool,
			report:String->Void) {
		this.picker = picker;
		this.heroId = heroId;
		this.preset = preset;
		this.start = start;
		this.inView = inView;
		this.report = report;
		for (weapon in preset.weapons) wanted.push(weapon == null ? null : weapon.uid);
	}
}
