package mods.loadout;

class SavedPreset {
	public final accountId:String;
	public final heroId:String;
	public final set:Int;
	public final name:String;
	public final weapons:Array<Null<SavedWeapon>>;

	public function new(accountId:String, heroId:String, set:Int, name:String, weapons:Array<Null<SavedWeapon>>) {
		this.accountId = accountId;
		this.heroId = heroId;
		this.set = set;
		this.name = name;
		this.weapons = weapons;
	}
}
