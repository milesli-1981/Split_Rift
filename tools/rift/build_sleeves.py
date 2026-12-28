"""Give the existing embroidered sleeves a flexible skin. Run after build_models.py.

Retain the character, lining, texture and bind pose from bride.glb. Refine
both hands here so rebuilding the two sleeve grids preserves finger detail.
"""
from pathlib import Path
import json
import struct
import math
import numpy as np

MODELS = Path(__file__).resolve().parents[2] / "rift" / "models"
COLUMNS, ROWS = 7, 11
X, Y, Z, DX, DY = .285, 1.555, -.020, .065, .091


def source():
    blob = (MODELS / "bride.glb").read_bytes()
    size = struct.unpack_from("<I", blob, 12)[0]
    gltf = json.loads(blob[20:20+size])
    data = blob[28+size:]
    chunks = [data[b.get("byteOffset", 0):b.get("byteOffset", 0)+b["byteLength"]]
              for b in gltf["bufferViews"]]

    def array(i, dt, width):
        a = gltf["accessors"][i]
        return np.frombuffer(chunks[a["bufferView"]], dt, offset=a.get("byteOffset", 0),
                             count=a["count"]*(1 if a["type"]=="SCALAR" else width)).reshape(-1, width).copy()
    return gltf, chunks, array


def write(gltf, chunks):
    buf = bytearray()
    for view, block in zip(gltf["bufferViews"], chunks, strict=True):
        view.update(byteOffset=len(buf), byteLength=len(block))
        buf.extend(block)
        buf.extend(bytes((-len(buf)) % 4))
    gltf["buffers"][0]["byteLength"] = len(buf)
    js = json.dumps(gltf, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    js += b" " * ((-len(js)) % 4)
    (MODELS / "bride_drape.glb").write_bytes(
        struct.pack("<4sIII4s", b"glTF", 2, len(js)+len(buf)+28, len(js), b"JSON") +
        js + struct.pack("<I4s", len(buf), b"BIN\0") + buf)


def island(points, faces, sign):
    # Weld coincident UV seams only for the connectivity query. At this cut
    # the hanging cloth, veil and fingers all occupy overlapping boxes.
    eligible = (points[:, 0]*sign > .202) & (points[:, 1] > .583)
    _, labels = np.unique(np.rint(points*50000).astype(int), axis=0, return_inverse=True)
    labels = labels.ravel().tolist()
    adj = {}
    for a, b, c in faces:
        for i, j in ((a,b), (b,c), (c,a)):
            if eligible[i] and eligible[j]:
                adj.setdefault(labels[i], set()).add(labels[j])
                adj.setdefault(labels[j], set()).add(labels[i])
    seed = np.argmin(np.linalg.norm(points-[.54*sign, .83, .02], axis=1))
    found, todo = set(), [labels[seed]]
    while todo:
        item = todo.pop()
        if item not in found:
            found.add(item)
            todo.extend(adj.get(item, []))
    mask = eligible & np.isin(labels, list(found))
    assert 390 < mask.sum() < 800 and points[mask,1].min() < .69
    assert abs(points[mask,0]).max() < .70
    return mask


def split_face(face, mids, verts):
    out = []
    n = 3-mids.count(None)
    if not n:
        out.append(face)
    elif n == 3:
        i,j,k = mids
        a,b,c = face
        out.extend([[a,i,k],[b,j,i],[c,k,j],[i,j,k]])
    elif n == 1:
        k = next(i for i,x in enumerate(mids) if x is not None)
        a,b,c = face[k:]+face[:k]
        out.extend([[a,mids[k],c], [mids[k],b,c]])
    else:
        k = (mids.index(None)+1)%3
        a,b,c = face[k:]+face[:k]
        i,j,_ = mids[k:]+mids[:k]
        out.append([i,b,j])
        if np.linalg.norm(verts[a][:3]-verts[j][:3]) < np.linalg.norm(verts[c][:3]-verts[i][:3]):
            out.extend([[a,i,j], [a,j,c]])
        else:
            out.extend([[a,i,c],[c,i,j]])
    return out


def subdivide(points, normals, uv, joints, weights, triangles, mask):
    # Long, skinny faces on the hem must use the same edge split across seams.
    # Interpolate original texture coordinates on each UV island separately.
    verts = list(np.column_stack((points, normals, uv)).astype(np.float64))
    binds = [{int(b):float(w) for b,w in zip(bones, ws) if w > 1e-7}
             for bones, ws in zip(joints, weights)]
    fs, side = triangles.tolist(), mask.tolist()
    for level in range(5):
        edges = {}
        out = []
        for face in fs:
            mids = [None]*3
            for i, a in enumerate(face):
                b = face[(i+1)%3]
                if not side[a] or side[b] != side[a]:
                    continue
                k = min(a,b), max(a,b)
                if k not in edges:
                    d = verts[b][:3]-verts[a][:3]
                    if d@d <= .032**2:
                        edges[k] = None
                    else:
                        edges[k] = len(verts)
                        verts.append((verts[a]+verts[b])*.5)
                        side.append(side[a])
                        wa, wb = binds[a], binds[b]
                        binds.append({j:.5*(wa.get(j,0)+wb.get(j,0)) for j in set(wa)|set(wb)})
                mids[i] = edges[k]
            out.extend(split_face(face,mids,verts))
        if len(out)==len(fs):
            break
        fs = out
    assert len(verts) < 65535
    return np.array(verts), binds, np.array(fs, dtype="<u2"), np.array(side)


def smooth(a,b,x):
    t = np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


def hands(doc,inv,data,joints,weights,faces,silk):
    # A curved edge split around the fingers only. The projections depend
    # on the two endpoint normals, so UV duplicates keep the same position.
    # Leave all old face IDs intact for the Blender garment finish.
    mask = (abs(data[:,0])>.663) & (data[:,1]>1.545)
    assert 710 < mask.sum() < 820 and not silk[mask].any()
    edges, verts, extra = {}, list(data), []
    out = faces.tolist()
    for row in np.flatnonzero(mask[faces].sum(1)>=2):
        face = out[row]
        mids = [None]*3
        for k,a in enumerate(face):
            b = face[(k+1)%3]
            if not mask[a] or not mask[b]:
                continue
            key = min(a,b), max(a,b)
            if key not in edges:
                v = .5*(data[a]+data[b])
                d = data[b,:3]-data[a,:3]
                na, nb = data[a,3:6],data[b,3:6]
                bump = ((nb@d)*nb-(na@d)*na)*.102
                v[:3] += bump*min(1.,.00086/max(1e-9,np.linalg.norm(bump)))
                v[3:6] /= np.linalg.norm(v[3:6])
                edges[key] = len(verts)
                verts.append(v)
            mids[k] = edges[key]
        pieces = split_face(face,mids,verts)
        out[row] = pieces[0]
        extra.extend(pieces[1:])
    data = np.array(verts)
    assert len(data)<65535 and len(edges)>1500
    faces = np.asarray(out+extra,dtype='<u2')
    silk = np.pad(silk,((0,len(edges)),(0,0)))
    # Keep the webbing's shared influences. Across a knuckle, use the
    # articular centre for the skin blend, not a long edge's midpoint.
    # In particular this keeps the nail rigid when the last joint flexes.
    vi = np.r_[np.flatnonzero(mask),np.arange(len(mask),len(data))]
    bones = [doc["nodes"][n]["name"] for n in doc["skins"][0]["joints"]]
    rest = np.linalg.inv(inv.reshape(-1,4,4).transpose(0,2,1))[:,:3,3]
    dense = np.zeros((len(data),len(bones)))
    np.add.at(dense,(np.arange(len(mask))[:,None],joints),weights)
    a,b = np.array(list(edges)).T
    dense[len(mask):] = .5*(dense[a]+dense[b])
    for side in ("Left","Right"):
        for finger in ("Thumb","Index","Middle","Ring","Pinky"):
            chain = [bones.index(side+"Hand"+finger+str(i)) for i in range(1,5)]
            ids = vi[dense[vi][:,chain].sum(1)>.72]
            root,hinge,tip,end = rest[chain]
            point = data[ids,:3]
            def influence(p,d):
                return smooth(-.009,.009,(point-p)@(d/np.linalg.norm(d)))
            u = influence(hinge,tip-root)
            v = influence(tip,end-hinge)
            amt = .73*smooth(-.016,-.003,(point-hinge)@((tip-root)/np.linalg.norm(tip-root)))
            dense[ids] *= (1.-amt[:,None])
            dense[np.ix_(ids,chain[:3])] += amt[:,None]*np.column_stack((1.-u,u-v,v))
    score = dense[vi]
    top = np.argsort(-score,axis=1,kind="stable")[:,:4]
    blend = np.take_along_axis(score,top,axis=1)
    joints = np.pad(joints,((0,len(edges)),(0,0)))
    weights = np.pad(weights,((0,len(edges)),(0,0)))
    joints[vi] = top
    weights[vi] = blend/blend.sum(1,keepdims=True)
    assert np.all(weights[vi]>=0.) and np.isfinite(data).all()
    print("hand vertices",len(vi),"new triangles",len(extra))
    return data,joints,weights,faces,silk


def rig_grid(doc, inv):
    skin = doc["skins"][0]
    hips = doc["nodes"][skin["joints"][0]]
    assert hips["name"]=="Hips"
    q = np.array(hips["rotation"])
    q[:3] *= -1
    extra = []
    start = len(inv)
    for side, sign in (("L", 1), ("R", -1)):
        for r in range(ROWS):
            for c in range(COLUMNS):
                p = np.array([sign*(X+c*DX), Y-r*DY, Z])
                local = (inv[0].reshape(4,4).T @ np.r_[p,1])[:3]
                new = len(doc["nodes"])
                doc["nodes"].append(dict(name=f"SleeveSilk{side}_{r}_{c}",
                                         translation=local.tolist(), rotation=q.tolist()))
                hips["children"].append(new)
                skin["joints"].append(new)
                bind = np.eye(4)
                bind[:3,3] = -p
                extra.append(bind.T.ravel())
    assert len(skin["joints"]) <= 256
    return start, np.concatenate([inv,extra]).astype("<f4")

def press(p, sign):
    # A few uneven longitudinal folds taper out into a flatter gold facing.
    # Carry both sides and the pale lining along the same continuous surface.
    x,y,z = p[:,0]*sign, p[:,1], p[:,2]
    u = (x-X)/(DX*(COLUMNS-1))
    v = np.clip((Y-y)/(.91),0,1)
    amount = smooth(1.581,1.462,y)*smooth(.235,.298,x)
    gather = (.55+.45*smooth(.02,.8,v)) * smooth(-.04,.19,u)*(1-.78*smooth(.68,.99,u))
    phi = math.tau*(2.67*u + .115*np.sin(8*u+1.3*v) + .122*v + .036*np.sin(v*6.3+.71*sign))
    fold = .0175*np.sin(phi)+.0065*np.cos(1.6*phi+v*3.)+.0035*np.sin(phi*2.14+.36)
    # A small bias fold curves out of the elbow; it disappears towards the
    # facing. The two lips close a little below the wrist, opening at the seam.
    bight = .011*np.sin(17*v-4.6*u+1.3*sign)*np.exp(-((v-.18)/.19)**2)
    lip = smooth(.74,.99,u)
    crush = .36+.11*v+lip*(.14+.07*np.sin(v*8.3+.81*sign))
    lift = lip*(.012*np.sin(7.8*v+1.76*sign)+.005*np.sin(v*13.7+2.3))
    out = p.copy()
    out[:,2] = z+amount*(gather*fold+bight*(1-lip)+lift-(z-Z)*crush)
    out[:,1] = y + amount*v*v*(.016*np.sin(1.24*phi+.79)+.012*np.cos(4*u))
    out[:,0] += sign*amount*(v*.009*np.cos(phi+.6)+lip*.009*np.sin(10.*v-.43))
    return out, amount, np.clip((gather*fold+bight*(1-lip))*np.sign(z-Z)*22.+.55-.17*lip,.105,.97)


def eyelids(doc, chunks, data, primitive):
    """Close the twinned lids over the original eyeballs. Do not move the pupils."""
    p,n=data[:,:3], data[:,3:6]
    sign=np.sign(p[:,0])
    x,y,z=np.abs(p[:,0]),p[:,1],p[:,2]
    # Use physical coordinates so the two copies of an eyelash UV seam
    # receive exactly the same displacement. Our source is 1.92 m tall.
    pit=(abs(x-.03469)<.00044)&(abs(y-1.82413)<.00046)&(abs(z-.08744)<.00046)
    assert pit.sum()==2, "The original face changed. Re-fit the closed eyelids."
    delta=np.zeros_like(p)
    edge=smooth(.014,.032,x)*smooth(.060,.044,x)
    upper=smooth(1.824,1.828,y)*smooth(1.839,1.829,y)*smooth(.093,.101,z)
    lower=smooth(1.810,1.818,y)*smooth(1.824,1.82,y)*smooth(.093,.098,z)
    weight=edge*(upper+lower)
    delta[:,1]=edge*(-upper*.0054+lower*.00148)
    delta[:,2]=edge*(upper*.00064+lower*.00119)
    delta[pit,1]=-.00332
    delta[pit,2]=.01589
    # Blend into the forehead above the lash, and into the cheek below.
    new_n=np.column_stack((sign*(x-.019)*12.,np.clip((y-1.822)*21.,-.26,.31),np.ones(len(x))))
    new_n/=np.linalg.norm(new_n,axis=1)[:,None]
    strength=np.where(pit,1.,weight*.86)[:,None]
    norm=n*(1.-strength)+new_n*strength
    norm/=np.maximum(1e-7,np.linalg.norm(norm,axis=1)[:,None])
    def accessor(values):
        a=len(doc["accessors"])
        value=values.astype("<f4")
        doc["accessors"].append(dict(bufferView=len(chunks),componentType=5126,
            count=len(value),type="VEC3",min=value.min(axis=0).tolist(),max=value.max(axis=0).tolist()))
        doc["bufferViews"].append(dict(buffer=0,target=34962))
        chunks.append(value.tobytes())
        return a
    primitive["targets"]=[{"POSITION":accessor(delta),"NORMAL":accessor(norm-n)}]
    doc["meshes"][0].update(weights=[0.0],extras={"targetNames":["LowerLids"]})


def main():
    doc, chunks, arr = source()
    prim = doc["meshes"][0]["primitives"][0]
    at = prim["attributes"]
    orig = arr(at["POSITION"], "<f4", 3)
    fs = arr(prim["indices"], "<u2", 3)
    side = island(orig,fs,1).astype(int)-island(orig,fs,-1).astype(int)
    print("sleeves", (side==1).sum(), (side==-1).sum())
    data, binds, faces, sign = subdivide(
        orig, arr(at["NORMAL"],"<f4",3), arr(at["TEXCOORD_0"],"<f4",2),
        arr(at["JOINTS_0"],"u1",4), arr(at["WEIGHTS_0"],"<f4",4), fs, side)
    ib = doc["skins"][0]["inverseBindMatrices"]
    start, inv = rig_grid(doc, arr(ib,"<f4",16))
    mask = sign != 0
    orig_p = data[mask,:3].copy()
    p, amt, shade = press(orig_p,sign[mask])
    # Inverse transpose of the pleat deformation keeps original smooth normals
    # and deliberately hard seams, even when the texture is split across islands.
    eps = .0001
    jac = np.stack([(press(orig_p+d,sign[mask])[0]-press(orig_p-d,sign[mask])[0])/(2*eps)
                    for d in np.eye(3)*eps],axis=2)
    norm = np.einsum("nji,nj->ni",np.linalg.inv(jac),data[mask,3:6])
    data[mask,3:6] = norm / np.maximum(1e-7, np.linalg.norm(norm,axis=1)[:,None])
    data[mask,:3] = p
    silk = np.zeros((len(data),2),"<f4")
    silk[mask,0] = smooth(1.65,1.49,orig_p[:,1])*smooth(.207,.277,abs(orig_p[:,0]))
    silk[mask,1] = shade
    joints = np.zeros((len(data),4),"u1")
    weights = np.zeros((len(data),4),"<f4")
    for i, v, intensity in zip(np.flatnonzero(mask), orig_p, amt):
        if intensity<1e-7:
            continue
        # Stitch the inner and outer cuffs to the same moving rail before
        # they leave the wrist. Mixed legacy panel weights could otherwise
        # turn the pale facing through the embroidered shell on supination.
        cuff=float(smooth(.371,.539,abs(v[0])))
        intensity+=cuff*(float(smooth(1.58,1.521,v[1]))-intensity)
        u = min(COLUMNS-1,max(0.,(abs(v[0])-X)/DX))
        h = min(ROWS-1,max(0.,(Y-v[1])/DY))
        col, row = min(int(u),COLUMNS-2), min(int(h),ROWS-2)
        base = start + (COLUMNS*ROWS if sign[i]<0 else 0) + row*COLUMNS+col
        du, dh = u-col, h-row
        new = {j:w*(1-intensity) for j,w in binds[i].items()}
        for k,w in zip((base,base+1,base+COLUMNS,base+COLUMNS+1),
                       ((1-du)*(1-dh),du*(1-dh),(1-du)*dh,du*dh)):
            new[k] = intensity*w
        binds[i] = new
    for i,b in enumerate(binds):
        main4 = sorted(b.items(),key=lambda r:(-r[1],r[0]))[:4]
        for k,(j,w) in enumerate(main4):
            joints[i,k],weights[i,k] = j,w
    weights /= weights.sum(axis=1,keepdims=True)
    # Preserve original data outside the tailored region, including weight order.
    same = np.flatnonzero(side==0)
    joints[same] = arr(at["JOINTS_0"],"u1",4)[same]
    weights[same] = arr(at["WEIGHTS_0"],"<f4",4)[same]
    data,joints,weights,faces,silk = hands(doc,inv,data,joints,weights,faces,silk)
    assert np.isfinite(data).all() and np.allclose(weights.sum(axis=1),1,atol=1e-5)
    def replace(i, values):
        a = doc["accessors"][i]
        a["count"] = len(values)
        if "min" in a:
            a.update(min=values.min(axis=0).tolist(), max=values.max(axis=0).tolist())
        chunks[a["bufferView"]] = values.tobytes()
    replace(at["POSITION"], data[:,:3].astype("<f4"))
    replace(at["NORMAL"], data[:,3:6].astype("<f4"))
    replace(at["TEXCOORD_0"], data[:,6:].astype("<f4"))
    replace(at["JOINTS_0"],joints)
    replace(at["WEIGHTS_0"],weights)
    replace(prim["indices"],faces.reshape(-1))
    replace(ib,inv)
    at["TEXCOORD_1"] = len(doc["accessors"])
    doc["accessors"].append(dict(bufferView=len(chunks),componentType=5126,count=len(data),type="VEC2"))
    doc["bufferViews"].append(dict(buffer=0, target=34962))
    chunks.append(silk.tobytes())
    # Reuse the exact original texture in the same directory.
    img = doc["images"][0]
    image = MODELS/"bride_bride_Albedo.jpg"
    if image.exists() and image.read_bytes()==chunks[img["bufferView"]]:
        img["uri"] = image.name
        slot = img.pop("bufferView")
        del doc["bufferViews"][slot],chunks[slot]
        for a in doc["accessors"]:
            if a["bufferView"]>slot:
                a["bufferView"] -= 1
    eyelids(doc, chunks, data, prim)
    write(doc,chunks)
    print("vertices",len(data),"triangles",len(faces),"bones",len(inv),"silk",mask.sum())

if __name__ == "__main__":
    main()
