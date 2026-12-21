# New characters, built in Blender (owner, Dec 21)

The owner wants every Daywalker body gone: Sol as the hero and one vampire model used three times. They do not match the new game and cause visible faults. **Decision: build the new ones in Blender, no Higgsfield credits.** The clips in `MOVES_FROM_VIDEO.md` are the reference for the mood: dark, lean, practical, real fabric and leather.

## How
- Blender 5.3 runs here without a window (`pip install bpy`, Python 3.13; checked).
- Bodies start from the MakeHuman base through the MPFB add-on: real proportions, separate fingers, face shapes for expressions and speech. Shape each one with its targets, then sculpt and edit until it is its own person.
- Use only packs marked **CC0** on https://static.makehumancommunity.org/assets/assetpacks.html . Skip CC-BY ones. Log every asset used in `game/assets/CREDITS.md`.
- Clothes are modelled and fitted per character. Bake normal, colour and roughness into small textures. Hide or delete skin under clothes.
- Build scripts go in `tools/characters/`, so any character can be rebuilt or changed. Export GLB, metres, with Lossy textures.
- Existing swings, kicks and walks are retargeted to the new skeleton. Scale stays as approved in `world_scale.gd`.
- Phone budget: hero about 20k triangles, vampires 8-12k with a lighter copy for distance, one 1024 texture set each.

## Who
| | Look |
|---|---|
| **Dominic**, 1.83 m | 34, lean and strong. Short dark fitted jacket to the waist, dark shirt, work trousers, boots, one glove, scabbard on a chest strap. Tired face, a scar at the neck where he was bitten. Not Sol, not Blade: no long coat, no locs, no sunglasses, no tattoos |
| **The driver**, 1.78 m | Fifties, heavy round the middle, city bus uniform, tie loose, blood down the collar |
| **The waitress**, 1.68 m | Late twenties, thin, black waitress dress and apron, one shoe gone. Fast |
| **The Doorman**, 2.30 m | His own body: huge neck, hands and shoulders, short legs for his size, dinner suit split at the seams |

Vampires: grey skin, dark round the eyes, eyes that catch light, longer canines. Colour and clothing variants so a crowd is not twins.

## Order
1. **Dominic**, in game and moving, for the owner to approve
2. The three vampires
3. Later: Tess, June, Isolde, the Matron
