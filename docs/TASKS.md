# Tasks

One at a time, in order. **Play link:** https://mygoodvibes24.github.io/vampire-slayer/ (opens without Claude; every push to `main` updates it)

**Backup link:** https://claude.ai/artifact/Vc2oHFr9kgD5usCaLxAbSj (private to the owner) - artifact slug: `e7a405bf-15fd-4660-b813-ca1dad357514`

- [x] **1. First playable: one street at RE9 scale.** Main menu with Phone Mode, one downtown street, the hero walking in it, touch and PC controls, three standing vampires for size. No fighting.
- [x] **2. Owner's size check.** Approved Dec 21, exactly as built: no size, lens or normal camera distance changes without the owner. All three CAM distances stay.
- [x] **3. Sword: quick swing and heavy swing, on vampires that react.** Details below.
- [x] **4. Sword moves posed by hand, and the KICK button**, from [`MOVES_FROM_VIDEO.md`](MOVES_FROM_VIDEO.md) (test only, named `ref_*`). Details below.
- [x] 5A. **Dominic's new body, made in Blender**: modelled, rigged, pose-tested and seen in the street, not in the live game ([`CHARACTERS.md`](CHARACTERS.md))
- [x] 5B. **Dominic is in the game** in place of Sol, with every move, real fists and fingers, sword on the back. As built: [`CHARACTERS.md`](CHARACTERS.md). Not yet played on a real phone
- [x] 6. **The driver, the waitress and the Doorman**, made in Blender; the shared vampire is gone. In Practice: two drivers, three waitresses, no two alike, and the Doorman at the door of The Lantern. Each has his own stance, hit zones and a lighter copy for distance; a kicked fledgling tumbles and gets up. As built: [`CHARACTERS.md`](CHARACTERS.md). Not yet played on a real phone
- [ ] 7. **Next: animations, and sword + kick + gun as one fight** (owner's priority, Dec 22). Details below.
- [ ] 8. **Jump and dash** (owner, Dec 21). Details below.
- [ ] 9. Fledglings that wake, chase and attack; the hero's health, death and retry
- [ ] 10. **Prologue part 1** (beats 1-3): Story on the main menu, objectives, radio lines with subtitles, checkpoints
- [ ] 11. Parry, dodge, stake finisher
- [ ] 12. **Prologue part 2** (beats 4-5): the laundry, June, the Doorman
- [ ] 13. **Prologue part 3** (beats 6-7): Isolde, the bite, the title
- [ ] 14. Tess, June and Isolde in Blender, then voices. Ask the owner before spending credits
- [ ] 15. Act 1

The order follows "Building order" in [`CAMPAIGN.md`](CAMPAIGN.md). Searching, the three powers and day and night come in with the missions that need them.

## The sword (task 3), as built
- **Worn on the back** in a scabbard. The first attack draws it straight into the cut; about 4 seconds after the last swing, with no vampire near, he puts it away over his shoulder. He can walk or run while he does, and an attack at any moment of it goes straight back to fighting.
- **Tap** for a quick swing, up to three in a row; a tap during a swing is remembered. **Hold** about a third of a second for the heavy swing, which staggers. Three quick hits kill a fledgling. The Doorman takes far more and flinches only on a heavy.
- A swing turns and steps him to the nearest vampire in front, or in a row to one beside or behind him. Moving cuts the late part of a swing short.
- A hit counts when the blade itself passes through a body, once per swing for each vampire.
- The vampires in Practice react, die to ash and come back after about 10 seconds. They do not chase or attack yet.
- **Where it is:** `swings.gd` (every timing and damage number), `sheath.gd` (draw and put away), `hero_anim.gd`, `vampire.gd`, `effects.gd`. `practice.gd` is the open street as a mode; a mission is another such script, added to `MODES` in `main.gd`.
- How it should feel: [`FIGHT_STYLE.md`](FIGHT_STYLE.md).

## Kicks and hand-posed moves (task 4), as built
- **KICK** (right mouse or F, gamepad B or RB): a high side kick to the chest, the leg held out a moment. Pressed again it goes out again from the knee, to the same vampire or one on either side. While sprinting: a low run, a turn and a leaping spin kick.
- A kick throws a fledgling on his back, with dust, and he gets up again. With a wall or a car right behind him he only reels. The Doorman rocks back and stays put.
- **ATTACK** taps: down from overhead, low across, rising cut held upright. If the nearest vampire is behind him he stabs back without turning round. Held with two or more close by: a full spin that cuts each once.
- Cut and kick follow each other in any order; two presses can wait.
- Sword in hand he stands dead still, and his eyes go to the next vampire. Vampires watch him when he is near. One who stands between the camera and him is drawn see-through.
- Practice has three more fledglings on the road ahead of the start.
- **Where it is:** `tools/ref_moves.gd` (the poses), `tools/bake_moves.gd` (how a pose is written; run it after a change), `swings.gd` (timing, damage, reach). A pistol shot would be another word in `hero.gd` `_choose()`.
- **Buttons:** `touch_controls.gd` `THUMB` already has places for JUMP and GUN; add them to `SHOWN`. Free for them: Space, gamepad A, LB, LT.
- **Not done yet:** the heavy cut on a single vampire is still an older clip; a second kick passes over one who is already lying down; a cut chain goes for the nearest one each time, not a new one on purpose; not yet played on a real phone.

## Jump and dash (task 8), what to build
- **JUMP** button on the phone (Space, gamepad A). A real, weighty jump: about 1 m standing, further with a run. No double jump for now. He can land on car bonnets and roofs, the bus and low walls, and drop off them; he still cannot leave the street.
- **Dash** by tapping RUN; holding RUN still runs (PC: tap or hold Shift; gamepad B or LB, whichever is free). About 3 m, quick, in the stick's direction, backwards with no direction. It gets him out of the way of a blow, passes between vampires but never through walls or cars, and cannot be spammed.
- **In a fight:** jump + ATTACK is a falling overhead cut, jump + KICK a flying kick, dash + ATTACK a fast lunge. Dash cuts the late part of any swing short.
- Later, once he has Isolde's powers in Act 1, the dash gets faster and the jump higher. In the Prologue he is only human.

## Animations, and sword + kick + gun (task 7), what to build
**Animations first.** Every move has to feel weighty and smooth on Dominic, judged as moving video from the game camera, not single frames:
- Starts, stops and turns with weight instead of sliding into and out of a run; shoulders and hips work against each other; head leads.
- Each attack: clear wind-up, very fast strike, a short hold on impact, follow-through, then settle. Smooth blends, no popping between moves.
- Replace the old heavy cut (squats too wide). Bring wrist bends under about 60 degrees. Make the stab behind readable from the game camera.
- Vampires react by where and how they were hit: head, body, leg, sword, kick, bullet.

**The gun:** pistol with silver rounds in the left hand, holstered on the right hip or thigh for a left-hand draw across, or on the left if that looks better.
- **GUN** button (PC: G and middle mouse; gamepad LT aims, RB or the free button fires). **Tap:** a quick shot from the hip at the vampire he faces, even in the middle of a sword chain. **Hold:** over-the-shoulder aim like the shooting parts of RE9, third person only, sticky aim on the phone, release or ATTACK to fire.
- 10 rounds, a reload he can walk through, a small ammo count shown only while the gun is out. Recoil, flash that lights the street and his face, smoke, a shell case, sparks on walls and cars, burning silver wounds, a heavy sound.
- A body shot staggers; a head shot drops a fledgling to its knees. The Doorman only slows. The gun opens or ends a fight; the sword stays the main weapon.

**The three together, any order, no memorised strings, never back to his stance between them.** At least these must look made for each other:
| | |
|---|---|
| Cut, cut, shot | Two cuts, then the pistol against its chest |
| Kick, shot | Kicked back, shot in the air before it lands |
| Shot, cut | Shot staggers it to its knees, he steps in and takes the head |
| Spin, shot | Full spin with the sword, then one shot at whoever is still standing |
| Cut one, shoot another | Blade in the one in front, arm across to shoot the one beside or behind him |
| Kick off the ground | A downed vampire is pinned with the boot and shot or stabbed |

