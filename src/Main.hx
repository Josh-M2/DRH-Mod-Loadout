package mods.loadout;

import mods.api.Context;
import mods.api.Mod;

class Main extends Mod {
	var probe:WeaponProbe;

	override public function init(context:Context):Void {
		context.log("Loadout initialized.");
		probe = new WeaponProbe(context);
	}

	override public function dispose():Void {
		if (probe != null) probe.dispose();
	}
}
