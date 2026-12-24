# Tasks

**Everything below is the older game, deleted in December 2026** (git history up to `d2e49fa`). The game now is the comic one: [`COMIC.md`](COMIC.md). The story carries over.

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
- [x] 9. **The vampires hunt**: they wake, chase, attack and bite; his health, bandages, death and retry; groups that get harder (Dec 22). As built, below. Not yet played on a real phone
- [x] 10. **Prologue part 1, "The Long Night"** (beats 1-3): Story on the main menu, objectives, radio lines with subtitles, checkpoints (Dec 22). As built, below. Not yet played on a real phone, or by a first-time player
- [x] 10B. **The enemies look like vampires** (owner, Dec 22): four new bodies, new stances, gaits and claws, glowing eyes, fangs, coats and hair that move; Walter drives the 14. No number of the fight changed. As built: [`CHARACTERS.md`](CHARACTERS.md). Not yet played on a real phone
- [x] 10C. **The cars drive** (owner, Dec 22). As built, below. Not yet played on a real phone
- [x] 11. **Prologue part 2, "The Lantern"** (owner, Dec 22: go inside a nightclub, with a story and cutscenes): the opening scene, June's door, the Doorman, the hall, the dance floor, the staff rooms with the switch board, Vesper's office, the cellar, Vesper, Isolde in the tunnel. As built, below. Not yet played on a real phone
- [x] 11B. **The Story begins in his cellar and on a motorcycle**, told by Dominic (owner, Dec 22). As built, below. Not yet played on a real phone. Told aloud since Dec 22
- [x] 11C. **His rage** (owner, Dec 22: "a special ability when he see a lot of vampire blood ... like he going to like a angry mode"). As built, below. Not yet played on a real phone
- [ ] 12. **After it:** Parry, dodge, stake finisher
- [ ] 13. **Prologue part 3** (beats 6-7): Isolde, the bite, the title
- [ ] 14. Tess, June and Isolde in Blender, then voices. Ask the owner before spending credits
- [ ] 15. Act 1

The order follows "Building order" in [`CAMPAIGN.md`](CAMPAIGN.md). Searching, the three powers and day and night come in with the missions that need them.

## Task 11C, his rage, as built
- **It builds from vampire blood** (`rage.gd`): every wound near him fills it by its size, a death or a head by more; his own blood adds a little. What is in it stays: it never ebbs and never breaks out by itself (owner: "I want it to be able to preserve it"). It is kept with every checkpoint, given back on a retry, and goes with him from part 1 to part 2. The bus driver fills about half; at the laundry it is full.
- **RAGE** lets it out: a button of its own over ATTACK on the phone, Q, or the right stick pressed in (or D-pad left). Blood rises in the button; full, it beats slowly, his heart is heard once, and the first times a line says so. Pressed too soon it only shakes. Pressed full it works at once, out of any swing and off the neck of one who has him; in the air, as soon as he lands. Not in scenes. Nobody has to be near.
- **The outbreak**, 1.15 s: he drops his head, roars and drives the nearest back, with time slowed round the roar.
- **The rage, 9 s** (8 in the Prologue), up to 3.6 s more for kills: a quarter faster, a third harder, three cuts of its own (`FURY` in `swings.gd`), a leap to one up to 5.2 m away, kicks throw further, three heads in five come off, a claw does not stop him but a pipe does, up to 26 health back in all. The Doorman and Vesper feel half of the extra and keep their heads. Some vampires back off; one at least always stays brave.
- **Then it drops away:** he looks at his hands and breathes, colour comes back, and for 26 s after it blood fills only half as much.
- **Prologue: human.** No burning eyes, no veins, a little weaker. Practice, the Dominic of twelve years later: his eyes burn.
- **The picture** (`main.gd` `_rage()`): all colour but red goes (one number in `street_light.gdshaderinc`, no picture of the screen is read), dark red edges in the one picture the HUD already draws, the camera 16 cm nearer. In The Lantern, which is red all over, its light goes as well and only blood stays red. City and music fall back behind his heart.
- **Blood** (`effects.gd` `bleed()`, `stain.gdshader`): stains on the ground for about 75 s, 96 at most in one draw call; spatter on him and the blade in his own shader.
- **Options:** "Rage picture" Full, Soft or Off; "Screen shake" off also stills the camera's shiver; "Practice: rage ready" keeps it full there.
- **Sounds:** `tools/make_rage_sounds.py`. **Moves:** `ref_rage`, `ref_rage_end`, `ref_hack`, `ref_rip`, `ref_hew`.
- **Checks:** `rage_checks.gd`, also in the GitHub build; with `--compare=16` it plays the same fights with and without the rage.
- **Weak:** the roar is made, not recorded, and is the first thing to replace once Dominic has a voice for fights; a browser cannot dull the music's treble, only turn it down.

## Task 11B, the ride in, as built
- **The film** (`ride_film.gd`: the lines and 16 shots; `ride.gd`: the places and their light): the shop, the cellar, the yard, the road, the bridge, the outskirts, Merrow Street, then four shots of the old opening. It plays when The Long Night begins, not after a death or from a checkpoint. SKIP, or leaving for the menu, ends in the same function (`_ride_over`) as watching it.
- **The motorcycle** (`bike.gd`, `tools/ride/bike.py`): our own, no maker's. Dominic's hands and boots are fitted to its grips and pegs every frame; wheels, lean, steering, stand, lamp and engine follow the speed. Parked at (-7.05, -93.2) it is solid, walked round, and can be stood on.
- **The cellar** is made and lit by `tools/ride/lair.py` with the club's tools. All of it but the motorcycle is freed when the film ends.
- **Voices:** Dominic is recorded, `intro_01` to `intro_11` in `game/assets/voice/`, one file a line; a line lasts as long as its file, and one without a file goes by its letters. The owner chose the voice and approved the recording (Dec 22): rough, deep, mid thirties, Black American; natural African American English, serious, nothing of hip hop. It was made with Seed Audio 1.0 on the owner's credits from a written description, in one take, then cut. Words and files must be changed together. His other lines in the game are still silent and in plain English.
- **Checks:** `ride_checks.gd`, also in the GitHub build.

## Task 10C, the cars drive, as built
- **Traffic** (`traffic.gd`): four at once in Practice (three in Phone Mode), three behind the title. They come out of the haze at one end of Merrow Street, keep to their lane and go into the haze at the other, then come again, never the same distance apart. The parked cars, the truck and the bus stay. A mode asks with `fill` / `drive(how many, lanes)`, `send(one car)`, `stand(cars left there)`, `clear()`.
- **Dominic in the road:** they brake, blow the horn, wait about 2 s and go round him. Stepping out right in front of one costs 8 to 24 health and throws him aside; it never kills him, and never touches him on the pavement, in a finisher or while he is bitten.
- **Vampires** who hunt are knocked over (24). One who only stands there is gone round, and so is the Doorman.
- **On a car:** he can jump on; it drives on at 6 m/s with him, stops before the end of the street, and a jump from it keeps its speed.
- **In the Story** nobody stands in the road with his lights on any more: people are leaving the city, three cars at a time (two in Phone Mode), along the outer lanes. They thin out before the bus talk, the laundry fight and the Doorman (`mission.gd` `flow(lanes)`, none: `flow([])`) and are back afterwards; none come in a scene. Two faster ones pass with a word from Dominic and Tess, one on the way to the bus and one after Walter. Somebody the story leads about is never knocked over: they stop.
- **Changed in the street:** the lights are green for Merrow and red for Canal; the barriers at both ends are open in the middle for the cars, but still stop him.
- **Cost:** no real lights. Farther than 30 m from the camera (7 m in Phone Mode) a car is a light model of 1 100 triangles (`tools/make_far_cars.gd`). In Phone Mode a third car stays away while four vampires are near, and his small gear and far posters are left out of the road's mirror. Worst spot in Phone Mode with five vampires in view: 148 draw calls and 252 000 triangles (156 and 257 000 before the cars drove). The Story's worst: 156 calls at the north end and 223 000 triangles by the laundry (180 and 274 000 before).
- **Checks:** `traffic_checks.gd`, at 60 and 30 frames a second; its `told` plays the Story through four times as far as The Lantern. `story_checks` and `club_checks` play with the cars driving. The fight checks run with `traffic.held`: nobody drives and six cars stand in the road, as a street that is the same every time.

## Task 11 as built
- **Menu:** Story, or "Continue story" and "Chapters" (1 The Long Night, 2 The Lantern). Part 1 runs straight on into part 2. Part 2 started from the menu has a short "so far".
- **Scenes** (`cinema.gd`): a list of shots with camera moves, lines, who looks at whom, mouths that move, hands. Skip at any moment; one that has been seen does not come again on a retry. What must be true afterwards is done by one function, watched or not. No voices: breath, growls, the radio, music.
- **The Lantern** (`lantern.gd`, rooms in `club.gd`): the Doorman at the door (160 health), the hall with a guest book and a coat check, the floor full of dancers, Vesper, two waves, a guard of the Doorman's size, the staff door.
- **Behind the staff door:** a corridor where two come out of two doors; a lift without power; the switch board in the kitchen (the battery carries two, the lift needs both, and what is in the freezer thaws); three of them under a light that goes on and off; the office with the key and the telephone; the cellar with the guests who are kept there, Ruth, and Vesper (170 health; at 62% she puts the lamps out and calls one more, at 34% they come back). Notes, and two bandages to find. 12 checkpoints, one before every fight.
- **The board** is a panel in `story_hud.gd` (`board`, `flicked`); Vesper is not killed by the last blow but beaten (`vampire.gd` `proud`, `beaten`), so that she can still say something.
- **The rooms** stand far north of the street (z 300 and on) and are made by `tools/club/`: built and lit in Python (light baked twice: mains and stage), joined into one mesh a room, only the rooms in view shown; the street is hidden while he is inside.
- **The crowd** (`crowd.gd`): about 40 dancers, then watchers on the gallery, 560 triangles each, danced by the shader. They cannot be fought.
- **Music** is made by `tools/club/music.py`; "Music" has its own slider. Through walls it is a second, dull copy of the same bars.
- **USE** is one button, there only when something is in reach (E, or right on the D-pad).
- **Ammunition stays without limit** (the magazine still has to be changed): counting rounds on a phone was judged no fun.
- **Tests:** `club_checks.gd`, also in the GitHub build.

## Task 10 as built
- **Menu:** Story first; once there is a checkpoint it is "Continue story" and "New". Then Practice, as it was. A pad could not press anything in the menus, and in Phone Mode neither could keys; now A or Enter presses, B or Esc goes back.
- **The mission** (`long_night.gd`, on `mission.gd`): the opening (skippable); the walk down from z -92 with the lamps going out behind him, a suitcase, somebody under the lamp he has passed, a payphone that rings (answer it or not), an empty car, a woman running across Canal, small shoes; the dead driver of the 14; The Lantern's door, which is shut; the three at Dove Laundry; the door opening a crack; "To be continued". June is a voice behind the door.
- **Checkpoints:** past Canal, the driver dead, the three dead. Kept with the options in the browser (`Settings.saves`); if the browser refuses to store, they last for the visit. What was said is not said again on a retry.
- **For the next mission:** a script on `mission.gd`, added to `modes` in `main.gd`. `aim()` is the goal and its mark (with what Tess says after 24 s without getting on, or 15 m the wrong way), `lines.say/cut/murmur` the talk, `teach()` a prompt in the words of the device in use, shown until he has done it, `reach()` a checkpoint, `shoot()` the camera of a scene. A vampire with `told` set does as the mission says.
- **Not to get stuck:** a hunter who has come no nearer for 11 s is put somewhere nearer, out of sight; the dead count wherever they died; the driver notices whoever is past him, on his roof or shoots him; the pole can be dropped anywhere; the phone stops ringing.
- **The third one** goes for the scaffold pole by the wall while the first two attack (blow 22, longer reach, longer wind-up). Struck on the way he forgets it. Two strike at once only after he has it.
- **Subtitles** stay between the stick and the buttons, three sizes, 1.25 s and more by length. No voices: a radio click for Tess, a key click for him.
- **The street changed a little:** Dove Laundry is now one shop with a door that opens (13 m left, z 52); its two old copies are Tobin Grocery and Kessler Drugs, and the second Lantern sign at the north end is Marlowe Tailor. The bus's seats are empty. Lamps can be put out (`Street.lamps()`).
- **Draw calls:** kerbs, cars' extras, trees, bins and barriers are one mesh, the touch buttons one picture. Worst frame in Phone Mode with the buttons went from 210 to 147 (both at the north end), at the south end from 192 to 133; fights are 48-113.
- **Leftovers of task 9:** "Main menu" on the death page is pressed in `story_checks.gd` and in the browser. Up on a car or the bus he had **no** shadow, only none on the street either; now there is a soft one under his feet on whatever he stands on.
- **Tests:** `story_checks.gd`, also in the GitHub build (there at 30 frames a second only). The scripted player needs 243 s walking and 150 s running, without a pause; a person who looks about should need 4-6 minutes. Tests started with `godot -s` now begin from plain options and never write the player's file: before, a saved "they attack" made `combat_checks.gd` fail.
- **Weak spots:** times and difficulty come from a scripted player who never hesitates. The three at the door are easy for one who dashes. The end picture is a door and a light, nothing behind it.

## Task 9 as built
**Harder since Dec 22 (owner: "they are not even fighting back"); these replace the numbers below:** they see him at 17 m; in Practice they come by themselves after about 4 s; from the first group on two may strike at once, with shorter pauses. A quick cut no longer stops a blow in its last quarter second (kick, heavy, bullet and dash still do or get out of it), and a second quick cut in a row to the same one makes him strike back at once. The "they attack" option is stored under a new name, so an old "off" is forgotten; when it is off, Practice says so. Scripted: one who only taps ATTACK against group 2 is struck 1-10 times in a 12-25 s fight.

**GUN and CAM** changed places on the phone (owner, Dec 22): GUN beside Pause, CAM by the thumb.

- **Waking:** they see him at up to 13 m ahead of them, feel him at 3.4 m, hear him run up at 7 m and a shot at 20 m. The head turns, the eyes flare, a hiss, and whoever wakes wakes those within 7 m. A quiet walk up to someone's back works.
- **Moving:** the Man 3.3 m/s, low, arms swept back; the Woman 3.9, quicker still; the Doorman 1.65, never faster, never round anyone. Each has his own hand-posed gait, played by the ground he covers. `way.gd` is the street as a grid of 0.4 m, read from the collision shapes, so new cars and bins need nothing.
- **On a car or the bus** he is clawed at from the street, or they climb up after him, the Doorman too; the Doorman's blows knock him off.
- **Turns** (`pack.gd`): one strikes at a time, two from group 2 on when there are enough of them; the rest go round him. Never two within half a second. One he cannot see hisses first, a red claw mark shows the side, and the blow comes about half a second later.
- **Blows** (`hunter.gd` BLOWS): claw 16, bite 8 and then 5 every 0.55 s, the Doorman's swing 30 and shove 14. Wind-up about 0.6-0.7 s, the Doorman's swing 1.05 s, with a sound. A dash gets out of all of them; so does running off at once. A cut or kick stops a fledgling's blow, only a heavy the Doorman's.
- **The picture** comes round a little so that his back does not hide the one who attacks. Distances and lens are as they were.
- **Dominic:** health 100. After a blow nothing touches him for 1 s (1.6 s after a hard one), nor in the first 0.34 s of a dash, nor during a finisher. He can walk on after a third of a second. **Held:** five taps of anything throw it off; it lets go by itself after about 2.75 s.
- **Bandages**, because in the Prologue he is only human: 2 at the start, one more for each group, 3 at most. 1.25 s to wind on, gives 45; he can walk meanwhile; a blow or an attack of his own stops it and the bandage is not lost.
- **Death:** he falls, the picture goes dark, "Try again" or "Main menu" (deaf for half a second, so that nobody chooses by accident). The same group again, where he met it, without loading.
- **Practice** (`practice.gd` GROUPS): two in the road who know nothing; three; the Doorman at his door with a driver; then groups that come hunting out of the dark, 4 or 5 of them, tougher and faster each time, without end. About 7 s of quiet between. **Options, "Practice: they attack: Off"** is the old Practice: they stand and come back.
- **Tests:** `hunt_checks.gd`, also in the GitHub build. Scripted players: one who does nothing is dead after about 48 s (they first notice him at about 24 s); one who cuts and often dashes wins group 1 eight times in eight; one who never dashes or heals, and swings only now and then, dies before the end of group 3 (48 of 48 runs).
- **Also:** the foot jerk of the back dash went from 22 to 8 m/s a frame.
- **Weak spots:** the thresholds come from scripted players, not from people. (Draw calls: see task 10.)

**The crash in the headless tests (Godot, signal 11): not settled.** Seen in 4 of about 25 runs, then in 1 of 29 of the same code. The one core dump shows Godot's own sound thread copying a player's volume block that had been freed. `sound.gd` used to write the volume of the two street beds every frame, and each write swaps that block. It now writes only when the volume changes, and plays nothing at all in a headless run. A test of only that write, about 40 s a run, did not reproduce the crash, so the cause is likely, not proven. The web build has no sound thread of this kind.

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

