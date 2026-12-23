# Where the assets came from

All carried over from the owner's earlier game unless it says "made here". Nothing was bought or generated for this game.

## Sounds (`audio/`, Ogg only: WAV crashes iPhones in the web version)
- `sword_swing_*`, `sword_hit_*`, `vamp_hiss`, `vamp_burn`, `step_wet_*`: generated with Higgsfield (Mirelo SFX), 2026-11-14
- `body_fall`: the same, 2026-11-18/19
- `knife_slash_*`, `heavy_whoosh_*`, `flesh_hit_*`, `street`, `rain_patter`, `siren_far`, `wind_gust_*`: synthesised by the earlier game's `tools/build_soundscape.py`
- `sword_draw`, `sword_sheathe`: made here from a synthesised scrape, mixed with the earlier game's own metal sounds

## Sword and moves
- Sword: Tripo through Higgsfield, 2026-11-13. Only the blade is left of it, redrawn here (`tools/characters/sword.glb`)
- Walk, run, sprint, heavy cut (retargeted to Dominic by `tools/retarget.gd`) and the vampires' stagger and fall: Meshy's auto-rigger library, re-timed here. Every other move is posed here

## Dominic (`characters/dominic/`), made here in Blender, 2026-12
Built by the scripts in `tools/characters/`. Everything outside those scripts is CC0:
- Base body, its shape targets and weights: MakeHuman, through the MPFB add-on (base and targets CC0), extensions.blender.org
- From the MakeHuman community packs marked CC0 (https://static.makehumancommunity.org/assets/assetpacks.html):
  - `hands01`: finger correction, thenar and hypothenar (Mindfront), knobby knuckles (jujube)
  - `ears01`: ear details; `nose01`: alar crease (Mindfront); `cheek01`: sunken cheeks 1 (Elvaerwyn)
  - `skins02`: male african middle age (Mindfront). Only its fine detail is used, the colour is painted here
  - `faceunits01`, `visemes02` (Mika Suominen): the face shapes
- Clothes, boots, hair, beard, strap, scabbard, sword hilt and all other surfaces: modelled and painted by the scripts
- Sword blade: the one above, carried over

## The vampires (`characters/driver/`, `waitress/`, `doorman/`, `busman/`), made here in Blender, 2026-12
Built by the scripts in `tools/characters/folk/`. Everything outside those scripts is CC0:
- Base body, shape targets and weights: MakeHuman, as for Dominic, with the same `hands01` fingers and ear, face and mouth targets
- From the community pack `suits01` (CC0): `suit_with_jacket_and_bowtie` (the Man), `female_double-breasted_suit` (the Woman), `male_double-breasted_suit` (the Doorman, Walter), all by toigo. Cut anew here into coats, with new lapels, skirts, belts and collars
- From the community pack `shoes01` (CC0): ankle boots, male and female, by toigo (the Man, the Woman)
- From MakeHuman's own system assets (released as CC0, September 2020): `shoes04` (the Doorman, Walter), and the fine detail of the skin `young_caucasian_male`
- Hair, fangs, nails, eyes, pointed ears, shirts, ties, cap, badge and all colours: modelled and painted by the scripts

## The pistol, 2026-12
Nothing from outside. Pistol, holster, pouch, magazine and case are modelled by `tools/characters/pistol.py` after no real maker's gun. Its sounds (`pistol_*`, `case_drop`, `ricochet`, `holster`, `silver_burn`) are made from noise and sine waves by `tools/make_pistol_sounds.py`.

## The Prologue, 2026-12
Nothing from outside. The radio's clicks and static, the pounding, the payphone, the bolt, the lamp that goes out and the low swell (`radio_*`, `pound_*`, `ring`, `bolt`, `lamp_out`, `swell`) are made from noise and sine waves by `tools/make_story_sounds.py`. The poses (`ref_pound`, `ref_call`, `ref_pick_up`, `ref_pipe`) are set by hand in `tools/ref_moves.gd`; the pole, the payphone, the suitcase and the shoes are built in `long_night.gd`.

## Traffic
Nothing from outside. The driving cars are the parked cars' two models with wheels of our own (`scripts/traffic.gd`). Their sounds (`car_by`, `horn_1`, `horn_2`, `brakes`, `bump`) are made from noise and sine waves by `tools/make_traffic_sounds.py`.

## The Lantern, 2026-12
Nothing from outside but surfaces already listed above. The rooms, furniture, signs, posters and light (`club/`) are built, painted and baked by `tools/club/` (letters: Cormorant Garamond, listed above, and DejaVu Sans, free licence, only as painted pixels); the crowd is a lighter copy of the vampires above. The music (`club_*`) is an own composition, played by `tools/club/music.py` from sine, saw and noise; so are `paper`, `door_big`, `crowd_hiss`, `music_stop`, `switch_big`, `lift_*`.

## The motorcycle and the ride in, 2026-12
Nothing from outside but surfaces and letters already listed above. The motorcycle (`ride/bike*`) is modelled and baked in Blender by `tools/ride/bike.py` after no real maker's; the cellar, its papers, map and photographs (`ride/lair*`, `ride/papers.jpg`) by `tools/ride/lair.py` and `papers.py`. The road, bridge and city are built by `scripts/ride.gd`. The sounds and the music (`bike_*`, `lair_*`, `ride_music`) are made from noise and sine waves by `tools/ride/sounds.py`.

## Dominic's voice, 2026-12
`voice/intro_01` to `intro_11`: generated with Seed Audio 1.0 (Higgsfield) from a written description of an invented man, no real person's voice; paid from the owner's credits.

## His rage
Nothing from outside. The two roars and the breaths before and after (`rage_*`) are made from noise and sine waves by `tools/make_rage_sounds.py`; nobody was recorded. The poses are in `tools/ref_moves.gd`; the blood on the ground and on him is drawn by the shaders.

## Loading screen, 2026-12
`web/loading.jpg`: Dominic as a comic book cover, generated with Higgsfield image models (Nano Banana 3, Seedream 5.5) from two pictures of our own model, on the owner's credits and at the owner's wish.
