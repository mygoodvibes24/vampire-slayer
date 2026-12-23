# Campaign: how the story plays

`STORY.md` says what happened. This says what the player does, in order. The owner asked (Dec 21) for the storyline to become the actual game: from here on, new features arrive as part of a mission, not in an empty test street. Practice mode (the open street) stays on the menu.

## Prologue. The Long Night (twelve years ago) - built first, on the street we already have
Merrow Street, second night of the blackout. Dominic is 22, on his first real job, with his sister Tess on the radio. He has no powers yet. About 15 minutes.

| # | Beat | The player does | Teaches |
|---|---|---|---|
| 0 | **The ride in** (a film, about 90 s, SKIP at any moment). Dominic, telling it twelve years later: his cellar under a clock repair shop across the river, the silver, Tess's note, the motorcycle; over the bridge against the cars that flee; a woman by the road who smiles at him; Merrow Street, engine off. Then Tess on the radio | Watches. The motorcycle stays parked where he leaves it | Who he is, why he goes, what is waiting |
| 1 | **"Stay on the lights."** Tess sends him up Merrow Street to The Lantern, where the vampires are coming from | Walks the street; objective and radio lines on screen | Moving, looking, camera |
| 2 | **The number 14 bus.** The driver is dead and still calling stops to empty seats. He stops when he notices Dominic | First fight, one fledgling | Drawing the sword, quick swing |
| 3 | **The laundry.** A pounding at Dove Laundry's door: three of them want in, and a child inside will not say yes | Fights three; one stays back and picks up something to swing | Heavy swing, dodge, being surrounded |
| 4 | **June, aged 7.** She opens the laundry door a crack. There are two marks on her wrist, and he tells Tess, "She's clean." Her mum Ruth does the coats at The Lantern and has not come home | A scene; he gets Ruth's staff badge and goes to fetch her | - |
| 5 | **The Lantern.** The Doorman checks the list, and Dominic is not on it. Inside: the hall, the dance floor where every head turns, Vesper who runs the place, the staff rooms, the cellar where they keep people | First boss; a big fight on the floor; searching, notes, a locked door; Ruth; Vesper | Rooms, USE, groups, a boss (parry and stake come later) |
| 6 | **The queen.** The street lights die one by one toward him. Isolde. She is fast, courteous, and he cannot win | A fight he is meant to lose; the bite; Tess and the stake; ash; the cathedral coming down | - |
| 7 | **Sunrise.** He wakes in the street. The sun is on his hands, and a heartbeat that is not his is in his ears | Title | - |

**His rage** (task 11C) is the player's to save: vampire blood fills it, RAGE lets it out. One foe, as on the bus, fills about half; at the laundry it is full for the first time, and it may be kept for the Doorman, the floor or Vesper. The first time he uses it within reach of the radio, Tess hears it. In the Prologue it is human: no burning eyes. In Act 1 the full one comes, as the first sign of what he carries.

**Why this opening:** it makes the bite happen to the player, shows Tess before we lose her, and gives Dominic a lie he must answer for. He *knew* June was bitten.

## Act 1. St. Brannoc's (now)
1. The ninth survivor is brought in drained. Dominic comes for the body and finds his own name on a list beside it.
2. The morgue wakes. Wards, stairwells, a power cut. First power: hearing heartbeats through walls.
3. **June, 19.** Played as June, no weapon, hunted by the Matron, who must be let in. She recognises his voice before he recognises her.
4. Out over the roof at dawn: the vampires stop at the edge of the light, and he walks through it. June sees that.
5. The eleventh survivor is already dead. Only the two of them are left.

## Act 2. Harrow Point, sealed twelve years
1. Through the wall by day: empty streets, only Dominic can use them.
2. Night: **Merrow Street again**, the same street as the Prologue, still living out its last night. The 14 is still at its stop.
3. Three districts in any order (theatre, market, waterfront). Each holds one piece of what Isolde was and one old vampire guarding it.
4. June finds the marks explained in a Lamplighter file, and learns he lied.

## Act 3. The Lamplighters' house
The order always knew what he carries. Tess is waiting. The fight is even, because she taught him. She takes June.

## Act 4. The cathedral
Isolde speaks in his head. The way in, the last three guards, Tess again, the choice (see `STORY.md`), Isolde.

## Building order
Each step is one agent's task and ends in something the owner can play from the link.
1. Sword (done)
   - then the moves from the owner's clips and the kick, then the pistol and sword-kick-gun mixes (`MOVES_FROM_VIDEO.md`)
2. Fledglings that wake, chase, attack; player health, death, retry
3. **Prologue part 1:** beats 1-3 as a real mission: Story on the main menu, objectives, radio lines with subtitles, checkpoints (done)
4. Parry, dodge, stake finisher
5. **Prologue part 2:** beats 4-5: the laundry interior, June, the Doorman
6. **Prologue part 3:** beats 6-7: Isolde, the bite, the title
7. Dominic's own look (and Tess, June, Isolde), then voices: ask the owner before spending credits
8. Act 1

## Moves from a video (free test, slots in after the sword)
The owner wants moves taken from a video reference and put on the rig, and accepts swapping them later. When the owner supplies a clip: track the body with MediaPipe Pose (free, runs here on the CPU), retarget to the hero's skeleton, clean up feet, hands and sword by hand. Track quality on a real clip is not yet tested.
Moves traced from a film clip are **test only**: name them `ref_*`, list them here, never commit the footage, and replace them before Steam.
