# The comic game

A new look from scratch: a dark inked comic book in real 3D. Story, voice, controls, moves, scale and cameras stay as they are. None of the old models or their pictures are used.

## How we work: pictures first
1. The pictures are drawn first and the owner looks at them. They are in `docs/art/`: `1-lair` to `8-queen` are the scenes, `turn.jpg` is Dominic from all sides.
2. Then the game is built after them. Every figure and place is held next to its picture until it looks like it, from the game's own camera.
3. One thing at a time. So far: Dominic, his sword and pistol, and a stand-in street with three practice dummies. The vampires and the real places come later.

## What is in `comic/`
Its own Godot 4.3 project. The live game in `game/` does not know about it.
- `assets/hero/`: Dominic (`dominic.glb`, one mesh, one picture), his gear, his moves
- `shaders/`: `ink` (flat light in steps, hatching fixed to the cloth, a rim of red or blue), `line` (the ink line round him), `flat`, `town`, `wet`
- `scripts/`: his moves, cameras and buttons as in the live game; new are `characters`, `street`, `dummy`, `effects`, `main`
- `make/`: the Blender scripts he is made with
- `tests/checks.gd`: what must hold for him. `tests/look.gd`: pictures and films of any row of button presses

Play it: `godot --path comic`. For the browser: `comic/tools/build_web.sh`, then serve `build/comic/`.
Check it: `godot --headless --path comic --fixed-fps 60 -s res://tests/checks.gd`

## How to rebuild Dominic
Needs Blender as a Python module (`bpy`). WORK is any empty folder with the generated base mesh in it as `dom.glb` (not in the repo).
1. `make/cut.py WORK/dom.glb WORK`: takes the generated mesh apart where arms, legs, collar and hands had grown together
2. `make/slim.py WORK 28500`: down to about 28,500 triangles, most kept in face and hands
3. `make/paint.py WORK dominic.jpg`: cleans the picture
4. `make/rig.py WORK dominic.glb`: 59 bones with the game's joint names, and weights
5. `make/pose.py WORK bends.jpg clay`: bends him far in every joint, to look at
6. `make/gear.py gear.glb gear.png`: sword, scabbard and pistol. `make/sky.py sky.jpg`: the sky
7. `tools/retarget.gd` lays walk, run, sprint and the heavy cut on his bones (needs the older body as the source: `game/assets/characters/dominic/`), `tools/bake_moves.gd` bakes all other moves from `tools/ref_moves.gd`
