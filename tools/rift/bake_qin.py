"""Bake the six in-game qin clips. Run res://tools/rift/qin_studio.gd first.
Blender 5.2 --background --factory-startup --python-exit-code 1 -P tools/rift/bake_qin.py
Add -- --verify-only to inspect the packed file, or -- --stills to render key poses.
"""
from pathlib import Path
import json
import struct
import sys
import bpy
from mathutils import Vector
import numpy as np

sys.path.insert(0,str(Path(__file__).resolve().parent))
import bake_studio as studio

CACHE=studio.CACHE/'qin-study'
DEST=studio.OUT/'老琴师 · 六式.blend'
AX=studio.AX

def read():
    with (CACHE/'qin-studio.bin').open('rb') as f:
        meta=json.loads(f.read(struct.unpack('<I',f.read(4))[0]))
        n=len(meta['bones'])
        rest=studio.homogeneous(np.fromfile(f,'<f4',n*12).reshape(n,4,3))
        dtype=np.dtype([('rig','f4',(4,3)),('qin','f4',(4,3)),('silk','f4',2),
                        ('stop','f4',3),('note','f4',4),('bones','f4',(n,4,3))])
        raw=np.fromfile(f,dtype)
    assert len(raw)==meta['clips'][-1]['end']
    skin=AX@studio.homogeneous(raw['bones'])@np.linalg.inv(rest)@AX.T
    return meta,raw,skin

def cloth_preview(o):
    # Give Workbench a vertex-colour approximation. The actual render and
    # the packed material still sample the full original costume texture.
    mesh=o.data
    tex=next(n.image for n in mesh.materials[0].node_tree.nodes if n.type=='TEX_IMAGE')
    w,h=tex.size
    buf=np.empty(w*h*4,dtype='f')
    tex.pixels.foreach_get(buf)
    texels=buf.reshape(h,w,4)
    uv=np.array([l.uv[:] for l in mesh.uv_layers[0].data])
    values=texels[(uv[:,1]*h).astype(int)%h,(uv[:,0]*w).astype(int)%w]
    col=mesh.color_attributes.new('织纹','BYTE_COLOR','CORNER')
    col.data.foreach_set('color_srgb',values.ravel())
    mesh.color_attributes.active_color=col

def key_silk(prop,raw):
    # Same pin and decaying vibration equations as qin_lacquer.gdshader.
    m=prop.data
    uv=np.zeros((len(m.vertices),2))
    for l,t in zip(m.loops,m.uv_layers[0].data):
        uv[l.vertex_index]=[t.uv[0],1.-t.uv[1]]
    x=np.array([p.co[0] for p in m.vertices])
    unit=float(prop['model_unit'][0])
    basis=prop.shape_key_add(name='原位')
    p=np.array([a.co[:] for a in basis.data])
    bag=studio.action(m.shape_keys,'古琴 · 穗与七弦')
    def morph(name,idx,delta,amount):
        block=prop.shape_key_add(name=name,from_mix=False)
        pt=p.copy()
        pt[idx]+=delta*unit
        block.data.foreach_set('co',pt.astype('f').ravel())
        block.slider_min=-1.
        studio.curves(bag,block.path_from_id('value'),amount,'弦与穗')
    tag=np.rint(uv[:,0]).astype(int)
    q=tag==3
    assert q.sum()>180
    t=uv[q,1:2]**2
    sx,sz=raw['silk'].T
    morph('穗 · 横移',q,t*[.25,0.,0.],sx/.25)
    morph('穗 · 后曳',q,t*[0.,-.25,0.],sz/.25)
    morph('穗 · 提起',q,t*t*[0.,0.,.15],1.34*(sx*sx+sz*sz)/.15)
    def smooth(v):
        a=np.clip(v,0.,1.)
        return a*a*(3.-2.*a)
    clock,active,gain,rake=raw['note'].T[:,:,None]
    sx,k,weight=raw['stop'].T[:,:,None]
    worst=0.
    for i in range(7):
        mask=(tag==i+4)
        u,inv=np.unique(uv[mask,1].round(5),return_inverse=True)
        assert len(u)==41
        pos=-.396+1.093*u
        pull=1.-smooth((np.abs(i-active)-.2)/.92)
        energy=pull*gain+rake*(.43+.32*pull)
        pinned=(1.-smooth((np.abs(i-k)-.2)/.8))*weight
        a=np.clip((pos+.396)/np.maximum(.15,sx+.396),0.,1.)
        b=np.clip((.697-pos)/np.maximum(.21,.697-sx),0.,1.)
        phase=u+(a-u)*pinned
        knot=np.sin(phase*np.pi)
        dz=.0031*energy*knot*np.sin(clock*74.+i*1.8+phase*6.283)
        dy=.0019*energy*knot*np.sin(clock*51.+i)-.007*np.minimum(a,b)*pinned
        movement=np.concatenate([-dz,dy],axis=1)
        # Compress the displacement of a string to a few editable
        # shape keys, keeping the maximum residual under 0.13 mm.
        _,axes=np.linalg.eigh(movement.T@movement)
        residual=movement.copy()
        for j,axis in enumerate(axes[:,::-1].T):
            if np.abs(residual).max()<.00013:break
            values=movement@axis
            peak=np.abs(values).max()
            residual-=values[:,None]*axis
            delta=np.column_stack((np.zeros_like(u),*np.split(axis,2)))
            morph(f'第{i+1}弦 · {j+1:02}',mask,delta[inv.ravel()]*peak,values/peak)
        worst=max(worst,np.abs(residual).max())
    print('String displacement residual in mm',worst*1000,'keys',len(m.shape_keys.key_blocks))
    assert worst<.00013

def bake(data,frames,skin):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.name='裂隙斗法 · 老琴师'
    actor=studio.import_mesh('qin_seated')
    rig=next(o for o in actor if o.type=='ARMATURE')
    rig.name='老琴师 · 骨架'
    rig.data.display_type='STICK'
    rig.show_in_front=True
    cloth_preview(next(o for o in actor if o.name=='Costume0'))
    qin=next(o for o in studio.import_mesh('qin_seven') if o.type=='MESH')
    qin.name='古琴 · 寒江三叠'
    bag=studio.object_keys(rig,AX@studio.homogeneous(frames['rig'])@AX.T,'老琴师 · 身段与指法')
    names=data['bones']
    assert len(names)==len(rig.pose.bones)
    rest=np.array([np.array(rig.data.bones[n].matrix_local) for n in names])
    posed=skin@rest
    for i,n in enumerate(names):
        joint=rig.pose.bones[n]
        joint.rotation_mode='QUATERNION'
        pose=posed[:,i]
        if joint.parent:
            up=names.index(joint.parent.name)
            pose=rest[up]@np.linalg.inv(posed[:,up])@pose
        local=np.linalg.inv(rest[i])@pose
        if np.max(abs(local[:,:3,3]))>1.e-5:
            studio.curves(bag,joint.path_from_id('location'),local[:,:3,3],n)
        if np.max(abs(local[:,:3,:3]-np.eye(3)))>1.e-5:
            studio.curves(bag,joint.path_from_id('rotation_quaternion'),studio.rotations(local),n)
    studio.prop_keys(qin,AX@studio.homogeneous(frames['qin'])@AX.T,'古琴 · 随膝')
    key_silk(qin,frames)
    for side,title in [('Right','右手 · 拨弦'),('Left','左手 · 按滑')]:
        group=rig.data.collections.new(title)
        for digit in range(5):
            for part in range(3):
                b=rig.data.bones[f'{side}F{digit}_{part}']
                for col in list(b.collections): col.unassign(b)
                group.assign(b)
    for side,label in [('L','左袖'),('R','右袖')]:
        group=rig.data.collections.new(label+' · 垂褶')
        for name in names:
            if not name.startswith('SleeveSilk'+side+'_'):continue
            b=rig.data.bones[name]
            for col in list(b.collections):col.unassign(b)
            group.assign(b)
    hem=rig.data.collections.new('下摆 · 前襟与后摆')
    for name in ('KneeHem','Train','LeftHem','RightHem'):
        b=rig.data.bones[name]
        for col in list(b.collections): col.unassign(b)
        hem.assign(b)
    scene.render.fps=data['fps']
    scene.frame_start=1
    scene.frame_end=len(frames)
    scene.sync_mode='FRAME_DROP'
    book=bpy.data.texts.new('老琴师 · 动作索引.txt')
    book.write('老琴师    云上抚琴   60 帧／秒\n\n')
    for clip in data['clips']:
        start=clip['start']
        name=f"{clip['take']+1:02}  {clip['name']}"
        scene.timeline_markers.new(name,frame=start)
        book.write(f"{name}     {start} – {clip['end']}\n")
        for key,offset in clip['events'].items():
            scene.timeline_markers.new('◆ '+key,frame=start+offset)
            book.write(f"       {start+offset}    {key}\n")
    book.write('\nRightF1 是右食指，LeftF3 是左无名指。每根手指有三节。\n')
    book.write('切换 04 和 05 机位近看拨弦与按滑，03 机位看背向的俯视角。\n')
    book.write('08 看斜襟与绣边，09 看后摆。KneeHem 控制前襟尖，Train 带动后摆，LeftHem 和 RightHem 控制左右布角。\n')
    book.write('琴穗和七弦的形态键保留游戏中的接触位置。云气、音浪与清场画面由游戏绘制。\n')
    return scene,rig,qin

def stage(scene,rig,qin):
    scene.render.engine='CYCLES'
    scene.cycles.samples=20
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=4
    scene.render.resolution_percentage=100
    scene.render.resolution_x=1600
    scene.render.resolution_y=1000
    scene.world=bpy.data.worlds.new('寒江')
    scene.world.use_nodes=True
    back=next(n for n in scene.world.node_tree.nodes if n.type=='BACKGROUND')
    back.inputs['Color'].default_value=(.048,.092,.113,1)
    back.inputs['Strength'].default_value=.49
    studio_lights=bpy.data.collections.new("机位与灯光")
    scene.collection.children.link(studio_lights)
    target=Vector((0.,0.,1.06))
    def point(name,data,loc,to):
        obj=bpy.data.objects.new(name,data)
        obj.location=loc
        obj.rotation_euler=(to-obj.location).to_track_quat('-Z','Y').to_euler()
        studio_lights.objects.link(obj)
        return obj
    def cam(name,dir_,size,at=target):
        lens=bpy.data.cameras.new(name)
        lens.type='ORTHO'
        lens.ortho_scale=size
        lens.passepartout_alpha=.99
        at=Vector(at)
        return point(name,lens,at+Vector(dir_).normalized()*9.,at)
    scene.camera=cam('01 · 斜前',(-.49,-1.,.33),3.36)
    cam('02 · 侧面',(-1.,-.036,.113),3.36)
    cam('03 · 俯视 45°',(0.,1.,1.),3.57)
    for n,side,dx in [('04 · 右手拨弦','RightF1_1',.074),('05 · 左手按滑','LeftF3_1',-.089)]:
        lens=cam(n,(-.185 if dx>0 else .247,-1.,.677),.932)
        follow=lens.constraints.new('COPY_LOCATION')
        follow.target=rig
        follow.subtarget=side
        follow.use_offset=True
        lens.location-=target
        lens.location+=Vector((dx,.027,.019))
    cam('06 · 琴面与双手',(0.,-.45,1.),1.995,(.09,-.207,1.1))
    cam('07 · 侧耳听弦',(-.36,-1.,.157),1.847,(0.,-.066,1.42))
    cam('08 · 膝前斜襟',(-.435,-1.,.212),1.56,(.0,-.213,.663))
    cam('09 · 后摆与坐席',(.91,1.,.458),1.687,(.0,.107,.714))
    for name,pos,power,col,width in [
            ('纸窗',(-3.2,-4.7,6.),675,(1.,.78,.59),3.9),
            ('天光',(4.,-3.,3.6),399,(.67,.83,1.),4.3),
            ('月光',(1.,3.2,4.7),906,(.86,.94,1.),2.9)]:
        lamp=bpy.data.lights.new(name,type='AREA')
        lamp.energy=power
        lamp.color=col
        lamp.shape='DISK'
        lamp.size=width
        point(name,lamp,pos,target)
    for image in bpy.data.images:
        if image.type=='IMAGE' and image.has_data and not image.packed_file:image.pack()
    for ob in bpy.context.selected_objects:ob.select_set(False)
    bpy.context.view_layer.objects.active=rig
    rig.select_set(True)
    scene.frame_set(102)
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active
            sp.region_3d.view_perspective='CAMERA'
            sp.region_3d.view_camera_zoom=6.
            sp.region_3d.view_distance=3.5
            sp.region_3d.view_location=target
            sp.shading.type='SOLID'
            sp.shading.color_type='VERTEX'
            sp.shading.light='STUDIO'
            sp.shading.show_specular_highlight=False
            sp.shading.background_type='WORLD'
            sp.overlay.show_overlays=False
            sp.show_region_ui=False
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.preferences.filepaths.file_preview_type='NONE'
    bpy.ops.wm.save_as_mainfile(filepath=str(DEST),compress=True)

def verify(meta,samples,skin):
    bpy.ops.wm.open_mainfile(filepath=str(DEST),load_ui=False)
    scene=bpy.context.scene
    rig=next(o for o in scene.objects if o.type=='ARMATURE')
    prop=next(o for o in scene.objects if o.name.startswith('古琴 ·'))
    unit=np.diag([*prop['model_unit'],1.])
    joints=[rig.pose.bones[n] for n in meta['bones']]
    target=skin@np.array([np.array(b.bone.matrix_local) for b in joints])
    bodies=AX@studio.homogeneous(samples['rig'])@AX.T
    instruments=AX@studio.homogeneous(samples['qin'])@AX.T
    peak=np.zeros(3)
    assert scene.frame_end==len(samples) and all(
        im.packed_file for im in bpy.data.images if im.type=='IMAGE' and im.has_data)
    for i in range(scene.frame_end):
        scene.frame_set(i+1)
        pose=np.array([np.array(j.matrix) for j in joints])
        peak=np.maximum(peak,[np.max(abs(pose-target[i])),
                      np.max(abs(np.asarray(rig.matrix_world)-bodies[i])),
                      np.max(abs(np.asarray(prop.matrix_world)@unit-instruments[i]))])
    print('VERIFIED',scene.frame_end,'frames. Peak error in bones, body, qin',peak,flush=True)
    assert max(peak)<.0002
    return scene

def stills(scene):
    scene.render.resolution_percentage=45
    scene.cycles.samples=4
    for id_,frame in [(1,102),(2,626),(3,1009),(4,1304),(5,1050),(6,1060),(8,102),(9,814)]:
        scene.frame_set(frame)
        scene.camera=next(o for o in scene.objects if o.type=='CAMERA' and o.name.startswith(f'{id_:02}'))
        scene.render.filepath=str(CACHE/f'qin_bl{id_}.png')
        bpy.ops.render.render(write_still=True)

if __name__=='__main__':
    data,frames,poses=read()
    if '--verify-only' not in sys.argv:
        stage(*bake(data,frames,poses))
    verified=verify(data,frames,poses)
    if '--stills' in sys.argv:stills(verified)
