"""He is bent far in every joint and photographed.  usage: vampire/pose.py <work folder> <out.jpg> [clay]"""
import bpy, sys, os, math
from mathutils import Vector, Quaternion, Euler, Matrix
W, OUT = sys.argv[1:3]; clay = 'clay' in sys.argv
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'rigged.blend'))
s = bpy.context.scene; ob = bpy.data.objects['Skeleton']; mesh = bpy.data.objects['Mesh']; bpy.data.objects['MeshShort'].hide_render = 'short' not in sys.argv
if 'short' in sys.argv: mesh.hide_render = True; mesh = bpy.data.objects['MeshShort']
im = bpy.data.images.load(os.path.join(W, 'clean.png'))
for m in mesh.data.materials:
    m.use_backface_culling = False
    for n in m.node_tree.nodes:
        if n.type == 'TEX_IMAGE': n.image = im
s.render.engine = 'CYCLES'; s.cycles.samples = 6; s.cycles.device = 'CPU'; s.view_settings.view_transform = 'Standard'
w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.5, .53, .6, 1)
if clay:
    m = bpy.data.materials.new('c'); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.6, .6, .6, 1); s.view_layers[0].material_override = m
l = bpy.data.lights.new('l', 'SUN'); l.energy = 3; lo = bpy.data.objects.new('l', l); s.collection.objects.link(lo)
c = bpy.data.cameras.new('c'); c.type = 'ORTHO'; cam = bpy.data.objects.new('c', c); s.collection.objects.link(cam); s.camera = cam
s.render.resolution_x = 520; s.render.resolution_y = 620
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)


def turn(n, axis, deg):  # in his own space, parents first
    b = ob.pose.bones[n]; r = Matrix.Rotation(math.radians(deg), 4, Vector(axis)); h = b.head.copy()
    b.matrix = Matrix.Translation(h) @ r @ Matrix.Translation(-h) @ b.matrix; bpy.context.view_layer.update()


def fist(side, k=1.0):
    P = {f: [ob.data.bones[f'{side}Hand{f}{j}'] for j in (1, 2, 3)] for f in ('Index', 'Middle', 'Ring', 'Pinky')}
    across = (P['Index'][0].head_local - P['Pinky'][0].head_local).normalized() * (-1 if side == 'Left' else 1)
    for f in P:
        for j, d in enumerate((68, 84, 60)):
            b = ob.pose.bones[P[f][j].name]; q = b.bone.matrix_local.to_quaternion(); b.rotation_mode = 'QUATERNION'; b.rotation_quaternion = q.inverted() @ Quaternion(across, math.radians(d * k)) @ q


POSES = {
    'rest': [], 'arms up': [('LeftShoulder', Y, -22), ('RightShoulder', Y, 22), ('LeftArm', Y, -115), ('RightArm', Y, 115)],
    'arms ahead': [('LeftArm', X, -80), ('RightArm', X, -80), ('LeftForeArm', X, -20)],
    'guard': [('LeftArm', X, -40), ('LeftForeArm', X, -100), ('RightArm', X, -60), ('RightForeArm', X, -110)],
    'arms down': [('LeftArm', Y, 26), ('RightArm', Y, -26)],
    'across': [('RightArm', X, -70), ('RightArm', Z, 60), ('LeftArm', X, 45), ('LeftForeArm', X, -90)],
    'kick': [('RightUpLeg', X, -95), ('LeftUpLeg', X, 15), ('Spine02', X, -15)],
    'knee': [('RightUpLeg', X, -100), ('RightLeg', X, 115), ('LeftUpLeg', X, 20), ('LeftLeg', X, 60)],
    'split': [('LeftUpLeg', Y, -55), ('RightUpLeg', Y, 30), ('RightLeg', X, 60)],
    'sit': [('LeftUpLeg', X, -80), ('RightUpLeg', X, -80), ('LeftLeg', X, 90), ('RightLeg', X, 90), ('LeftUpLeg', Y, -15), ('RightUpLeg', Y, 15), ('Spine02', X, 20), ('Spine01', X, 15)],
    'twist': [('Spine02', Z, 20), ('Spine01', Z, 20), ('Spine', Z, 25), ('neck', Z, -30), ('Head', Z, -40)],
    'bend': [('Spine02', X, 25), ('Spine01', X, 25), ('Spine', X, 20), ('neck', X, -25), ('Head', X, -30)],
}
VIEWS = {'kick': (60, 0, 0, .95, 2.0), 'knee': (60, 0, 0, .95, 2.0), 'sit': (55, 0, 0, .95, 2.0), 'bend': (70, 0, -.1, 1.1, 1.7), 'across': (20, 0, 0, 1.25, 1.3), 'guard': (30, 0, 0, 1.25, 1.3), 'arms ahead': (40, 0, -.2, 1.25, 1.4)}
fs = []
only = [a for a in sys.argv[3:] if a in POSES]
for n in only or POSES:
    for b in ob.pose.bones: b.matrix_basis = Matrix()
    bpy.context.view_layer.update()
    for q in POSES[n]: turn(*q)
    if n in ('guard', 'arms ahead', 'arms up'): fist('Left'); fist('Right')
    a, cx, cy, cz, size = VIEWS.get(n, (0, 0, 0, 1.0, 2.1))
    for back in (0, 180):
        r = Euler((math.radians(82), 0, math.radians(a + back))); cam.rotation_euler = r; cam.location = Vector((cx, cy, cz)) + r.to_matrix() @ Vector((0, 0, 5)); c.ortho_scale = size
        lo.rotation_euler = (math.radians(45), math.radians(-30), math.radians(a + back))
        p = f'/tmp/p{os.getpid()}_{len(fs)}.png'; fs.append(p); s.render.filepath = p; bpy.ops.render.render(write_still=True)
os.system(f"montage {' '.join(fs)} -tile 6x -geometry +3+3 -quality 88 {OUT}"); [os.remove(p) for p in fs]
