# Working rules

The owner plays every build on an iPhone, an Android phone or a PC, from a link.

1. **One agent, one task at a time.** The main agent coordinates and hands each task in `docs/TASKS.md` to one sub-agent. No two agents build at once.
2. **A task is finished only when** it is tested, committed and pushed to `main`, the play link is updated, and `docs/TASKS.md` is ticked. The main agent then posts the link to the owner.
3. **The play link never changes:** https://mygoodvibes24.github.io/vampire-slayer/, once the owner turns GitHub Pages on. A push to `main` builds and deploys it (`.github/workflows/web.yml`). The claude.ai artifact (slug in `docs/TASKS.md`) is the backup: republish to the same one.
4. **Scale is law.** Every size comes from `game/scripts/world_scale.gd`, in real metres, matching `docs/RE9_STUDY.md`. Never enlarge the hero or shrink the world to make a shot work.
5. **Phone Mode** is a visible switch on the main menu and in Options: touch controls and the light graphics settings. On by default on a touch device, off on PC, remembered.
6. **Third person only**, over the shoulder, like Leon's fighting and shooting sections. No first-person mode.
7. Ask the owner before spending Higgsfield credits.
8. Original story, names and art. RE9 is the reference for feel and proportion; none of its characters, places, logos or assets are used.

## Lessons from Daywalker (the earlier game)
- iPhone: do not override `devicePixelRatio`, and ship no WAV sounds on web. Both crashed or broke Safari.
- Character and prop textures: Lossy import, never VRAM-compressed, on web.
- Keep `rendering/limits/spatial_indexer/threaded_cull_minimum_instances.web=65536` (Godot 4.3 single-threaded web culling bug).
- Shaders on phones: no `pow()` on negative values, no `fract(sin(big))` hashes.
- "The character looks bigger than the buildings" came back after doors and storeys were enlarged. The causes measured were the wide lens held close to him, his broad coat, and a low 2-3 storey city under an empty sky.
