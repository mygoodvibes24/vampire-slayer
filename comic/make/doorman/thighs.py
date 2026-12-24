"""slim.py took away what his coat hides of his thighs. When he lifts a knee the coat opens over it, and there they are
missed. Only the right one ever goes so high (his stamp): a plain sleeve of trouser cloth, from a little under the knee
into the coat, put into the finished model.
    python3 make/doorman/thighs.py assets/doorman/doorman.glb      (after rig.py; once: it refuses a second time)
"""
import json, struct, sys
import numpy as np

SIDES = 14
# height, half as wide (x), half as deep (z), the middle's x and z  (metres, his right leg)
RINGS = [(.500, .098, .100, -.170, .012), (.570, .101, .102, -.166, .016), (.620, .101, .096, -.164, .012), (.670, .098, .100, -.162, .012),
         (.740, .090, .092, -.160, .004), (.820, .080, .083, -.156, .000), (.900, .062, .062, -.156, -.004), (.970, .036, .036, -.156, -.012)]

# (the left one: only over the open top of what is left of it, seen for a moment as the coat goes up)
SHORT = [(.500, .096, .098, -.170, .012), (.570, .096, .097, -.166, .016), (.620, .060, .056, -.156, .000), (.665, .040, .040, -.160, .000)]

path = sys.argv[1]
d = open(path, 'rb').read()
n = struct.unpack('<I', d[12:16])[0]
J = json.loads(d[20:20 + n])
B = d[20 + n + 8:]
J['extras'] = J.get('extras', {})
assert 'thighs' not in J['extras'], 'he has them already'
KIND = {5126: '<f4', 5123: '<u2', 5121: 'u1', 5125: '<u4'}
MANY = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def read(i):
    a = J['accessors'][i]
    v = J['bufferViews'][a['bufferView']]
    return np.frombuffer(B, KIND[a['componentType']], a['count'] * MANY[a['type']], v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(a['count'], -1)


p = J['meshes'][0]['primitives'][0]
at = {k: read(i) for k, i in p['attributes'].items()}
faces = read(p['indices'])
names = [J['nodes'][j]['name'] for j in J['skins'][0]['joints']]
P = at['POSITION']
new = {k: [] for k in at}
tri = []
for side, s, rings in (('Right', 1.0, RINGS), ('Left', -1.0, SHORT)):
    up, low = names.index(side + 'UpLeg'), names.index(side + 'Leg')
    share = sum(np.where(np.isin(at['JOINTS_0'][:, k], (up, low)), at['WEIGHTS_0'][:, k], 0) for k in range(4))
    shin = np.nonzero((share > .9) & (P[:, 1] > .40) & (P[:, 1] < .56))[0]
    like = shin[np.argsort(at['COLOR_0'][shin, 2])[len(shin) // 2]]  # a point of his trousers like many
    cloth = np.median(at['COLOR_0'][shin], axis=0)
    first = len(P) + len(new['POSITION'])
    for y, rx, rz, x, z in rings:
        for k in range(SIDES):
            a = 2 * np.pi * k / SIDES
            q = np.array((s * (x + rx * np.cos(a)), y, z + rz * np.sin(a)))
            nor = np.array((s * np.cos(a) / rx, 0, np.sin(a) / rz))
            w = np.clip((y - .545) / .14, 0, 1)
            w = w * w * (3 - 2 * w)
            new['POSITION'].append(q)
            new['NORMAL'].append(nor / np.linalg.norm(nor))
            new['TEXCOORD_0'].append(at['TEXCOORD_0'][like])
            new['TEXCOORD_1'].append((q[1] + (abs(q[0]) * .75 + q[2]) * .55, at['TEXCOORD_1'][like][1]))
            new['COLOR_0'].append(cloth)
            new['JOINTS_0'].append((up, low, 0, 0))
            new['WEIGHTS_0'].append((w, 1 - w, 0, 0))
    for r in range(len(rings) - 1):
        for k in range(SIDES):
            a, b = first + r * SIDES + k, first + r * SIDES + (k + 1) % SIDES
            c, e = a + SIDES, b + SIDES
            t = [(a, c, b), (b, c, e)]
            tri += t if s > 0 else [(i, l, j) for i, j, l in t]
# (which way round his faces go is as in the rest of him)
F = faces.reshape(-1, 3)[:4000]
turn = np.sign(np.median(np.einsum('ij,ij->i', np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]), at['NORMAL'][F[:, 0]])))
Q = np.concatenate([P, np.array(new['POSITION'])])
N = np.concatenate([at['NORMAL'], np.array(new['NORMAL'])])
tri = [t if np.dot(np.cross(Q[t[1]] - Q[t[0]], Q[t[2]] - Q[t[0]]), N[t[0]]) * turn > 0 else (t[0], t[2], t[1]) for t in tri]

out = b''
for i, a in enumerate(J['accessors']):
    key = next((k for k, v in p['attributes'].items() if v == i), None)
    x = read(i)
    if key:
        x = np.concatenate([x, np.array(new[key]).astype(x.dtype)])
        if key == 'POSITION':
            a['min'], a['max'] = x.min(0).tolist(), x.max(0).tolist()
    elif i == p['indices']:
        x = np.concatenate([x.ravel(), np.array(tri).astype(x.dtype).ravel()]).reshape(-1, 1)
    v = J['bufferViews'][a['bufferView']]
    a['count'] = len(x)
    a.pop('byteOffset', None)
    v['byteOffset'], v['byteLength'] = len(out), x.nbytes
    out += x.tobytes()
    out += b'\0' * (-len(out) % 4)
J['buffers'][0]['byteLength'] = len(out)
J['extras']['thighs'] = True
j = json.dumps(J, separators=(',', ':')).encode()
j += b' ' * (-len(j) % 4)
open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(out)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(out), 0x004E4942) + out)
print('thighs:', len(tri), 'triangles more, now', (faces.size + 3 * len(tri)) // 3)
