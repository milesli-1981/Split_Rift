"""Close the robe beneath the fur mantle in the riding pose.

Called by build_grips. Coordinates are millimetres on the original beast.glb
in the game's Y-up frame. At rest the upper and lower pieces overlap, but
the thighs used to pull the top of the lower piece through the seat.
"""
import bmesh
from mathutils import Vector
from build_qin import smooth, to_blender


def sew_back(coat):
    # The two open edges run in opposite directions in the source mesh.
    # Follow them only to the side seams, leaving the sleeve openings alone.
    hem = [(-411,967,-101),(-368,958,-180),(-286,950,-257),(-182,940,-285),
           (-90,946,-320),(1,941,-316),(90,947,-320),(182,941,-285),
           (289,951,-254),(378,955,-176),(428,961,-112)]
    yoke = [(-398,920,-117),(-340,871,-148),(-272,804,-234),(-141,814,-296),
            (1,810,-204),(141,814,-296),(272,804,-234),(340,871,-148),(398,920,-117)]
    bm = bmesh.new()
    bm.from_mesh(coat.data)
    weights = bm.verts.layers.deform.active
    tex = bm.loops.layers.uv.active
    spine = coat.vertex_groups['Spine'].index
    hips = coat.vertex_groups['Hips'].index
    thighs = {coat.vertex_groups[side+'UpLeg'].index for side in ('Left','Right')}
    groups = {}
    adjusted = 0
    for v in bm.verts:
        x,y,z = v.co.x,v.co.z,-v.co.y
        key = tuple(round(q*1000) for q in (x,y,z))
        groups.setdefault(key,[]).append(v)
        # Blend out knee motion over the back panel. The seated hem and the
        # side flaps still need the thighs. Include both sides of every UV cut.
        f = smooth(.59,.927,y)*smooth(.016,.102,-z)*(1.-smooth(.419,.503,abs(x)))
        w = v[weights]
        if not f or not any(g in w for g in thighs):
            continue
        for g in thighs:
            if g not in w:
                continue
            old = w[g]
            if f>.999:
                del w[g]
            else:
                w[g] = old*(1.-f)
            dst = spine if spine in w or hips not in w else hips
            w[dst] = w.get(dst,0.)+old*f
        assert len(w)<=4 and abs(sum(w.values())-1.)<.002
        adjusted += 1

    def rail(points):
        out=[]
        for p in points:
            target = Vector(to_blender(p))*.001
            candidates = groups.get(p) or [min(bm.verts,key=lambda v:(v.co-target).length_squared)]
            v = min(candidates,key=lambda u:(u.co-target).length_squared)
            assert (v.co-target).length<.001, 'Back panel landmarks changed'
            out.append(v)
        return out

    # Zip together the two different tessellations. A UV island inside the
    # existing back brocade gives the folded seam the same fabric and grain.
    lower, upper = rail(hem), rail(yoke)
    def stitch(a,b,c):
        face = bm.faces.new((a,b,c))
        assert face.calc_area()>1.e-6
        face.smooth = True
        for loop in face.loops:
            u = .5+loop.vert.co.x*1.08
            v = 1. if loop.vert in upper else 0.
            loop[tex].uv = ((435.+u*103.)/1024.,(175.+v*21.)/1024.)

    i=j=0
    while i+1<len(lower) or j+1<len(upper):
        if j+1==len(upper) or (i+1<len(lower) and
                (lower[i+1].co-upper[j].co).length_squared < (lower[i].co-upper[j+1].co).length_squared):
            stitch(lower[i+1],lower[i],upper[j])
            i+=1
        else:
            stitch(lower[i],upper[j],upper[j+1])
            j+=1
    bm.normal_update()
    bm.to_mesh(coat.data)
    bm.free()
    coat.data.update()
    print('Riding coat:',adjusted,'weights corrected,',i+j,'seam triangles')
