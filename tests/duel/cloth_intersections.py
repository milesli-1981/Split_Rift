"""Measure the hanging sleeves against hands, costume, veil and parasol.
Use the exact Godot bind poses with the runtime's four weights per vertex.
Run from the project root with Blender 5.2 -b --factory-startup -P this_file.
The open/closed parasol Game GLB uses normalized blend shape mode.
This checks these surface pairs only, not every seam or adjacent joint.
"""
from pathlib import Path
import json,struct,sys
import numpy as np
from mathutils.bvhtree import BVHTree
from collections import defaultdict
root=Path(__file__).resolve().parents[2]/".rift-work"
handoff='--handoff' in sys.argv
portrait='--portrait' in sys.argv
stem='portrait' if portrait else ('handoff' if handoff else 'drape')
if '--crossing' in sys.argv:stem='crossing'
if '--boundary' in sys.argv:stem='boundary'
if '--pendant' in sys.argv:stem='pendant'
f=open(root/(stem+'.bin'),'rb')
def rs():return struct.unpack('i',f.read(4))[0]
def arr(d='f4',n=3):return np.fromfile(f,dtype=d,count=rs()*n).reshape(-1,n)
v=arr()
j=arr('i4',1).reshape(-1,4)
w=arr('f4',1).reshape(-1,4)
idx=arr('i4',1).reshape(-1,3)
keys=json.loads(f.read(rs()).decode())
p=arr()
it=arr('i4',1).reshape(-1,3)
delta=arr()
lids=arr()
fixtures={name:(arr(),arr("i4",1).reshape(-1,3)) for name in ["chest","cover","lock"]}
lamp=(arr(),arr("i4",1).reshape(-1,3))
fixtures.update({"lamp"+str(i):lamp for i in range(4)})
if lids.shape!=v.shape or not .010<np.max(abs(lids-v))<.025:raise ValueError("Invalid eyelid target")
print('mesh',v.shape,j.shape,w.shape,idx.shape,'parasol',p.shape,delta.shape,'ranges',p.min(0),p.max(0),delta.min(0) if delta.size else [])

# Triangles are partitioned by rest position and skin influence. Exclude
# adjacent mesh seams, wrist contacts and the sewn-in upper arm.
x,y,z=v.T
is_arm=np.array([any(k in name for k in ['Hand','Arm','Shoulder','Sleeve']) for name in keys])
sleeve_bias=(w*is_arm[j]).sum(axis=1)
clothes=((abs(x)<.29)&(y<1.64)&(sleeve_bias<.25))|(y<.61)
is_head=(abs(x)<.211)&(y>1.64)
arm=(sleeve_bias>.72)&(abs(x)>.28)&(y<1.545)
veil_pins=np.array([name.startswith("VeilRow") for name in keys])
if veil_pins.sum()!=20:raise ValueError("Expected a fresh veil binding")
veil=(w*veil_pins[j]).sum(axis=1)>.0
# The collar shares its upper seam with the head. For the loose lower
# half, also check the space between silk and the back of the gown.
def tris(mask):return idx[np.all(mask[idx],axis=1)].tolist()
parts={'torso':tris(clothes),'head':tris(is_head),'left':tris(arm&(x>0)),'right':tris(arm&(x<0)),
       'left_hand':tris((x>.663)&(y>1.545)),'right_hand':tris((x<-.663)&(y>1.545))}
parts['veil']=tris(veil)
parts['back']=tris(clothes & ~veil & (y<1.58) & (z<-.015))
parts['falling']=tris(veil & (y<1.53))
# Guard against a name change silently excluding new deformation bones.
if not all(len(t)>400 for name,t in parts.items() if name not in ("falling","back")) or min(len(parts["falling"]),len(parts["back"]))<100:
    raise ValueError("Missing skin region in cloth check")
print('test triangles',{k:len(t) for k,t in parts.items()})
hom=np.c_[v,np.ones(len(v),dtype=np.float32)]
blink=np.c_[lids-v,np.zeros(len(v),dtype=np.float32)]
dtype=np.dtype([('act','i4'),('time','f4'),('m','f4',(len(keys),4,3)),('p','f4',(4,3)),('blend','f4'),('blink','f4'),('visible','i4'),('art','f4',(len(fixtures),4,3))])
data=np.fromfile(f,dtype=dtype)
f.close()
if stem=='pendant':
    if len(data)!=1872 or len(np.unique(data['act']))!=12:raise ValueError("Expected all twelve hanging and intake paths")
elif stem=='boundary':
    if len(data)!=2880 or len(np.unique(data['act']))!=24:raise ValueError("Expected 12 edge and turn paths from front and rear")
elif stem=='crossing':
    if len(data)!=2160 or len(np.unique(data['act']))!=6:raise ValueError("Expected all six live parasol paths")
elif handoff:
    if len(data)!=720 or not np.all(data['act']==2):raise ValueError("Expected the full 120 Hz parasol clip")
elif portrait:
    if '--quick' not in sys.argv and (len(data)!=2844 or len(np.unique(data['act']))!=5):
        raise ValueError("Expected 2,844 samples including the 3 live interruptions.")
elif '--quick' not in sys.argv and (len(data)!=6127 or len(np.unique(data['act']))!=15):
    raise ValueError("Expected 6,127 frames from all 15 sets. Use --quick for the short run.")
def bvh(m,t):return BVHTree.FromPolygons(m,t,all_triangles=True)
skin_sets={name:np.unique(triangles) for name,triangles in parts.items()}
def check(frame):
    act=int(frame['act'])
    t=round(float(frame['time']),3)
    sm=(frame['m'][j]*w[:,:,None,None]).sum(axis=1)
    pose=np.einsum('vi,vij->vj',hom+blink*frame['blink'] if frame['blink']>0. else hom,sm)
    verts=pose.tolist()
    regions={name:pose[indices] for name,indices in skin_sets.items()}
    boxes={key:(verts_.min(0),verts_.max(0)) for key,verts_ in regions.items()}
    trees={}
    def tree(name):
        if name not in trees:
            trees[name]=bvh(pm.tolist(),it.tolist()) if name=='umbrella' else bvh(verts,parts[name])
        return trees[name]
    def touches(name,lo,hi):
        a,b=boxes[name]
        return (hi>=a).all() and (lo<=b).all()
    if frame['visible']:
        pp=p+(delta-p)*frame['blend'] if delta.size else p
        pm=pp@frame['p'][:3,:]+frame['p'][3]
        boxes['umbrella']=(pm.min(0),pm.max(0))
    events={}
    # A second broad phase in the rigid case's frame rejects nearly all
    # closed frames. Refine any candidate against both actual meshes.
    for k,(name,(mesh,triangles)) in enumerate(fixtures.items()):
        mat=frame["art"][k]
        if name.startswith("lamp") and mat[3,1]>10.:continue
        fixed=mesh@mat[:3]+mat[3]
        lo,hi=fixed.min(0),fixed.max(0)
        rigid=None
        for target in boxes:
            if target in ('falling','back'):continue
            # A knotted silk cord is intentionally fastened through a rib.
            if target=='umbrella' and name.startswith("lamp"):continue
            if not touches(target,lo,hi):continue
            if rigid is None:rigid=bvh(fixed.tolist(),triangles.tolist())
            pairs=tree(target).overlap(rigid)
            if not pairs:continue
            where=fixed[triangles[np.unique([b for _,b in pairs])].reshape(-1)]
            events[name+"-"+target]=[len(pairs),[round(float(q),3) for q in where.mean(0)]]
    for source in ['left','right','umbrella','left_hand','right_hand','falling']:
        if source not in boxes:continue
        targets=['torso','head','veil'] if source!='falling' else ['back']
        if source in ['left','right']:
            targets+=['left_hand','right_hand','umbrella']
        if source=='left':targets.append('right')
        if source.endswith('_hand'):targets.append('umbrella')
        if source=='left_hand':targets.append('right_hand')
        for target in targets:
            if target not in boxes or not touches(target,*boxes[source]): continue
            contacts=tree(target).overlap(tree(source))
            if not contacts:continue
            if target=='umbrella':
                found=pm[it[np.unique([c[0] for c in contacts])].reshape(-1)]
            else:
                found=pose[np.array(parts[target])[np.unique([c[0] for c in contacts])].reshape(-1)]
            events[source+'-'+target]=[len(contacts),[round(float(v),3) for v in found.mean(0)]]
    return act,t,events
hit=defaultdict(list)
report=[]
for frame in data:
    act,t,events=check(frame)
    report.append((act,t,events))
    for kind,(count,pos) in events.items():hit[(act,kind)].append((t,count,pos))
for (act,kind),frames in sorted(hit.items()):
    print(act,kind,len(frames),'times',frames[0][0],frames[-1][0],'peak',max(frames,key=lambda r:r[1]))
(root/('clothcheck.json' if stem=='drape' else stem+'.json')).write_text(json.dumps(report))
bad=sum(1 for r in report if len(r[2]))
print(len(data),'samples',bad,'frames with overlap',flush=True)
if len(data)<(569 if portrait else (720 if handoff else 600)) or bad:raise SystemExit(3)
