import bpy,math
from pathlib import Path
from mathutils import Vector, Matrix
s=bpy.context.scene;s.frame_set(1);out=Path(bpy.data.filepath).parent;root=bpy.data.objects['Sword flight']
with bpy.data.libraries.load(str(out/'老剑修_闲游剑诀_短柄.blend')) as (src,dst):dst.objects=['御剑（道具原模）']
o=dst.objects[0];s.collection.objects.link(o);o.parent=root;o.matrix_parent_inverse=Matrix.Identity(4)
r=next(x for x in s.objects if x.type=='ARMATURE')
from mathutils import Quaternion
for i,side in [(32,1),(36,-1)]:
 b=r.pose.bones['bone_'+str(i)];axis=b.matrix.to_quaternion().inverted()@Vector((0,1,0));b.rotation_quaternion=b.rotation_quaternion@Quaternion(axis,side*.128)
bpy.context.view_layer.update()
body=next(ob for ob in s.objects if ob.type=='MESH' and ob.find_armature());ev=body.evaluated_get(bpy.context.evaluated_depsgraph_get());feet=[ev.matrix_world@v.co for v in ev.data.vertices];sole=min(p.z for p in feet)
low=[p for p in feet if p.z<sole+.06];a,b=[sum(g,Vector())/len(g) for g in ([p for p in low if p.x>0],[p for p in low if p.x<0])]
o.rotation_mode='XYZ';c=(a+b)*.5;o.rotation_euler.z=0.0;bpy.context.view_layer.update()
# Seat both feet over the mid-blade, using the actual triangulated upper surface.
ok=False
for y in [-.45,-.55,-.65,-.75,-.35]:
 for x in [0,-.04,.04,-.08,.08,-.12,.12]:
  local=Vector((x,y,0));offset=o.matrix_basis.to_3x3()@local;o.location=(c.x-offset.x,c.y-offset.y,0);bpy.context.view_layer.update()
  hits=[]
  for foot in (a,b):
   inv=o.matrix_world.inverted();hit,pos,_,_=o.ray_cast(inv@Vector((foot.x,foot.y,2)),inv.to_3x3()@Vector((0,0,-1)))
   if hit:hits.append((o.matrix_world@pos).z)
  if len(hits)==2:ok=True;break
 if ok:break
assert ok,(a,b,o.matrix_world)
o.location.z+=sole-sum(hits)/2
for f in range(1,98,4):
 t=2*math.pi*(f-1)/96;root.location.z=.025*math.sin(t);root.rotation_euler.y=.013*math.sin(t);root.keyframe_insert(data_path='location',frame=f);root.keyframe_insert(data_path='rotation_euler',frame=f)
s.frame_set(1);s.camera.data.ortho_scale=3.65;s.camera.location=(3.6,-2.9,1.2);s.camera.rotation_euler=(Vector((0,0,-.14))-s.camera.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.file.pack_all();bpy.ops.wm.save_as_mainfile(filepath=str(out/'老剑修_正向踏剑待机.blend'));s.frame_step=2;s.render.filepath=str(out/'jian_idle_forward_frames'/'frame_');bpy.ops.render.render(animation=True)
