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

## Sword, boot and gun
| Want | Now |
|---|---|
| Any of the three after any other, no return to his stance | Yes |
| Cut, cut, shot against the chest; kick, then a shot before he lands; spin, then shot | Yes |
| Cut one, shoot the one beside him | Yes |
| Shot to its knees, then its head | Yes. A head shot needs aiming: hold GUN |
| Boot on one who is down, stabbed or shot | Yes, but the boot is more beside him than on him |
| The sword stays the main weapon | A cut does 10 and never runs out; a round does 8 to 15 and there are ten |

## Hand-posed moves
The cuts, the heavy, the stab behind, the spin, the kicks, the shots, both finishers, and the vampires' reeling, kneeling and dying are posed by hand (`tools/ref_moves.gd`). Still to come: throws, parry.

## Checking a move
Judge it from frames at the game camera, not from the clip alone: `tests/film.gd`, or `tests/act.gd` for a whole row of buttons.
