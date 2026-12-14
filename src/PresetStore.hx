package mods.loadout;

import haxe.Json;
import sys.FileSystem;
import sys.io.File;

class PresetStore {
	public static inline final SLOT_COUNT = 3;
	public static inline final NAME_LIMIT = 24;
	static inline final VERSION = 1;

	public var readError(default, null):Null<String>;
	final path:String;
	final backup:String;
	var presets:Array<SavedPreset> = [];

	public function new(directory:String) {
		path = directory + "/loadouts.json";
		backup = path + ".bak";
		reload();
	}

	public function reload():Void {
		try {
			presets = decode(read());
			readError = null;
		} catch (_:Dynamic) {
			readError = "Could not read loadouts.json. The saved file has been preserved.";
		}
	}

	public function get(accountId:String, heroId:String, set:Int):Null<SavedPreset> {
		return find(presets, accountId, heroId, set);
	}

	public function save(accountId:String, heroId:String, set:Int, weapons:Array<Null<SavedWeapon>>, expected:Null<SavedPreset>):Void {
		checkKey(accountId, heroId, set);
		if (weapons.length != SLOT_COUNT) throw "A loadout must have three weapon slots.";
		var original = read();
		var updated = decode(original);
		var existing = find(updated, accountId, heroId, set);
		if (expected == null ? existing != null : existing == null || existing.name != expected.name || !matches(existing.weapons, expected.weapons)) {
			throw "This preset changed on disk. Reopen Loadout to see the latest version.";
		}
		var name = existing == null ? label(set) : existing.name;
		put(updated, existing, new SavedPreset(accountId, heroId, set, name, weapons.copy()), original);
	}

	public function rename(accountId:String, heroId:String, set:Int, name:String):Void {
		checkKey(accountId, heroId, set);
		name = StringTools.trim(name);
		if (name.length == 0 || name.length > NAME_LIMIT) throw 'Enter a name with 1–$NAME_LIMIT characters.';
		var original = read();
		var updated = decode(original);
		var existing = find(updated, accountId, heroId, set);
		if (existing == null) throw "Save this set before renaming it.";
		put(updated, existing, new SavedPreset(accountId, heroId, set, name, existing.weapons), original);
	}

	public static function label(set:Int):String {
		return "Set " + ["A", "B", "C"][set];
	}

	public static function matches(saved:Array<Null<SavedWeapon>>, current:Array<Null<SavedWeapon>>):Bool {
		if (saved.length != SLOT_COUNT || current.length != SLOT_COUNT) return false;
		for (slot in 0...SLOT_COUNT) {
			var savedId = saved[slot] == null ? null : saved[slot].uid;
			var currentId = current[slot] == null ? null : current[slot].uid;
			if (savedId != currentId) return false;
		}
		return true;
	}

	function put(updated:Array<SavedPreset>, existing:Null<SavedPreset>, replacement:SavedPreset, original:Null<String>):Void {
		if (existing != null) updated.remove(existing);
		updated.push(replacement);
		var content = encode(updated);
		var staged = path + ".tmp-" + Std.string(Math.random());
		try {
			File.saveContent(staged, content);
			if (read() != original) throw "Loadouts changed on disk. Reopen the panel and try again.";
			if (FileSystem.exists(path)) {
				if (FileSystem.exists(backup)) FileSystem.deleteFile(backup);
				FileSystem.rename(path, backup);
			}
			FileSystem.rename(staged, path);
		} catch (error:Dynamic) {
			if (FileSystem.exists(staged)) FileSystem.deleteFile(staged);
			throw error;
		}
		presets = updated;
		readError = null;
	}

	static function encode(entries:Array<SavedPreset>):String {
		var data:Array<Dynamic> = [];
		for (entry in entries) {
			var weapons:Array<Dynamic> = [];
			for (weapon in entry.weapons) weapons.push(weapon == null ? null : {uid: weapon.uid, name: weapon.name});
			data.push({accountId: entry.accountId, heroId: entry.heroId, set: entry.set, name: entry.name, weapons: weapons});
		}
		return Json.stringify({version: VERSION, presets: data}, null, "  ") + "\n";
	}

	function read():Null<String> {
		try {
			if (FileSystem.exists(path)) return File.getContent(path);
			// Recover the preceding save if the game closed during replacement.
			if (FileSystem.exists(backup)) return File.getContent(backup);
		} catch (_:Dynamic) {
			throw "Could not read loadouts.json. The saved file has been preserved.";
		}
		return null;
	}

	static function decode(content:Null<String>):Array<SavedPreset> {
		if (content == null) return [];
		try {
			var data:Dynamic = Json.parse(content);
			if (Reflect.field(data, "version") != VERSION) throw "Unsupported version";
			var decoded:Array<SavedPreset> = [];
			for (entry in array(Reflect.field(data, "presets"))) {
				var accountId = requiredText(Reflect.field(entry, "accountId"));
				var heroId = requiredText(Reflect.field(entry, "heroId"));
				var set:Dynamic = Reflect.field(entry, "set");
				if (!Std.isOfType(set, Int)) throw "Invalid set";
				var setIndex:Int = set;
				checkKey(accountId, heroId, setIndex);
				if (find(decoded, accountId, heroId, setIndex) != null) throw "Duplicate set";
				var rawWeapons = array(Reflect.field(entry, "weapons"));
				if (rawWeapons.length != SLOT_COUNT) throw "Invalid slots";
				var weapons:Array<Null<SavedWeapon>> = [];
				for (raw in rawWeapons) {
					weapons.push(raw == null ? null : new SavedWeapon(requiredText(Reflect.field(raw, "uid")), requiredText(Reflect.field(raw, "name"))));
				}
				decoded.push(new SavedPreset(accountId, heroId, setIndex, requiredText(Reflect.field(entry, "name")), weapons));
			}
			return decoded;
		} catch (_:Dynamic) {
			throw "Could not read loadouts.json. The saved file has been preserved.";
		}
	}

	static function find(entries:Array<SavedPreset>, accountId:String, heroId:String, set:Int):Null<SavedPreset> {
		for (entry in entries) {
			if (entry.accountId == accountId && entry.heroId == heroId && entry.set == set) return entry;
		}
		return null;
	}

	static function checkKey(accountId:String, heroId:String, set:Int):Void {
		if (accountId.length == 0 || heroId.length == 0 || set < 0 || set >= 3) throw "Invalid loadout key.";
	}

	static function array(value:Dynamic):Array<Dynamic> {
		if (!Std.isOfType(value, Array)) throw "Invalid list";
		return cast value;
	}

	static function requiredText(value:Dynamic):String {
		if (!Std.isOfType(value, String) || value == "") throw "Invalid text";
		return cast value;
	}
}
