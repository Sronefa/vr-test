# Shrunk

A personal VR survival game for the Pico 4. You are 3 cm tall (or another size you pick) in your friend's kitchen. Survive as many days as you can: find food and water, sleep in the mouse hole, and don't let her see you. If she does, run for a gap.

Food is scarce. Old crumbs on the floor can make you sick; the good ones fall next to her feet when she sits down to eat, twice a day. Leave too many and she cleans. Until she gets a close look, she thinks you are an insect.

Made with Godot 4.8. It runs on the headset alone.

## Get it on the headset

1. Open the latest green run under **Actions** and download `shrunk-pico4`. Unzip it to get `shrunk.apk`.
2. Connect the Pico 4 to the computer by USB and copy `shrunk.apk` into its internal storage.
3. In the headset, open **File Manager**, then **APKs**, and choose it to install. ([Steps with pictures](https://support.virtualwareco.com/help/en-us/71/227-headsets-como-instalar-apk))
4. Start **Shrunk** from the headset's **Library**.

Every build is signed with the same throwaway debug key (`tools/debug.keystore`), so a new version installs over the old one.

## Your own character models

The game uses any rigged humanoid in `.vrm` or `.glb` format. Without files, it falls back to simple shapes.

Each look for her is one folder, and the folder's name is up to you:

```
models/
  friends/
    evelyn/
      model.glb        needed (or model.vrm)
      barefoot.glb     the same model without shoes
      character.cfg    settings, only if something needs them
    somebody_else/
      model.vrm
  player/
    everyday.glb       your own body, one file for each outfit
    another_outfit.glb
```

1. Start the game once, so that its folder exists, then close it.
2. Copy the `models` folder to `Android/data/com.sronefa.shrunk/files` in the headset's internal storage and start the game again. On a PC, put it next to `project.godot`.
3. Touch the orange card in the menu (or press 6) to go through the looks. The game remembers the last one. A run you saved carries on with whichever look is chosen.

If a file can't be used, the menu says why, for example which bones are missing. The game sizes the models itself. Models below about 50,000 triangles are a sensible start for the headset. A single `models/friend.glb` still works too.

She leaves her boots at the front door, so she is barefoot all day. That is what `barefoot.glb` is for. Nothing else about her outfit changes. It must have the same bones; the game keeps only the parts that differ. Without it she looks as she does in `model.glb`.

Most models need no `character.cfg`. It fills in what the game can't guess, and every line is optional:

```
[character]
name="Evelyn"                     ; shown in the menu
hide=["Sword"]                    ; parts of the model to leave out
loose=["scarf"]                   ; more bones that swing, by words in their names

[bones]
hips="Bone_001"                   ; for bones with names the game doesn't know

[faces]
blink=["Eyes_Shut"]               ; blink, wide, tired, angry, smile, open

[materials]
skin=["mat_03"]                   ; skin, face, hair, metal, eyes, cloth

[feet]
smell=1.0                         ; 0 to 2, compared to the usual
ridges=1103                       ; skin ridges, for feet with their own second UV map
dirt_area=[0.47, 0.64, 0.36, 0.36]  ; where the dirt map lies on that UV map
```

Your own body is a file in `player/`, one for each outfit; the purple menu card goes through them. A single `player.glb` works too. The head is hidden from you, the spine, arms and legs follow your head and hands, and the feet step by themselves. It learns your height in the first seconds you stand. Some things show only on models made for them:

- crushed limbs, if the model has shape keys named `Crushed_L_ARM`, `Crushed_R_ARM`, `Crushed_L_LEG` and `Crushed_R_LEG`;
- blood, bruises, infection, scars, bandages, wear and filth on skin and clothes, if every point carries its place on the body at rest: across and up in the second UV map, front to back and arm (-1 left, 1 right) in the third, leg in the fourth.

Dirt on the soles shows only on models with a dirt map: a texture in the occlusion slot of the foot material, plus `dirt_area`. The smell and the rest of the dirt rules work with every model.

These work when the model has them: face shapes (blink, wide or tired or angry eyes, smile, open mouth; the names are in `FACE` in `scripts/rig.gd`), finger and toe bones, and loose hair or coat bones (`LOOSE` in the same file), which sway.

Models are drawn with the game's anime shader (`scripts/anime_look.gd`). It picks skin, face, hair, metal or eyes from words in the material names, such as `Hair` or `FaceSkin`, and treats the rest as cloth.

Git ignores the `models` folder, which is for trying things out. The characters that come with the app are in `characters/`, laid out the same way. To add one, copy its files there with a `.glb.import` file next to each model like the ones already there (it tells Godot to pack the file as it is), then check it with `godot --headless --path . -s tools/pack_check.gd`.

**Keep this repository private.** `characters/` holds downloaded models, and most licences don't allow sharing them. They stay in its history even if they are deleted later.

## Player size

Touch the blue card in the menu (or press 5) to go through 1.5, 2, 3, 4.5, 6 and 8.5 cm. Each size has its own record. The size is one number, `Kitchen.size_cm`, and the room, her body, distances and sounds all follow from it. Add more to `SIZES` in `scripts/game.gd`.

## Dangers of the house

- Bare wounds get dirty, faster when you crawl. A dirty wound gets infected, and that gets worse every day. Rinse it with a water drop and cover it with tissue. Once you are ill, only the ointment helps. It stands on the shelf in the bathroom cabinet: climb the cloth, then the pipe.
- Every other day she vacuums the open floor. The motor hides your noise, but the nozzle kills. Get under something.
- Spilled water and oil are slippery. Running over them ends in a fall.
- The hob and the oven door are hot around meals, and the towel hangs over the oven.
- The bathroom door opens for her and falls shut behind her. Crawl under it, and never stand in its way.
- Gum on the floor holds your foot until you yank yourself loose, which she can hear. A nail clipping cuts it quickly. Clippings also cut bare feet.
- A gummy or sweaty foot can take you along, glued to her sole. Every step hurts. Yank your arms to tear loose before she looks.
- "Ah... ah..." means a sneeze is coming. Get under something, or lie down.
- Every third day is laundry day. The basket in the bathroom is a fine hiding place until then.
- Her patience, hearing, sight and favourite trick are rolled for every run (`Friend.roll_traits()`).

## Her bedroom

Its door is in the kitchen's south wall. You can crawl under it; she opens it. The best food in the house stands on her nightstand, but only while she sleeps: chocolates and clean water, next to her face.

- She goes to bed in the evening, gets up once for a snack and lies down again. She turns over every 14 to 30 seconds. "Mmh..." and a shaking mattress come first, then whoever is in the way is crushed.
- Her breath drags you to the edge of the nightstand and blows you across it. Lie flat to hold on. Right in front of her mouth you get inhaled.
- The alarm clock goes off now and then. Three seconds later her hand lands on it.
- Noise near the bed adds up. When her snoring stops, freeze. Wake her in a mean mood and both feet come down beside the bed.
- Ways up: the duvet hanging down on both sides and at the foot, or the charger cable behind the glue board. The cable's bare stretch sparks every 5.5 seconds. A bookmark bridges the gap between bed and nightstand.
- The fan on the floor throws you across the room, straight at the traps. Its blades are open at the bottom, and behind it you are drawn in.
- Drawing pins are spilled between vanity and wardrobe: walk slowly. Mouse traps snap under your weight, or a moment after you take the cheese. Throw something at the plate first.
- The tower of comics sways, then falls along the aisle. Her perfume burns until you cover your mouth, and the straighteners stay hot for two minutes. The wardrobe door slams.

## Controls

| | Headset | Keyboard and mouse (quick checks on a PC) |
|---|---|---|
| Move, sprint | Left stick, click it | WASD, Shift |
| Turn | Right stick | Mouse |
| Jump | A | Space |
| Lie down or stand up | B | C |
| Climb, grab, throw | Grips | Left and right mouse button, Space to pull up |
| Eat and drink | Hold it to your mouth | Hold E |
| Keep quiet when out of breath, or halve a smell | Empty hand over your mouth | Q |
| Sleep (this saves) | Lie still in the mouse hole when tired or in the evening | Same |
| Use first aid | Wrap tissue or thread around the wound, rub water over it, hold a match still on a broken limb | Hold E |
| Belt (two small things) | Let go of them at your hip, grip there to take them | - |
| Make a bag (four things) | Hold a tissue and a thread together, then use it over your shoulder | Hold E with both |
| Carry a grape or biscuit | Grip it with both hands | Both mouse buttons |
| Hang up a hair to climb | Throw it at one of the brass pins on the furniture | Same |
| Climb any wall for 45 seconds | Press a piece of gum between your hands | Hold E |
| Ride along with her | Grip the loose threads that hang from her trousers behind the heel. It costs strength each step, and she may feel you | Same |
| Use her phone | Touch the keys with your hand. Scraps of paper around the house show the code. It tells her plans for the day and orders snacks | Look at a key and click |
| Pull free when pinned | Yank your hands | Shake the mouse |
| Restart after an ending | A | R |

## Where things are

| File | What it does |
|---|---|
| `scripts/game.gd` | Rounds, menu, endings |
| `scripts/body_health.gd` | Health per body part, bleeding, splints |
| `scripts/carry.gd` | The belt and the bag |
| `scripts/needs.gd` | Hunger, thirst, sleep and the length of a day |
| `scripts/mind.gd` | The mind bar, blackouts and their scars |
| `scripts/smells.gd` | Her boots and sock by the door |
| `scripts/captivity.gd` | Being kept: her moods, what she does, and the ways out |
| `scripts/owning.gd` | How she marks a captive: filth, bell, collar, costume, walks, the bad nurse, disgusting food, mockery |
| `scripts/marks.gd` | What is on you, what it does to you and how it comes off |
| `scripts/games.gd` | The games she makes you play: musical feet, red light green light, Simon says, staring |
| `scripts/punishments.gd` | The freezer, the shaker, the flypaper and the two fists |
| `scripts/enthralled.gd` | The ending after the third blackout |
| `scripts/footprint.gd` | Which body parts are under her foot, measured from the skin of the model she uses |
| `scripts/pin_state.gd` | Escape, release, capture or death while pinned |
| `scripts/player.gd`, `hand.gd` | Movement, climbing, grabbing |
| `scripts/friend.gd`, `suspicion.gd` | Her behaviour and senses |
| `scripts/friend_body.gd` | Her poses and her placeholder shapes |
| `scripts/character.gd` | One folder per look for her, and its settings |
| `scripts/rig.gd` | Loads and moves your character models |
| `scripts/quick_images.gd` | Reads the pictures inside a model file quickly |
| `scripts/kitchen.gd` | The room, items and hiding places |
| `scripts/bathroom.gd`, `swing_door.gd` | The bathroom and its door |
| `scripts/bedroom.gd` | Her bedroom: the room, its furniture and what lies in it |
| `scripts/bed.gd` | Her nights: getting in and out, turning over, breath, the alarm, the duvet |
| `scripts/traps.gd` | The fan, tacks, mouse traps, glue, cable, comics and perfume |
| `scripts/accidents.gd` | Riding her, sticking to her sole, sneezes and burps |
| `scripts/phone.gd` | Her phone and its code |
| `scripts/vision_fx.gd`, `sfx.gd` | Vision effects and generated sounds |

The surfaces of the house use `shaders/room.gdshader` (paint, wood, tiles, metal, cloth, paper), made with `Toon.room()`. There are no real-time shadows: `Kitchen._paint_floor()` draws them, and the sunlight, into one small texture when the room is built. Still objects are merged into one mesh per material.

The kitchen and the friend are built by code, so the editor's 3D view is empty until you press Play.

## Tests

```
godot --headless --import
godot --headless --path . --fixed-fps 72 -s tests/run_tests.gd
```

Add `-- a`, `-- b`, `-- c`, `-- d` or `-- f` to run one part. The parts can run at the same time.

## Pico notes

- The game uses the OpenGL (Compatibility) renderer, which Godot recommends for standalone headsets.
- Eye-tracked foveation is switched off on purpose. The Pico 4 has no eye tracker, and leaving it on [is reported to crash Godot games at launch](https://forum.godotengine.org/t/godot-xr-pico-4-export-broken/139688).
- The Pico plugin is not stored here. The build downloads version 5.2.1 of the [Godot OpenXR Vendors plugin](https://github.com/GodotVR/godot_openxr_vendors). Install the same version if you export from your own editor.
