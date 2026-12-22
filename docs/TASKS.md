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
- [x] 7. **Animations, and sword + kick + gun as one fight** (owner's priority, Dec 22). As built, below. Not yet played on a real phone
- [x] 8. **Jump and dash**, and what they lead into in a fight (Dec 22). As built, below. Not yet played on a real phone
- [ ] 9. **Next:** fledglings that wake, chase and attack; the hero's health, death and retry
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
- **Where it is:** `tools/ref_moves.gd` (the poses), `tools/bake_moves.gd` (how a pose is written; run it after a change), `swings.gd` (timing, damage, reach). A shot is the word `shot` in `hero.gd` `_choose()`.
- **Buttons:** `touch_controls.gd` `THUMB` already has a place for JUMP; add it to `SHOWN`. Free for it: Space, gamepad A, LB.
- **Not done yet:** a second kick passes over one who is already lying down; a cut chain goes for the nearest one each time, not a new one on purpose; not yet played on a real phone.

## Task 8 as built
- **Dash:** RUN runs from the moment it is down; let go within 0.2 s it was a dash. 3 m where the stick points, backwards with the stick at rest, one every 1.05 s. It cuts swings and shots short, goes between vampires, stops at walls and cars. Four moves, `ref_dash_*`. On a phone he runs on for 0.7 s after RUN is let go, so the same thumb gets to JUMP or ATTACK. Shift; LB on a pad.
- **Jump** (`leap.gd`): 1.05 m standing, 1.12 m running. A press 0.2 s before he lands or 0.1 s after an edge still counts. Its height is worked out from what is under him (`street.gd top_y()`, shapes in `vehicles.gd TOPS`): bonnets, roofs, truck, bus, shelter, mailboxes, bins, the barriers. Mailbox to shelter to bus is a way up. Long drops land deeper and stop him.
- **In a fight:** `ref_fall_cut` (24, heavy), `ref_jump_kick` (14), `ref_lunge` out of a dash (14), and a shot from the hip in a jump, a dash or on a car. From a car ATTACK or KICK takes him down on to the one below.
- **Camera:** follows a jump softly; closes in behind him when a car is at its back; a Doorman at arm's length is seen past Dominic's side.
- **From task 7:** the waitress's hair is loose strands (`strands()` in `folk/export.py`); ash and smoke are paler; the boot of the pinned shot and stab goes on the belly.
- **Weak:** the ground shadow stays on the street when he is on a car; the arms are the same in every run jump; in the pinned stab the boot is still on one side of the belly.

## Jump and dash (task 8), what was asked
- **JUMP** button on the phone (Space, gamepad A). A real, weighty jump: about 1 m standing, further with a run. No double jump for now. He can land on car bonnets and roofs, the bus and low walls, and drop off them; he still cannot leave the street.
- **Dash** by tapping RUN; holding RUN still runs (PC: tap or hold Shift; gamepad B or LB, whichever is free). About 3 m, quick, in the stick's direction, backwards with no direction. It gets him out of the way of a blow, passes between vampires but never through walls or cars, and cannot be spammed.
- **In a fight:** jump + ATTACK is a falling overhead cut, jump + KICK a flying kick, dash + ATTACK a fast lunge. Dash cuts the late part of any swing short.
- Later, once he has Isolde's powers in Act 1, the dash gets faster and the jump higher. In the Prologue he is only human.

## Task 7 as built
- **Moving:** every change from one move to the next carries on at the speed the body had (`body_anim.gd ease_from_here()`); he leans into starts, stops and turns; the wrist never bends past about 56 degrees; new heavy cut with a narrow stance; the camera comes round to show the stab behind from the side.
- **Pistol** (`pistol.gd`, model `tools/characters/pistol.py`): holster on the left thigh, left hand. **GUN** tapped fires at the one ahead, on the run too; held, he aims over the shoulder and walks forwards, across and back. Sliding from the held button aims, letting go fires; ATTACK fires while it is held. With thumbs or a pad the sight turns to the nearest one and settles on him; with a mouse it does not. 10 rounds, reload on the move, by itself when empty or when it is quiet.
- **Damage** (`swings.gd` SHOT): head 15, body 12, limb 8; close to the chest 1.4 times, on the ground 3.4 times. Fledglings have 34, the Doorman 150.
- **Mixes** (`_choose()`, `_choose_shot()`): after a cut, close to the chest; after a kick, at the one in the air; after a spin, at the nearest; mid-cut with another beside him, at that one. **On his knees** (a head shot does it): ATTACK takes the head. **On the ground:** ATTACK or GUN with a boot on him. A few steps away, ATTACK runs up first.
- **Vampires** (`vampire.gd` `hurt()`): give way by zone, direction and weapon; arms and head are knocked aside; to the knees; five ways to end, one without a head. The Doorman only rocks and never kneels.
- **By the throat** (`hero.gd` `_grab_at()`, `_hold()`; moves `ref_grab_road`, `ref_grab_wall`): ATTACK held on one on his knees drives him down on the road; any attack on one who kneels or reels with a wall within 2 m behind him pins him to it. The left hand stays on the throat and the sword in the chest while he burns. Not the Doorman. A tap on one on his knees in the open is still the beheading.
- **The burning** starts at the wound, runs outward as glowing cracks under charred skin, and leaves dark ash and smoke that hangs. **After the last one** he stands dead still for about 3 s before he reloads or puts anything away.
- **Seen from a script:** `tests/act.gd` plays any row of buttons and saves strips, films or a list of jerks.
- **Weak:** in cuts and hip-height shots the gun is partly behind his own back from the game camera; boots slide a little (up to 0.4 m) while he turns round with the gun up; a boot is beside the one on the ground more than on him.

## Animations, and sword + kick + gun (task 7), what was asked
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

