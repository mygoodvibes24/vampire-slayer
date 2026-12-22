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
| **The Man** (`driver`), 1.78 m | A night-club predator of today: slicked hair, long black leather coat with a low sharp collar and red lining, red shirt |
| **The Woman** (`waitress`), 1.68 m | Long heavy black hair, belted leather coat to the thigh, tall boots. Fast |
| **The Doorman** (`doorman`), 2.30 m | Bald, massive, still as a statue; long double-breasted black coat, red tie |
| **Walter** (`busman`), 1.78 m | The dead driver of the 14, only in the Story: his uniform coat and cap, neat, turned not long ago |

Vampires (owner, Dec 22: they must read as vampires at once): skin smooth and pale as marble, slightly pointed ears, dark lips, long upper fangs that show when they hiss, eyes that glow red across the street, long dark nails. Clothes dark, whole and elegant. No rot, no rags, and no film character's look. Colour sets so that a crowd is not twins.

## Order
1. **Dominic**, in game and moving, for the owner to approve
2. The three vampires
3. Later: Tess, June, Isolde, the Matron

## Putting a new body in
Everything that belongs to one body is its entry in `game/scripts/characters.gd`; the comments there explain each field.

1. **Scene:** a `Skeleton3D` with a skinned `Mesh`, an `AnimationPlayer` beside it. Metres, facing +Z, feet on the ground.
2. **Joints needed:** the 22 names in `JOINTS` in `game/scripts/body_anim.gd` (hips, three spine, neck, head; each side shoulder, upper arm, forearm, hand, thigh, shin, foot, ball of the foot). Bones named otherwise go in `bones`. Extra bones (fingers, face, more spine) are fine, but not between upper arm, forearm and hand, or between thigh, shin and foot. Twist bones as side branches (`LeftForeArmTwist`, `LeftArmTwist`) are driven by `body_anim.gd` on any body that has them.
3. **Rest pose:** any. `rest_fix` turns bones that do not lie in the neutral way at rest (upright, facing +Z, soles flat, palms to the thighs).
4. **Hero only:** `grip` (sword in the right hand) and `mount` (sword on the back).
5. Run `godot --headless --path game -s "$PWD/tools/bake_moves.gd"`. This writes every `ref_*` move for every body, fitted to its own arms and legs. Hero moves can go on any body with `"rig": "hero"`.
6. **Older clips** (walk, run, sprint, sword versions, heavy cut; vampires' stagger and death) go over with `tools/retarget.gd`; its first lines explain it.
7. Run `scale_checks`, `combat_checks` and `body_checks`, then look at `tests/film.gd` strips from the side and from the game camera.

## Dominic, as built (task 5)
In `game/assets/characters/dominic/`, in the live game since Dec 22.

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

- **See him:** `xvfb-run -a -s "-screen 0 1700x1000x24" godot --path game --rendering-driver opengl3 -s res://tests/portrait.gd -- --out=DIR` puts him in the real street. `tools/characters/pose.py` renders the test poses in Blender.
- **Materials:** `looks` in his `characters.gd` entry. `lift` is extra light from all round and along his outline so that he reads against the dark street; vampires have none. Hair, beard and lashes use `shaders/hair.gdshader`, which cuts holes where the picture is empty.
- **Fingers:** `scripts/hands.gd`, from open and easy (0) to a closed fist (1). `sheath.gd` says when.
- **Sword and scabbard** are meshes of their own in the glb. `export.py` prints the `mount` to copy into his entry. A raised thigh pushes the scabbard aside (`_clear()` in `sheath.gd`).
- **Idle** is hand-posed (`ref_idle`), with breathing and blinking added in `hero_anim.gd`.
- **Weak spots:** the wind-up of the single heavy cut still squats wide (old clip); the sword wrist bends up to about 80 degrees at the ends of some cuts and kicks; in the flying kick the scabbard's end brushes a thigh for a moment; the hero has no wound or burn effect, that comes with his health (task 9).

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

## The vampires, as built (redesigned Dec 22)
In `game/assets/characters/driver/`, `waitress/`, `doorman/`, `busman/`: the names in the code are the old ones. On Dominic's skeleton (its 59 bones, names and heights unchanged) with side bones for lips, brows, coat and hair.

| | The Man | The Woman | The Doorman | Walter |
|---|---|---|---|---|
| Height | 1.78 m | 1.68 m | 2.30 m | 1.78 m |
| Triangles, near / far | 11,957 / 2,809 | 12,060 / 2,896 | 11,792 / 2,592 | 11,215 / 2,537 |
| Draw calls | 1 | 1 | 1 | 1 |
| Colour sets | 3 | 3 | 1 | 1 |

- **Pictures:** one 1024 set each for everything, hair too (colour, relief, shade/roughness/part). The lighter copy takes over at 15 m, 8 m in Phone Mode (`NEAR` in `vampire.gd`).
- **Colours:** `wear` in `characters.gd`: skin, first cloth, second cloth, hair over the same pictures. The blue channel of `orm` says which is which: 0.25 skin, 0.5 and 0.75 cloth, 0.875 hair, 1 eyes. Skin takes more of a little light and never more than so much of a lamp's (`character_body.gdshaderinc`).
- **Eyes:** `eyes.gd` draws the glow of all of them in one go, never smaller than a few pixels. Dim at rest; they flare when he wakes, hisses or strikes.
- **Hiss:** `Jaw`, `LipLeft/Right`, `BrowLeft/Right` in `vampire.gd`: the corners of the lips go up over the fangs.
- **Hands:** hang open, palm to the thigh; the fingers bend to claws to strike (`claws` in `characters.gd`).
- **Coat and hair:** `tails.gd`. Not simulated: each piece hangs, trails behind the way he goes, is pushed out by the leg under it and stays above the street. The Woman's front locks are bones of her head kept to her breast, so they leave with it.
- **Walter** has `"kin": "driver"`: numbers and moves are the Man's. He is a seventh vampire made by `long_night.gd`; Practice sends him away.
- **Hit zones:** `hit` in `characters.gd`, unchanged. `vampire.touched_by(a, b)` gives `[point, zone]` for a blade, `vampire.shot_by(a, b)` gives `[point, zone, metres]` for a bullet.
- **Moves:** `tools/ref_moves.gd`: at rest upright and still; the head turns slowly, then eyes and teeth; a straight unhurried walk; runs low with the arms swept back. Lengths, strides and hit moments are the old ones.
- **Kicked:** `ref_knocked`: folds, lands on his seat, rolls up over his shoulders, drops crooked on one side, gets up. The Doorman is never knocked down.
- **Rebuild:** `tools/characters/folk/build.sh driver` (needs `CHAR_WORK` and `PY`). `people.py`: figure, face, triangles. `wear_<who>.py`: clothes and hair, cut by `tailor.py`. `paint_night.py`: colours. Then import, `tools/bake_moves.gd -- --who=driver`.
- **See them:** `tests/lineup.gd` (all of them in the street, from near and far) and `tests/moves.gd` (strips of what they do), both with `-- --out=DIR`.
- **Weak spots:** in a wide lunge the rear leg can show through the coat for a frame or two; stagger and death are still the old clips.

### Lessons for the next body
- Same skeleton (`export.py`) means fingers, twist bones and moves work at once: an entry in `characters.gd`, `retarget.gd` for the old clips, `bake_moves.gd`, done. The vampires' stagger and death now live in `driver/clips.res`: `--from=res://assets/characters/driver/driver.glb --from-clips=res://assets/characters/driver/clips.res`.
- **Longer legs:** knees bent as much as on the short body make a crouch. `LIFT` and `UPRIGHT` in `retarget.gd` raise him and straighten his back. The Doorman's short legs needed nothing: his stagger and death fit as they are.
- **Feet:** measure the new gait with `tests/gait_probe.gd` and copy its numbers into `CLIPS` in `hero_anim.gd`, or the feet slide.
- **Sword arm:** the way the old bones roll is not carried over. `tools/wrist.gd` picks elbow and grip so that forearm and wrist stay human.
- The jacket and hair must be judged in the street, not in Blender: painted pale wear on edges showed as a ragged fringe there.
- **Memory:** if phones struggle, set `process/size_limit=512` on the six large textures. Not done for Dominic.
