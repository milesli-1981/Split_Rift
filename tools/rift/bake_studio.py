"""Editable motion from Godot, using Blender 5.2 in background.
Run animation_samples.gd first. This creates new files in build/动作源文件.
Neither the character source .blend files nor the game GLBs are saved.
"""
from pathlib import Path
import sys, json, struct
import bpy
import numpy as np
from mathutils import Matrix, Vector
ROOT=Path(__file__).resolve().parents[2]
CACHE=ROOT/'.rift-work'
OUT=CACHE/'forge'/'actors' if '--staging' in sys.argv else ROOT/'build'/'动作源文件'
MODELS=ROOT/'rift/models'
OUT.mkdir(parents=True,exist_ok=True)
NAMES={'jian':'老剑修','bride':'嫁衣女鬼'}
AX=np.array(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)),dtype=np.float64)
LINEAR=bpy.types.Keyframe.bl_rna.properties["interpolation"].enum_items["LINEAR"].value
def homogeneous(p):
    out=np.zeros((*p.shape[:-2],4,4),np.float64)
    out[...,:3,:]=p.swapaxes(-2,-1)
    out[...,3,3]=1.
    return out

def samples(label):
    with (CACHE/(label+'-studio.bin')).open('rb') as f:
        data=json.loads(f.read(struct.unpack('I',f.read(4))[0]))
        if data.get("layout")!=2:raise ValueError("Run tools/rift/animation_samples.gd again")
        nb=len(data['bones'])
        rest=homogeneous(np.fromfile(f,dtype='<f4',count=nb*12).reshape(nb,4,3))
        dtype=np.dtype([('actor','f4',(4,3)),('prop','f4',(4,3)),('fold','f4'),('blink','f4'),('visible','f4'),('plum','f4',(4,3)),('pose','f4',(nb,4,3))])
        frames=np.fromfile(f,dtype)
    assert len(frames)==data['clips'][-1]['end']
    motion=AX@homogeneous(frames['pose'])@np.linalg.inv(rest)@AX.T
    return data,frames,motion

def import_mesh(label):
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(MODELS/(label+'.glb')),import_pack_images=True)
    return list(set(bpy.data.objects)-before)

def action(ob,label):
    a=bpy.data.actions.new(label)
    slot=a.slots.new(ob.id_type,ob.name)
    anim=ob.animation_data_create()
    anim.action=a
    anim.action_slot=slot
    strip=a.layers.new("六式").strips.new(type="KEYFRAME")
    return strip.channelbags.new(slot)

def curves(bag,path,values,group):
    seq=np.asarray(values,dtype=np.float32)
    if seq.ndim==1:seq=seq[:,None]
    n=len(seq)
    keys=np.empty((n,2),np.float32)
    keys[:,0]=np.arange(1,n+1)
    interp=np.full(n,LINEAR,dtype=np.int32)
    for i in range(seq.shape[1]):
        fc=bag.fcurves.new(path,index=i,group_name=group)
        pts=fc.keyframe_points
        keys[:,1]=seq[:,i]
        pts.add(n)
        pts.foreach_set('co',keys.ravel())
        pts.foreach_set('interpolation',interp)
        fc.update()

def rotations(arr):
    result=np.array([tuple(Matrix(x).to_quaternion()) for x in arr],np.float32)
    # Keep successive quaternion keys on the same hemisphere.
    flips=(result[1:]*result[:-1]).sum(1)<0
    result[1:]*=np.cumprod(np.where(flips,-1.,1.))[:,None]
    return result

def object_keys(obj,arr,caption):
    obj.rotation_mode='QUATERNION'
    bag=action(obj,caption)
    curves(bag,'location',arr[:,:3,3],caption)
    scale=np.linalg.norm(arr[:,:3,:3],axis=1)
    pure=arr.copy()
    pure[:,:3,:3]/=scale[:,None,:]
    curves(bag,'rotation_quaternion',rotations(pure),caption)
    if np.max(abs(scale-1.))>1e-5:curves(bag,'scale',scale,caption)
    return bag

def silk_controls(rig, costume):
    # The upper arm deforms the cuff. The two collections below carry the
    # independent cloth samples, one deform bone per row and column.
    for side, caption in (("L","左袖"),("R","右袖")):
        group=rig.data.collections.new("绸面 · "+caption)
        for b in rig.data.bones:
            if b.name.startswith("SleeveSilk"+side+"_"):
                for existing in list(b.collections):
                    existing.unassign(b)
                group.assign(b)
        assert len(group.bones)==77
        group.is_visible=False
    mat=costume.active_material
    uv=costume.data.uv_layers
    if not mat or not mat.node_tree or len(uv)<2:
        raise ValueError("Missing embroidered costume or cloth mask")
    tree=mat.node_tree
    bsdf=next(n for n in tree.nodes if n.type=="BSDF_PRINCIPLED")
    mask=tree.nodes.new("ShaderNodeUVMap")
    mask.uv_map=uv[1].name
    mask.label="绸面范围"
    mask.location=(bsdf.location.x-750,bsdf.location.y-660)
    channels=tree.nodes.new("ShaderNodeSeparateXYZ")
    channels.location=(bsdf.location.x-500,bsdf.location.y-660)
    strength=tree.nodes.new("ShaderNodeMath")
    strength.operation="MULTIPLY"
    strength.label="袖面柔光"
    strength.inputs[1].default_value=.155
    strength.location=(bsdf.location.x-250,bsdf.location.y-660)
    tree.links.new(mask.outputs[0],channels.inputs[0])
    tree.links.new(channels.outputs[0],strength.inputs[0])
    tree.links.new(strength.outputs[0],bsdf.inputs["Sheen Weight"])
    bsdf.inputs["Sheen Roughness"].default_value=.57
    bsdf.inputs["Sheen Tint"].default_value=(.64,.28,.219,1.)
    uv.active_index=0
    uv[0].active_render=True


def plum_keys(scene, frames):
    # Independent, cupped geometry for the flower on the swordsman's nose.
    verts=[(0.,.007,-.003)]
    for i in range(28):
        u=np.pi*2*i/28.
        size=.024*(1.-.23*max(0.,np.cos(u))**42)
        verts.append((np.sin(u)*size*(.68+.21*np.cos(u)),-.003*np.sin(u),np.cos(u)*size))
    mesh=bpy.data.meshes.new("梅瓣")
    mesh.from_pydata(verts,[],[(0,1+(i+1)%28,i+1) for i in range(28)])
    mesh.update()
    obj=bpy.data.objects.new("梅瓣 · 落鼻与吹开",mesh)
    scene.collection.objects.link(obj)
    pigment=bpy.data.materials.new("绛红梅瓣")
    pigment.diffuse_color=(.76,.034,.057,1.)
    pigment.use_nodes=True
    bsdf=next(n for n in pigment.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value=pigment.diffuse_color
    bsdf.inputs["Roughness"].default_value=.65
    mesh.materials.append(pigment)
    arr=AX@homogeneous(frames["plum"])@AX.T
    ids=np.flatnonzero(frames["visible"]>.5)
    assert len(ids)>300
    for outside,index in ((slice(0,ids[0]),ids[0]), (slice(ids[-1]+1,None),ids[-1])):
        arr[outside]=arr[index]
        arr[outside,:3,:3]*=.00001/np.linalg.norm(arr[index,:3,0])
    bag=object_keys(obj,arr,"梅瓣 · 轻落")
    curves(bag,"hide_render",1.-frames["visible"],"梅瓣 · 隐显")
    curves(bag,"hide_viewport",1.-frames["visible"],"梅瓣 · 隐显")


def garment_finish(costume):
    # Blender copy only. Give the coincident sides of seven small ornament
    # facets (veil and bodice) relief. No change to silhouette, skin weights,
    # UVs, sleeve controls or relative displacement of the eyelid shape key.
    mesh=costume.data
    # Only the original and the hand subdivision preserve these face IDs.
    if len(mesh.vertices) not in (14834,16674):
        return
    details=[
        (1338,9339,None), (1340,9338,None),
        (1339,9382,[1873]), (1341,9383,[1861]),
        (1388,9422,None), (2387,2390,None), (8740,8735,None)]
    for f,g,only in details:
        surface,back=mesh.polygons[f],mesh.polygons[g]
        if (surface.center-back.center).length>.011 or abs(surface.normal.dot(back.normal))<.995:
            continue
        offset=surface.normal.copy()*(.00092 if only else .00049)
        if surface.normal.dot(surface.center-back.center)<-.00001:
            offset.negate()
        for v in only or surface.vertices:
            mesh.vertices[v].co+=offset
            for key in mesh.shape_keys.key_blocks:
                key.data[v].co+=offset
    mesh.update()


def prop_keys(prop,motion,caption):
    # Bake the static part of the game scale into the blade / canopy mesh.
    # A brief unfurl action on the flying canopy keeps its own scale keys.
    unit=np.median(np.linalg.norm(motion[:,:3,:3],axis=1),axis=0)
    prop["model_unit"]=unit.tolist()
    prop.data.transform(Matrix.Diagonal((*unit,1.)),shape_keys=True)
    relative=motion.copy()
    relative[:,:3,:3]/=unit[None,None,:]
    prop.scale=(1.,1.,1.)
    object_keys(prop,relative,caption)


def bake(label):
    data,frames,transforms=samples(label)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    name=NAMES[label]
    scene.name='裂隙斗法 · '+name
    meshes=import_mesh("bride_drape" if label=="bride" else "jian_jue")
    rig=next(o for o in meshes if o.type=='ARMATURE')
    props=import_mesh('blade' if label=='jian' else 'parasol')
    prop=next(o for o in props if o.type=='MESH')
    prop.name='飞剑 · 站位' if label=='jian' else '朱伞 · 飞出与回手'
    rig.name=name+' · 骨架'
    if label=="bride":
        cloth=next(o for o in meshes if o.name=="Costume0")
        garment_finish(cloth)
        silk_controls(rig,cloth)
    assert len(data['bones'])==len(rig.pose.bones)
    idx={n:i for i,n in enumerate(data['bones'])}
    bone_rest=np.array([np.array(rig.data.bones[n].matrix_local) for n in data['bones']])
    target=transforms@bone_rest
    bag=object_keys(rig,AX@homogeneous(frames['actor'])@AX.T,name+' · 身法和骨骼')
    for n in data['bones']:
        b=rig.pose.bones[n]
        b.rotation_mode='QUATERNION'
        i=idx[n]
        local=target[:,i]
        if b.parent:
            parent=idx[b.parent.name]
            local=bone_rest[parent]@np.linalg.inv(target[:,parent])@local
        local=np.linalg.inv(bone_rest[i])@local
        if np.max(np.abs(local[:,:3,3]))>1.e-5:
            curves(bag,b.path_from_id('location'),local[:,:3,3],n)
        if np.max(np.abs(local[:,:3,:3]-np.eye(3)))>1.e-5:
            curves(bag,b.path_from_id('rotation_quaternion'),rotations(local),n)
    prop_keys(prop,AX@homogeneous(frames['prop'])@AX.T,name+' · 法器轨迹')
    if label=='bride':
        keys=prop.data.shape_keys
        folds=action(keys,'朱伞 · 伞骨开合')
        curves(folds,keys.key_blocks[1].path_from_id('value'),frames['fold'],'伞面')
        face=next(o for o in meshes if o.name=="Costume0")
        lids=face.data.shape_keys
        keys=action(lids,'嫁衣女鬼 · 垂目')
        curves(keys,lids.key_blocks["LowerLids"].path_from_id("value"),frames["blink"],"垂目")
    else:
        plum_keys(scene,frames)
    scene.render.fps=data['fps']
    scene.frame_start=1
    scene.frame_end=len(frames)
    scene.sync_mode='FRAME_DROP'
    rig.show_in_front=True
    rig.data.display_type='STICK' if label=='bride' else 'OCTAHEDRAL'
    doc=bpy.data.texts.new('动作索引.txt')
    doc.write('裂隙斗法    '+name+'\n\n')
    doc.write('每秒 60 帧。人物保留原地动作与载具倾斜，地图中的横移由游戏控制。\n')
    doc.write('在时间线拖动查看各段。切换到姿态模式后打开视图叠加和骨架显示，查看骨骼。\n')
    doc.write('相机可选斜前、侧面或实战俯视。战斗光效、云雾与弹幕由游戏实时绘制。\n')
    if label=='bride':
        idle,_,cast,rite,_,settle=data['clips']
        release,catch=cast['moment'],cast['catch_frame']
        clear=rite['sweep_frame']
        assert release<catch<=cast['end'] and rite['moment']<clear<=rite['end']
        doc.write('04 宽袖侧面、05 正面看褶。两只袖子均已烘焙为骨骼关键帧，无需布料缓存。\n')
        doc.write(f'06 握伞近景。镜头跟随右腕，放伞看第 {release} 帧，接伞看第 {catch} 帧。\n')
        doc.write('需要调整袖褶时，在骨骼集合中显示「绸面 · 左袖」或「绸面 · 右袖」。\n')
        doc.write(f'「朱伞引路」第 {idle["start"]} 至 {idle["end"]} 帧。看伞先动，手臂随后，袖底最后回落。\n')
        doc.write(f'08 左手近景。从第 {settle["start"]} 帧看收势，观察手腕和袖口停下的时间差。\n')
        doc.write(f'第 {clear} 帧，行礼与清场同步。完整队伍和木棺演出请在游戏内按 F3 查看。\n')
        beats=[(catch,"接伞"),(clear,"行礼 · 清场")]
    else:
        doc.write('第 1 至 960 帧，捋须、掸指、看花落鼻、仰头吹开。梅瓣有独立动作。\n')
        doc.write('04 剑诀、05 背拳、06 侧后。第 1656 帧立诀，1676 帧出指，1722 帧双手归位。\n')
        doc.write('Jue 开头的骨骼控制右手，Rest 开头的骨骼控制左手。金色虚影由游戏实时绘制。\n')
        beats=[(1637,"左手握拳"),(1656,"掐剑诀"),(1676,"出指"),(1705,"松指"),(1722,"归位"),(79,"抬肘"),(138,"捋须"),(240,"掸指"),(520,"看花"),(560,"落鼻"),(653,"吹花")]
    for f,caption in beats:
        scene.timeline_markers.new("· "+caption,frame=f)
    doc.write('07 身段近景。战斗光照与眼部妆色由游戏着色器完成。\n\n')
    for clip in data['clips']:
        num=clip['take']+1
        text=f"{num:02}   {clip['name']}     {clip['start']} – {clip['end']}"
        scene.timeline_markers.new(f"{num:02}  {clip['name']}",frame=clip['start'])
        if clip['moment']>0:
            tag=['','','出招','大招','受击',''][num-1]
            scene.timeline_markers.new('◆ '+tag,frame=clip['moment'])
            text+='     '+tag+' '+str(clip['moment'])
        doc.write(text+'\n')
    return scene,rig,prop

def stage(scene,rig,prop,label):
    scene.render.engine='CYCLES'
    scene.cycles.samples=18
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=5
    scene.render.resolution_percentage=100
    scene.render.resolution_x=1600
    scene.render.resolution_y=1000
    scene.render.film_transparent=False
    scene.world=bpy.data.worlds.new('云影')
    scene.world.use_nodes=True
    env=next(n for n in scene.world.node_tree.nodes if n.type=='BACKGROUND')
    env.inputs['Strength'].default_value=.53
    env.inputs['Color'].default_value=(.147,.277,.31,1) if label=='jian' else (.048,.077,.126,1)
    scenery=bpy.data.collections.new("摄影与灯光")
    scene.collection.children.link(scenery)
    target=Vector((0,0,.98 if label=='jian' else 1.18))
    def look(ob,pt):
        ob.location=pt
        ob.rotation_euler=(target-ob.location).to_track_quat('-Z','Y').to_euler()
        scenery.objects.link(ob)
    def camera(name,direction,size):
        lens=bpy.data.cameras.new(name)
        lens.type='ORTHO'
        lens.ortho_scale=size
        lens.passepartout_alpha=.99
        cam=bpy.data.objects.new(name,lens)
        look(cam,target+Vector(direction).normalized()*11.)
        return cam
    main=camera("01 · 斜前",(-.67,-.81,.19) if label=='jian' else (-.35,-1.,.22),4.81 if label=='jian' else 5.12)
    side=camera("02 · 侧面",(-1.,0.,.06),5.0)
    overhead=camera("03 · 俯视 45°",(0,1,1),5.61)
    if label=="bride":
        # Centre the envelope of all six actions in camera space. In
        # particular the returning rim rises well above the idle pose.
        for shot,up in [(main,.115),(side,.153),(overhead,.43)]:
            shot.location+=shot.rotation_euler.to_matrix()@Vector((0,up,0))
    # The close cameras travel with the named wrist. The visual axis
    # stays fixed, so the hand's own roll can be judged in projection.
    def watch(name, view, size, bone, screen_offset):
        cam=camera(name,view,size)
        cam.location-=target
        cam.location+=cam.rotation_euler.to_matrix()@Vector((*screen_offset,0))
        pin=cam.constraints.new("COPY_LOCATION")
        pin.name="跟随手腕"
        pin.target=rig
        pin.subtarget=bone
        pin.use_offset=True
        return cam
    if label=="bride":
        camera("04 · 宽袖侧面",(.966,-.283,.061),3.54)
        camera("05 · 正面看褶",(.14,-.99,.075),3.85)
        watch("06 · 握伞近景",(.55,-.84,.18),.78,"RightHand",(-.048,-.009))
        watch("08 · 左手近景",(.16,-.96,.34),.98,"LeftHand",(.038,-.073))
    else:
        watch("04 · 剑诀",(.912,-.451,.087),.828,"bone_22",(.041,.072))
        watch("05 · 背拳",(-.14,1.,.086),.795,"bone_9",(.074,-.009))
        watch("06 · 侧后",(.881,.655,.134),.723,"bone_9",(.034,-.014))
    acting=camera("07 · 身段近景",(-.36,-1.,.19) if label=='bride' else (-.52,-1.,.18),2.43 if label=='bride' else 2.11)
    acting.location.z+=.374 if label=="bride" else .444
    scene.camera=main
    for name,pos,power,rgb,width in [
        ("暖光",(-3.2,-5.2,6.),780,(1.,.82,.68),4.0),
        ("天光",(4.,-3.,3.6),467,(.61,.81,1.),4.5),
        ("轮廓",(.3,3.2,5.),960,(.93,1.,1.),3.4)]:
        lamp=bpy.data.lights.new(name,type='AREA')
        lamp.energy=power
        lamp.color=rgb
        lamp.shape='DISK'
        lamp.size=width
        look(bpy.data.objects.new(name,lamp),pos)
    for image in bpy.data.images:
        if image.type=='IMAGE' and image.has_data and not image.packed_file:image.pack()
    for ob in bpy.context.selected_objects:ob.select_set(False)
    bpy.context.view_layer.objects.active=rig
    rig.select_set(True)
    bpy.context.preferences.filepaths.save_version=0
    scene.frame_set(1656 if label=='jian' else 644)
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active
            sp.region_3d.view_perspective='CAMERA'
            sp.region_3d.view_camera_zoom=2.
            sp.region_3d.view_distance=4.
            sp.region_3d.view_location=target
            sp.shading.type='SOLID'
            sp.shading.color_type='TEXTURE'
            sp.shading.light='STUDIO'
            sp.shading.show_specular_highlight=False
            sp.shading.background_type='WORLD'
            sp.overlay.show_overlays=False
            sp.show_region_ui=False
    bpy.ops.wm.save_as_mainfile(filepath=str(path_for(label)),compress=True)

def path_for(label):
    return OUT/(NAMES[label]+' · 六式.blend')

def render(scene,label):
    scene.cycles.samples=4
    scene.render.resolution_percentage=45
    scene.render.image_settings.file_format='PNG'
    frames=[154,582,1041,1411,1437,1974]
    if label=='bride':
        idle,_,cast,rite,_,settle=samples(label)[0]['clips']
        frames=[127,263,cast['moment'],cast['catch_frame'],rite['sweep_frame'],settle['start']+87]
    for f in frames:
        scene.frame_set(f)
        scene.render.filepath=str(CACHE/(label+'_bl'+str(f)+'.png'))
        bpy.ops.render.render(write_still=True)

def verify(label):
    bpy.ops.wm.open_mainfile(filepath=str(path_for(label)),load_ui=False)
    scene=bpy.context.scene
    rig=next(o for o in scene.objects if o.type=='ARMATURE')
    prop=next(o for o in scene.objects if o.name.startswith(('飞剑 ·','朱伞 ·')))
    data,frames,expected=samples(label)
    pose=[rig.pose.bones[n] for n in data['bones']]
    rest=np.array([np.array(b.bone.matrix_local) for b in pose])
    expected=expected@rest
    bodies=AX@homogeneous(frames['actor'])@AX.T
    equipment=AX@homogeneous(frames['prop'])@AX.T
    detail=next(o for o in scene.objects if o.name.startswith("梅瓣 · 落鼻")) if label=='jian' else scene.objects["Costume0"].data.shape_keys.key_blocks["LowerLids"]
    unit=np.diag([*prop.get('model_unit',[1.,1.,1.]),1.])
    peak=np.zeros(5)
    for idx in range(scene.frame_end):
        scene.frame_set(idx+1)
        check=np.array([np.array(b.matrix) for b in pose])
        err_pose=np.max(np.abs(check-expected[idx]))
        err_rig=np.max(np.abs(np.asarray(rig.matrix_world)-bodies[idx]))
        err_gear=np.max(np.abs(np.asarray(prop.matrix_world)@unit-equipment[idx]))
        err_fold=abs(prop.data.shape_keys.key_blocks[1].value-frames['fold'][idx]) if label=='bride' else 0.
        if label=='bride':
            err_detail=abs(detail.value-frames['blink'][idx])
        elif frames['visible'][idx]>.5:
            target=AX@homogeneous(frames['plum'][idx])@AX.T
            err_detail=max(float(detail.hide_render),np.max(abs(np.asarray(detail.matrix_world)-target)))
        else:
            err_detail=float(not detail.hide_render)
        peak=np.maximum(peak,[err_pose,err_rig,err_gear,err_fold,err_detail])
    print('VERIFY',label,'frames',len(frames),'max pose, object, prop, fold, lids or petal',peak,flush=True)
    print('PACKED',[(i.name,bool(i.packed_file)) for i in bpy.data.images if i.type=='IMAGE'],flush=True)
    if peak.max()>2.e-4:raise ValueError('Baked animation deviates from game')
    return scene

if __name__=='__main__':
    for actor in NAMES:
        if "--bride" in sys.argv and actor!="bride":continue
        if "--jian" in sys.argv and actor!="jian":continue
        if '--verify-only' not in sys.argv:
            sc,arm,gear=bake(actor)
            stage(sc,arm,gear,actor)
        sc=verify(actor)
        if '--stills' in sys.argv:render(sc,actor)
