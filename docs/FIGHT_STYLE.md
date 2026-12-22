# How he fights

The owner's reference (Dec 21) is the fighting in the Blade films. We match the feel. We do not copy a scene, prop, costume or gag.

| Point | In the game now |
|---|---|
| **Calm and upright.** Shoulders down, chin level, no bouncing. He walks into a fight | Yes. Armed, he stands nearly still with the sword low at his side; his head and eyes turn to the next vampire |
| **Fast, stop, fast.** Very short wind-up, fast cut, then the end pose is held | Yes. Each swing has its own speed curve in `swings.gd` |
| **Power from the hips.** Planted stance, wide clean arcs, the body turns in the third cut | Yes. The boots are locked to the street; every step is a real one |
| **One line from cut to cut.** He changes targets, also beside and behind, without starting over | Yes. He stabs behind him without turning, spins through a ring of them, and cut and kick run together |
| **Heavy: a coil, one decisive cut, the pose held while it burns** | Yes |
| **Draw and put away without looking or hurry** | Yes |
| **Ash.** Embers spread from the wound, then dark ash and smoke | Yes |

## Hand-posed moves
The cuts, the stab behind, the spin, the kicks and the kicked-back fall are posed by hand (`tools/ref_moves.gd`), test only until the owner likes them. Still to come: throws, finishers, the pistol, parry. The heavy cut on a single vampire is still a clip we own.

## Checking a move
Judge it from frames at the game camera, not from the clip alone: `tests/film.gd`.
