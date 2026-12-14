# Loadout

A [Dungeon Rampage Haxe](https://github.com/Tutez64/Dungeon-Rampage-Haxe) mod built from the [official DRH mod template](https://github.com/Tutez64/DRH-Mods-Template).

<!-- drh:show -->
Loadout saves three weapon presets per hero in the town inventory. Select a hero in **Town → Inventory → Weapons** and open **Loadout** to preview or manage their sets.
<!-- /drh:show -->

## Development

See the [development phases](docs/development-phases.md) for the current status and in-game checks. From the project folder, run the launcher with `--check-mod .` to check the mod and `--run-mod .` to start DRH with it. The launcher prints the game log and the mod outcome.

Use **Save current** on an empty set to copy the selected hero's three weapon slots. Open **Edit preset** to change the name or choose **Replace saved weapons…**. Review the equipped weapons and confirm with **Replace weapons** to update the saved slots. Presets are saved in `loadouts.json` in the mod's data folder.

Click **Equip** on a saved set to apply it to the hero shown in the Weapons tab. Loadout checks the preset first, applies each move through the native inventory, and verifies the result before continuing. **Equipped** means all three slots match, including empty slots. If an apply stops, the panel reports the slots that changed. Clicking **Equip** again starts from the gear currently equipped.
