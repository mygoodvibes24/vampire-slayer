# Where the assets came from

- Pictures (`docs/art/`, `web/loading.jpg`) and the base mesh of Dominic: generated with Higgsfield (Seedream 5.5, Nano Banana 3, Tripo H3.1), on the owner's credits.
- `hero/dominic.glb`, `hero/dominic.jpg`: that mesh cut, slimmed, cleaned, given bones and weights here by the scripts in `make/`. Nothing of the older game's body or its pictures is in it.
- `hero/gear.*` (sword, scabbard, pistol, magazine, case): modelled and drawn here by `make/gear.py`, after no real maker's.
- `sky.jpg`: drawn here by `make/sky.py`.
- `hero/clips.res` (walk, run, sprint, heavy cut): Meshy's auto-rigger library, carried over from the older game and laid on the new body by `tools/retarget.gd`.
- `hero/moves.res` (every other move): posed by hand for the older game in `tools/ref_moves.gd`, baked anew for the new body by `tools/bake_moves.gd`.
- `audio/`: carried over from the older game. `sword_swing_*`, `sword_hit_*`, `step_wet_*`, `body_fall`: generated with Higgsfield (Mirelo SFX); all others synthesised from noise and sine waves (see `game/assets/CREDITS.md`).
