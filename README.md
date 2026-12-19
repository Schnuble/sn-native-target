# VI:MP Raycast Tester

Inspect the object under the crosshair, copy its model, and place a temporary copy on a surface. The red line starts at the player's projected head. The debug panel shows the model name, 64-bit model key, name hash, position, distance, and available actions.

## Install

1. Extract the package or clone [sn-native-target](https://github.com/Schnuble/sn-native-target) into the server’s `resources` directory. Check that the manifest is at `resources/sn-native-target/fxmanifest.lua`. Rename the folder if GitHub added a branch suffix.
2. Review [config.lua](https://github.com/Schnuble/sn-native-target/blob/main/config.lua) before allowing players to connect. The default `Permission = false` gives every player access for private testing.
3. Add the following line to `server.cfg` and start the server.

```cfg
ensure sn-native-target
```

The resource includes its own English debug panel and model catalogs. It runs on VI:MP alone, with no framework, database, external UI, Node.js, or internet connection required at runtime. Run only one version of the tester. A framework with an integrated copy may already register the same commands and keys.

To restrict access, set `Permission = 'raycast.use'` in the config. Use the VI:MP console command `players` to find the tester's license. Replace `<license>` below with its value and grant access to a dedicated group in `server.cfg`.

```cfg
add_ace group.raycast raycast.use allow
add_principal identifier.license:<license> group.raycast
ensure sn-native-target
```

The server checks access when activating the tool and authorizing edits. The requesting client performs the edits using its local entity handles. Use an isolated test session. A vehicle can start syncing when occupied, and another script can change the state of a door or prop during a test.

## Quick test

Press **F7** or enter `/raycast` to toggle the tool. Use `/raycast on` and `/raycast off` to request a specific state. The panel leaves camera movement and input focus unchanged. Edit keys are inactive when the tester is closed, the pause menu is open or a UI has focus.

1. Aim at a freestanding prop such as a crate. Check the model and position.
2. Press **Page Up**, then aim at the ground and press **Page Down**. A copy should appear on the surface.
3. Aim at the copy and press **Delete** to remove it. **Home** clears the clipboard.
4. Close the tester with **F7**. The panel, line, and remaining unoccupied copies should disappear.

## Key bindings

Edit the `Keys` table in [config.lua](https://github.com/Schnuble/sn-native-target/blob/main/config.lua) and restart the resource. Use unique VI:MP keyboard names such as `F6`, `K`, `INSERT` or `PAGEUP`. Names are case insensitive. Set any binding to `false` to disable its shortcut. For example, `toggle = false` leaves the command available for opening and closing. The panel shows the configured bindings.

| Default | Config key | Action |
| --- | --- | --- |
| F7 | `toggle` | Open or close the tester. |
| Page Up | `copy` | Copy the targeted model and orientation, including its tint when available. |
| Page Down | `place` | Place a copy at the current hit. Keep the clipboard for repeated placement. |
| Home | `clear` | Clear the clipboard and cancel pending placement. Existing copies stay in place. |
| Delete | `interact` | Remove a copy, hide a map prop, toggle a vehicle lock, or interact with a door or window. The panel shows the current action. |
| Comma | `tintDown` | Try the previous tint. |
| Period | `tintUp` | Try the next tint. |
| Minus | `tintReset` | Restore the first tint read from this prop. |
| U | `scan` | Show or hide up to three nearby billboard candidates. |
| O | `building` | Test a door lock or a window joint, without deleting anything. |
| P | `swing` | Move an unlocked building door on a client that supports door tests. |

## Reading the panel

The ray starts at the rendered camera and extends **150 m** by default. This keeps the crosshair aligned with nearby surfaces in third person. The line and crosshair are local UI elements. If the head is off screen, only the crosshair remains.

- **Hit point** is the surface under the crosshair. **Entity position** is the object's origin. Coordinates are X, Y, Z in meters. Distance is measured from the camera.
- **Entity** is a local handle. For remote players the panel also shows the name and VI:MP connection ID when the player ped can be resolved.
- **Model** is the 64-bit key returned by `GetEntityModel`. **Name hash** is a 32-bit JOAAT value from `GetEntityModelNameHash` or `GetHashKey`. Hex formatting preserves precision. An unknown model can still be copied by key.
- **World geometry** means the ray hit a collision surface without a usable entity handle. A painted door or a prop baked into a wall may give this result. Objects without collision can be missed entirely.
- **Status** reports the shape test result and elapsed game time. Status 1 means pending, 2 means complete. A synchronous result can take 0 ms of game time even if it consumed CPU time.
- **Head** shows the resolved bone index or an estimate based on the ped position. The tester pauses when the screen fades out.

## Objects and cleanup

The tester places up to `MaxPlacements` simultaneous copies, 24 by default. On level ground, upright models rest on their lower bound when the client supplies dimensions. Other placements use the model origin. Aiming at empty sky provides no surface for placement.

Props and door copies are static. A door copy has no registered lock. Vehicles spawn stationary. Removing a tester-created vehicle requires it to be empty. Closing the tester releases occupied vehicles in place. Player and NPC models can be inspected and copied, but this version does not spawn peds. Peds and attached objects are protected from deletion.

For ordinary map props, **Delete** requests a local hide at the model origin. Equal models within `HideRadius` (0.10 m by default) can disappear together. Script-owned props are protected by default. **Enabling `RemoveScriptProps` allows irreversible deletion of other scripts' props.**

On an existing vehicle, **Delete** toggles its lock. When the tester closes, it attempts to restore the previous lock state. Vehicle synchronization can overwrite local changes.

Closing the tester or stopping the resource clears the clipboard and removes reversible overrides where the original entities are still available. No database or map files are edited.

## Building doors and windows

Aim at a movable leaf or pane. **O** checks the mechanism without hiding the object or changing its collision.

- On a **standard client**, **Delete** temporarily disables local collision on a detected building door. Press **Delete** again to restore collision immediately. `DoorPassageMs` sets the duration in milliseconds, with 10,000 as the default and 0 to disable the feature. The lock remains unchanged. Separate collision in the surrounding building can still block passage.
- On a client exposing **`VimpBuildingDoor`**, the panel shows **Door test client**. **O** or **Delete** requests an unlock and verifies the state after `DoorCheckMs`. **P** moves the unlocked door and checks its position after `DoorMotionMs`. A 0% reading means the door leaf is closed even when the lock is open. Press **O** again to release your override. The game or another script can keep the door unlocked.
- **Door (model name)** indicates a match based on naming. A confirmed mechanism requires a valid door ID and a successful state read. The optional test client resolves the ID from the entity on each write. See the [VISE door tests](https://github.com/letilav0/VISE/blob/main/docs/re-deep/world-doors-1.0.2.1.md) for background.
- Windows require the relevant [object natives](https://github.com/ragetools/vi-natives/tree/main/natives/OBJECT) and a movable joint. The tester checks joints 0 through 7 and selects the nearest one. **O** reports any joint on an unknown model. Add a verified window to `Windows` to enable movement. A rule cannot add a joint to fixed glass.

## Tints and billboards

`Tint.Min` and `Tint.Max` define the trial range, initially 0 through 7. A successful readback of `GetObjectTintIndex` does not guarantee a visible change. `Tint.Copy = true` includes the current index, including zero, in a copy. Attached props also display a parent handle if available.

**U** checks entries within `BillboardRadius` meters of the hit. **Nearby** means the client detected the catalog model within two meters of its recorded origin. **Catalog** means only that the recorded position is in range. A match does not establish which artwork belongs to the billboard frame.

## Configuration and catalogs

`Distance`, `Flags`, `Options`, `ResultFlag`, `HeadBones`, and `HeadOffset` control ray and head measurements. Keep the default filters when trying a new client build.

- `Synchronous = true` requests and reads a synchronous ray in the same game tick where supported. This call can block the game thread. `PanelMs = 100` limits regular scans to ten per second. Edit actions can take an additional sample.
- In asynchronous mode, one probe remains pending at a time until completion or `TimeoutMs`. The default `IntervalMs = 25` sets the usual delay between head projections. While waiting for a probe, the client requests another update after 1 ms.

To add a name or correct a door classification, edit the corresponding tables in [config.lua](https://github.com/Schnuble/sn-native-target/blob/main/config.lua). Use the 64-bit model key shown in the panel. Numeric overrides take precedence over names. Use `false` to exclude a false match.

```lua
Models = {
    [0x02015AC523C46996] = 'prop_am_door_comind_04a_l',
},
Doors = {
    prop_am_door_comind_04a_l = true,
    a_td_dcdoor_double_frame = false,
},
```

The bundled model index uses [RAGE Tools](https://github.com/ragetools/vi-data/tree/83e3ab27f58fd6afef54bd1ba0d0a09052468b33), [Kerosene](https://kerosene.gg/research/database/) and additional Sixnature model names. Keys follow [VI:MP's model key implementation](https://github.com/VI-MP/VI-MP/blob/develop/client/mapper.h). The billboard catalog uses [Ivansky1's Leonida placements](https://gist.github.com/Ivansky1/3717e4f4dcbc593b19aad9ae1fd57258).

## Package for VI:MP

The [package manifest](https://github.com/Schnuble/sn-native-target/blob/main/vimp-resource.json) describes a server resource. The Lua scripts run in VI:MP and the JavaScript runs in the debug panel. No separate JavaScript runtime is needed.

From a clean checkout of version 1.0.0, use Git to create an uploadable archive.

```sh
git archive --format=zip --prefix=sn-native-target/ --output=sn-native-target-1.0.0.zip HEAD
```

The [VI:MP package format](https://github.com/VI-MP/resources/blob/main/docs/FORMAT.md) requires the top-level directory to match the resource ID. GitHub's automatic source archive adds the branch or tag name to that directory. Use the command above for an upload. For a new release, set the same new version in both manifests before committing and adjust the output filename.

## License

Copyright © 2026 Schnuble. The resource code is licensed under the [GNU General Public License, version 3 only](https://github.com/Schnuble/sn-native-target/blob/main/LICENSE) (`GPL-3.0-only`). The catalog sources are credited above.
