"""Run from the project root with Blender 5.2 in background. No source files are saved."""
import bpy, bmesh, sys, math
from pathlib import Path
from mathutils import Vector, Matrix
from math import pi
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'rift/models'
OUT.mkdir(parents=True, exist_ok=True)
ART = ROOT/'assets/animation_work'
I = Matrix.Identity(4)
def scene():
    return bpy.context.scene

def load(name):
    if name.endswith('.blend'):
        bpy.ops.wm.open_mainfile(filepath=str(ART/name))
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(ROOT/'resources'/(name+'.glb')), import_pack_images=True)
    for o in scene().objects:
        o.hide_viewport = o.hide_select = False
        o.hide_set(False)
        o.select_set(False)
    bpy.context.view_layer.update()

def skin(objects, label, maxsize=1024):
    done=set()
    for o in objects:
        if o.type!='MESH': continue
        for mat in o.data.materials:
            if mat in done or not mat: continue
            done.add(mat)
            tree=mat.node_tree
            images=[n.image for n in tree.nodes if n.type=='TEX_IMAGE' and n.image]
            if not images: continue
            im=next((i for i in images if i.colorspace_settings.name=='sRGB'),images[0])
            if im.size[0]>maxsize:
                im.scale(maxsize,int(im.size[1]*maxsize/im.size[0]))
            im.name=label+'_Albedo'
            tree.nodes.clear()
            tex=tree.nodes.new('ShaderNodeTexImage')
            tex.image=im
            bs=tree.nodes.new('ShaderNodeBsdfPrincipled')
            bs.inputs['Roughness'].default_value=.79
            tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
            tree.links.new(bs.outputs[0],tree.nodes.new('ShaderNodeOutputMaterial').inputs[0])
            mat.name=label+'_silk'
            mat.use_backface_culling=False

def export(label,objects,res=1024):
    bpy.ops.object.select_all(action='DESELECT')
    skin(objects,label,res)
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.export_scene.gltf(filepath=str(OUT/(label+'.glb')),export_format='GLB',
        use_selection=True, export_animations=False, export_skins=True,
        export_image_format='JPEG',export_jpeg_quality=94,export_morph=True,
        export_morph_normal=True,export_tangents=False,export_cameras=False,export_lights=False)
    print('Built',label,[o.name for o in objects])

def qin_bind(obj):
    # Rebuild the bad source bind on the undistorted second scan.
    arm=bpy.data.objects.new('Qin',bpy.data.armatures.new('Qin'))
    scene().collection.objects.link(arm)
    arm.select_set(True)
    bpy.context.view_layer.objects.active=arm
    bpy.ops.object.mode_set(mode='EDIT')
    def add(name,head,tip,parent=None):
        b=arm.data.edit_bones.new(name)
        b.head,b.tail=head,tip
        b.parent=parent
        return b
    root=add('Hips',(0,0,.42),(0,0,.5))
    mid=add('Spine',(0,0,.5),(0,0,.6),root)
    up=add('Spine2',(0,0,.6),(0,0,.73),mid)
    add('Head',(0,0,.79),(0,0,.93),up)
    for side,d in [('Left',1),('Right',-1)]:
        u=add(side+'Arm',(.074*d,0,.782),(.191*d,0,.779),up)
        f=add(side+'ForeArm',u.tail,(.296*d,0,.78),u)
        add(side+'Hand',f.tail,(.36*d,0,.781),f)
        for i in range(3):
            a=(.142+.052*i)*d
            add(side+'Drape'+str(i),(a,0,.73),(a,0,.395),u if i==0 else f)
    bpy.ops.object.mode_set(mode='OBJECT')
    groups={b.name:obj.vertex_groups.new(name=b.name) for b in arm.data.bones}
    def smooth(t):
        t=max(0,min(1,t))
        return t*t*(3-2*t)
    for v in obj.data.vertices:
        x,y,z=v.co
        d='Left' if x>0 else 'Right'
        x=abs(x)
        h=smooth((z-.771)/.055)*(1-smooth((x-.066)/.019))
        reach=smooth((x-.063)/.027)*(1-h)*smooth((z-.115)/.165)
        if z<.45 and x<.119:reach=0
        if .45<=z<.58 and x<.077:reach=0
        # Skirts are separate from the long hanging arm panels.
        drape=reach*(1-smooth((z-.665)/.089))*smooth((x-.084)/.048)
        for i in range(3):
            k=min(2,max(0,(x-.142)/.052))
            w=drape*max(0,1-abs(k-i))
            if w>.0001:groups[d+'Drape'+str(i)].add([v.index],w,'REPLACE')
        fore=smooth((x-.154)/.083)
        hand=smooth((x-.28)/.042)
        spine=smooth((z-.45)/.14)
        chest=smooth((z-.56)/.13)
        body=1-h-reach
        reach-=drape
        for name,w in [('Head',h),('Hips',body*(1-spine)),('Spine',body*spine*(1-chest)),('Spine2',body*spine*chest),
                       (d+'Arm',reach*(1-fore)),(d+'ForeArm',reach*fore*(1-hand)),(d+'Hand',reach*fore*hand)]:
            if w>0.0001: groups[name].add([v.index],w,'REPLACE')
    obj.modifiers.new('Qin skin','ARMATURE').object=arm
    obj.parent=arm
    return arm

def isolate_skirt(obj):
    # In rest space the hem and the inner sleeve lip sit only 3 cm apart.
    # Arrest the stray mixed weights at the gap, retaining the authored
    # panel blend higher up. Apply only to the disposable game copy.
    hips=next(g for g in obj.vertex_groups if g.name.endswith('Hips'))
    repaired=0
    for v in obj.data.vertices:
        x,depth,z=v.co
        x=abs(x)
        if z>1.33:continue
        skirt=z<.633 or (x<(.30 if z<.885 else .269))
        delete=[]
        for e in v.groups:
            name=obj.vertex_groups[e.group].name
            sleeve=('Arm' in name or 'Sleeve' in name or 'Hand' in name or 'Shoulder' in name)
            if (skirt and sleeve) or (not skirt and not sleeve):delete.append(e.group)
        if not delete:continue
        for idx in delete:obj.vertex_groups[idx].remove([v.index])
        weights=[(e.group,e.weight) for e in v.groups]
        total=sum(w for _,w in weights)
        if total<.00001:
            if skirt:hips.add([v.index],1,'REPLACE')
            else:
                side='.R' if v.co.x<0 else '.L'
                group=next(g for g in obj.vertex_groups if g.name.endswith('SleevePanel0'+side))
                group.add([v.index],1,'REPLACE')
        else:
            for idx,w in weights:obj.vertex_groups[idx].add([v.index],w/total,'REPLACE')
        repaired+=1
    print("Isolated hem vertex groups on",repaired,"points")

def actor(label,source):
    load(source)
    scene().frame_set(25)
    meshes=[o for o in scene().objects if o.type=='MESH' and (o.name=='character' or o.name.startswith(('Bride_Wiggle_Mesh','Coffin_Rigid_Pendant')) or (not source.endswith('.blend') and len(o.data.vertices)>1000))]
    if label=='qin':
        obj=meshes[0]
        obj.data.transform(obj.matrix_world)
        obj.parent=None
        obj.matrix_world=I
        qin_bind(obj)
    rig=next(o for o in scene().objects if o.type=='ARMATURE')
    if label=='jian':
        blade=next(o for o in scene().objects if '道具原模' in o.name)
        blade.data.transform(Matrix.Translation((0,0,1.042)) @ blade.matrix_local)
        blade.parent=None
        blade.matrix_world=I
        export('blade',[blade])
    if label=='bride':
        fan=next(o for o in scene().objects if o.name.startswith('Bride_Parasol'))
        fan.parent=None
        fan.animation_data_clear()
        fan.matrix_world=I
        fan.data.shape_keys.animation_data_clear()
        fan.data.shape_keys.key_blocks[1].value=0
        export('parasol',[fan])
    rig.animation_data_clear()
    rig.data.pose_position='REST'
    for b in rig.pose.bones:
        for c in list(b.constraints): b.constraints.remove(c)
        b.matrix_basis=I
    bpy.context.view_layer.update()
    matrices=[o.matrix_world.copy() for o in meshes]
    world=rig.matrix_world.copy()
    main=max(meshes,key=lambda o:len(o.data.vertices))
    z=[(main.matrix_world@v.co).z for v in main.data.vertices]
    adjust=Matrix.Scale(2/(max(z)-min(z)),4) @ Matrix.Translation((0,0,-min(z)))
    rig.parent=None
    rig.matrix_world=I
    rig.data.transform(adjust@world)
    rig.name='Rig'
    for n,(o,mat) in enumerate(zip(meshes,matrices)):
        o.animation_data_clear()
        if o.data.shape_keys:o.shape_key_clear()
        for m in list(o.modifiers):
            if m.type!='ARMATURE':o.modifiers.remove(m)
        o.parent=rig
        o.matrix_parent_inverse=I
        o.matrix_basis=I
        o.data.transform(adjust@mat)
        o.name='Costume'+str(n)
        if label=='bride' and o==main:isolate_skirt(o)
    for b in rig.data.bones:
        b.name=b.name.replace('mixamorig:','')
    rig.data.pose_position='POSE'
    bpy.context.view_layer.update()
    export(label,[rig]+meshes,1536 if label in ('bride','jian') else 1024)

def props():
    load('道具')
    o=next(o for o in scene().objects if o.type=='MESH')
    bm=bmesh.new()
    bm.from_mesh(o.data)
    bm.transform(o.matrix_world)
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.0002)
    vs=set(bm.verts)
    bm.verts.index_update()
    parts={k:set() for k in ['gourd','dial','brush','zither']}
    while vs:
        stack=[vs.pop()]
        com=[]
        while stack:
            v=stack.pop()
            com.append(v)
            for e in v.link_edges:
                w=e.other_vert(v)
                if w in vs:
                    vs.remove(w)
                    stack.append(w)
        x,y,z=sum((v.co for v in com),Vector())/len(com)
        if x<-.05:continue
        if z<.155 and x<.206: key='dial'
        elif x>.207 and z<.135:key='zither'
        elif x>.213 and z<.329:key='gourd'
        elif z<.347 and z>.156 and x>.014 and x<.221 and z<x+.187:key='brush'
        else:continue
        parts[key].update(v.index for v in com)
    for key,indices in parts.items():
        mesh=bm.copy()
        bmesh.ops.delete(mesh,geom=[v for v in mesh.verts if v.index not in indices],context='VERTS')
        data=bpy.data.meshes.new(key)
        mesh.to_mesh(data)
        mesh.free()
        data.materials.append(o.active_material)
        obj=bpy.data.objects.new(key,data)
        scene().collection.objects.link(obj)
        bpy.context.view_layer.update()
        center=sum((Vector(p) for p in obj.bound_box),Vector())/8
        data.transform(Matrix.Scale(1/max(obj.dimensions),4)@Matrix.Translation(-center))
        export(key,[obj])
    bm.free()

jobs={'jian':'老剑修_V5_比例修正.blend','bride':'bride_sleeve_clearance_v46.blend','seal':'符师','beast':'御兽师','forge':'炼器师','qin':'老琴师-2'}
targets=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [*jobs,'props']
for target in targets:
    if target=='props':props()
    else:actor(target,jobs[target])
print('Asset build complete')
