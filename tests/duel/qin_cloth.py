"""Check the hanging silk against the fitted sleeve, body, hands, knees and instrument.
Run qin.gd with -- --test --cloth first, then this script with Blender -b -P.
Coordinates are in the ensemble's rest space, in metres. The stitched joint
between the sleeve and the upper arm is intentionally outside these pairs.
"""
import json
from pathlib import Path
import struct
import numpy as np
from mathutils.bvhtree import BVHTree

root = Path(__file__).resolve().parents[2] / '.rift-work'
with (root / 'qin-cloth.bin').open('rb') as src:
    def length():
        return struct.unpack('<I', src.read(4))[0]

    def array(kind, width):
        return np.fromfile(src, kind, length()*width).reshape(-1, width)

    joints = json.loads(src.read(length()).decode())
    parts = []
    for _ in range(2):
        points, faces = array('<f4', 3), array('<i4', 1).reshape(-1, 3)
        binds = array('<i4', 1).reshape(-1, 4)
        weights = array('<f4', 1).reshape(-1, 4)
        parts.append((points, faces, binds, weights))
    qin, indices = array('<f4', 3), array('<i4', 1).reshape(-1, 3)
    table = np.fromfile(src, '<f4', 12).reshape(4, 3)
    qin = qin@table[:3] + table[3]
    data = np.fromfile(src, dtype=[('clip', '<i4'), ('frame', '<i4'),
                                  ('skin', '<f4', (len(joints), 4, 3))])
if len(data) != 3091 or set(data['clip']) != set(range(10)):
    raise ValueError('Expected all six studio clips and four live gameplay tests')


def surface(vertices, faces):
    return BVHTree.FromPolygons(vertices.tolist(), faces.tolist(), all_triangles=True)


def deform(part, frame):
    points, _, binds, weights = part
    matrix = (frame[binds]*weights[:, :, None, None]).sum(1)
    return np.einsum('ij,ijk->ik', points, matrix[:, :3]) + matrix[:, 3]


def hanging_panel(points, silk):
    # UV cuts in the imported glTF are still sewn cloth. Join equivalent
    # corners, then grow from the sleeve into its hem. The independent
    # hardware is meant to touch the hem and is not part of this sheet.
    rest, vertex, welded = np.unique(np.round(points, 5), axis=0,
                                     return_index=True, return_inverse=True)
    faces = welded.ravel()[silk]
    faces = faces[rest[faces, 1].max(1) < 1.422]
    keep = rest[faces, 1].min(1) > .965
    used = np.zeros(len(rest), dtype=bool)
    while True:
        used[faces[keep]] = True
        more = used[faces].any(1)
        if np.array_equal(keep, more):
            break
        keep = more
    faces = faces[keep]
    # A sharp turn across a transverse edge makes a horizontal wrinkle.
    # Measure only the broad silk, leaving out the rolled edges and the
    # gathered material directly under the elbow.
    sides = {}
    for t, (a, b, c) in enumerate(faces):
        for i, j in ((a,b), (b,c), (c,a)):
            sides.setdefault((min(i,j), max(i,j)), []).append(t)
    seams = []
    for (a, b), pair in sides.items():
        if len(pair) == 2:
            height = (rest[a, 1] + rest[b, 1]) * .5
            x, y, z = abs(rest[a] - rest[b])
            if .976 < height < 1.287 and x > .005 and y < .45*x and z < .91*x:
                seams.append(pair)
    if len(faces) < 4800 or len(seams) < 600:
        raise ValueError('Missing hanging silk or transverse edges')
    ids, tri = np.unique(faces, return_inverse=True)
    return vertex[ids], tri.reshape(-1, 3), np.asarray(seams)


def measure_folds(points, tri, seams):
    sheet = surface(points, tri)
    pairs = np.asarray(sheet.overlap(sheet), dtype=int).reshape(-1, 2)
    i, j = pairs.T
    shared = (tri[i][:, :, None] == tri[j][:, None, :]).any((1,2))
    crossings = i[(i < j) & ~shared]
    a, b, c = points[tri].transpose(1,0,2)
    n = np.cross(b-a, c-a)
    n /= np.maximum(1.e-12, np.linalg.norm(n, axis=1))[:, None]
    dot = (n[seams[:,0]] * n[seams[:,1]]).sum(1)
    angle = np.degrees(np.arccos(np.clip(np.quantile(dot, .05), -1., 1.)))
    return crossings, angle


regions = {}
for i, (v, idx, j, w) in enumerate(parts):
    # Classify using the strongest skin influence. Leave the sewn point
    # of attachment out, but include the hanging ring and its tassel.
    main = j[np.arange(len(j)), w.argmax(1)]
    if i == 0:
        free = np.array([k.startswith('SleeveSilk') for k in joints])[main]
        silk = idx[free[idx].all(1)]
        # Folding the arm sharply used to pull the dark lining right
        # through the light facing. Only use the fitted part above the
        # seam, so a shared edge is never mistaken for a penetration.
        arm = np.array([k.endswith('Arm') for k in joints])[main]
        fitted = arm & (v[:, 1] > 1.505) & (abs(v[:, 0]) > .195)
        sleeves = idx[fitted[idx].all(1)]
    else:
        fingers = np.array([k.endswith('Hand') or ('F' in k and k[-1].isdigit())
                            for k in joints])[main]
        regions['hands'] = i, idx[fingers[idx].all(1)]
        cuff = np.array([k.endswith('Arm') for k in joints])[main]
        guards = idx[cuff[idx].all(1)]
    body = np.array([k in ('Hips','Spine','Spine2','Train') or
                     k.endswith(('Hem','Thigh','Shin','Foot')) for k in joints])[main]
    regions['legs' if i else 'robe'] = i, idx[(body & (v[:, 1] < 1.475))[idx].all(1)]
if len(silk) < 5000 or len(sleeves) < 300 or min(len(t) for _, t in regions.values()) < 2000:
    raise ValueError('Missing qin sleeve, robe, leg or finger geometry')
regions['fitted sleeves'] = 0, sleeves
if len(guards) < 1000:
    raise ValueError('Missing fitted forearm and wrist guard')
regions['forearms'] = 1, guards
ids, panel, seams = hanging_panel(parts[0][0], silk)
angles = []

instrument = surface(qin, indices)
hits = []
for frame in data:
    pos = [deform(part, frame['skin']) for part in parts]
    cloth = surface(pos[0], silk)
    outer = surface(pos[0], sleeves)
    layer = pos[0][ids]
    crossings, angle = measure_folds(layer, panel, seams)
    angles.append(angle)
    if len(crossings):
        where = layer[panel[crossings]].mean((0, 1))
        hits.append([int(frame['clip']), int(frame['frame']), 'inside panel', len(crossings), where.tolist()])
    for name in ('qin', *regions):
        if name == 'qin':
            target = instrument
        elif name == 'fitted sleeves':
            target = outer
        else:
            i, faces = regions[name]
            target = surface(pos[i], faces)
        if name == 'forearms':
            contact = outer.overlap(target)
            if contact:
                where = pos[0][sleeves[np.unique([x for x, _ in contact])]].mean((0, 1))
                hits.append([int(frame['clip']), int(frame['frame']), 'wrist opening', len(contact), where.tolist()])
        pairs = cloth.overlap(target)
        if pairs:
            where = pos[0][silk[np.unique([x for x, _ in pairs])]].mean((0, 1))
            hits.append([int(frame['clip']), int(frame['frame']), name, len(pairs), where.tolist()])
(root / 'qin-cloth.json').write_text(json.dumps(hits), encoding='utf-8')
print('Qin', len(data), 'poses,', len(silk), 'sleeve triangles,', len(hits), 'overlaps')
print('Hanging panels:', len(panel), 'triangles,', len(seams), 'cross edges.',
      'Median / highest frame P95 fold (degrees):', round(float(np.median(angles)), 2),
      round(float(max(angles)), 2))
if not np.isfinite(angles).all() or max(angles) > 22.:
    raise ValueError('Sharp transverse creases in hanging sleeve')
if hits:
    print('Largest overlap', max(hits, key=lambda h: h[3]))
    raise SystemExit(3)
