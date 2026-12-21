# Where the assets came from

All carried over from the owner's earlier game unless it says "made here". Nothing was bought or generated for this game.

## Sounds (`audio/`, Ogg only: WAV crashes iPhones in the web version)
- `sword_swing_*`, `sword_hit_*`, `vamp_hiss`, `vamp_burn`, `step_wet_*`: generated with Higgsfield (Mirelo SFX), 2026-11-14
- `body_fall`: the same, 2026-11-18/19
- `knife_slash_*`, `heavy_whoosh_*`, `flesh_hit_*`, `street`, `rain_patter`, `siren_far`, `wind_gust_*`: synthesised by the earlier game's `tools/build_soundscape.py`
- `sword_draw`, `sword_sheathe`: made here from a synthesised scrape, mixed with the earlier game's own metal sounds

## Sword and moves
- Sword: Tripo through Higgsfield, 2026-11-13. The blade is redrawn and the scabbard built here, in `tools/bake_characters.gd`
- Swing, hit and fall clips: Meshy's auto-rigger library, re-timed here
