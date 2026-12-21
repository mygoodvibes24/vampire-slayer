# Tasks

One at a time, in order. **Play link:** https://mygoodvibes24.github.io/vampire-slayer/ (opens without Claude; every push to `main` updates it)

**Backup link:** https://claude.ai/artifact/Vc2oHFr9kgD5usCaLxAbSj (private to the owner) - artifact slug: `e7a405bf-15fd-4660-b813-ca1dad357514`

- [x] **1. First playable: one street at RE9 scale.** Main menu with Phone Mode, one downtown street, the hero walking in it, touch and PC controls, three standing vampires for size. No fighting.
- [x] **2. Owner's size check.** Approved Dec 21, exactly as built: no size, lens or normal camera distance changes without the owner. All three CAM distances stay.
- [x] **3. Sword: quick swing and heavy swing, on vampires that react.** Details below.
- [ ] 4. **Next:** sword moves posed by hand, and the KICK button, from [`MOVES_FROM_VIDEO.md`](MOVES_FROM_VIDEO.md) (test only, named `ref_*`)
- [ ] 5. **Jump and dash** (owner, Dec 21). Details below.
- [ ] 6. **Dominic's new body, made in Blender** ([`CHARACTERS.md`](CHARACTERS.md)), replacing Sol
- [ ] 7. **The driver, the waitress and the Doorman**, made in Blender, replacing the shared vampire
- [ ] 8. Pistol, and sword, kick and gun as one fighting style (same file)
- [ ] 9. Fledglings that wake, chase and attack; the hero's health, death and retry
- [ ] 10. **Prologue part 1** (beats 1-3): Story on the main menu, objectives, radio lines with subtitles, checkpoints
- [ ] 11. Parry, dodge, stake finisher
- [ ] 12. **Prologue part 2** (beats 4-5): the laundry, June, the Doorman
- [ ] 13. **Prologue part 3** (beats 6-7): Isolde, the bite, the title
- [ ] 14. Tess, June and Isolde in Blender, then voices. Ask the owner before spending credits
- [ ] 15. Act 1

The order follows "Building order" in [`CAMPAIGN.md`](CAMPAIGN.md). Searching, the three powers and day and night come in with the missions that need them.

## The sword (task 3), as built
- **Worn on the back** in a scabbard. The first attack draws it straight into the cut; about 4 seconds after the last swing, with no vampire near, he puts it away over his shoulder. He can walk or run while he does, and an attack at any moment of it goes straight back to fighting.
- **Tap** for a quick swing, up to three in a row; a tap during a swing is remembered. **Hold** about a third of a second for the heavy swing, which staggers. Three quick hits kill a fledgling. The Doorman takes far more and flinches only on a heavy.
- A swing turns and steps him to the nearest vampire in front, or in a row to one beside or behind him. Moving cuts the late part of a swing short.
- A hit counts when the blade itself passes through a body, once per swing for each vampire.
- The vampires in Practice react, die to ash and come back after about 10 seconds. They do not chase or attack yet.
- **Where it is:** `swings.gd` (every timing and damage number), `sheath.gd` (draw and put away), `hero_anim.gd`, `vampire.gd`, `effects.gd`. `practice.gd` is the open street as a mode; a mission is another such script, added to `MODES` in `main.gd`.
- How it should feel: [`FIGHT_STYLE.md`](FIGHT_STYLE.md).

## Jump and dash (task 5), what to build
- **JUMP** button on the phone (Space, gamepad A). A real, weighty jump: about 1 m standing, further with a run. No double jump for now. He can land on car bonnets and roofs, the bus and low walls, and drop off them; he still cannot leave the street.
- **Dash** by tapping RUN; holding RUN still runs (PC: tap or hold Shift; gamepad B or LB, whichever is free). About 3 m, quick, in the stick's direction, backwards with no direction. It gets him out of the way of a blow, passes between vampires but never through walls or cars, and cannot be spammed.
- **In a fight:** jump + ATTACK is a falling overhead cut, jump + KICK a flying kick, dash + ATTACK a fast lunge. Dash cuts the late part of any swing short.
- Later, once he has Isolde's powers in Act 1, the dash gets faster and the jump higher. In the Prologue he is only human.
