# Vampire Slayer (working title)

Third-person action-horror, in the vein of Resident Evil Requiem's Leon sections, about vampires instead of zombies. Built in Godot 4.3. Tested on phones and PC through a web link first, then Steam.

- [`docs/STORY.md`](docs/STORY.md): story, characters, enemies
- [`docs/RE9_STUDY.md`](docs/RE9_STUDY.md): how RE9 plays and is scaled, and the numbers we build to
- [`docs/TASKS.md`](docs/TASKS.md): the task list, one at a time
- [`docs/FIGHT_STYLE.md`](docs/FIGHT_STYLE.md): how the fighting should look and feel
- [`CLAUDE.md`](CLAUDE.md): how the agents work on this repo

## Controls

| | Phone | PC | Gamepad |
|---|---|---|---|
| Walk, run | Left stick | W A S D | Left stick |
| Sprint / dash | Hold RUN / tap RUN | Hold Shift / tap Shift | Hold LB (or L3) / tap LB |
| Jump | JUMP | Space | A |
| Quick / heavy swing | Tap / hold ATTACK | Tap / hold left click | RT or X |
| Kick | KICK | Right click or F | B or RB |
| Shoot / aim | Tap / hold GUN | G or middle click | LT |
| Bandage | Round button, top left | H | D-pad up |
| Held by one of them | Tap anything, fast | Space, or any of these | A |
| Falling cut, flying kick | JUMP, then ATTACK or KICK | the same | the same |
| Lunge | Tap RUN, then ATTACK | the same | the same |
| Skip a scene | SKIP, top right | Space | A |

A dash goes where the stick points, backwards with the stick at rest. The pause menu lists all of them. **Story** on the main menu is the Prologue so far, "The Long Night" (**Continue story** and **New** once there is a checkpoint); **Practice** is the open street. Options has subtitles on or off, their size, the story's reminders, and "Practice: they attack: Off", to practise in peace.

## Run and build

- Play it here: `godot --path game` (Godot 4.3). Phone Mode is a switch on the main menu.
- Web version: `tools/build_web.sh` writes `build/web`; publish those files as they are, to the slug in `docs/TASKS.md`. GitHub does the same on every push to `main`, for https://mygoodvibes24.github.io/vampire-slayer/.

**Trailer:** https://mygoodvibes24.github.io/vampire-slayer/trailer/ (page and film in `game/web/trailer`, original score, filmed in the game)
- Sizes: `godot --headless --path game -s res://tests/scale_checks.gd` measures the built world against `game/scripts/world_scale.gd` and must say ALL GOOD.
- Story: `godot --headless --fixed-fps 2000 --path game -s res://tests/story_checks.gd` has a scripted player go through the mission from start to end, die at every checkpoint and try the ways to get stuck, at 60 and 30 frames a second (`-- --only=whole --rate=30` for a part of it), and must say ALL GOOD.
- Sword: `godot --headless --fixed-fps 2000 --path game -s res://tests/combat_checks.gd` plays the swings, kicks, shots, aiming, reloads, mixes, falls, dashes, jumps on to everything that carries him, and random buttons at 60 and 30 frames a second, and must say ALL GOOD (`-- --only=air` for the dashes and jumps alone). `tests/film.gd` makes a strip of frames of any move, `tests/act.gd` of any row of buttons.
- Vampires: `godot --headless --fixed-fps 2000 --path game -s res://tests/hunt_checks.gd` has them wake, chase, take turns, bite and climb, has him heal, die and try again, and lets scripted players fight whole groups (about 3.5 minutes; `-- --only=cars --rate=60` for a part).
- Pictures: `xvfb-run godot --path game --rendering-driver opengl3 -s res://tests/shots.gd -- --out=/some/folder [--phone] [--only=street,door]`.
- Hand-posed moves: edit `tools/ref_moves.gd`, then `godot --headless --path game -s "$PWD/tools/bake_moves.gd"`.
- After a change to a body or a move: `godot --headless --fixed-fps 2000 --path game -s res://tests/body_checks.gd` lists where blade, scabbard or arms run into him. `tests/portrait.gd` takes pictures of the hero.
- `tools/make_textures.py` made the textures from the earlier game; it only needs running again if those change.
- The vampires: `tools/characters/folk/build.sh driver` (or `waitress`, `doorman`), see `docs/CHARACTERS.md`.
