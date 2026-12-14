# Agent instructions for Loadout

## Project scope

Loadout is a Haxe mod for Dungeon Rampage Haxe. Its v0.1 feature is **Set A**, **Set B**, and **Set C** for the hero shown in **Town → Inventory → Weapons**. Players can save, rename, preview, overwrite, and apply presets. Keep Full Inventory compatibility in view when changing the UI or gear flow.

Read [the development phases](docs/development-phases.md) before changing the project. Use each phase's exit criteria to report progress. Record source verification and in-game results explicitly, with the tested versions.

## Working with DRH

- Use the official mod template. The manifest ID is `loadout`. The Haxe entry is `src/Main.hx` in `mods.loadout` and extends `mods.api.Mod`.
- Use the public Mod API for the state and UI it exposes. Keep native hooks limited to the town inventory, its selected avatar, and the normal gear operations. Declare `"uses": ["extends"]` and record tested DRH tags in `mod.json` when using native classes.
- Resolve the target hero from the weapon picker. Use the owned avatar ID and the weapon's individual inventory ID. Preserve slot indices and empty slots explicitly.
- Reuse the game's eligibility checks and native equip and unequip paths. Let the game apply its normal restrictions for weapon type, hero level, slot, and storage. Use fresh inventory objects for operations after an update.
- Keep one gear move in flight. Verify the resulting gear before continuing. On failure or a change of hero or relevant screen, stop issuing moves, refresh from live state, and show the actual result. Retry from that state.
- Own the added UI controls and their cleanup. Leave the existing paging and card handlers in place, and use inventory lifecycle events and change callbacks to refresh the panel. Use game-provided weapon icons at runtime when available.

## Preset data

Use a versioned file named `loadouts.json` under `context.data`. Keep `settings.json` for the Mod API. Store each account's presets by owned hero ID. Include stable preset and item IDs, labels, and explicit slot values. Reopening the inventory should show the saved presets and the current live equipment. If saved data is unreadable, surface the issue and retain the original file.

## Verification and release

- Run `--check-mod` and `--run-mod` through DRH Launcher as appropriate. Use a real game session for claims about equipment changes.
- For equip changes, verify one move from storage and one occupied-slot swap, then check a missing weapon and an interrupted apply. For UI or release changes, launch with Full Inventory enabled on a mutually supported DRH version and verify both mods.
- Record compatibility only for combinations tested together. The phase plan has the source references and release checks. Public publishing is optional.
