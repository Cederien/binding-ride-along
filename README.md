# Binding Ride Along

An addon for [Binding](https://github.com/LazyPalm/BindingUpdated) in which the dom rides on the player's horse.

- **Face-down riding rule in force:** the dom sits in the saddle. The player hangs face down beneath the horse and still steers.
- **Otherwise:** the dom sits behind the player.

The dom boards when the player mounts and the dom is within range. The dom gets off when the player dismounts or a fight starts.

**Status: testing.** It needs Binding's face-down riding rule, which is still in review: [BindingUpdated PR #24](https://github.com/LazyPalm/BindingUpdated/pull/24).

## Requirements
- Skyrim SE / AE with SKSE and Address Library
- Binding, with PR #24 (`BindingUpdated.esm` must contain `bindc_RideFaceDownFaction`)
- PapyrusUtil (StorageUtil)
- NiOverride (RaceMenu)
- Open Animation Replacer
- Optional: SkyrimNet. When it is installed, boarding and getting off are registered as events.

## What's inside
- `BindingRideAlong.esp`: the quest and the passenger faction.
- `SKSE/Plugins/BindingRideAlong.dll`, built from `src/` with CommonLibSSE-NG:
  - keeps the dom on the horse, anchored to the live saddle bone;
  - pins the camera;
  - after each load, calls `bindra_Main.OnGameLoaded`.
- `Scripts/`: `bindra_Main` (boarding, release, settings, fade) and `bindra_Native`.
- An OAR submod, `BindingRideAlong/Passenger`. The dom plays the cart-driver idle, and the submod turns it into the horse-rider idle (the clips are copies of the vanilla rider idle).

## Settings
The settings are global StorageUtil values (see the header of `bindra_Main.psc`):

| Setting | Default | What it does |
|---|---|---|
| `bindra_enabled` | 1 | Turns the addon on or off |
| `bindra_facedown_fwd` / `_up` | | Seat position in the saddle |
| `bindra_behind_fwd` / `_up` | | Seat position behind the player |
| `bindra_dismount_on_load` | 1 | A save made while riding loads with the player on foot |
| `bindra_fade` | 1 | Screen goes black while the dom boards |
| `bindra_fade_gear_wait` | 8.0 | Longest wait in black for Binding's face-down gear |

## Building
Run `build.cmd`. It needs VS 18 Build Tools and their bundled vcpkg, and uses a release-only overlay triplet. Then run `deploy.ps1 -Mod <MO2 mod folder>` to copy the DLL and scripts.
