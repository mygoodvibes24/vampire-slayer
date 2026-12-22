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

## The three vampires, as built (task 6)
In `game/assets/characters/driver/`, `waitress/`, `doorman/`, on Dominic's skeleton (59 bones).

| | Driver | Waitress | Doorman |
|---|---|---|---|
| Height as built | 1.78 m | 1.67 m, stands about 1.47 hunched | 2.30 m |
| Triangles, near / far | 10,076 / 2,647 | 11,912 / 3,169 | 12,358 / 3,256 |
| Draw calls | 2: all of him, hair | 2 | 1 |
| Colours in Practice | 3 sets | 3 sets | 1 |

- **Pictures:** one 1024 set each for everything (colour, relief, shade/roughness/part) and a 512 for hair. The lighter copy takes over at 15 m, 8 m in Phone Mode (`NEAR` in `vampire.gd`).
- **A crowd without twins:** `wear` in `characters.gd` is a list of colour sets over the same pictures: skin, first cloth, second cloth, hair. The blue channel of the `orm` picture says which is which (nothing on them is metal); 1 is the eyes, which throw light back. `main.vampire(name, who, at, yaw, variant, health, tough)` picks one.
- **Hit zones:** `hit` in `characters.gd`: "head", "body", "left arm", "right arm", "left leg", "right leg", capsules that follow the pose. `vampire.touched_by(a, b)` gives `[point, zone]` for a blade, `vampire.shot_by(a, b)` gives `[point, zone, metres]` for a bullet: the first part a straight shot goes into. Nothing reacts to the zone yet: task 7.
- **Stance:** `ref_idle_driver`, `ref_idle_waitress`, `ref_idle_doorman` in `tools/ref_moves.gd`. `twitch` makes her go through hers in snatches. The jaw drops when they are hurt.
- **Kicked:** `ref_knocked`: folds, lands on his seat, rolls up over his shoulders, drops crooked on one side, gets up. The Doorman is never knocked down.
- **Rebuild:** `tools/characters/folk/build.sh driver` (needs `CHAR_WORK` and `PY`). `people.py`: figure, face, triangles. `wear_<who>.py`: clothes and hair. `paint_<who>.py`: colours, blood, badges. Then import, `tools/retarget.gd` if the figure changed, `tools/bake_moves.gd -- --who=driver`.
- **Weak spots:** the waitress's locks are flat strips, a little like dreadlocks up close; stagger and death are still the old clips; badge and name tag are only readable close up; the Doorman's death puts a hand through the road for a moment while he burns.

### Lessons for the next body
- Same skeleton (`export.py`) means fingers, twist bones and moves work at once: an entry in `characters.gd`, `retarget.gd` for the old clips, `bake_moves.gd`, done. The vampires' stagger and death now live in `driver/clips.res`: `--from=res://assets/characters/driver/driver.glb --from-clips=res://assets/characters/driver/clips.res`.
- **Longer legs:** knees bent as much as on the short body make a crouch. `LIFT` and `UPRIGHT` in `retarget.gd` raise him and straighten his back. The Doorman's short legs needed nothing: his stagger and death fit as they are.
- **Feet:** measure the new gait with `tests/gait_probe.gd` and copy its numbers into `CLIPS` in `hero_anim.gd`, or the feet slide.
- **Sword arm:** the way the old bones roll is not carried over. `tools/wrist.gd` picks elbow and grip so that forearm and wrist stay human.
- The jacket and hair must be judged in the street, not in Blender: painted pale wear on edges showed as a ragged fringe there.
- **Memory:** if phones struggle, set `process/size_limit=512` on the six large textures. Not done for Dominic.
