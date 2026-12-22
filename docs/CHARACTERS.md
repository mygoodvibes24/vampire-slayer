# New characters, built in Blender (owner, Dec 21)

The owner wants every Daywalker body gone: Sol as the hero and one vampire model used three times. They do not match the new game and cause visible faults. **Decision: build the new ones in Blender, no Higgsfield credits.** The clips in `MOVES_FROM_VIDEO.md` are the reference for the mood: dark, lean, practical, real fabric and leather.

## How
- Blender 5.3 runs here without a window (`pip install bpy`, Python 3.13; checked).
- Bodies start from the MakeHuman base through the MPFB add-on: real proportions, separate fingers, face shapes for expressions and speech. Shape each one with its targets, then sculpt and edit until it is its own person.
- Use only packs marked **CC0** on https://static.makehumancommunity.org/assets/assetpacks.html . Skip CC-BY ones. Log every asset used in `game/assets/CREDITS.md`.
- Clothes are modelled and fitted per character. Bake normal, colour and roughness into small textures. Hide or delete skin under clothes.
- Build scripts go in `tools/characters/`, so any character can be rebuilt or changed. Export GLB, metres, with Lossy textures.
- Existing swings, kicks and walks are retargeted to the new skeleton. Scale stays as approved in `world_scale.gd`.
- Phone budget: hero about 20k triangles, vampires 8-12k with a lighter copy for distance, one 1024 texture set each.

## Who
| | Look |
|---|---|
| **Dominic**, 1.83 m | 34, lean and strong. Short dark fitted jacket to the waist, dark shirt, work trousers, boots, one glove, scabbard on a chest strap. Tired face, a scar at the neck where he was bitten. Not Sol, not Blade: no long coat, no locs, no sunglasses, no tattoos |
| **The driver**, 1.78 m | Fifties, heavy round the middle, city bus uniform, tie loose, blood down the collar |
| **The waitress**, 1.68 m | Late twenties, thin, black waitress dress and apron, one shoe gone. Fast |
| **The Doorman**, 2.30 m | His own body: huge neck, hands and shoulders, short legs for his size, dinner suit split at the seams |

Vampires: grey skin, dark round the eyes, eyes that catch light, longer canines. Colour and clothing variants so a crowd is not twins.

## Order
1. **Dominic**, in game and moving, for the owner to approve
2. The three vampires
3. Later: Tess, June, Isolde, the Matron

## Putting a new body in
Everything that belongs to one body is its entry in `game/scripts/characters.gd`; the comments there explain each field.

1. **Scene:** a `Skeleton3D` with a skinned `Mesh`, an `AnimationPlayer` beside it. Metres, facing +Z, feet on the ground.
2. **Joints needed:** the 22 names in `JOINTS` in `game/scripts/body_anim.gd` (hips, three spine, neck, head; each side shoulder, upper arm, forearm, hand, thigh, shin, foot, ball of the foot). Bones named otherwise go in `bones`. Extra bones (fingers, face, more spine) are fine, but not between upper arm, forearm and hand, or between thigh, shin and foot: use a rig without twist bones there.
3. **Rest pose:** any. `rest_fix` turns bones that do not lie in the neutral way at rest (upright, facing +Z, soles flat, palms to the thighs).
4. **Hero only:** `grip` (sword in the right hand) and `mount` (sword on the back).
5. Run `godot --headless --path game -s "$PWD/tools/bake_moves.gd"`. This writes every `ref_*` move for every body, fitted to its own arms and legs. Hero moves can go on any body with `"rig": "hero"`.
6. **Not covered:** the older clips (idle, walk, run, sprint, their sword versions and the heavy cut; for vampires idle, stagger and death) are tied to the old skeletons and must be retargeted into the new scene separately.
7. Run both checks, then look at `tests/film.gd` strips. `bones` and `rest_fix` are written but only tested with the two old skeletons.

## Dominic, as built (task 5A)
In `game/assets/characters/dominic/`. He is **not in the live game yet** and is left out of the web export (`exclude_filter` in `export_presets.cfg`; part B must take that out).

| | |
|---|---|
| Height | 1.83 m |
| Triangles | 20,232 with sword and scabbard |
| Draw calls | 5: body and clothes, head and hands, hair, sword hilt, blade |
| Skeleton | 59 bones: the game's 22 names, jaw, eyes, three joints a finger, and `...ArmTwist` / `...ForeArmTwist` as side branches |
| Face shapes | blink, jaw_open, brow_down, visemes aa, E, O, PP, FF |
| Textures | body 1024 and head 1024 (colour, relief, shade/roughness/metal), hair 512. Lossy |
| Size | model 1.2 MB; about 4 MB in all once imported |
| Share of the picture's width | 18.4% at the Normal camera |

- **See him:** `xvfb-run -a -s "-screen 0 1700x1000x24" godot --path game --rendering-driver opengl3 -s res://tests/dominic.gd -- --out=DIR` puts him in the real street. `tools/characters/pose.py` renders the test poses in Blender.
- **Materials:** `dress()` in `tests/dominic.gd` has the settings. Hair, beard and lashes need `dominic/hair.gdshader`, which cuts holes where the picture is empty.
- **Fist:** `curl()` in `pose.py` closes the hand round a 3 cm grip, thumb included. Copy its axes and shares.

### How to change his looks
Everything is in `tools/characters/look.py`. Then run `tools/characters/build.sh` (needs `CHAR_WORK` and `PY`, see its first lines).

| Change | In `look.py` | Then |
|---|---|---|
| Skin tone | `SKIN["tone"]` | `build.sh paint` |
| Jacket, shirt, trousers, boots, glove, strap colour and wear | `JACKET`, `SHIRT`, `TROUSERS`, `BOOTS`, `GLOVE`, `STRAP` | `build.sh paint` |
| Eye colour | `EYES` | `build.sh paint` |
| Hair length, fade, colour, or none | `HAIR` (the hairline itself is `LINE` in `hair.py`) | `build.sh parts` |
| Beard length, thickness, grey, or none | `BEARD` (its outline is `beard()` in `hair.py`) | `build.sh parts` |
| Face and build | `TARGETS`, `MACRO`, `HEIGHT` | `build.sh` |
| Triangles | `TRIS` | `build.sh parts` |

Colours are linear light, not the numbers a colour picker shows. The bite scar is `BITE` and the lines after it in `paint.py`.

### Part B, putting him in
1. His entry in `characters.gd`: `mount` and `grip` for the sword, and a separate `Sword`, `Scabbard`, `Fist` and `OpenHand` as `sheath.gd` expects. The scabbard is part of his body mesh now. With real fingers, `Fist` and `OpenHand` become finger poses.
2. Retarget the old clips (idle, walk, run, sprint, sword versions, heavy cut), then run `bake_moves.gd` for the rest.
3. Drive the twist bones in code: the forearm one takes about half the hand's roll, the upper-arm one gives back about two thirds of the arm's. `twist()` in `pose.py` shows it. Undriven, they simply follow.
4. Wounds and burning use the same shader file; check them on him.
5. Check on a phone. If memory is tight, set `process/size_limit=512` on his six large textures.
