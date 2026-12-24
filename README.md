# Shrunk

A personal VR survival game for the Pico 4. You are 3 cm tall in your friend's kitchen. Survive as many days as you can: find food and water, sleep in the mouse hole, and don't let her see you. If she does, run for a gap.

Food is scarce. Old crumbs on the floor can make you sick; the good ones fall next to her feet when she sits down to eat, twice a day. Leave too many and she cleans. Until she gets a close look, she thinks you are an insect.

Made with Godot 4.8. It runs on the headset alone.

## Get it on the headset

1. Open the latest green run under **Actions** and download `shrunk-pico4`. Unzip it to get `shrunk.apk`.
2. Connect the Pico 4 to the computer by USB and copy `shrunk.apk` into its internal storage.
3. In the headset, open **File Manager**, then **APKs**, and choose it to install. ([Steps with pictures](https://support.virtualwareco.com/help/en-us/71/227-headsets-como-instalar-apk))
4. Start **Shrunk** from the headset's **Library**.

Every build is signed with the same throwaway debug key (`tools/debug.keystore`), so a new version installs over the old one.

## Controls

| | Headset | Keyboard and mouse (quick checks on a PC) |
|---|---|---|
| Move, sprint | Left stick, click it | WASD, Shift |
| Turn | Right stick | Mouse |
| Jump | A | Space |
| Lie down or stand up | B | C |
| Climb, grab, throw | Grips | Left and right mouse button, Space to pull up |
| Eat and drink | Hold it to your mouth | Hold E |
| Keep quiet when out of breath | Empty hand over your mouth | Q |
| Sleep (this saves) | Lie still in the mouse hole when tired or in the evening | Same |
| Use first aid | Hold it to your chest and let go | Hold E while letting go |
| Pull free when pinned | Yank your hands | Shake the mouse |
| Restart after an ending | A | R |

## Where things are

| File | What it does |
|---|---|
| `scripts/game.gd` | Rounds, menu, endings |
| `scripts/body_health.gd` | Health per body part, bleeding, splints |
| `scripts/needs.gd` | Hunger, thirst, sleep and the length of a day |
| `scripts/footprint.gd` | Which body parts are under her foot |
| `scripts/pin_state.gd` | Escape, release, capture or death while pinned |
| `scripts/player.gd`, `hand.gd` | Movement, climbing, grabbing |
| `scripts/friend.gd`, `suspicion.gd` | Her behaviour and senses |
| `scripts/friend_body.gd` | Her placeholder model |
| `scripts/kitchen.gd` | The room, items and hiding places |
| `scripts/vision_fx.gd`, `sfx.gd` | Vision effects and generated sounds |

The kitchen and the friend are built by code, so the editor's 3D view is empty until you press Play.

## Tests

```
godot --headless --import
godot --headless --path . --fixed-fps 72 -s tests/run_tests.gd
```

## Pico notes

- The game uses the OpenGL (Compatibility) renderer, which Godot recommends for standalone headsets.
- Eye-tracked foveation is switched off on purpose. The Pico 4 has no eye tracker, and leaving it on [is reported to crash Godot games at launch](https://forum.godotengine.org/t/godot-xr-pico-4-export-broken/139688).
- The Pico plugin is not stored here. The build downloads version 5.2.1 of the [Godot OpenXR Vendors plugin](https://github.com/GodotVR/godot_openxr_vendors). Install the same version if you export from your own editor.
