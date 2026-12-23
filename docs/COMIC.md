# The comic game

A new look from scratch: a dark inked comic book in real 3D. Story, voice, controls, moves, scale and cameras stay as they are. None of the old models or their pictures are used.

## How we work: pictures first
1. The pictures are drawn first and the owner looks at them. They are in `docs/art/`: `1-lair` to `8-queen` are the scenes, `turn.jpg` is Dominic from all sides.
2. Then the game is built after them. Every figure and place is held next to its picture until it looks like it, from the game's own camera.
3. One thing at a time. So far: Dominic, his sword and pistol, the vampire in the long coat, and a stand-in street to fight in. The other vampires and the real places come later.

## What is in `comic/`
Its own Godot 4.3 project. The live game in `game/` does not know about it.
- `assets/hero/`: Dominic (`dominic.glb`, one mesh, one picture), his gear, his moves
- `assets/vampire/`: the vampire (`man.glb`: long coat and short jacket in one file), his pictures, his moves
- `scenes/fight.tscn`: Dominic against one, then three, then four (the game starts here). `scenes/main.tscn`: the three practice dummies. Pause leads from one to the other
- `shaders/`: `ink` (flat light in steps, hatching fixed to the cloth, a rim of red or blue), `line` (the ink line round him), `flat`, `town`, `wet`; `vamp` (ink for him, with his colours) and `vamp_burn` (he turns to ash)
- `scripts/`: his moves, cameras and buttons as in the live game; new are `characters`, `street`, `dummy`, `effects`, `main`. The vampire: `vampire` (his body), `hunter` (his mind), `pack` (whose turn it is), `tails` (his coat)
- `make/`: the Blender scripts he is made with
- `source/`: the slimmed, cleaned models both men are built from (Godot does not look in there)
- `tests/checks.gd`: what must hold for Dominic. `tests/vamp_checks.gd`: for the vampires, with whole fights played. `tests/bot.gd` plays him there. `tests/look.gd`: pictures and films of any row of button presses

Play it: `godot --path comic`. For the browser: `comic/tools/build_web.sh`, then serve `build/comic/`.
Check it: `godot --headless --path comic --fixed-fps 60 -s res://tests/checks.gd`, and the same with `vamp_checks.gd`

## The vampire in the long coat
- 1.78 m, 13,500 triangles (11,300 with the short jacket). Four at once with Dominic and the street: at most about 55 draw calls and 165,000 triangles.
- He goes round Dominic, comes in when it is his turn, claws right or left, or leaps and bites; now and then he dodges a blow. Only one strikes at a time. 34 health, 16 for a claw, as in the live game.
- Five looks from the one body, in `scripts/characters.gd` under `wear`: black and burgundy, oxblood jacket, midnight blue, ash grey, olive jacket. `short` is the jacket, `tall` his size, the rest are colours.
- His own moves stand in `tools/ref_moves.gd` between "the vampire in the long coat" and "END man"; what he shares with the others and the pairs with Dominic are there too. After a change: `tools/bake_moves.gd -- --who=man`.

## How to rebuild the vampire
As Dominic below, with the scripts in `make/vampire/`. From `comic/source/vampire/` (copy it to WORK first) only the last two are needed; the earlier ones want the raw mesh, which is not in the repo.
1. `cut.py RAW.glb WORK`, `slim.py WORK`, `paint.py WORK OUT` (takes the pale patch off the coat, draws his eyes, and the map of coat, lining, waistcoat and hair)
2. `rig.py WORK man.glb`: bones, with coat tails and fingers
3. `pose.py WORK bends.jpg`: to look at

## How to rebuild Dominic
From `comic/source/dominic/` (copy it to WORK) step 4 alone gives the same `dominic.glb` again.
Needs Blender as a Python module (`bpy`). WORK is any empty folder with the generated base mesh in it as `dom.glb` (not in the repo).
1. `make/cut.py WORK/dom.glb WORK`: takes the generated mesh apart where arms, legs, collar and hands had grown together
2. `make/slim.py WORK 28500`: down to about 28,500 triangles, most kept in face and hands
3. `make/paint.py WORK dominic.jpg`: cleans the picture
4. `make/rig.py WORK dominic.glb`: 59 bones with the game's joint names, and weights
5. `make/pose.py WORK bends.jpg clay`: bends him far in every joint, to look at
6. `make/gear.py gear.glb gear.png`: sword, scabbard and pistol. `make/sky.py sky.jpg`: the sky
7. `tools/retarget.gd` lays walk, run, sprint and the heavy cut on his bones (needs the older body as the source: `game/assets/characters/dominic/`), `tools/bake_moves.gd` bakes all other moves from `tools/ref_moves.gd`
