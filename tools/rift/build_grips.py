"""Author fitted hands and the ferruled thunder brush, in the game's Y-up space.

Run blender -b --factory-startup --python-exit-code 1 -P tools/rift/build_grips.py
[-- model_directory]. Source models are read-only. Grip centre and nib length
match fighter.gd. Both props attach to a bone and never chase an animated palm.
"""
from pathlib import Path
from math import cos, sin, tau, pi
import sys
import bmesh
import bpy
import numpy as np
from mathutils import Vector as V

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_qin import OUT, Piece, export, make_material, to_blender, rgb, smooth, mix

# In a right wrist frame -X runs to the knuckles, +Z to the thumb.
GRIP = V((-.118, -.042, .008))
BARREL = .0224
NIB = .665


def game(co):
    return V((co.x, co.z, -co.y))


def focus(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def read_model(stem):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(OUT/(stem+'.glb')), bone_heuristic='BLENDER')
    return bpy.context.scene.objects


def brush():
    """Use the painted original. Give the shaft a real grip between finial and ferrule."""
    o = read_model('brush')['brush']
    axis = V((-.751, -.66, 0)).normalized()
    across = V((-axis.y, axis.x, 0.))
    # Distance along source, distance from grip, scale of the cross section.
    knots = np.array([
        (-.652,-.392,.59),(-.58,-.341,.59),(-.46,-.249,.59),
        (-.344,-.155,.54),(-.304,-.124,.42),(-.286,-.101,.37),
        (-.232,-.018,.39),(-.18,.092,.37),(-.152,.134,.42),
        (-.108,.169,.55),(-.052,.21,.60),(.129,.329,.61),
        (.285,.428,.69),(.60,.631,.73),(.659,NIB,.73)])
    mesh = o.data
    focus(o)
    if mesh.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    for v in mesh.vertices:
        p = game(v.co)
        t = axis.dot(p)
        r = V((across.dot(p)-.0078, p.z+.005, 0))
        z = np.interp(t, knots[:,0], knots[:,1])
        r *= np.interp(t, knots[:,0], knots[:,2])
        # True cylindrical section, even at the thumb. Blend back to the
        # cast fittings at either end and straighten the very tip.
        fit = smooth(-.143,-.103,z)*(1.-smooth(.093,.144,z))
        r = r.lerp(r.normalized()*BARREL, fit)
        r *= 1.-smooth(.615,.658,t)
        v.co = to_blender((r.x, r.y, z))
    # Keep split texture seams but share shading at coincident vertices.
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.000011)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.polygons.foreach_set('use_smooth',np.ones(len(mesh.polygons),dtype=bool))
    mesh.update()
    o.name = 'InkBrush'
    export([o], 'ink_brush.glb')


def island(mesh, left, anchor=None):
    """The low-poly mitten and coat are separate islands, even across UV seams."""
    keys = [tuple(round(k,5) for k in v.co) for v in mesh.vertices]
    seed = (max if left else min)(keys) if anchor is None else min(keys,key=lambda p:(V(p)-anchor).length)
    adjacency = {}
    for e in mesh.edges:
        i, j = map(keys.__getitem__,e.vertices)
        adjacency.setdefault(i,set()).add(j)
        adjacency.setdefault(j,set()).add(i)
    stack, found = [seed], {seed}
    while stack:
        for item in adjacency[stack.pop()]:
            if item not in found:
                found.add(item)
                stack.append(item)
    return [i for i,k in enumerate(keys) if k in found]


def cut(o, region):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm,geom=[bm.verts[i] for i in region],context='VERTS')
    bm.to_mesh(o.data)
    bm.free()
    o.data.update()


def belt_charm(o):
    # Keep the original painted piercing pattern, weights and the silk
    # tassel below it. Just split out the brass to receive moving reflections.
    mask=set(island(o.data,True,V(to_blender((.11,.912,.71)))))
    assert len(mask)==164, 'Unexpected belt charm'
    bell=o.copy()
    bell.data=o.data.copy()
    bell.name='BeltBell'
    bpy.context.scene.collection.objects.link(bell)
    cut(bell,set(range(len(o.data.vertices)))-mask)
    cut(o,mask)
    return bell


def remove_mitten(o, side, expected=None):
    remove = island(o.data,side=='Left')
    assert len(remove)==(expected or (665 if side=='Left' else 460)), 'Source topology changed'
    # Keep the cuff rigid with respect to the wrist, not the carved thumb.
    hand = o.vertex_groups[side+'Hand']
    digits = {g.index for g in o.vertex_groups if g.name.startswith(hand.name) and g!=hand}
    for v in o.data.vertices:
        parts = [(g.group,g.weight) for g in v.groups if g.group in digits]
        if parts:
            for key,_ in parts:
                o.vertex_groups[key].remove([v.index])
            hand.add([v.index],sum(w for _,w in parts),'ADD')
    cut(o,remove)


def fingers():
    # Each row starts just inside the palm, then MCP, PIP, DIP and fingertip.
    # A small fan and stagger keep separate pads readable in a side view.
    return {
        'Index': [(-.077,.013,.051,.021),(-.107,.018,.056,.0184),
                  (-.149,.002,.057,.0165),(-.161,-.032,.057,.0155),(-.144,-.065,.053,.014)],
        'Middle':[(-.078,.018,.021,.023),(-.111,.020,.021,.019),
                  (-.155,-.001,.020,.0171),(-.16,-.043,.019,.016),(-.134,-.078,.013,.0146)],
        'Ring':  [(-.077,.017,-.011,.021),(-.109,.018,-.013,.018),
                  (-.154,-.004,-.014,.0162),(-.160,-.043,-.014,.0146),(-.135,-.075,-.015,.0136)],
        'Pinky': [(-.069,.008,-.038,.019),(-.099,.012,-.045,.0162),
                  (-.146,-.007,-.046,.0148),(-.157,-.033,-.044,.0134),(-.149,-.062,-.041,.012)],
        'Thumb': [(-.020,-.009,.031,.030),(-.039,-.016,.051,.029),
                  (-.061,-.042,.066,.024),(-.087,-.073,.056,.020),(-.12,-.081,.038,.0165)]
    }


def sample(rows, t):
    i = min(int(t),len(rows)-2)
    a,b,c,d = (np.array(rows[max(0,min(i+k,len(rows)-1))]) for k in [-1,0,1,2])
    u = t-i
    return b+.5*u*(c-a+u*(2*a-5*b+4*c-d+u*(3*(b-c)+d-a)))


def tube(m, path, color, sides=14, squash=1.):
    rows, uz = [], V((0.,0.,1.))
    for p,tan,w,h in path:
        uz = (uz-tan*tan.dot(uz)).normalized()
        ux = tan.cross(uz)
        rows.append([m.v(p+ux*(w*sin(k*tau/sides))+uz*(h*cos(k*tau/sides)*squash),color)
                     for k in range(sides)])
    m.skin(rows)


def rough_hand(m, lines):
    # Rounded heel, thumb mound, broad metacarpal arch under the knuckles.
    sections = [
        (.043,-.003,.007,.034,.043),(.006,-.002,.006,.042,.052),
        (-.027,-.003,.008,.043,.058),(-.054,-.002,.008,.042,.063),
        (-.079,.004,.009,.034,.066),(-.102,.011,.009,.027,.066),
        (-.119,.014,.010,.021,.062),(-.132,.011,.010,.011,.050)]
    tube(m,[(V(r[:3]),V((-1.,0.,0.)),r[3],r[4]) for r in sections],'e1a689',24)
    for name, control in lines.items():
        path = []
        for t in np.linspace(0.,4.,23):
            row = sample(control,t)
            p = V(row[:3])
            d = (V(sample(control,min(4.,t+.026))[:3])-V(sample(control,max(0.,t-.026))[:3])).normalized()
            joint=min(abs(t-i) for i in (1.,2.,3.))
            knuckle=1.+.055*(1.-smooth(.0,.26,joint))
            path.append((p,d,row[3]*knuckle,row[3]))
        for phi in [.42,.78,1.1,1.44]:
            r = row[3]*cos(phi)
            path.append((p+d*(row[3]*sin(phi)),d,r,r))
        tube(m,path,'e1a689',14,.96)


def carved_mesh(lines):
    # Fuse the finger roots to the palm. Keep the creases, open webbing and
    # negative space between the pads; only the gripped cylinder is projected.
    block = Piece()
    rough_hand(block,lines)
    mesh = bpy.data.meshes.new('Block')
    mesh.from_pydata(block.p,[],block.f)
    block = bpy.data.objects.new('Block',mesh)
    bpy.context.collection.objects.link(block)
    focus(block)
    mesh.remesh_voxel_size = .0014
    mesh.use_remesh_preserve_volume = True
    bpy.ops.object.voxel_remesh()
    relax = block.modifiers.new('Round joints','SMOOTH')
    relax.factor = .72
    relax.iterations = 6
    bpy.ops.object.modifier_apply(modifier=relax.name)
    reduce = block.modifiers.new('Contour','DECIMATE')
    reduce.ratio = min(1., 3800./len(mesh.polygons))
    bpy.ops.object.modifier_apply(modifier=reduce.name)
    points = [game(v.co) for v in mesh.vertices]
    faces = [tuple(f.vertices) for f in mesh.polygons]
    bpy.data.objects.remove(block,do_unlink=True)
    return points,faces


def bone_paths(arm, joint, lines, world):
    focus(arm)
    bpy.ops.object.mode_set(mode='EDIT')
    for name, rows in lines.items():
        bones = [arm.data.edit_bones[joint+name+str(i)] for i in range(1,5)]
        for b in bones:
            b.use_connect=False
        pts = [world(V(row[:3])) for row in rows[1:]]
        pts.append(pts[-1]+(pts[-1]-pts[-2]).normalized()*.012)
        for b,a,z in zip(bones,pts,pts[1:]):
            b.head = to_blender(a)
            b.tail = to_blender(z)
            b.align_roll(V((0.,-1.,0.)))
    bpy.ops.object.mode_set(mode='OBJECT')


def pigment(joint, lines, p, centerlines, contact, guiding=False):
    # Pick the local phalanx and blend over the joint, not across a gap to
    # a neighbour. Add warm pads, darker webbing and a low-contrast nail bed.
    cost, label, t = min(((p-q).length-r,name,u) for q,r,name,u in centerlines)
    base = rgb('e3a98d') if joint=='RightHand' else rgb('e4a787')
    base *= .96+.06*smooth(-.02,.034,p.y)
    part = smooth(.52,1.42,t)*smooth(-.018,-.001,cost)
    k = max(1,min(3,int(t+.5)))
    u = smooth(k-.42,k+.42,t)
    out = {joint:1.-part}
    prev = joint+label+str(k-1) if k>1 else joint
    out[prev] = out.get(prev,0)+part*(1.-u)
    out[joint+label+str(k)] = part*u
    color = mix(base,rgb('df9478'),.67*smooth(2.6,3.9,t))
    crease=min(abs(t-i) for i in (2.,3.))
    if t>1.5:
        color *= .91+.09*smooth(.0,.23,crease)
    if t>2.8:
        path = lines[label]
        end = V(path[-1][:3])
        tangent = (end-V(path[-2][:3])).normalized()
        normal = end-GRIP
        normal.z = .016 if label=='Thumb' else 0.
        if guiding:
            normal = V((0., .38, .94)) if label=='Thumb' else V((tangent.y,-tangent.x,0.))
        normal = (normal-tangent*normal.dot(tangent)).normalized()
        width = normal.cross(tangent)
        d = (p-end)/path[-1][3]
        edge = ((d.dot(tangent)+.19)/.98)**2+(d.dot(width)/.63)**2
        nail = smooth(.31,.77,d.dot(normal))*(1.-smooth(.68,1.35,edge))
        color = mix(color,rgb('f6c4a9'),nail*.88)
    color *= .76+.24*smooth(.000,.015,contact)
    return color,out


def sleeve(arm, coat, wrist):
    # The lower edge of a loose sleeve should hang from the wrist during a
    # lift, not rotate forward through the bronze. Only affect the left cuff.
    focus(arm)
    bpy.ops.object.mode_set(mode='EDIT')
    b=arm.data.edit_bones.new('BellHem')
    b.head=to_blender(wrist)
    b.tail=to_blender(wrist+V((0.,-.27,0.)))
    b.parent=arm.data.edit_bones['LeftForeArm']
    bpy.ops.object.mode_set(mode='OBJECT')
    group=coat.vertex_groups.new(name='BellHem')
    for v in coat.data.vertices:
        x,y,z=game(v.co)
        blend=.86*smooth(.035,.209,wrist.y-y)*smooth(.756,1.075,x)
        if blend<.001:
            continue
        weights=sorted([(g.weight,g.group) for g in v.groups],reverse=True)
        amount=sum(w for w,g in weights[:3])
        for i,(w,g) in enumerate(weights):
            if i>=3:
                coat.vertex_groups[g].remove([v.index])
            else:
                coat.vertex_groups[g].add([v.index],(1.-blend)*w/amount,'REPLACE')
        group.add([v.index],blend,'REPLACE')


def blend_webbing(points, weights, faces):
    # Diffuse on edges only, so two fingertips brought together never pick up
    # one another's bones. Ease abrupt transitions at the base of the thumb.
    names = sorted({key for row in weights for key in row})
    table = np.array([[row.get(k,0.) for k in names] for row in weights])
    edges = sorted({edge for f in faces for a,b in zip(f,f[1:]+f[:1])
                    for edge in ((a,b),(b,a))})
    a,b = np.array(edges).T
    length = np.array([(points[u]-points[v]).length for u,v in edges])
    factor = 1./np.maximum(length,.0004)**2
    # Inverse squared distance avoids pinches on short edges after decimation.
    degree = np.bincount(a,weights=factor)[:,None]
    for _ in range(51):
        near = np.zeros_like(table)
        np.add.at(near,a,table[b]*factor[:,None])
        table = .39*table+.61*near/degree
    result = []
    for row in table:
        keep = [k for k in row.argsort()[-4:] if row[k]>.001]
        total = sum(row[k] for k in keep)
        result.append({names[k]:float(row[k]/total) for k in keep})
    return result



def guide_hand(arm, coat):
    """Left hand of the scribe. Sculpt partway between rest and the sign.

    Distances and radii in metres from the wrist. The first two digits
    retain a sliver of daylight. The other two start in a half curl so
    the knuckles keep their shape all the way to the folded pose.
    """
    remove_mitten(coat, 'Left', 437)
    joint = 'LeftHand'
    wrist = game(arm.data.bones[joint].head_local)
    lines = {
        'Index': [(-.076,.012,.050,.021),(-.107,.018,.055,.018),
                  (-.153,.014,.060,.0162),(-.183,.010,.062,.0148),(-.208,.005,.063,.0135)],
        'Middle':[(-.079,.016,.020,.022),(-.112,.019,.019,.0184),
                  (-.158,.014,.019,.0167),(-.192,.008,.019,.0153),(-.218,.001,.019,.014)],
        'Ring':  [(-.077,.014,-.011,.020),(-.109,.016,-.016,.0176),
                  (-.149,-.007,-.017,.0157),(-.165,-.036,-.017,.0145),(-.16,-.064,-.016,.013)],
        'Pinky': [(-.065,.009,-.039,.018),(-.099,.011,-.049,.0159),
                  (-.133,-.011,-.053,.0143),(-.146,-.036,-.054,.013),(-.141,-.058,-.053,.0118)],
        'Thumb': [(-.014,-.007,.024,.030),(-.034,-.014,.048,.029),
                  (-.064,-.043,.077,.024),(-.101,-.056,.082,.019),(-.132,-.063,.074,.0165)]
    }
    def world(p):
        return wrist+V((-p.x,p.y,p.z))
    bone_paths(arm,joint,lines,world)
    hand = Piece()
    points,faces = carved_mesh(lines)
    paths = [(V(row[:3]),row[3],name,t) for name,path in lines.items()
             for t in np.linspace(0.,4.,56) for row in [sample(path,t)]]
    for p in points:
        color,weight = pigment(joint,lines,p,paths,.1,guiding=True)
        hand.v(world(p),color,weight)
    hand.f = [f[::-1] for f in faces]
    hand.w = blend_webbing(points, hand.w, faces)
    return hand.finish('GuideHand',make_material('Guiding palm'),arm)


def held(stem, side, filename):
    objects = read_model(stem)
    arm, coat = objects['Rig'],objects['Costume0']
    joint = side+'Hand'
    wrist = game(arm.data.bones[joint].head_local)
    remove_mitten(coat,side)
    if side=='Left':
        sleeve(arm,coat,wrist)
    lines = fingers()
    def world(p):
        return wrist+(V((-p.x,p.y,p.z))*1.17 if side=='Left' else p)
    bone_paths(arm,joint,lines,world)
    hand = Piece()
    points,faces = carved_mesh(lines)
    centerlines = []
    for name,path in lines.items():
        for t in np.linspace(0.,4.,50):
            row = sample(path,t)
            centerlines.append((V(row[:3]),row[3],name,t))
    for p in points:
        radial = p-GRIP
        radial.z = 0.
        gap = radial.length-BARREL
        if gap<.0016:
            p += radial.normalized()*(.0016-gap)
        color,weight = pigment(joint,lines,p,centerlines,gap)
        hand.v(world(p),color,weight)
    hand.f = faces if side=='Right' else [f[::-1] for f in faces]
    digits = hand.finish('Grip',make_material('Warm skin'),arm)
    parts = [arm,coat,digits]
    if stem=='seal':
        parts.append(guide_hand(arm,coat))
    if side=='Left':
        parts.append(belt_charm(coat))
    if stem=='beast':
        from mend_tamer import sew_back
        sew_back(coat)
    export(parts,filename)


if __name__ == '__main__':
    if '--tamer-only' not in sys.argv:
        brush()
        held('seal','Right','scribe.glb')
    held('beast','Left','tamer.glb')
