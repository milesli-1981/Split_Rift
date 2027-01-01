"""Fit both hands with independent finger joints to the game's sword rider, preserving the source GLB.

Run this from any directory with Python and NumPy. Rest-space landmarks below
are for Costume0 only. Each row is MCP, PIP, DIP, tip (CMC, MCP, IP, tip
for the thumb). Units are millimetres, with x along the outstretched hand.
The original 40 joints stay intact so that e.g. the beard cue is unchanged.
"""
from pathlib import Path
import json
import struct

import numpy as np

MODELS = Path(__file__).resolve().parents[2] / "rift" / "models"
LANDMARKS = {
    "Thumb": [(662,1515,39),(696,1505,62),(723,1498,79),(752,1487,101)],
    "Index": [(738,1527,41),(781,1526,48),(811,1520,54),(841,1514,58)],
    "Middle": [(739,1527,16),(789,1525,16),(820,1520,17),(852,1514,17)],
    "Ring": [(735,1525,-9),(778,1524,-13),(808,1518,-17),(839,1512,-20)],
    "Little": [(723,1523,-30),(762,1520,-38),(786,1515,-44),(812,1507,-51)],
}


def ramp(x, start, end):
    v = np.clip((x - start) / (end - start), 0, 1)
    return v*v*(3-2*v)


def build():
    source = (MODELS / "jian.glb").read_bytes()
    magic, ver, length, size, kind = struct.unpack_from("<4sIII4s", source)
    assert magic == b"glTF" and ver == 2 and length == len(source) and kind == b"JSON"
    meta = json.loads(source[20:20+size])
    data = bytearray(source[28+size:])
    skin = meta["skins"][0]
    joints = skin["joints"]
    attr = meta["meshes"][0]["primitives"][0]["attributes"]
    views = meta["bufferViews"]
    acc = meta["accessors"]

    def array(i, dtype, cols):
        a = acc[i]
        view = views[a["bufferView"]]
        offset = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(data, dtype, count=a["count"]*cols, offset=offset).reshape(-1, cols).copy()

    def replace(i, values):
        a = acc[i]
        view = views[a["bufferView"]]
        start = view["byteOffset"]
        chunk = values.tobytes()
        old = view["byteLength"]
        assert len(chunk)==old or start+old==len(data)
        a["count"] = len(values)
        view["byteLength"] = len(chunk)
        data[start:start+old] = chunk

    xyz = array(attr["POSITION"], "<f4", 3)
    ids = array(attr["JOINTS_0"], "u1", 4)
    weights = array(attr["WEIGHTS_0"], "<f4", 4)
    bind = array(skin["inverseBindMatrices"], "<f4", 16)
    assert len(xyz)==31562 and len(joints)==40
    # The left hand is the same sculpt across the midline, offset at the
    # wrist by 12 mm along X and 20 mm in Y. Keep the original markers
    # and assign fresh controls only to the two hand regions.
    extra = []
    select_all = np.zeros(len(xyz), bool)
    for prefix, hand, sign, shift in (("Jue",22,1,np.zeros(3)),
                                      ("Rest",9,-1,np.array([.0121,-.020,0.]))):
        first = len(joints)
        wrist = joints[hand]
        assert meta["nodes"][wrist]["name"]==f"bone_{hand}"
        parent_inv = bind[hand].reshape(4,4).T
        for digit, points in LANDMARKS.items():
            parent = wrist
            local = parent_inv.copy()
            for i, point in enumerate(points[:3]):
                pos = np.array(point)*[-sign*.001,.001,.001]+shift
                child = len(meta["nodes"])
                offset = local[:3,:3] @ pos + local[:3,3]
                meta["nodes"].append({"name":f"{prefix}{digit}{i}", "translation":offset.tolist()})
                meta["nodes"][parent].setdefault("children", []).append(child)
                joints.append(child)
                local[:3,3] = -(local[:3,:3] @ pos)
                extra.append(local.T.ravel().copy())
                parent = child

        # Digit separations follow the webs, without letting the ring-finger
        # weights spill onto the middle finger. Every split normal/UV at the
        # same point receives identical weights, including at the knuckles.
        x, y, z = ((xyz-shift)*[-sign*1000,1000,1000]).T
        select = (x>647) & (y>1440) & (y<1590)
        assert select.sum()>1200
        which = np.select([z>np.clip(52+.28*(x-705),43,68), z>30, z>2,
                           z>-.18*(x-735)-20], [0,1,2,3], default=4)
        for k, (digit, points) in enumerate(LANDMARKS.items()):
            mask = select & (which==k)
            coord = x[mask]
            a,b,c = [p[0] for p in points[:3]]
            prox = ramp(coord, a-14, a+14)
            mid = ramp(coord, b-12, b+11)
            end = ramp(coord, c-10, c+10)
            if k==0:
                prox *= ramp(z[mask], 38, 56)
            ids[mask] = [hand, first+k*3, first+1+k*3, first+2+k*3]
            weights[mask] = np.column_stack((1-prox,prox-mid,mid-end,end))
            print(prefix, digit, int(mask.sum()))
        select_all |= select
    select = select_all
    # Limit the reassignment to the palm and hand, preserving the wrist seam.
    assert weights.min()>=-1e-6 and np.max(np.abs(weights[select].sum(1)-1))<1e-5
    # Blend across the wrist itself, not halfway up the casting arm.
    # Shared normals at a ring of the wrist need the same amount of roll.
    right = (xyz[:,0]<-.49) & (xyz[:,0]>=-.647) & (xyz[:,1]>1.42) & (xyz[:,1]<1.59)
    mix = ramp(-xyz[right,0],.598,.652)
    ids[right]=[21,22,0,0]
    weights[right]=np.column_stack((1-mix,mix,np.zeros((len(mix),2))))
    # Trace from both sets of fingers through the forearms. The skin and
    # the garment overlap at the elbows, so distance to the bone cannot
    # distinguish them. Only cloth should inherit the relaxed cuff roll.
    pairs, seam = np.unique(xyz.round(5), axis=0, return_inverse=True)
    seam = seam.ravel()
    faces = seam[array(meta["meshes"][0]["primitives"][0]["indices"], "<u2", 1).reshape(-1,3)]
    arms = np.abs(pairs[:,0])>.68
    while True:
        edge = arms[faces]
        fringe = faces[edge.any(1) & ~edge.all(1)]
        if not len(fringe):
            break
        arms[fringe] = True
    x,y,z = xyz.T
    # Both elbows need a separate cloth blend. The casting arm is
    # 12.5 mm closer to the centre plane in the source rest pose.
    for sign, upper, lower, shift in ((1, 7, 8, 0.), (-1, 20, 21, .0125)):
        span = sign*x + shift
        cuff = (span>.26) & (span<.45) & (y>1.30) & (y<1.61) & ~arms[seam]
        forearm = arms[seam] & (span>.29) & (span<.485)
        zone = cuff | forearm
        if sign > 0:
            follow = ramp(span[cuff],.274,.402)
            fore = np.sum((ids[cuff]==lower)*weights[cuff],axis=1)
            fore *= 1-.62*follow
            weights[cuff] = np.column_stack((1-fore,fore,np.zeros((len(fore),2))))
            fore = ramp(span[forearm],.332,.43)
            weights[forearm] = np.column_stack((1-fore,fore,np.zeros((len(fore),2))))
        else:
            # Seat the casting elbow inside the tube. The original forearm
            # grazes the lining even in the bind pose. Preserve wrist and fist.
            flare = ramp(span[cuff],.25,.357)
            xyz[cuff,1] += .016*flare*ramp(y[cuff],1.42,1.55)
            xyz[cuff,2] += .27*flare*(z[cuff]+.01)
            elbow = arms[seam] & (span>.28) & (span<.542)
            xyz[elbow,1] -= .026*(1-ramp(span[elbow],.395,.542))
            # Both sides of the opening must follow the same bend.
            roll = ramp(span[zone],.30,.43)
            weights[zone] = np.column_stack((1-roll,roll,np.zeros((len(roll),2))))
        ids[zone] = [upper,lower,0,0]
        print("Cuff", upper, int(cuff.sum()), "forearm", int(forearm.sum()))
    # The imported mesh splits vertices at hard normals and UV boundaries.
    # Agree on skinning at coincident points, while keeping all splits and
    # their normals, UVs and tangents. Limit each vertex to four influences.
    summed = np.zeros((len(pairs),len(joints)), dtype=np.float64)
    np.add.at(summed, (seam[:,None],ids), weights)
    top = np.argsort(-summed, axis=1, kind="stable")[:,:4]
    blend = np.take_along_axis(summed,top,axis=1)
    blend /= blend.sum(1,keepdims=True)
    weights = blend[seam].astype("<f4")
    ids = top[seam].astype("u1")
    assert weights.min()>=0 and np.isfinite(weights).all()
    print("Seam copies", len(seam)-len(pairs))
    replace(attr["POSITION"], xyz)
    replace(attr["JOINTS_0"], ids)
    replace(attr["WEIGHTS_0"], weights)
    replace(skin["inverseBindMatrices"], np.vstack([bind,extra]).astype("<f4"))
    meta["buffers"][0]["byteLength"] = len(data)
    raw = json.dumps(meta, ensure_ascii=False, separators=(",",":")).encode()
    raw += b" " * (-len(raw) % 4)
    out = struct.pack("<4sIII4s",magic,ver,len(raw)+len(data)+28,len(raw),kind)
    out += raw + struct.pack("<I4s",len(data),b"BIN\0") + data
    (MODELS / "jian_jue.glb").write_bytes(out)
    print("Saved sword rider,", len(joints), "joints. Original mesh, UVs and textures retained.")


if __name__ == "__main__":
    build()
