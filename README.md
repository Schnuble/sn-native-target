![Raycast — VI:MP standalone entity and door inspector](https://raw.githubusercontent.com/Schnuble/sn-native-target/main/docs/images/raycast.jpg)

# Native Target

A standalone, English raycast inspector for VI:MP. Aim at an object to see its type, model, coordinates, distance and available actions in a compact monochrome panel. The tester leaves the mouse and camera under your control.

## Install

1. Place the resource in `resources/sn-native-target` with `fxmanifest.lua` at the top level.
2. Review [config.lua](config.lua) and [config/permissions.lua](config/permissions.lua). The default `Raycast.enabled = false` disables the ACE check. Use it on a private development server or restrict access before starting.
3. Add `ensure sn-native-target` to `server.cfg`. No framework, database, external UI or build step is required.

For restricted access, set `Raycast.enabled = true` in the server permission config and grant the configured ACE to your test group. Replace `<license>` with the tester's license from the VI:MP server console.

```cfg
add_ace group.raycast raycast.use allow
add_principal identifier.license:<license> group.raycast
ensure sn-native-target
```

Run only one raycast tester at a time to avoid overlapping bindings. The server checks permission when enabling the panel and before each edit. Changes are made on the requesting client. Other resources or vehicle synchronization can affect the outcome.

## Controls

Press **F7** or enter `/raycast`. The command also accepts `on` and `off`. If F7 also changes your camera, rebind `Keys.toggle` in [config.lua](config.lua). Set any key to `false` to disable that shortcut. Restart the resource after editing the config.

| Key | Action |
| --- | --- |
| F7 | Toggle the panel, ray and crosshair. Closing starts cleanup. |
| Page Up | Copy the targeted model, rotation and available tint to the tester's clipboard. |
| Page Down | Paste a local copy at the hit point. Repeat to place multiple copies. |
| Home | Clear the clipboard and cancel pending placement. |
| Delete | Remove a copy, hide a map prop, toggle a vehicle lock or interact with a door or window. |
| O | Toggle a building door lock override, test a window or probe a joint. |
| P | Open or close a confirmed, unlocked building door. |
| Comma / Period | Try the previous or next object tint. |
| Minus | Restore the saved tint. |
| U | Toggle up to three nearby billboard matches. |

To test placement, aim at a prop and press **Page Up**. Its model name appears under **Clipboard**. Point at the ground and press **Page Down** to place a copy. Aim at the copy and press **Delete** to remove it. Only props and vehicles can be pasted. Occupied vehicles and player peds are protected. Shortcuts pause when another UI has input focus.

![Raycast hitting a utility pole with its model in the clipboard and the paste shortcut available](https://raw.githubusercontent.com/Schnuble/sn-native-target/main/docs/images/prop-clipboard.png)

## Reading the panel

The probe starts at the rendered camera and travels through the center of the screen for up to 150 m by default. A line connects the projected head to the reticle in third person. The reticle stays visible when the head is off screen.

The current entity glows red on your client. Moving off the entity, pausing or closing the panel clears the effect. Set `Highlight = false` to disable it, for example when another resource controls entity highlights. World geometry has no individual entity to highlight.

- **Player** shows the name and server ID when a matching player ped can be resolved. **Ped** identifies an NPC. Vehicles, props, doors, windows and world geometry have separate labels.
- **Model key** is the 64-bit model identifier. **Name hash** is a 32-bit hash. **Entity** is the local handle. **Network ID** appears when available.
- **Origin XYZ** is the entity position. **Hit XYZ** is the point on the surface. Both use meters.
- **Cash override** reads the amount stored on the targeted prop via `N_0xfaee8de190fd4a1a`. A confirmed zero displays as **$0**. **Not set** means there is no explicit amount. The game may still roll a payout on pickup. **Unknown** means a zero could not be verified. **Unavailable** indicates a missing or invalid read. **Looted** appears when the game reports that state for a relevant object. The tester never assigns cash or modifies balances.
- **Door candidate** indicates a model match only. A **Door** requires the model guard, the native door check and a valid `VimpBuildingDoor` response. For a locked door, press **O** to unlock, then **P** to open. Aim at the moving door leaf again and press **P** to close. Press **O** again to release the override. The percentage is the signed open ratio. A closed door can still be unlocked.

![A locked door highlighted in red with its door ID, model key and O shortcut to unlock it](https://raw.githubusercontent.com/Schnuble/sn-native-target/main/docs/images/door-inspector.png)

## Configuration and cleanup

`Distance`, `PanelMs` and `IntervalMs` control range, probe frequency and line refresh. Use `Models`, `Doors` and `Windows` to add verified model names or exclude false positives. A model hint alone cannot enable door writes. Clients without the door bridge cannot move doors. The optional right-of-way test on those clients temporarily disables collision for `DoorPassageMs`. Set it to zero to disable it.

Closing the tester or stopping the resource attempts to remove unoccupied copies and restore model hides, tints, vehicle locks, window joints, door positions and lock overrides. Keep `RemoveScriptProps = false` to protect objects created by other scripts. Deleting those objects cannot be undone. `MaxPlacements` defaults to 24. Object tint support depends on the model. A billboard catalog match can exist without a collision entity.

## Development

From the repository root, run these checks with Lua 5.4. The tests stub game calls and do not require a running server.

```sh
lua tests/entity.lua
lua tests/cash.lua
lua tests/doors.lua
lua tests/highlight.lua
lua tests/session.lua
```

The [package manifest](vimp-resource.json) describes a server resource. To create a [VI:MP package](https://github.com/VI-MP/resources/blob/main/docs/FORMAT.md) with the required directory name, run the following command from a clean checkout.

```sh
git archive --format=zip --prefix=sn-native-target/ --output=sn-native-target-1.1.0.zip HEAD
```

## Credits and license

The model index uses [RAGE Tools](https://github.com/ragetools/vi-data/tree/83e3ab27f58fd6afef54bd1ba0d0a09052468b33), [Kerosene](https://kerosene.gg/research/database/) and additional Sixnature model names. Keys follow [VI:MP's model key implementation](https://github.com/VI-MP/VI-MP/blob/develop/client/mapper.h). The billboard catalog uses [Ivansky1's Leonida placements](https://gist.github.com/Ivansky1/3717e4f4dcbc593b19aad9ae1fd57258). See also the [VISE door tests](https://github.com/letilav0/VISE/blob/main/docs/re-deep/world-doors-1.0.2.1.md).

Copyright © 2026 Schnuble. Resource code is licensed under the [GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`).
