import bpy,numpy as np
from pathlib import Path
s=bpy.context.scene;out=Path(bpy.data.filepath).parent;o=bpy.data.objects['御剑（道具原模）'];me=o.data
# Bake a transverse lighting gradient into a separate copy of the blade atlas.
mat=o.material_slots[0].material;node=next(n for n in mat.node_tree.nodes if n.type=='TEX_IMAGE' and n.image);src=node.image;w,h=src.size
pixels=np.empty(w*h*4,dtype=np.float32);src.pixels.foreach_get(pixels);pixels=pixels.reshape(h,w,4)
uv=me.uv_layers.active.data;me.calc_loop_triangles()
from mathutils import Vector
a=np.array([v.co[:] for v in me.vertices]);blade=a[(a[:,1]<0)&(a[:,1]>-1.2)];mid=(blade[:,0].min()+blade[:,0].max())/2
changed=0
for tri in me.loop_triangles:
 xyz=a[list(tri.vertices)]
 if xyz[:,1].mean()>.19:continue
 pts=np.array([uv[i].uv[:] for i in tri.loops])*[w,h]-.5
 lo=np.maximum(0,np.floor(pts.min(0)).astype(int));hi=np.minimum([w-1,h-1],np.ceil(pts.max(0)).astype(int))
 if (hi<lo).any():continue
 x,y=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1));v1,v2=pts[1]-pts[0],pts[2]-pts[0];den=v1[0]*v2[1]-v1[1]*v2[0]
 if abs(den)<1e-7:continue
 dx=x-pts[0,0];dy=y-pts[0,1];u=(dx*v2[1]-dy*v2[0])/den;v=(dy*v1[0]-dx*v1[1])/den;mask=(u>=0)&(v>=0)&(u+v<=1)
 coord=xyz[0,0]+u*(xyz[1,0]-xyz[0,0])+v*(xyz[2,0]-xyz[0,0])-mid
 factor=.76+.38*np.tanh(coord/.009)+.35*np.exp(-(coord/.007)**2)
 yy,xx=y[mask],x[mask];pixels[yy,xx,:3]=np.clip(pixels[yy,xx,:3]*factor[mask,None],0,1);changed+=len(xx)
assert changed>200
im=src.copy();im.name='飞剑_剑脊分面';im.pixels.foreach_set(pixels.ravel());im.update();im.pack();node.image=im;mat.node_tree.nodes.active=node
s.frame_set(1);bpy.ops.wm.save_as_mainfile(filepath=str(out/'老剑修_战道朝上_剑脊明暗.blend'))
s.frame_step=2;s.render.filepath=str(out/'jian_ridge_frames'/'frame_');bpy.ops.render.render(animation=True)
