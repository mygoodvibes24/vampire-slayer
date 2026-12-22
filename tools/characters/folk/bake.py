"""One vampire's pictures: everything he is made of on one 1024 sheet (colour, relief, shade/roughness/part), by the
painter Dominic's use (../texture.py), with the colours of paint_<who>.py. usage: bake.py <who> [size]"""
import os, sys, types
HERE_ = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE_, os.path.dirname(HERE_)]
WHO = sys.argv[1]; SIZE_ = sys.argv[2] if len(sys.argv) > 2 else "1024"
sys.argv = [sys.argv[0], SIZE_, "1"]
os.environ["SHEETS"] = "none"
look = types.ModuleType("look")  # (Dominic's looks are not theirs: only what the shared files ask for)
look.HAIR = {"on": False, "color": (0.02, 0.02, 0.02), "fade": 0.05}
look.SKIN = {"tone": (0.2, 0.2, 0.2), "file": ""}; look.EYES = (0.1, 0.1, 0.1); look.TROUSERS = look.SHIRT = look.STRAP = (0.05, 0.05, 0.05)
look.JACKET = look.BOOTS = {"color": (0.05,) * 3, "worn": (0.1,) * 3}; look.GLOVE = {"hand": "", "color": (0.05,) * 3}; look.BEARD = {"on": False}
sys.modules["look"] = look
import texture as T
import people
C = people.ALL[WHO]
exec(open(os.path.join(HERE_, "paint_folk.py")).read(), T.__dict__)
T.WHO = WHO
exec(open(os.path.join(HERE_, "paint_night.py")).read(), T.__dict__)
exec(open(os.path.join(HERE_, f"paint_{WHO}.py")).read(), T.__dict__)
T.DENS = T.__dict__["DENSITY"]
names = [n for n in T.P if not n.startswith("hair") and n not in ("lashes",)]
names.sort(key=lambda n: n != "head")
T.bake(names, "body", 0.0016)
for o in T.H.values():
    T.bpy.data.objects.remove(o)
T.save("game.blend")
