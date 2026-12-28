"""Run after build_sleeves.py in Blender background. Bake rest-space
surface metadata and bind the veil to its own 20 controls. The silhouette,
original positions, UVs, eyelids, body and sleeve weights stay intact.
Requires the current bridal mesh with its original UV islands.
"""
from pathlib import Path
from mathutils.bvhtree import BVHTree
from mathutils import Vector
import numpy as np
import json,struct,sys

root=Path(__file__).resolve().parents[2]
path=root/'rift/models/bride_drape.glb'
blob=path.read_bytes()
size=struct.unpack_from('<I',blob,12)[0]
gt=json.loads(blob[20:20+size])
data=blob[28+size:]
buf=[data[b.get("byteOffset",0):b.get("byteOffset",0)+b["byteLength"]] for b in gt["bufferViews"]]
def array_at(index):
    b=gt["accessors"][index]
    n={'VEC2':2,'VEC3':3,'VEC4':4,'SCALAR':1}[b['type']]
    fmt={5126:"f",5123:"H",5121:"B",5125:"I"}[b["componentType"]]
    return np.frombuffer(buf[b["bufferView"]],fmt,count=b["count"]*n,
                         offset=b.get("byteOffset",0)).reshape(-1,n)
prim=gt['meshes'][0]["primitives"][0]
attr=prim["attributes"]
p,n,u,uv2=[array_at(attr[k]) for k in ['POSITION','NORMAL','TEXCOORD_0','TEXCOORD_1']]
f=array_at(prim['indices']).reshape(-1,3)
# The topology of the UV islands is stable across rest-space animation.
edges=[[] for _ in p]
for a,b,c in f:
    edges[a].append(b);edges[b].append(c);edges[c].append(a)
groups=[]
seen=set()
for i in range(len(p)):
    if i in seen:continue
    now={i}
    q=[i]
    while q:
        for j in edges[q.pop()]:
            if j not in now:now.add(j);q.append(j)
    groups.append(list(now))
    seen.update(now)
groups.sort(key=len,reverse=True)
kinds=np.zeros(len(p))
for g in groups:
    x,y,z=p[g].mean(0)
    low,high=p[g].min(0),p[g].max(0)
    code=0 # robe, sleeves and lining
    if len(g) in (465,350) and low[1]<.13 and high[1]>1.61:code=1
    elif len(g)==531 and y>1.6:code=2 # face
    elif len(g)==57 and y>1.8:code=3 # eyes
    elif y>1.82 and len(g)>100 and low[1]>1.78:code=4 # hair
    elif abs(x)>.652 and y>1.45 and low[1]>1.49:code=8 # hand
    elif 1.72<y<1.79 and abs(x)<.028 and z>.072:code=7 # lips
    elif y>1.77 and len(g)<65 and z<.04 and high[1]>1.82:code=2 # ear
    elif y>1.675 and len(g)<65 and abs(x)>.045:
        code=5 if y>1.87 else 6 # hair flower and earrings
    elif len(g)<45 and .064<x<.138 and 1.353<y<1.48 and z>.04:
        code=6 if y>1.411 else 10
    elif ((y>1.15 and z<-.055 and high[0]<.293 and low[0]>-.293) or
          (high[1]>1.96 and len(g)>50) or
          (y>1.08 and z<-.142 and len(g)<80 and high[1]>1.19)):
        code=9 # veil
    if code!=1 and np.max(uv2[g,0])>.02:code=0
    kinds[g]=code
print('SURFACES',np.bincount(kinds.astype(int)))
assert np.all(np.bincount(kinds.astype(int))[:10]>0) and (kinds==1).sum()==815
# Gather soft contact shadows with a bounded visibility cone. Smooth within
# an island, then weld coincident vertices to avoid seams through the crown.
tree=BVHTree.FromPolygons(p.tolist(),f.tolist(),all_triangles=True)
j=np.arange(108)
y=(j+.5)*2/len(j)-1
disc=np.sqrt(1-y*y)
sphere=np.column_stack((disc*np.cos(j*2.39996),y,disc*np.sin(j*2.39996)))
rays=[Vector(r) for r in sphere]
ao=np.ones(len(p))
for i,(v,axis) in enumerate(zip(p,n)):
    origin=Vector(v+.00123*axis)
    scale=.062 if kinds[i] in (2,3,4,5,6,7,8) else .104
    dots=sphere@axis
    weight=.0
    dark=.0
    for k in np.flatnonzero(dots>.045):
        dist=tree.ray_cast(origin,rays[k],scale)[3]
        weight+=dots[k]
        if dist is not None:dark+=dots[k]*(1-dist/scale)**1.34
    ao[i]=1.-dark/max(.1,weight)
for _ in range(2):
    src=np.zeros(len(p))
    count=np.zeros(len(p))
    for src_i,dst in zip(f.T,np.roll(f.T,-1,axis=0)):
        np.add.at(src,dst,ao[src_i])
        np.add.at(count,dst,1)
    ao=.723*ao+.277*src/np.maximum(1,count)
_,key=np.unique((p*40000).round().astype(int),axis=0,return_inverse=True)
key=key.ravel()
ao=(np.bincount(key,weights=ao)/np.bincount(key))[key]
height=.496*p[:,1]
angle=.5+np.arctan2(p[:,0],np.abs(p[:,2])+.002)/np.pi
# Skin and hair carry a stable local coordinate for a lacquer highlight.
units=np.column_stack([ao,kinds/16.,height,angle])
eye=kinds==3
units[eye,2]=.5+(p[eye,0]-np.sign(p[eye,0])*.03295)/.050
units[eye,3]=.5+(p[eye,1]-1.8264)/.052
hair=kinds==4
units[hair,2]=.5+p[hair,0]/.2
units[hair,3]=(p[hair,1]-1.82)/.16
units[kinds==9,3]=.5+p[kinds==9,0]/.58
# The skirt islands have an unused second UV channel. Bind the embroidered
# panel to the sculpt, with high precision through folds and duplicated seams.
# Preserve the source atlas and the existing cuff controls.
loom=uv2.copy()
g=kinds==1
loom[g,0]=p[g,0]+.5
loom[g,1]=p[g,1]*.5
# Shoulders, cuffs and hangings keep their width and strain weights. Move
# those two masks to B/A and use their spare half precision UVs for the
# curled relief at the armhole. Repeated bakes read the masks back from
# the same channels instead of interpreting the new UVs as sleeve weights.
prior=array_at(attr["COLOR_0"])/255. if "COLOR_0" in attr else None
for group in groups:
    if kinds[group[0]]!=0 or np.max(uv2[group,0])<.003:continue
    g=np.array(group)
    if prior is not None and round(16*prior[g[0],1])==11:
        units[g,2:]=prior[g,2:]
    else:
        units[g,2:]=uv2[g]
    units[g,1]=11/16.
    loom[g,0]=.5+p[g,0]/1.44
    loom[g,1]=p[g,1]*.5
# The embroidered shoes have their own scale and a long rounded toe.
# Normalize a pair locally so the small flower knots turn with each step.
for group in groups:
    if kinds[group[0]]!=0:continue
    g=np.array(group)
    if np.max(p[g,1])<.19 and np.min(np.abs(p[g,0]))>.068:
        units[g,1]=12/16.
        units[g,2]=p[g,1]/.18
        units[g,3]=.5+(np.abs(p[g,0])-.135)/.12
# Distal position along the final phalanx. Carry the polish with the
# finger, including fingertips bent around the parasol. Avoid wrist seams.
distal=array_at(attr['JOINTS_0'])[:,0]
tags=[gt["nodes"][k]["name"] for k in gt["skins"][0]["joints"]]
units[kinds==8,2:]=0.
for side,sign in [('Left',1),('Right',-1)]:
    for label in ('Index','Middle','Ring','Pinky','Thumb'):
        joint=tags.index(side+'Hand'+label+'3')
        g=np.flatnonzero((kinds==8)&(distal==joint))
        pts=p[g].astype(float)
        axis=np.linalg.svd(pts-pts.mean(0),full_matrices=False)[2][0]
        if axis@(pts.mean(0)-[sign*.681,1.595,.016])<0:axis=-axis
        u_tip=pts@axis
        units[g,2]=np.clip(1.-(u_tip.max()-u_tip)/.032,0.,1.)
        back=np.array([-.7*sign,.23,-.67] if label=='Thumb' else [0.,.0,-1.])
        units[g,3]=.5+.5*n[g]@back
buf[gt['accessors'][attr['TEXCOORD_1']]['bufferView']]=loom.astype('<f4').tobytes()
# Dedicated hem controls. The stock weights pull the silk to the thighs,
# shoulders and arm on alternating folds. Use a compact shoulder-to-hem
# grid. All duplicate vertices at UV seams use the same point in the grid.
def bind_veil():
    skin=gt['skins'][0]
    nodes=gt["nodes"]
    hips=nodes[skin["joints"][0]]
    assert hips["name"]=="Hips"
    inv_a=gt['accessors'][skin["inverseBindMatrices"]]
    ib=inv_a['bufferView']
    inv=np.frombuffer(buf[ib],dtype='<f4').reshape(-1,16)
    rot=np.array(hips["rotation"])
    rot[:3]*=-1
    tags=[nodes[k]["name"] for k in skin["joints"]]
    root=tags.index("VeilRow0_0") if "VeilRow0_0" in tags else len(tags)
    assert root==232 and len(tags) in (232,252)
    columns=5
    heights=[1.692,1.498,1.302,1.076]
    depths=[-.132,-.158,-.184,-.238]
    extra=[]
    for r,(h,d) in enumerate(zip(heights,depths)):
        for c in range(columns):
            rest=np.array([(c-2)*.133,h,d])
            local=(inv[0].reshape(4,4).T @ np.r_[rest,1.])[:3]
            label=f"VeilRow{r}_{c}"
            node=dict(name=label,translation=local.tolist(),rotation=rot.tolist())
            at=root+r*columns+c
            if at==len(skin['joints']):
                hips['children'].append(len(nodes))
                skin["joints"].append(len(nodes))
                nodes.append(node)
            else:
                assert tags[at]==label
                nodes[skin["joints"][at]]=node
            bind=np.eye(4)
            bind[:3,3]=-rest
            extra.append(bind.T.ravel())
    inv_a['count']=len(skin['joints'])
    assert inv_a['count']<=256
    buf[ib]=np.concatenate([inv[:root],extra]).astype('<f4').tobytes()
    joints=array_at(attr["JOINTS_0"]).copy()
    weights=array_at(attr["WEIGHTS_0"]).copy()
    head=tags.index("Head")
    for i in np.flatnonzero(kinds==9):
        x,y,z=p[i].astype(float)
        col=np.clip(x/.133+2.,.0,4.)
        lo=min(3,int(col))
        top=np.clip((y-1.692)/.146,.0,1.)
        top=top*top*(3.-2.*top)
        row=float(np.interp(-y,-np.array(heights),range(len(heights))))
        up=min(2,int(row))
        base=root+up*columns+lo
        du=col-lo
        dv=row-up
        if y>=1.692:
            joints[i]=[head,base,base+1,0]
            weights[i]=[top,(1.-top)*(1.-du),(1.-top)*du,0.]
        else:
            joints[i]=[base,base+1,base+columns,base+columns+1]
            weights[i]=[(1.-du)*(1.-dv),du*(1.-dv),(1.-du)*dv,du*dv]
    assert np.max(abs(weights[kinds==9].sum(axis=1)-1.)) < .00001
    for name,arr in [("JOINTS_0",joints),("WEIGHTS_0",weights)]:
        buf[gt["accessors"][attr[name]]["bufferView"]]=arr.tobytes()
    print("Veil pins",root,len(skin["joints"]),int((kinds==9).sum()))
bind_veil()
colors=np.rint(255*np.clip(units,0.,1.)).astype('u1')
if "COLOR_0" in attr:
    loc=gt["accessors"][attr["COLOR_0"]]
    buf[loc['bufferView']]=colors.tobytes()
else:
    attr["COLOR_0"]=len(gt["accessors"])
    gt["accessors"].append(dict(bufferView=len(buf),componentType=5121,count=len(p),
                                type="VEC4",normalized=True))
    gt["bufferViews"].append(dict(buffer=0, target=34962))
    buf.append(colors.tobytes())
out=bytearray()
for chunk,v in zip(buf,gt["bufferViews"]):
    v.update(byteOffset=len(out),byteLength=len(chunk))
    out.extend(chunk)
    out.extend(bytes(-len(out)%4))
gt["buffers"][0]["byteLength"]=len(out)
js=json.dumps(gt,ensure_ascii=False,separators=(',',':')).encode('utf-8')
js+=b' '*(-len(js)%4)
result=struct.pack('<4sIII4s', b'glTF',2,len(js)+len(out)+28,len(js),b'JSON')+js+struct.pack('<I4s',len(out),b'BIN\0')+out
if result!=blob:path.write_bytes(result)
print('Bridal silk',len(p),len(f),[round(float(q),2) for q in np.quantile(ao,[.0,.1,.5,.9,1.])])
