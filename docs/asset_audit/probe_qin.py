import bpy, json, pathlib
from mathutils import Vector

root = pathlib.Path(__file__).resolve().parents[2]
out = pathlib.Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(root / 'resources' / '老琴师.glb'))
scene = bpy.context.scene
arm = next(o for o in scene.objects if o.type == 'ARMATURE')
mesh = next(o for o in scene.objects if o.type == 'MESH' and o.name != 'Icosphere')
result = {'armature_matrix': [list(r) for r in arm.matrix_world], 'mesh_matrix': [list(r) for r in mesh.matrix_world],
          'mesh_parent': mesh.parent.name if mesh.parent else None, 'modes': {}}
for mode in ['POSE', 'REST']:
    arm.data.pose_position = mode
    bpy.context.view_layer.update()
    ev = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
    points = [ev.matrix_world @ v.co for v in ev.data.vertices]
    low = Vector([min(v[d] for v in points) for d in range(3)])
    high = Vector([max(v[d] for v in points) for d in range(3)])
    result['modes'][mode] = {'min': list(low), 'max': list(high), 'size': list(high-low)}
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.color_type = 'TEXTURE'
    scene.world = bpy.data.worlds.new('ProbeWorld'+mode)
    scene.world.color = (0.07,)*3
    scene.display.shading.background_type = 'WORLD'
    camd = bpy.data.cameras.new('ProbeCamera'+mode)
    cam = bpy.data.objects.new('ProbeCamera'+mode, camd)
    scene.collection.objects.link(cam)
    center = (low+high)/2
    span = max(high-low)
    cam.location = center + Vector((0, -span*3, span*0.2))
    cam.rotation_euler = (center-cam.location).to_track_quat('-Z','Y').to_euler()
    camd.type = 'ORTHO'
    camd.ortho_scale = span*1.2
    scene.camera = cam
    scene.render.resolution_x=800
    scene.render.resolution_y=1000
    scene.render.resolution_percentage=100
    scene.render.filepath=str(out / ('qin_'+mode.lower()+'.png'))
    bpy.ops.render.render(write_still=True)
(out / 'qin_pose_probe.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
print(json.dumps(result))
