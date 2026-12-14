# Loadout development phases

Loadout v0.1 adds three weapon presets per hero in **Town → Inventory → Weapons**. The player can save, rename, preview, overwrite, and equip **Set A**, **Set B**, and **Set C**. Each preset remembers exact weapon copies and slot positions, including empty slots, and persists across restarts. **Equip** uses the game's normal inventory operations. Compatibility with Full Inventory is a release requirement.

The display name is **Loadout**, the mod ID is `loadout`, and the package is `mods.loadout`. The local project folder is `DRH-Loadout`. Use `DRH-Mod-Loadout` as the GitHub repository name when preparing a release with the launcher's packaging workflow.

## Phase 1 · Set up and verify the mod

**Status** Complete. Startup verified in DRH.

- Scaffold a minimal Haxe mod using the official DRH template. Add `mod.json` and `src/Main.hx` with a startup log. Preserve the existing documentation. If using `--new-mod`, generate the scaffold in a scratch folder and bring its template files into this project.
- Confirm the target DRH and Mod API versions in the launcher. Use the `extends` mod kind for the native inventory integration, and record the DRH versions tested once the hooks are in place.
- Run the directory with `--run-mod` and inspect the game log and the launcher's outcome.

**Done when** DRH starts with the mod loaded and the startup message appears in the log.

### Verification on 2026-12-14

- DRH Launcher 0.5.0 on Windows, DRH V20, and Mod API 1.7.0.
- `--check-mod .` returned `loadout 0.1.0: ok`.
- `--run-mod .` launched DRH and logged `mod loadout: Loadout initialized.`. DRH reported Loadout 0.1.0 as `ok` in `compiled` mode. A repeat run produced the same startup message and status.
- The run stopped before town when Steamworks failed to initialize after the mod loaded. Phase 2's inventory checks require an active Steam session that can enter town.

## Phase 2 · Prove native weapon switching

**Status** Complete. Native equip and occupied-slot swapping verified in town.

- Follow the town inventory lifecycle through `InventoryTownSubState`. Read the avatar selected in the inventory's weapon picker so the operation targets the hero the player is viewing.
- Build a temporary in-inventory control that performs one equip from storage through the native weapon picker. Verify the actual hero, item, and slot from refreshed inventory state after the game responds.
- Test a swap between two occupied slots using the game's existing swap flow. Capture the order of moves, displaced-item behavior, and what happens when a move is rejected or storage is full.

**Done when** both operations complete in an actual DRH session and the expected weapon instances appear in the intended slots. Record the tested DRH version and what it permits.

### Verification on 2026-12-14

- DRH Launcher 0.5.0 accepted the manifest. On DRH V20 with Mod API 1.7.0, the development build loaded in `compiled` mode with status `ok`.
- The signed-in town session verified seven equips from storage across slots 1–3 and six swaps between occupied slots 1 and 2. In each swap, the first move sent the displaced weapon to storage and the second move equipped it in slot 2. The mod verified both final slots.
- Full storage, rejected or interrupted moves, and coexistence with Full Inventory remain for the later test phases.

## Phase 3 · Build and persist A, B, and C

**Status** Pending

- Add a Loadout control to the existing town Weapons tab. Show the three presets with weapon previews and their slot positions. Give **Save current weapons** and **Equip** distinct controls.
- Allow a player to save, rename, and overwrite a preset for the hero currently shown in inventory. Show **Equipped** when every saved slot matches the current equipment.
- Store presets by account and owned hero ID in a versioned `loadouts.json` under the mod's data directory. Save individual weapon instance IDs by slot, with empty slots represented explicitly.
- Attach and remove Loadout's own UI with the inventory screen. When the viewed hero changes, load that hero's three presets.

**Done when** two heroes can keep different sets, a rename or overwrite affects only the chosen preset, and the data reloads after restarting DRH.

## Phase 4 · Implement one-click Equip

**Status** Pending

- Read the current inventory and check the target hero, exact item ownership, equip eligibility, and slot or storage constraints before starting. If a weapon was sold or is equipped on another hero, identify the affected slot in the preset.
- Skip matching slots. Use the proven native operations for the remaining moves, with one move in flight at a time. Wait for the game's result and verify the refreshed equipment before starting the next move.
- Recheck the target hero and inventory state between operations. If a move fails or the player leaves the relevant inventory or changes heroes, stop the remaining moves. Refresh the equipment shown and report any slots already changed.
- Build a new plan from live inventory when the player retries. Show **Equipped** only when the saved weapon and empty-slot positions match.

**Done when** a single click applies a saved set, a repeated click on the same equipped set submits no moves, and an interrupted apply can be safely retried from the actual gear state.

## Phase 5 · Test with Full Inventory and package

**Status** Pending

- Run the mod on its own and with Full Inventory enabled on a shared DRH version. Verify that the inventory grid, paging, and normal equip controls work alongside Loadout. Full Inventory 0.2.0 declares support for DRH V16–V17, so V17 is a candidate for the coexistence test. Use only versions confirmed to run in the test environment.
- Test switching heroes, duplicate copies of one weapon, a sold weapon, a weapon equipped by another hero, empty slots, occupied-slot swaps, full storage, an interrupted or rejected apply, and persistence after restarting.
- Remove any temporary test controls, run `--check-mod`, and package the release ZIP. Import the ZIP in DRH Launcher's **Mods** page, confirm Loadout is listed, then launch and repeat a save and equip with the packaged copy. Record the exact DRH, Mod API, and Full Inventory versions that passed.

**Done when** the installed ZIP passes the smoke test and the named Full Inventory combination passes in-game. Public catalog submission is optional.

## Source references

- [Making a mod](https://github.com/Tutez64/Dungeon-Rampage-Haxe/blob/master/docs/making-a-mod.md)
- [DRH Mod API reference](https://github.com/Tutez64/DRH-Mod-API/blob/master/docs/api.md)
- [DRH V17 native weapon picker](https://github.com/Tutez64/Dungeon-Rampage-Haxe/blob/V17/src/uI/equipPicker/HeroWithEquipPicker.hx#L582) and [V20 native weapon picker](https://github.com/Tutez64/Dungeon-Rampage-Haxe/blob/V20/src/uI/equipPicker/HeroWithEquipPicker.hx#L575)
- [Full Inventory lifecycle hook](https://github.com/Tutez64/DRH-Mod-Full-Inventory/blob/master/src/Main.hx) and [version manifest](https://github.com/Tutez64/DRH-Mod-Full-Inventory/blob/master/mod.json)
- [Shared Pet equipment callback pattern](https://github.com/Tutez64/DRH-Mod-Shared-Pet/blob/master/src/Main.hx)
