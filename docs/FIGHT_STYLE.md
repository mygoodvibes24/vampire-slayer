# How he fights

The owner's reference (Dec 21) is the fighting in the Blade films. We match the feel. We do not copy a scene, prop, costume or gag.

| Point | In the game now |
|---|---|
| **Calm and upright.** Shoulders down, chin level, no bouncing. He walks into a fight | Yes. Armed, he stands nearly still with the sword low at his side; the clips' hunch is taken out |
| **Fast, stop, fast.** Very short wind-up, fast cut, then the end pose is held | Yes. Each swing has its own speed curve in `swings.gd` |
| **Power from the hips.** Planted stance, wide clean arcs, the body turns in the third cut | Mostly. The boots still slip a little as one cut runs into the next |
| **One line from cut to cut.** He changes targets, also beside and behind, without starting over | Partly. He turns to them; he cannot yet cut one without facing it |
| **Heavy: a coil, one decisive cut, the pose held while it burns** | Yes |
| **Draw and put away without looking or hurry** | Yes |
| **Ash.** Embers spread from the wound, then dark ash and smoke | Yes |

## What the clips we own cannot give
A stab behind without looking, a side cut with his eyes elsewhere, kicks, a low run into a turn, throws. These are posed by hand next, from [`MOVES_FROM_VIDEO.md`](MOVES_FROM_VIDEO.md).

## Checking a move
Judge it from frames at the game camera, not from the clip alone: `tests/film.gd`.
