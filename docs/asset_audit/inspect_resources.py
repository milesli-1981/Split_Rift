"""Read-only source asset audit, run with Blender's bundled Python."""
import bpy
import collections
import hashlib
import json
import math
import pathlib
import struct
import traceback
from mathutils import Vector

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = pathlib.Path(__file__).resolve().parent
SOURCE = ROOT / 'resources'

def glb_metadata(path):
    data = path.read_bytes()
    magic, version, declared = struct.unpack_from('<4sII', data)
    if magic != b'glTF' or version != 2 or declared != len(data):
        raise ValueError('Invalid GLB header or length')
    chunks = []
    offset = 12
    while offset < len(data):
        length, kind = struct.unpack_from('<II', data, offset)
        chunks.append((kind, data[offset + 8:offset + 8 + length]))
        offset += 8 + length
    doc = json.loads(next(payload for kind, payload in chunks if kind == 0x4E4F534A))
    accessors = doc.get('accessors', [])
    prims = []
    for mesh in doc.get('meshes', []):
        for prim in mesh.get('primitives', []):
            n = accessors[prim['indices']]['count'] if 'indices' in prim else accessors[prim['attributes']['POSITION']]['count']
            mode = prim.get('mode', 4)
            prims.append({'mesh': mesh.get('name'), 'mode': mode, 'triangles': n // 3 if mode == 4 else max(n - 2, 0) if mode in (5, 6) else 0,
                          'attributes': list(prim.get('attributes', {})), 'material': prim.get('material')})
    return {'generator': doc.get('asset', {}).get('generator'), 'triangles': sum(p['triangles'] for p in prims),
            'mesh_count': len(doc.get('meshes', [])), 'primitives': prims,
            'skin_joint_counts': [len(s.get('joints', [])) for s in doc.get('skins', [])],
            'animations': [{'name': a.get('name', ''), 'channels': len(a.get('channels', [])),
                            'end_time': max((accessors[s['input']].get('max', [0])[0] for s in a.get('samplers', [])), default=0)} for a in doc.get('animations', [])],
            'materials': [{'name': m.get('name'), 'alphaMode': m.get('alphaMode', 'OPAQUE'), 'doubleSided': m.get('doubleSided', False),
                           'has_base_color_texture': 'baseColorTexture' in m.get('pbrMetallicRoughness', {}),
                           'has_normal_texture': 'normalTexture' in m,
                           'has_metallic_roughness_texture': 'metallicRoughnessTexture' in m.get('pbrMetallicRoughness', {})} for m in doc.get('materials', [])],
            'images': [{'name': i.get('name'), 'mimeType': i.get('mimeType'), 'embedded': 'bufferView' in i, 'uri': i.get('uri')} for i in doc.get('images', [])],
            'extensions_required': doc.get('extensionsRequired', []), 'node_names': [n.get('name') for n in doc.get('nodes', [])]}

def components(mesh):
    parents = list(range(len(mesh.vertices)))
    def find(x):
        while parents[x] != x:
            parents[x] = parents[parents[x]]
            x = parents[x]
        return x
    for edge in mesh.edges:
        a, b = map(find, edge.vertices)
        if a != b:
            parents[b] = a
    sizes = collections.Counter(find(i) for i in range(len(parents)))
    return sorted(sizes.values(), reverse=True)

def welded_topology(mesh):
    keys = {}
    ids = []
    for v in mesh.vertices:
        key = tuple(round(c, 6) for c in v.co)
        ids.append(keys.setdefault(key, len(keys)))
    parent = list(range(len(keys)))
    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x
    edges = collections.Counter()
    degenerate = 0
    for p in mesh.polygons:
        vs = [ids[i] for i in p.vertices]
        degenerate += len(set(vs)) < 3 or p.area < 1e-14
        for a, b in zip(vs, vs[1:] + vs[:1]):
            if a != b:
                edges[tuple(sorted((a, b)))] += 1
                ra, rb = find(a), find(b)
                if ra != rb:
                    parent[rb] = ra
    face_counts = collections.Counter(find(ids[p.vertices[0]]) for p in mesh.polygons)
    bounds = {}
    for v in mesh.vertices:
        key = find(ids[v.index])
        if key not in bounds:
            bounds[key] = [list(v.co), list(v.co)]
        else:
            for d in range(3):
                bounds[key][0][d] = min(bounds[key][0][d], v.co[d])
                bounds[key][1][d] = max(bounds[key][1][d], v.co[d])
    return {'unique_positions_1e6': len(keys), 'components': len(face_counts),
            'largest_components': [{'faces': n, 'min': bounds[k][0], 'max': bounds[k][1]} for k, n in face_counts.most_common(12)],
            'boundary_edges': sum(n == 1 for n in edges.values()), 'nonmanifold_edges': sum(n > 2 for n in edges.values()),
            'degenerate_faces': degenerate}

def audit_model(path, index):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    raw = glb_metadata(path)
    bpy.ops.import_scene.gltf(filepath=str(path))
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.name != 'Icosphere']
    arms = [o for o in bpy.context.scene.objects if o.type == 'ARMATURE']
    for arm in arms:
        arm.data.pose_position = 'REST'
    bpy.context.view_layer.update()
    bounds = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
    lo = Vector([min(v[d] for v in bounds) for d in range(3)])
    hi = Vector([max(v[d] for v in bounds) for d in range(3)])
    raw['bounds_blender_xyz'] = {'min': list(lo), 'max': list(hi), 'dimensions': list(hi - lo)}
    raw['meshes_blender'] = []
    for obj in meshes:
        mesh = obj.data
        linked = [False] * len(mesh.vertices)
        for poly in mesh.polygons:
            for v in poly.vertices:
                linked[v] = True
        joints = set()
        unweighted = 0
        max_weights = 0
        for v in mesh.vertices:
            weights = [g for g in v.groups if g.weight > 1e-5]
            joints.update(g.group for g in weights)
            unweighted += not weights
            max_weights = max(max_weights, len(weights))
        pieces = components(mesh)
        raw['meshes_blender'].append({'name': obj.name, 'vertices': len(mesh.vertices), 'polygons': len(mesh.polygons),
            'faces_by_corners': dict(collections.Counter(len(p.vertices) for p in mesh.polygons)), 'uv_layers': [u.name for u in mesh.uv_layers],
            'vertex_groups': len(obj.vertex_groups), 'unweighted_vertices': unweighted if arms else None,
            'max_weights_per_vertex': max_weights, 'loose_vertices': linked.count(False),
            'connected_components': len(pieces), 'largest_components_vertices': pieces[:12],
            'welded_topology': welded_topology(mesh),
            'scale': list(obj.scale), 'shape_keys': list(mesh.shape_keys.key_blocks.keys()) if mesh.shape_keys else [],
            'armature_modifiers': [m.object.name if m.object else None for m in obj.modifiers if m.type == 'ARMATURE']})
    raw['armatures'] = [{'name': a.name, 'bone_count': len(a.data.bones), 'bones': [b.name for b in a.data.bones]} for a in arms]
    raw['loaded_images'] = [{'name': im.name, 'size': list(im.size), 'channels': im.channels, 'packed': bool(im.packed_file)} for im in bpy.data.images if im.type == 'IMAGE']
    raw['file'] = path.name
    raw['bytes'] = path.stat().st_size
    raw['preview_index'] = index
    # Render real imported geometry with texture using Blender Workbench.
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'TEXTURE'
    scene.display.shading.show_shadows = True
    scene.display.shading.show_cavity = True
    scene.display.shading.background_type = 'WORLD'
    if scene.world is None:
        scene.world = bpy.data.worlds.new('AuditWorld')
    scene.world.color = (0.07, 0.07, 0.07)
    scene.render.resolution_x = 800
    scene.render.resolution_y = 1000
    scene.render.resolution_percentage = 100
    center = (lo + hi) / 2
    dim = hi - lo
    cam_data = bpy.data.cameras.new('AuditCamera')
    cam = bpy.data.objects.new('AuditCamera', cam_data)
    scene.collection.objects.link(cam)
    span = max(dim.z, dim.x * 1.25, dim.y * 1.25, 0.1)
    cam.location = center + Vector((span * 0.18, -span * 2.8, span * 0.20))
    cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
    cam_data.type = 'ORTHO'
    cam_data.ortho_scale = span * 1.2
    cam_data.clip_end = max(1000, span * 10)
    scene.camera = cam
    scene.render.image_settings.file_format = 'PNG'
    scene.render.filepath = str(OUT / f'model_{index:02d}.png')
    try:
        bpy.ops.render.render(write_still=True)
        raw['preview'] = f'model_{index:02d}.png'
    except Exception as exc:
        raw['render_error'] = str(exc)
    return raw

report = {'models': [], 'pngs': [], 'duplicate_groups': []}
hashes = collections.defaultdict(list)
for path in sorted(SOURCE.rglob('*')):
    if not path.is_file():
        continue
    hashes[hashlib.sha256(path.read_bytes()).hexdigest()].append(str(path.relative_to(ROOT)))
    if path.suffix.lower() == '.png':
        with path.open('rb') as f:
            header = f.read(26)
        width, height = struct.unpack_from('>II', header, 16)
        report['pngs'].append({'file': str(path.relative_to(ROOT)), 'width': width, 'height': height, 'bytes': path.stat().st_size})
report['duplicate_groups'] = [paths for paths in hashes.values() if len(paths) > 1]
OUT.mkdir(parents=True, exist_ok=True)
for index, path in enumerate(sorted(SOURCE.glob('*.glb')), 1):
    try:
        item = audit_model(path, index)
        report['models'].append(item)
        print('AUDIT_MODEL ' + json.dumps({k: item[k] for k in ('file', 'triangles', 'skin_joint_counts', 'animations', 'loaded_images', 'bounds_blender_xyz')}, ensure_ascii=False), flush=True)
    except Exception as exc:
        report['models'].append({'file': path.name, 'error': str(exc), 'traceback': traceback.format_exc()})
        print('AUDIT_ERROR ' + str(path.name) + ': ' + str(exc), flush=True)
    (OUT / 'resources_audit.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
print('AUDIT_COMPLETE ' + str(OUT / 'resources_audit.json'), flush=True)
