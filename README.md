# Binding Ride Along

An addon for [Binding](https://github.com/LazyPalm/BindingUpdated) with two riding features:

- **Riding Rule: Face Down**, an external Binding rule. While the rule is in force, the player rides every horse tied face down beneath it, strapped to a frame under the saddle, and still steers.
- **The dom rides along** on the player's horse. With the face-down rule in force the dom sits in the saddle; otherwise the dom sits behind the player. The dom boards when the player mounts and the dom is within range, and gets off when the player dismounts or a fight starts.

**Status: testing.**

## Requirements
- Skyrim SE / AE with SKSE and Address Library
- Binding with the external rules API and the `BindingRideChanged` event (`BindingPublicAPI.RegisterRule`, `BindingPublicAPI.IsRiding`). The riding event is in [BindingUpdated PR #25](https://github.com/LazyPalm/BindingUpdated/pull/25), not yet in a Binding release.
- PapyrusUtil (StorageUtil)
- NiOverride (RaceMenu)
- Open Animation Replacer
- SkyUI (MCM)
- Optional: SkyrimNet. When it is installed, the face-down ride, boarding and getting off are registered as events.

## How the face-down rule works
- `bindra_FaceDown` registers "Riding Rule:Face Down" with `BindingPublicAPI.RegisterRule` each time Binding opens its registration window after a load. Binding adds and removes the rule like its own rules (Rules Change event, MCM row with the option picker).
- While the rule is in force the player is in `bindra_FaceDownFaction`. The OAR submod `BindingRideAlong/FaceDown` swaps every rider locomotion, idle, turn, jump, stagger and swim clip for the face-down pose from Riding Styles 2 (open permissions). Mount, dismount and weapon clips stay vanilla.
- On Binding's `BindingRideChanged` (sent after Binding's Riding Outfit is on) the horse gets the riding frame (slot 45, the saddle slot) and the player the rider ropes (slot 61). Both come off on the dismount. If an outfit change takes the ropes off mid-ride, they go back on.
- The rider is moved and scaled with NiOverride on the `NPC` node, so riders of different sizes fit the frame.

## What's inside
- `BindingRideAlong.esp` (ESL-flagged): the Ride Along quest and passenger faction, the face-down quest, faction, frame and ropes, and the MCM quest.
- `SKSE/Plugins/BindingRideAlong.dll`, built from `src/` with CommonLibSSE-NG:
  - keeps the dom on the horse, anchored to the live saddle bone;
  - pins the camera;
  - after each load, calls `bindra_Main.OnGameLoaded`.
- `Scripts/`: `bindra_Main` (boarding, release, fade), `bindra_Native`, `bindra_FaceDown` + `bindra_FaceDownPlayer` (the rule), `bindra_Mcm`.
- `meshes/BindingRideAlong/FaceDown/`: the horse frame and the rider ropes.
- OAR submods: `BindingRideAlong/Passenger` (the dom's cart-driver idle becomes the horse-rider idle; copies of the vanilla rider idle) and `BindingRideAlong/FaceDown`.

## Settings
All settings are in the MCM ("Binding Ride Along"). They are global StorageUtil values:

| Setting | Default | What it does |
|---|---|---|
| `bindra_rider_z` / `bindra_rider_y` | 1 / 16 | Face-down rider height and forward/back offset |
| `bindra_rider_scale_fit` | 1 | Scale the face-down rider to a Nord's size |
| `bindra_rider_ref` | 52.93 | Reference head-pelvis distance in the pose (no MCM option) |
| `bindra_enabled` | 1 | The dom rides along |
| `bindra_facedown_fwd` / `_up` | 12 / -10 | Dom's seat in the saddle |
| `bindra_behind_fwd` / `_up` | -25 / -2 | Dom's seat behind the player |
| `bindra_dismount_on_load` | 1 | A save made while riding loads with the player on foot |
| `bindra_fade` | 1 | Screen goes black while the dom boards and the face-down gear goes on |
| `bindra_fade_gear_wait` | 8.0 | Longest wait in black for the face-down gear (no MCM option) |

Settings from the earlier built-in Binding rule (`bindc_ride_facedown_*`) are taken over once.

## Building
Run `build.cmd`. It needs VS 18 Build Tools and their bundled vcpkg, and uses a release-only overlay triplet. Then run `deploy.ps1 -Mod <MO2 mod folder>` to copy the DLL, scripts, plugin and meshes.
