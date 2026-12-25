# The comic game

A new look from scratch: a dark inked comic book in real 3D. Story, voice, controls, moves, scale and cameras stay as they are. None of the old models or their pictures are used.

## How we work: pictures first
1. The pictures are drawn first and the owner looks at them. They are in `docs/art/`: `1-lair` to `8-queen` are the scenes, `turn.jpg` is Dominic from all sides.
2. Then the game is built after them. Every figure and place is held next to its picture until it looks like it, from the game's own camera.
3. One thing at a time. So far: Dominic, his sword and pistol, the vampire in the long coat, the woman in red, others of both kinds, Merrow Street with its cars, the doorman, and The Lantern from its hall to the staff door, with Vesper. What is behind the staff door comes later.

## What is in `comic/`
The game: a Godot 4.3 project. The older game (`game/`, its `tools/`, checks and trailer) was deleted in December 2026 at the owner's wish; it is in the git history up to commit `d2e49fa`.
- `assets/hero/`: Dominic (`dominic.glb`, one mesh, one picture), his gear, his moves
- `assets/vampire/`: the vampire (`man.glb`: long coat and short jacket in one file), his pictures, his moves
- `assets/woman/`: the woman in red (`woman.glb`: hair down and hair up in one file), her pictures, her moves
- `assets/doorman/`: the doorman of The Lantern (`doorman.glb`), his pictures, his moves
- `assets/club/`: the rooms of The Lantern and its guests. `assets/vesper/`: Vesper's body and her face; all else of her is the woman's
- `assets/opening/`: the lair, the road, his motorcycle, the opening's sounds and lettering
- `assets/street/`: Merrow Street, its cars, its light, its signs
- `scenes/street.tscn`: the game starts here: down Merrow Street to The Lantern (`scripts/story.gd`). `scenes/fight.tscn`: Dominic against one, then three, then four. Pause also offers the woman in red alone, and two men with two women (`scripts/main.gd` `LOTS`). `scenes/main.tscn`: the three practice dummies. Pause leads from one to the other
- `shaders/`: `shade` (the red shadows in his rage), `ink` (flat light in steps, hatching fixed to the cloth, a rim of red or blue), `line` (the ink line round him), `flat`, `street`, `town`, `stands`, `car`, `wet`, `glow`, `beam`, `steam`, `rain`, `sky` (clouds and the moon, sharp at any size); `vamp` (ink for him, with his colours) and `vamp_burn` (he turns to ash)
- `scripts/`: his moves, cameras and buttons as in the live game; new are `characters`, `street`, `story`, `traffic`, `dummy`, `effects`, `main`. The vampire: `vampire` (his body), `hunter` (his mind), `pack` (whose turn it is), `tails` (his coat)
- `make/`: the scripts he, they and the street are made with
- `source/`: the slimmed, cleaned models all three are built from (Godot does not look in there)
- `tests/checks.gd`: what must hold for Dominic. `tests/vamp_checks.gd`: for the vampires, with whole fights played. `tests/woman_checks.gd`: for the woman in red, her two deaths and the mixed group. `tests/street_checks.gd`: for the street, its story and cars, the camera, the hints, Pause, and that one button alone loses the last fight. `tests/controls_checks.gd`: for the buttons and the page that changes them. `tests/doorman_checks.gd`: for the doorman's body and his three moves; `tests/doorman_look.gd` takes his pictures. `tests/bot.gd` plays him there. `tests/look.gd`: pictures and films of any row of button presses

Play it: `godot --path comic`. For the browser: `comic/tools/build_web.sh`, then serve `build/comic/`.
Check it: `godot --headless --path comic --fixed-fps 60 -s res://tests/checks.gd`, and the same with `vamp_checks.gd`, `woman_checks.gd`, `street_checks.gd`, `controls_checks.gd`, `opening_checks.gd`, `doorman_checks.gd`, `doorfight_checks.gd`, `club_checks.gd`, `cold_checks.gd`, `cellar_checks.gd` and `skip_checks.gd`

## The vampire in the long coat
- 1.78 m, 13,500 triangles (11,300 with the short jacket). Four at once with Dominic and the street: at most about 55 draw calls and 165,000 triangles.
- He goes round Dominic, comes in when it is his turn, claws right or left, or leaps and bites; now and then he dodges a blow. Only one of the men strikes at a time. 34 health, 16 for a claw, as in the live game.
- Five looks from the one body, in `scripts/characters.gd` under `wear`: black and burgundy, oxblood jacket, midnight blue, ash grey, olive jacket. `short` is the jacket, `tall` his size, the rest are colours.
- His own moves stand in `tools/ref_moves.gd` between "the vampire in the long coat" and "END man"; what he shares with the others and the pairs with Dominic are there too. After a change: `tools/bake_moves.gd -- --who=man`.

## The woman in red
- The first vampire Dominic meets on arriving (CAMPAIGN.md beat 0, the woman by the road who smiles at him). The story gives her no name yet. Her red coat with black hair is hers alone: `wear` 0 of "woman" in `scripts/characters.gd`, and never in a mixed group.
- 1.68 m, 14,079 triangles (14,331 with her hair up). Four more looks for groups: black coat and fair knot, green and red hair, camel and black knot, violet and white hair.
- 26 health to his 34 (the one in red 145: see "The fight"), runs 3.9 m/s to his 3.3, turns faster. Double claw 9 and 9, spinning claw 16 (she winds up for it), high leap 16 (it throws him), grab and bite 8 and more while she holds on. Numbers in `scripts/hunter.gd` `BLOWS` and `WAYS`.
- Her moves stand in `tools/ref_moves.gd` between "the woman in red" and "END woman". How she is hit, thrown and killed she shares with the man. After a change: `tools/bake_moves.gd -- --who=woman`.
- Rebuild her like the vampire, with `make/woman/` and `source/woman/`.

## The doorman of The Lantern
- His body; his fight stands under the next heading. After the picture of him before the door: 2.30 m (`DOORMAN_H`) beside Dominic's 1.83, shoulders three heads wide, a small bald grey head deep in a black double-breasted overcoat, and hands as long as his head with black claws. On his left lapel the club's pin, a lantern in red enamel, and in his breast pocket the folded guest list: both are part of his mesh and his picture. His coat is black with inked folds and solid blacks, no pale edges.
- One mesh, 30,000 triangles, 67 bones by the same names as the others, two draw calls with his ink line, the same shaders. No lighter version for far away: none of the others has one, and there is only one of him. With Dominic and the street before the door: at most 37 draw calls and 169,000 triangles, no cars counted. 1.9 MB in the download (3.0 MB in `assets/doorman/`). The biggest street fight already draws 220,000 triangles: with him in it it would pass 250,000, so give him a fight with few others.
- `scripts/doorman.gd` moves him: `guard()` (he breathes, and his head follows the `hero` within 14 m), `walk_to(place)` (0.8 m/s), `reach()` (a long step and his left hand comes out; `reached` when he stands again, `hand_at()` is where the hand is; while he holds it out its fingers slowly close). A boot that stands is held where it stands, over kerbs too; one left standing wrong is put right with a small step. Whoever puts him into a scene must also give his feet to the wet road's `folk`, or there is no dark under him (`tests/doorman_look.gd` `_dark`).
- His moves stand in `tools/ref_moves.gd` between "the doorman of The Lantern" and "END doorman". After a change: `tools/bake_moves.gd -- --who=doorman`. His `rig` is "keeper", so he is baked nothing else; "vampire" would give him what the others share. Under his coat his trousers are cut away where nothing ever shows them (`slim.py`), and the coat goes where his thighs go (`tails.gd` `exact`, `wrap`); a longer step than these needs a look with `flat=1` (coat green, lining blue, trousers red) and the checks that no trousers come through. New for him, and free for all: `rh` and `lh` bend and roll an empty hand at its wrist.
- To look at him: `godot --path comic --rendering-driver opengl3 --fixed-fps 60 -s res://tests/doorman_look.gd -- out=/tmp/x do="0:reach" at=1.8 seen=game`; what else it can is at the top of the file.
- To rebuild him, with a Python that has `bpy`, `numpy`, `scipy`, `scikit-image` and `Pillow`, in `make/doorman/`: `sculpt.py ../../source/doorman/base.npz WORK`, `slim.py WORK`, `rig.py WORK ../../assets/doorman/doorman.glb`, `thighs.py ../../assets/doorman/doorman.glb`, `paint.py WORK ../../assets/doorman` (it prints the `middles` for `scripts/characters.gd`), then import and bake. About four minutes. `body.py` has his measures. Head and shoes began as the coat vampire's; coat, hands and trousers are sculpted there from nothing.

## His fight at the door
- After the last fight of the street two more vampires hiss and draw back, he comes out ("Not on the list.", a caption that follows the subtitle setting), and Dominic is alone with him. From Pause: "The doorman". Struck down, one begins again at the door.
- `scripts/door_keeper.gd` is the doorman who fights: his blows, his `meter`, what gets through to him. For the hero and the camera he is one of the folk, like `vampire.gd`. `scripts/door_fight.gd` stages it: the scene, the ground (`AREA`, invisible walls on layer 32), hints, music, the end, the doors. `scripts/door_meter.gd` draws the three marks, the red star of a warning, the gold one while he stands open.
- The rule: light cuts do nothing (a pale flash and a clang). He warns slowly and strikes fast; what misses leaves him open for about a second, and only then heavy cuts and kicks fill the meter. Full, he is on one knee for 2.5 s; the third time he stays down till he is finished. A shot tears Dominic loose but fills little. In rage one heavy cut brings him down, once, and he cannot throw him.
- Warning, then open: grab 0.95 s, 1.2 s; backhand 0.6, 0.75; stamp (only for one who stays at his feet) 0.8, 0.75; from half his strength on the sweep with the brass post 0.8, 0.9. The clip seconds stand in `LANDS`, `OPEN`, `AIMS`; what his step may add so that hand and body meet, in `STEPS`.
- A boot that stands stays where it is. Where a blow takes him too far from it he puts it right with a quick step (`FAR_OFF` in `doorman.gd`) rather than drag it.
- While he holds Dominic up or throws him the camera goes round to their side and a little back (`round_`, `back`), and stays there afterwards (`stays_round`).
- His moves and Dominic's (`ref_lifted`, `ref_flung`, `ref_flung_dead`, `ref_door_stab`) are in `tools/ref_moves.gd`.
- **What comes after**: `story.door.next` is called when Dominic walks through the doors, in place of the end card: it leads into the club; the signal `entered` says the same. `street.open_doors(k)` moves the doors, `club_party` is playing in full by then.
- `tests/door_bot.gd` plays it in seven ways (good, ordinary, only light cuts, only the gun, running away, standing still, in rage); `tests/doorfight_checks.gd` uses it, and so does the bot of the street's checks.
- Budget: at most about 40 draw calls and 155,000 triangles.
- **Memory**: his pictures take 22 MB. So the women's are let go while he is there (`main.gd` `ladies_rest()`, `characters.gd` `rest()`; the two who draw back in the scene are men), and the club, the cold room and the cellar as soon as one is on the street again (`away()` in `story.gd` `begin()`). They come back when the club is made, behind its black, or with whatever else is chosen in Pause. He is made once the last of the street have burnt out.
- **The way there.** Once the street is his the line "The door. Go into The Lantern" comes back every nine seconds
  (`AGAIN`), and `scripts/door_pointer.gd` draws a small red lantern at the edge of the picture, on the side to turn to,
  while the real one is out of it. The same shows the way in when he is dead.
- **Hints** stand on a dark strip (`main.gd` `_put_toast`): at the top in the street, at the bottom against him, whose
  head is where the top is. A new warning or the end of his opening takes the old one down (`_hush`); one that comes up
  while he strikes waits till that is over.
- **His end** is seen twice: from outside till the doors burst, with Dominic whole in the picture, then from within
  (`INSIDE`), where he falls towards us and lies on his back, head and claw to the camera. The fire starts at the wound
  (`burn_from`) as he lands; his head and claw go last.
- **His coat** falls open over a leg he lifts higher than level: `FALLS_OPEN` in `tails.gd`. The thigh under it is put
  into the finished model by `make/doorman/thighs.py`, after `rig.py`. `tests/doorman_checks.gd` counts the points of
  his trousers that are through the coat in every move (`MOVES`, with how the limits were found).

- **Edges.** The ground of the fight (`AREA`) keeps a camera's length from the houses opposite. He does not choose the
  grab where he would hold Dominic out over an edge (`_holds`), and steps no nearer to one than an arm (`REACHES`).
- **Boots.** Where a lunge is longer than his leg, the boot comes off the ground and goes the rest of the way as a
  short step (`falls` in doorman.gd); it never snaps into place.
- **Try other seeds.** One seed of tests/doorfight_checks.gd passed while others found the corner cases above.
  After a change to his moves run it with four or five.

## Inside The Lantern
- The hall, the curtain, the dance floor, the scene with Vesper, two fights, the staff door. After pictures 5 and 6. From Pause: "The club". Struck down, he begins again at the wave he was in, without the scene.
- `scripts/club_fight.gd` stages it, part after part (`enum`: dark, hall, look, cross, scene, fight, breath, way, done). `scripts/club.gd` builds the rooms (`Club.AT`: they lie 450 m east of the street; `Club.out` and `Club.within` go between their metres and the world's), `scripts/club_plan.gd` says what is solid and is written by `make/club/club.py`. z = 0 is the curtain, the floor lies at z 5 to 19, the stage at 22.
- **The black comes first.** Two pictures are drawn black, then the rooms, Vesper and the vampires are made, then all of it is drawn four times behind the black (`peep`), so that nothing has to be made ready later. Whatever is added to the club belongs into that same black.
- **The guests** (`scripts/crowd.gd`, `shaders/crowd.gdshader`, `make/club/crowd.py`): four figures without bones, cut from the vampire's and the woman's bodies, each once for near and once for far; the shader makes them dance, stand and turn, and paints faces, necklines and hands. Three kinds of them in few draw calls: those one passes, a dark row before the stage, and three seen from behind in the picture from the curtain. Whoever is within 2.5 m of the camera or between it and a vampire is not drawn. Nobody can touch or hurt them.
- **The crossing.** He only walks. Those beside him stop, then all of them, then they close the way behind him.
- **Vesper** has the woman's bones and all the woman's moves, so she can be fought: `characters.gd` "vesper". `make/vesper/vesper.py` reshapes the woman's body, `make/vesper/face.py` draws her face over the woman's. In vertex alpha below a half is the white streak in her hair and the bare skin of her neckline. Two moves are her own, `ref_idle_vesper` and `ref_hush_vesper`: after a change `tools/bake_moves.gd -- --who=vesper`.
- **Her scene**: ten seconds, five pictures (`SHOTS`), any button ends it after 0.4 s. Then she stands on her stage while they fight, nobody can aim at her, and when the last one falls she goes out by the staff door (`WAY_OUT`).
- **The fights** (`WAVES`): never more than four at him. Who falls once finds the same again and is told once what to do (KICK); who falls twice in one wave finds them slower to see through him and weaker. In the pause between the fights no button is lit. The tables break.
- **The music**: `club_wall` comes through the curtain, `club_party` is the same tune in the room, `music_stop` and silence as she lifts her hand, `club_fight` till the last one falls.
- **What comes after**: `story.club.next`, called at the staff door in place of the end card.
- `tests/club_checks.gd` plays it all: with thumbs, with keys and mouse, with a controller, with buttons of one's own, and once without a break from the last fight of the street. `tests/club_bot.gd` plays him. `tests/club_look.gd` takes pictures of any part of it, or a film.
- Budget: at most 150 draw calls and 250,000 triangles; it takes about 70 and 225,000.
- To rebuild (Python with bpy): `make/club/club.py assets/club scripts/club_plan.gd`, `make/club/crowd.py assets/club/crowd.glb`, `make/vesper/face.py assets/vesper`, `make/vesper/vesper.py assets/vesper/vesper.glb`, all from `comic/`.

## Behind the staff door: the kitchen, the cold room, the lift
- After picture 7. From Pause: "The cold room". `story.club.next` leads here; what follows at the foot of the lift is `story.cold.next`, and without it the card "Below the club".
- `scripts/cold_fight.gd` stages it, part after part (`enum`: dark, kitchen, pull, opens, look, among, fight, way, lift, done). `scripts/cold.gd` builds the rooms (`Cold.AT`, 550 m east), `make/cold/cold.py` makes them and writes `scripts/cold_plan.gd`: what is solid, where the coffins, lamps and doors are.
- **What a chapter indoors shares**: `scripts/chapter.gd` (black, what is said and said again, the arrow, scenes, music, who is there) under `club_fight.gd` and `cold_fight.gd`; `scripts/indoors.gd` (solid things, the ring round a fight) under `club.gd` and `cold.gd`. The next chapter begins with these two.
- **Light**: no lamp is a real one. `cold.gdshaderinc` knows how far each is lit; `night` puts all of it out, `flash` lights it by the sparks of a blow. In the dark he and the vampires keep an edge (`night` in `ink.gdshader` and `vamp.gdshaderinc`), and they their eyes, never smaller than a few pixels.
- **Those who sleep** (`vampire.gd` `asleep`, `perch`, `lids`): no breath, no sway, the head comes round after him. One stab beside the box ends one of them (`ref_door_stab`), and whom he has stabbed stays dead when he falls and begins again. A shot, a kick or a stab wakes the others at once; else her eyes open when he is past the middle (`MIDDLE`), or after 15 s. The picture comes round to her as it opens them, he goes on the way he went, and they wake when she has been seen for half a second.
- **The lamps go out** once in each fight: when the first of those awake is dead, or 10 s after the last has stepped out, never sooner than 3 s after that, not while a blow is on its way, and only when one of them is in the picture and looks at him: else the picture turns first, to one who stands (`OUT_TURN`; if that one falls meanwhile there is time for another, `TURNS`, at the most `WAITS`). Nothing is taught while it is dark. For 4 s only one strikes at a time, none in the first second, and none from outside the picture unless he was heard 0.6 s before.
- **How hard**: `LASTS` is how much more they can take than on the street, `PRESS` how closely they come. After the second fall `wise` and `mild` go down. `tests/cold_runs.gd` plays it with three kinds of players and prints how long and how close it was: run it after every change to either.
- **The switch** in the dark kitchen is shown by the little red lamp on its box; an arrow comes only to who stands about for 6 s.
- **Cold air** (`cold_air.gdshader`): flat wisps along the floor, out through the door as it opens, and his breath. They have none.
- **The lift's scene** (`WORDS`, `SHOTS`, `RIDE` 20 s): the lift and he stand where they are, and `cold.gd` `sink()` lets the rooms go up and the shaft run past. The bars of light that run down him are `bars` in `ink.gdshader`. The last picture stays behind the card.
- **Its music** is `club_dread` and, for the fight, `cold_fight.ogg`: the club's fight as it sounds through a wall (`club_fight.ogg` through a low filter, one channel, 45 KB).
- **The camera** may stand behind a wall: every face is seen from inside only. Whatever would still be drawn between it and him is cut away (`cold.gdshader`: `him`, `opened`).
- `tests/cold_checks.gd` plays it all; `tests/cold_look.gd` takes pictures, and with `film=` and `--write-movie` a film with its sound. `tests/cold_runs.gd -- only=slow hand=2.6` is a very slow thumb.


## Under The Lantern: Vesper
- After picture 8. From Pause: "Vesper". `story.cold.next` leads here. What follows is `story.vesper.next`: it is called with the gate open, the light on and Dominic where he stands, no black. Without it comes the card "She's awake".
- `scripts/vesper_fight.gd` stages it (`enum`: dark, lift, walk, meet, plays, puts out, hunts, no time, last, done). `scripts/cellar.gd` builds the vault (`Cellar.AT`, 350 m east). `make/cellar/cellar.py` makes it and writes `scripts/cellar_plan.gd`.
- **Its lights are numbers for the shaders** (`cellar.gdshader`, `cellar_floor.gdshader`, `cellar.gdshaderinc`): every group of candles by itself (`light(i, yes)`, `dims(k)`), `pale` behind the gate, `lean` (the flames bend to it), `win` (the pool where she lies open), `amber` (far back on the steps), `cage` (the lift), `flash`. The water shows the gate, the candles and her eyes without a second picture.
- **Two scenes** (`MEET_SHOTS`, `LAST_SHOTS`: till when, from, to where, lens): she sits by the candles, 9 s; the end, 12 s. He does not kill her: the light behind the gate takes her (`drawn_to`: her ash goes into the passage). Her moves: `ref_sit_vesper`, `ref_getup_vesper`, `ref_yield_vesper`, `ref_taken_vesper`; `smile` in `vamp.gdshaderinc` lifts the ends of her mouth.
- **Every step of hers comes from this script** (`told`, vampire.gd), not from hunter.gd: `way` says what she is at. `holds_at` keeps her alive at the end of a part, `slides` lets the script move her while the clip `ref_rush_vesper` plays.
- **She plays** (100 to 65 %): a blow, a moment, off between the pillars, back from there. Two quick cuts in a row and she slips away.
- **She puts out the light** (65 to 25 %), the rush: gone (1.0-2.2 s), her eyes open at one of six places, she comes (`RUSH`, longer from far off), past him, gone. Cut or kick in the last `ANSWER` seconds: she lies in the light. A bullet once her eyes are open: she drops out of the dark. A dash: she stumbles by. A cut or kick while there are only her eyes: they shut and open elsewhere (`_shies`), so hammering ATTACK is slow. One opening gives at most `AT_ONCE`, so two good answers are enough. Never without her eyes in the picture for `IN_SIGHT` or a hiss `HEARD` before. After `TIRES` rushes without an answer she comes out by herself.
- **She has no more time** (25 to 0 %): the gate glows, no hiding. After two blows comes the whirl, which no cut stops (`unbroken`): out of its way or over it, and she is open longer. Outside an opening she takes half (`HARDENED`), one opening gives at most `HALF`.
- Struck down, he begins that part again with her as she was; then "Cut as she comes" (gone as the dark is over); from the second fall on her eyes stay longer and her blows cost less.
- Sound: `cold_fight` while she plays, only steps and hisses in the dark, the pulse (`beat()`) when she has no more time, silence at the end.
- **Memory**: once the lift is down the club is freed and the street's houses are let go (`club_fight.gd` `away()`, `street.gd` `rest()`), the cold room when he has left the lift. The street reads its houses again as he comes back to it (`enter()`), the rooms are made again when they are needed. Candles nearer to the lens than 1.2 m are not drawn, and those up to 1.7 m thin out.
- For what follows: `Gate`, `Bolt`, `Passage`, `Stair`, `VaultMiddle` and the ladder in the lift's shaft are pieces of their own in `cellar.glb`; the lift stands open and lit; past the gate one can walk already.
- `tests/cellar_checks.gd` plays it all (`-- only=_the_rush,_by_hand`), `tests/cellar_runs.gd` measures players (`-- only=slow,quick,attack,cut,gun,run,none,still runs=8`), `tests/cellar_look.gd` takes pictures.

## The download
- `tools/build_web.sh` prints what a player fetches and fails above 54 MB, or 28 MB packed. The data goes as `game0.wasm`; if the host does not give it whole, the page fetches `game-data.json`, the same as text (`WEB_TEXT_COPY=0` leaves it out).
- `tools/bake_moves.gd` keeps only the keys a move needs. Bake single moves with `--moves=`: baking all of them again changes some that are finished.

## Merrow Street
- After the story's third picture, with the layout and sizes of the live game's street and nothing of its models. Coordinates: he walks along +Z, his left is +X; the road is 18 m wide, house fronts at 13 m; he may walk from z -101 to 46; Canal Street crosses at -56; The Lantern's door is at (12, 32) on his left; the cathedral and the moon stand at the end.
- Everything on it is made by the scripts in `comic/make/street/` (the houses, the Lantern, the bus, the parked cars, the motorcycle, every sign; all names invented). `street.py` also writes `scripts/street_plan.gd`: what is solid, where the lamps, red lights and steam are.
- The look: every face carries its own size, so the shader (`shaders/town.gdshaderinc`) draws its edges as ink lines, and bricks, stones, slats and letters on it; no outline hull. The light of the lamps and red signs is worked out once into `assets/street/light.png` and cut into hard steps with strokes between them. The wet road (`shaders/wet.gdshader`) mirrors the fronts, the sky, the lamps, people and cars without a second picture. What stands about (lamp posts, bins, benches) is drawn by `stands.gdshader`: where it comes between the camera and Dominic it is not drawn, and round that only in strokes. The sky's moon stands where the light comes from (`MOON` in `street.gd` and `street.gdshaderinc`).
- The story (`scripts/story.gd`): the woman in red stands by the road and smiles, then two, three and four mixed ones, bandages on a bench before the third fight, and the door. `FIGHTS` says who stands where and where he begins again when he falls. Each button is named once, at the moment it is of use (`HINTS`).
- The cars (`scripts/traffic.gd`): three kinds in eight paints, four lanes, seven cars on a computer and five in Phone Mode. A car measures the room it has before it moves and never goes further, so none can overlap another or anybody on foot; it leaves 0.2 m beside a shoulder or waits (`BESIDE`), and nobody can step nearer to it than 0.1 (`ROUND`). While a fight is on they wait at least 17 m from its middle and 9 m from anybody in it, and back away if it comes nearer.
- To rebuild: `cd comic/make/street && python street.py ../../assets/street ../../scripts/street_plan.gd` with a Python that has Blender's `bpy`, `numpy` and `Pillow`, then `godot --headless --path comic --import`.
- Budget: the biggest fight takes about 65 draw calls and 220,000 triangles, cars included. The street adds 1.8 MB to the download (about 1.4 as the server packs it).
- `tests/street_checks.gd` plays it: end to end, every fight lost and won, 18 minutes of cars, both sides and ends of the street.

## The opening: lair, ride, arrival
The first time the game opens with its title; then `scripts/opening.gd` runs a row of parts (`PARTS`), about 95 s if nobody hurries or skips.
- **Lair** (`lair.gd`, `lair.gdshader`, `make/opening/lair.py`): a scene, in which he looks along his sword and lays it on the bench; then the player walks Dominic to his sword and his pistol, takes them (USE, or attack) and gets on the motorcycle. After 14 s without a touch Dominic does the next thing himself.
- **Ride** (`ride.gd`, `way`, `roadside`, `ride_car`, `skyline`, `water`, `spray`, `streak`; `make/opening/ride.py`): 1,160 m of harbour road, iron bridge and city. Left and right (stick, thumb, keys) lean him; run or forward is faster, back slower. A hair's breadth past a car (CLOSE!) carries him along, 9 m/s faster for a second, and one soon after the other is counted; about to hit one, he is thrown past it: a wobble, less speed. The rail holds him back to 9.5 m/s while he scrapes. Nothing ends it. Two scenes are cut in: the bridge, and the woman in red. In the picture of him from in front on the bridge the moon and the cathedral are turned round to stand behind him (`behind_him`); they really lie ahead. After her he rides past three more at the kerb, who turn as he goes by, and later one on the other side (`OTHERS`); the next three are drawn, no more.
- **Its camera** (`chase`) stays on that side of a car on which he went by (`_keep_out`), and what of a car comes within 3.4 m of it is hatched away (`ride_car.gdshader`); a car right beside it goes as a whole, its shadow too.
- **His sword** hangs lower and farther out while he rides (`worn` in `sheath.gd`), so that the hilt keeps off his face from in front.
- **Arrival**: he turns off, the street takes the road's place, he stops at `Bike.PARK`, gets off, and `story.gd` goes on with him where he stands.
- **SKIP** (see "Scenes, and how they are skipped"): tapped, this part; held 0.7 s, everything.
- Seen once (or skipped as a whole), it does not come by itself again: whoever comes back finds the title with "Go on" and "From the start" (see "Where he was"). Pause has "From the lair". Dying never leads back to it.
- `bike.gd` is the motorcycle and his seat on it; `make/street/bike.py` makes it, for the street too. `opening_sound.gd`: voice, engine, wind, music (all fall back while he speaks). `opening_hud.gd`: the caption boxes and prompts. `make/opening/papers.py` draws the map and the photographs.
- All of it is built when it begins and freed part by part. At the most 68 draw calls and 200,000 triangles.
- `tests/opening_checks.gd` plays it well, badly, not at all, skipped at every moment and paused in every part.

## Scenes, and how they are skipped
Only SKIP skips, everywhere in the game (`scripts/skip.gd`), so that nobody who still taps ATTACK after the last blow loses the story.
- On a phone SKIP stands where CAM stands and Pause beside it, and there is no other button. With keys and a controller it is the Camera button, whatever the player has made of it; small words top right say which.
- The press must begin in that scene, not in its first 0.5 s. What was down before does not count, nor does a key that repeats. One tap ends one scene. Anything else lights SKIP up for a second.
- Three kinds: `TAP` (every scene), `BOTH` (the opening: tapped, this part; held 0.7 s, all of it; its parts have no first 0.5 s), `HOLD` (only held). A chapter whose scene must not be lost by a slip returns "hold" from `skips()` (`chapter.gd`): meant for the end of the game.
- `main.gd` `watch()` asks `story.scene()` which scene is on and tells `skip.gd`; as one begins the thumbs' buttons change (`touch_controls.gd` `film()`) and whatever was held for the fight is let go; the thumb on the stick may stay. A new chapter needs only `cutting()` and `skip()`; after `skip()` all must be as if the scene had been watched.
- Pause works in every scene.
- `tests/skip_checks.gd` plays all nine: left alone, with ATTACK, KICK and RUN tapped, with ATTACK held from before, then with SKIP; by thumb, keys, controller and buttons of one's own.

## Where he was
- `scripts/progress.gd` keeps the chapter that began last (on the street also which fight) in the browser, under a name of its own (`vsStory` in `web/shell.html`), apart from the options. The single fights change nothing in it.
- The game opens with its title. If something is kept, two buttons stand there: "Go on: Vesper" and "From the start" (the lair); then it does not go on by itself. If nothing is kept, any button begins as the first time. Who has seen the opening but played before this was kept is offered Merrow Street.
- Nothing there, something broken, no storage (a private tab): the title as the first time, and no error. From a later version: a chapter this one knows is used, and what it does not understand stays as it is; a chapter it does not know is not offered.
- A new chapter goes into `CHAPTERS` with its number in `story.gd`.

## How his swings are made
- Posed by hand for his build and his sword in `tools/ref_moves.gd`, baked with `tools/bake_moves.gd -- --who=hero`; when each one hurts, how far it steps and when the next may start stand in `scripts/swings.gd`.
- ATTACK over and over (`QUICK`) is one figure of eight in four cuts: from over his right shoulder down to his left hip, back up the same way and on over his head, down again, then the long level one from left to right into a deep lunge, blade up behind him. Each ends where the next begins, so the blade is never still. `ref_cut_run` takes the place of the first one when he runs. After a kick or a shot the next cut comes from his right, where the sword hangs.
- In his rage (`FURY`): down, torn back up, a full turn with the blade out, and a leap down on what is left.
- Order within a cut: a foot leaves the ground first, then hips (`pel`), then shoulders (`chest`), then arm (`r`), and the blade last, 0.02 to 0.04 s apart; the free arm (`l`) opens the other way; `look` holds his head on the other one. The blade is under way 0.1 to 0.2 s, the end pose is held about 0.3 s and drifts a little; the next press comes in before that.
- Mind when posing: `r`, `l` and `blade` turn with the chest, their height does not. A rear boot left too far behind drags his hips down (the baker says how far: "sinks"), so let it step after him. The left forearm is what the blade meets first.
- From one blow to the next (`hero_anim.gd`): the pose fades over (`ease_from_here`, 0.12 to 0.22 s, a third longer in his rage), each boot goes from where it is in the world to where the new move plants it, never in one leap (`_boot_goes`), his arms likewise (`_no_leap`), and what his hips must go down so that both feet reach the street comes on a soft spring (`body_anim.gd` `_sinks_to`), not at once.
- `tests/jerks.gd`, called by `tests/checks.gd` "BETWEEN TWO BLOWS": every blow after every other one (cuts, heavy, kick, gun, aim, dash, jump, run, stab, spin), at several gaps, calm and in his rage. His head may go 0.10 m from one picture to the next beyond his own travel, boots and hands no further than in a fast blow.
- `tests/checks.gd` "SWINGS" measures every cut in the game: how long the blade is under way and whether that is when it hurts, that a foot steps and none slides, that the blade keeps clear of him, that he stays in the picture, and how far the blade is from the one it hurts.

## The camera
`scripts/follow_camera.gd`. Distances and shoulder as in the live game. Only house walls push it in, never nearer than 1.5 m (`STAY`); what is then between it and Dominic, and any car there, is cut away in the shader (`between()` in `town.gdshaderinc`). It swings a little aside so that he does not cover the one he strikes, and comes round in a third of a second to somebody who strikes, or is struck, outside the picture, unless the thumb is steering. On a phone the picture counts as ending where the buttons begin. In a deep cut it goes down with his head and back a little (`SINK`, `AWAY`), so that he stays in the upper half of a phone's picture: down quickly, up slowly, and through a row of blows it stays a little lower all the while (`UNDER`), so that it does not bob with each one.

## Keys and controllers
Pause, Controls: every move with the keys and mouse buttons, or the controller's buttons, that do it. Choose one, press what it shall be. `scripts/controls.gd` knows what does what, `scripts/controls_page.gd` is the page.
- **No move is ever without.** Each move has as many places as it had at first (Kick: F and right click). What is already taken changes places with the new one, and the page says so. Escape is always Pause and stands in no list, and the pause button on the screen stays.
- **What cannot be chosen**: Ctrl, Alt, Cmd, the F keys and the locks (the browser needs them, Ctrl and W closes the page), and the wheel.
- **The press that chooses does nothing else**, not even while it is held when the game goes on. It waits ten seconds, then stops; six when a controller asked, whose only way back that is.
- **Controllers the browser knows** share one list, by where the button is. The names are those of the make (`make()`, `OWN`); for any other it says where it is ("Bottom button").
- **Controllers it does not know** number their buttons as they like. Each kind has its own list, begins with the usual order (`ODD_PAD`), and shows numbers. Triggers that rest at -1 and a D-pad that is one axis work; Look, Set it finds the look stick. What it has no button for says "Set it" in red (`has()`), and nothing gives up its only button for that.
- **Triggers**: Godot 4.3 loses the triggers of every controller in a browser; `STANDARD` puts that right. One press is one, however it trembles, and a worn trigger's rest is learnt. Where any button will do (`press()`), a trigger does; but `press()` uses that press up, so ask it only there, or `read()` finds no move in it.
- **In menus** the lower button says yes and the right one goes back; on one of Nintendo's, where the right one is A, the other way round.
- Kept in the browser by itself (`vsControls` in `web/shell.html`), because the old game writes the shared settings anew. Broken data: only what makes sense is taken.
- **A text that names a button** never says it outright: `Controls.fill("{kick}: kick")`, or `Controls.say(with a thumb, with buttons)`. It shows what he played with last.

## The fight
- In the last two fights (`pack.gd` `wise`) whoever repeats one thing is seen through: from the fourth of the same on end the one it is meant for slips out from under it and strikes back harder, and what lands does less. A man who only shoots they run at. Anything else in between and it is forgotten. In his rage he may cut loose: cuts at the air do not count, and of those meant for somebody it takes the fourth on end (`WILD`; what they knew before RAGE is forgotten). After that he is no better off than without it: they come one more at a time, strike back harder still (`ANSWER`), and his cuts give him no health. A line on the screen says so.
- The woman in red dies twice (`characters.gd` `twice`): the first deadly blow only wounds her, she tears loose, leaps clear and comes back angrier. In the first fight her blows do less once she is hurt (`mild`).
- His rage lasts 13 seconds and 1.2 more for each one he kills (`rage.gd`). Red shadows of his body trail him in it (`shades.gd`, `shade.gdshader`): five at most, each gone in half a second, clear when he moves, none when he stands; behind him, and never over anybody. They hang on him: each is drawn to where his head is now and comes out on the one side the blade came from, 0.3 m at the most, so that they read as a smear off his body and not as a second man. They are drawn with a light body of 2,072 triangles, made anew after a change to his mesh by `tools/light_body.gd`.
- On a phone those who wait keep out from under the buttons (`pack.gd` `THUMBS`). For the first three seconds after RAGE (`ROOM`) that sector is wider, the roar throws them out of it, and the camera comes round to the nearest one if he is under a button, unless the thumb is steering.
- Sound: a low pulse while anybody hunts him (`make/music.py`, own work), heart and breath in rage.

## How groups press him
`scripts/main.gd` `PRESS`: how many come in at a time, the pause between turns, how quick the blows are. Of the men still only one strikes at a time, the next one is already at arm's length; in the mixed group two may strike at once. They wait nearer, a quick cut has to come earlier to stop their blow, and while Dominic cuts one down it is another's turn. Nobody waits where the camera stands, and whoever comes right before the lens is seen through (`vampire.gd` `_step_aside`).

## How to rebuild the vampire
As Dominic below, with the scripts in `make/vampire/`. From `comic/source/vampire/` (copy it to WORK first) only the last two are needed; the earlier ones want the raw mesh, which is not in the repo.
1. `cut.py RAW.glb WORK`, `slim.py WORK`, `paint.py WORK OUT` (takes the pale patch off the coat, draws his eyes, and the map of coat, lining, waistcoat and hair)
2. `rig.py WORK man.glb`: bones, with coat tails and fingers
3. `pose.py WORK bends.jpg`: to look at

## How to rebuild Dominic
From `comic/source/dominic/` (copy it to WORK) step 4 alone gives the same `dominic.glb` again.
Needs Blender as a Python module (`bpy`). WORK is any empty folder with the generated base mesh in it as `dom.glb` (not in the repo).
1. `make/cut.py WORK/dom.glb WORK`: takes the generated mesh apart where arms, legs, collar and hands had grown together
2. `make/slim.py WORK 28500`: down to about 28,500 triangles, most kept in face and hands
3. `make/paint.py WORK dominic.jpg`: cleans the picture
4. `make/rig.py WORK dominic.glb`: 59 bones with the game's joint names, and weights
5. `make/pose.py WORK bends.jpg clay`: bends him far in every joint, to look at
6. `make/gear.py gear.glb gear.png`: sword, scabbard and pistol. `make/sky.py sky.png`: where the clouds lie (`shaders/sky.gdshader` paints them)
7. `tools/retarget.gd` lays walk, run, sprint and the heavy cut on his bones (needs the older body as the source: `game/assets/characters/dominic/` in commit `d2e49fa`), `tools/bake_moves.gd` bakes all other moves from `tools/ref_moves.gd`
