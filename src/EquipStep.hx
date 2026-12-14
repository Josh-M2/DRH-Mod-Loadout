package mods.loadout;

class EquipStep {
	public final slot:Int;
	public final after:Array<Null<String>>;

	public function new(slot:Int, after:Array<Null<String>>) {
		this.slot = slot;
		this.after = after;
	}
}
