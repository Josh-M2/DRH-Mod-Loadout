package mods.loadout;

import mods.api.Context;
import mods.api.Mod;

class Main extends Mod {
	var panel:LoadoutPanel;

	override public function init(context:Context):Void {
		context.log("Loadout initialized.");
		panel = new LoadoutPanel(context);
	}

	override public function ready(context:Context):Void {
		panel.ready();
	}

	override public function dispose():Void {
		if (panel != null) panel.dispose();
	}
}
