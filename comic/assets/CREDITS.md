# Where the assets came from

- Pictures (`docs/art/`, `web/loading.jpg`) and the base meshes of Dominic, the vampire and the woman in red: generated with Higgsfield (Seedream 5.5, Nano Banana 3, Tripo H3.1), on the owner's credits.
- `hero/dominic.glb`, `hero/dominic.jpg`: that mesh cut, slimmed, cleaned, given bones and weights here by the scripts in `make/`. Nothing of the older game's body or its pictures is in it.
- `hero/gear.*` (sword, scabbard, pistol, magazine, case): modelled and drawn here by `make/gear.py`, after no real maker's.
- `vampire/man.glb`, `man.jpg`, `man_face.jpg`, `man_wear.png`: the vampire's mesh cut, slimmed, cleaned, given bones and weights here by the scripts in `make/vampire/`; the eyes drawn here.
- `woman/woman.glb`, `woman.jpg`, `woman_face.jpg`, `woman_wear.png`: the same for the woman in red, by the scripts in `make/woman/`. `woman/moves.res`: her stance, waking, claws, spin, leap, bite and dodge posed here; her walk and run after motion data of the older game; hits, falls and the pairs with Dominic as the vampire's. `woman/clips.res`: as his.
- `vampire/moves.res`: his stance, waking, prowl, run and dodge posed here; claws, leap, bite, hits, falls and the pairs with Dominic posed by hand for the older game; all in `tools/ref_moves.gd`.
- `vampire/clips.res` (the fall when he dies): Meshy's auto-rigger library, carried over from the older game.
- `sky.png`: drawn here by `make/sky.py`.
- `hero/clips.res` (walk, run, sprint, heavy cut): Meshy's auto-rigger library, carried over from the older game and laid on the new body by `tools/retarget.gd`.
- `hero/moves.res` (every other move): posed by hand for the older game in `tools/ref_moves.gd`, baked anew for the new body by `tools/bake_moves.gd`.
- `audio/`: carried over from the older game. `sword_swing_*`, `sword_hit_*`, `step_wet_*`, `body_fall`, `vamp_hiss`, `vamp_burn`: generated with Higgsfield (Mirelo SFX); all others (`growl_*` too) synthesised from noise and sine waves (see `game/assets/CREDITS.md`).
- `street/`: Merrow Street, its signs, its cars, the bus and the motorcycle: modelled, lettered (with the free fonts FreeSerif, FreeSans and Caladea) and drawn here by the scripts in `make/street/`. Every name on it is invented. The cars' sounds (`car_by`, `horn_1`, `horn_2`, `brakes`) are carried over from the older game, which made them from noise and sine waves.
- `audio/fight_pulse.ogg` (the low drum and bass under a fight): composed and synthesised here by `make/music.py`.

## Kept from the older game for the ride and the club (`source/voice/`, `source/sounds/`; not in the build yet)
- `voice/intro_01` to `intro_11`: Dominic's narration, generated with Seed Audio 1.0 (Higgsfield) from a written description of an invented man, no real person's voice; paid from the owner's credits. The words are in `voice/lines.txt`.
- `sounds/`: `sword_swing_2`: Mirelo SFX (Higgsfield). `rain_patter`: synthesised for the earlier game. All others (motorcycle, lair, club music, radio, doors, lift) are our own, made from noise and sine waves. Ogg only: WAV crashes iPhones in the web version.
