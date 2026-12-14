# Loadout development phases

Loadout v0.1 targets DRH V20 and adds three weapon presets per hero in **Town → Inventory → Weapons**. The player can save, rename, preview, overwrite, and equip **Set A**, **Set B**, and **Set C**. Each preset remembers exact weapon copies and slot positions, including empty slots, and persists across restarts. **Equip** uses the game's normal inventory operations.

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
- Storage limits, rejected moves, and interrupted moves are covered by the Phase 4 fixtures.

## Phase 3 · Build and persist A, B, and C

**Status** Complete. Two-hero behavior passed in offline fixtures, and the user verified weapon previews and names after a DRH V20 restart.

- Add a Loadout control to the existing town Weapons tab. Show the three presets with weapon previews and their slot positions. Provide **Save**, **Overwrite**, and **Rename** in this phase. The **Equip** control belongs to Phase 4.
- Allow a player to save, rename, and overwrite a preset for the hero currently shown in inventory. Show **Equipped** when every saved slot matches the current equipment.
- Store presets by account and owned hero ID in a versioned `loadouts.json` under the mod's data directory. Save individual weapon instance IDs by slot, with empty slots represented explicitly.
- Attach and remove Loadout's own UI with the inventory screen. When the viewed hero changes, load that hero's three presets.

**Done when** two heroes can keep different sets, a rename or overwrite affects only the chosen preset, and the data reloads after restarting DRH.

### Offline verification on 2026-12-14

- A fixture with sample inventory verified per-hero and per-account isolation, the A/B/C controls, rename, overwrite, and empty slots. Identically named weapon copies compare by their individual inventory ID.
- A fresh Haxe process restored both heroes' preset data. Separate checks verified recovery from the previous save and preserved an unreadable primary file.
- The DRH V20 hxScript parser accepted all three mod source files. The launcher accepted the manifest. The fixtures and parser ran in standalone Haxe processes.

## Phase 4 · Implement one-click Equip

**Status** A complete preset applied in a signed-in DRH V20 session. No-op, interruption, and retry checks passed in offline fixtures.

- Read the current inventory and check the target hero, exact item ownership, equip eligibility, and slot or storage constraints before starting. If a weapon was sold or is equipped on another hero, identify the affected slot in the preset.
- Skip matching slots. Use the proven native operations for the remaining moves, with one move in flight at a time. Wait for the game's result and verify the refreshed equipment before starting the next move.
- Recheck the target hero and inventory state between operations. If a move fails or the player leaves the relevant inventory or changes heroes, stop the remaining moves. Refresh the equipment shown and report any slots already changed.
- Build a new plan from live inventory when the player retries. Show **Equipped** only when the saved weapon and empty-slot positions match.

**Done when** a single click applies a saved set, a repeated click on the same equipped set submits no moves, and an interrupted apply can be safely retried from the actual gear state.

### Offline verification on 2026-12-14

- A fixture verified Equip on a renamed set, exact weapon copies, an occupied-slot swap, unequipping a weapon from a slot saved as empty, and zero moves for a matching preset.
- Fixtures covered missing weapons, weapons on another hero, eligibility, full storage, and an equip that makes room before a swap. Each impossible preset stopped before sending a move.
- Simulated native callbacks verified one move in flight, stopping on hero or tab changes, reporting a partial result on a rejected or unverified move, and retrying from the refreshed slots. The DRH V20 hxScript parser and launcher manifest check passed.

## Phase 5 · Verify and package for V20

**Status** Complete for Loadout 0.1.1 on DRH V20. The package passed validation, Equip worked in-game, and saved presets survived a restart.

- Test switching heroes, duplicate copies of one weapon, a sold weapon, a weapon equipped by another hero, empty slots, occupied-slot swaps, full storage, an interrupted or rejected apply, and persistence after restarting.
- Remove any temporary test controls, run `--check-mod`, and validate the release ZIP. Launch the packaged build on DRH V20 and record the game and Mod API versions used for the save, equip, and restart checks.

**Done when** the package passes validation and the installed build can save and equip a set on V20 and reload it after restarting.

### Verification on 2026-12-14

- Built the `dist/loadout-0.1.1-v20-test.zip` hotfix. Its eleven files match the source bytes, the archive CRC check passed, and DRH Launcher 0.6.0 returned `loadout 0.1.1: ok`. SHA-256 is `7d223d991692787afbd593fd4e21dc64546e78d9067b8839c359af41d7ebc837`.
- The 0.1.0 ZIP passed the parser check but used anonymous typedefs that failed DRH V20's native compilation pass. That forced the mod set into interpreted mode and produced `Unknown identifier: Hub` through the shared API. Version 0.1.1 uses named classes and keeps the same preset JSON format.
- A real V20 startup with isolated copies of the installed files reported all 25 enabled mods as `compiled` and `ok`, including Loadout 0.1.1 and Mod API 1.7.0. A separate fixture in V20 verified reading the old preset format, renaming and saving, and planning a swap.
- The signed-in V20 session with Loadout 0.1.1 reached ready state with all 25 enabled mods compiled. Its log records one successful preset equip, and the installed mod's data contains three saved sets for one hero.
- After a later DRH restart, Loadout 0.1.1 again reached ready state. The user confirmed that the saved weapons and preset names reappeared, and the data file still contained three named sets with all slot positions present.

### Loadout 0.1.2 UI verification on 2026-12-14

- On DRH V20 with Mod API 1.7.0, Loadout 0.1.2 and all other enabled mods in the isolated startup reported `compiled` and `ok`.
- An isolated UI fixture in the V20 client verified the preset cards and replacement preview. It covered canceling, dismissing stale controls, confirming after a gear change, switching heroes, renaming with Enter, reopening the panel, and rejecting a save after a newer file update.
- DRH Launcher 0.6.0 passed `--check-mod` on the extracted `dist/loadout-0.1.2-v20-test.zip`. All eleven files match the source bytes and passed the archive CRC check. SHA-256 is `0436a1752212d2d2632668dca6d147ec8130ca8dd5128d547167eb222665b109`.
- The user confirmed the signed-in Town smoke test passed on DRH V20. The launcher's report shows Loadout 0.1.2 and Mod API 1.7.0 as `compiled` and `ok`, with the game in the ready state.

### Manual V20 smoke test

1. In DRH Launcher, open **Mods → More mods → Install from a zip or a GitHub link… → Choose a zip…** and select the 0.1.2 test ZIP.
2. In V20, open **Town → Inventory → Weapons → Loadout**. Use **Equip** on a saved preset and confirm the weapon copies appear in the saved slots.
3. Open **Edit preset → Replace saved weapons…**. Check the three previewed slots, click **Cancel**, and confirm the saved preview is intact. Try the replacement on a spare set and confirm its saved slots update.
4. Close and relaunch DRH through the launcher. Confirm that the names and slot previews reload. Record the outcome under Phase 5.

## Publish to the launcher catalog

1. Push the source to a public GitHub repository named `DRH-Mod-Loadout`. Keep `mod.json`, `src/`, `README.md`, `LICENSE`, and `.github/workflows/release.yml` in the release commit.
2. Push the tag that matches the tested manifest version, such as `v0.1.2`. The release workflow drafts a GitHub Release with the mod ZIP and its index entry. Test the workflow-built ZIP, then publish the draft release.
3. Run `DRH-Launcher --submit-mod .` from the project folder. Fork the DRH Mods Index if the launcher prompts you, then run the command again and open the proposed pull request.
4. After the reviewers merge the entry and the catalog refreshes, players can install Loadout from **DRH Launcher → Mods → Catalog**. [Publishing guide](https://github.com/Tutez64/Dungeon-Rampage-Haxe/blob/master/docs/making-a-mod.md#publish) · [DRH Mods Index](https://github.com/Tutez64/DRH-Mods-Index)

## Source references

- [Making a mod](https://github.com/Tutez64/Dungeon-Rampage-Haxe/blob/master/docs/making-a-mod.md)
- [DRH Mod API reference](https://github.com/Tutez64/DRH-Mod-API/blob/master/docs/api.md)
- [DRH V17 native weapon picker](https://github.com/Tutez64/Dungeon-Rampage-Haxe/blob/V17/src/uI/equipPicker/HeroWithEquipPicker.hx#L582) and [V20 native weapon picker](https://github.com/Tutez64/Dungeon-Rampage-Haxe/blob/V20/src/uI/equipPicker/HeroWithEquipPicker.hx#L575)
- [Full Inventory lifecycle hook](https://github.com/Tutez64/DRH-Mod-Full-Inventory/blob/master/src/Main.hx) and [version manifest](https://github.com/Tutez64/DRH-Mod-Full-Inventory/blob/master/mod.json)
- [Shared Pet equipment callback pattern](https://github.com/Tutez64/DRH-Mod-Shared-Pet/blob/master/src/Main.hx)
