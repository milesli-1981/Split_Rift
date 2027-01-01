"""Build the bridal chest and the spectral wedding in the game's Y-up frame.
Run with Python 3 and numpy. Colours are stored per vertex. UV.x selects
the surface finish and UV.y carries the loose fabric weight for Godot.
Standalone glTF meshes can also be edited directly in Blender.
"""
from pathlib import Path
from math import tau, pi, sin, cos, exp, sqrt
import json
import struct
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "rift" / "models"
X, Y, Z = np.eye(3)
O = X * 0


def unit(v):
    return v / max(1e-9, np.linalg.norm(v))


def cubic(a, b, c, d, count=12):
    a, b, c, d = map(np.array, (a, b, c, d))
    return [a*(1-t)**3 + b*(3*t*(1-t)**2) + c*(3*t*t*(1-t)) + d*t**3
            for t in np.linspace(0, 1, count+1)]


def cycle(n):
    return [tau*i/n for i in range(n)]


def rgba(c):
    return np.array([round((v/255)**2.2*255) for v in bytes.fromhex(c)]+[255])


def write(filename, parts):
    buf = bytearray()
    desc = dict(asset=dict(version="2.0", generator="Split Rift / Wedding"),
                scene=0, scenes=[dict(name=filename,nodes=list(range(len(parts))))],
                nodes=[],meshes=[],bufferViews=[],accessors=[],
                materials=[dict(name="Embroidered", doubleSided=True,
                                pbrMetallicRoughness=dict(roughnessFactor=.52, metallicFactor=.06))])
    def attach(values, dtype, code, width, kind, bounds=False):
        v = np.array(values,dtype=dtype).reshape(-1,width)
        index = len(desc["accessors"])
        acc = dict(bufferView=index,componentType=code,count=len(v),type=kind)
        if bounds:
            acc.update(min=v.min(0).tolist(), max=v.max(0).tolist())
        if code==5121: acc["normalized"]=True
        desc["accessors"].append(acc)
        desc["bufferViews"].append(dict(buffer=0, byteOffset=len(buf),byteLength=v.nbytes))
        buf.extend(v.tobytes())
        buf.extend(bytes(-len(buf)%4))
        return index
    for key, m in parts.items():
        pos = np.array(m.v)
        idx = np.array(m.i,dtype=int)
        a,b,c = (pos[idx[:,k]] for k in range(3))
        n = np.cross(b-a,c-a)
        ok = np.linalg.norm(n,axis=1)>1.e-11
        idx,n = idx[ok],n[ok]
        norm = np.zeros_like(pos)
        for k in range(3): np.add.at(norm, idx[:,k], n)
        norm /= np.maximum(1.e-11,np.linalg.norm(norm,axis=1)[:,None])
        used, idx = np.unique(idx.reshape(-1),return_inverse=True)
        attr = dict(POSITION=attach(pos[used],'<f4',5126,3,"VEC3",True),
                    NORMAL=attach(norm[used],'<f4',5126,3,"VEC3"),
                    COLOR_0=attach(np.asarray(m.colors)[used],'u1',5121,4,"VEC4"),
                    TEXCOORD_0=attach(np.asarray(m.uv)[used],'<f4',5126,2,"VEC2"))
        if hasattr(m,"thread"):
            attr['TEXCOORD_1']=attach([m.thread.get(i,(0.,0.)) for i in used],'<f4',5126,2,"VEC2")
        ind = attach(idx,'<u4',5125,1,"SCALAR")
        desc['nodes'].append(dict(name=key,mesh=len(desc['meshes'])))
        desc['meshes'].append(dict(name=key,primitives=[dict(attributes=attr,indices=ind,material=0)]))
        print(key,len(used),len(idx)//3)
    desc["buffers"]=[dict(byteLength=len(buf))]
    h = json.dumps(desc,separators=(',',':')).encode('utf-8')
    h += b' '*(-len(h)%4)
    path = ASSETS/(filename+'.glb')
    path.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(h)+len(buf),len(h),0x4e4f534a)
                     +h+struct.pack('<I4s',len(buf),b'BIN\0')+buf)


class Mesh:
    def __init__(self):
        self.v, self.i, self.colors, self.uv = [], [], [], []

    def row(self,p,color,finish=0,w=0):
        pts=np.array(p,dtype=float)
        n=len(pts)
        k=len(self.v)
        self.v.extend(pts)
        self.colors.extend([rgba(color)]*n if isinstance(color,str) else color)
        self.uv.extend([(finish,w(p) if callable(w) else w) for p in pts])
        return np.arange(k,k+n)

    def connect(self,lo,hi,wrap=True,back=False):
        n=len(lo)
        assert n==len(hi)
        if back: lo,hi=hi,lo
        for i in range(n if wrap else n-1):
            j=(i+1)%n
            self.i.extend(((lo[i],lo[j],hi[j]),(lo[i],hi[j],hi[i])))

    def skin(self,rows,c,mat=0,w=0,wrap=True,back=False):
        last=None
        for pts in rows:
            now=self.row(pts,c,mat,w)
            if last is not None: self.connect(last,now,wrap,back)
            last=now

    def fill(self,rim,c,mat=0,w=0,back=False,center=None):
        if center is None:center=np.mean(rim,axis=0)
        k=self.row([center]+list(rim),c,mat,w)
        for a,b in zip(k[1:],np.roll(k[1:],-1)):
            self.i.append((k[0],b,a) if back else (k[0],a,b))

    def coin(self,pts,deep,c,mat=0,w=0):
        base=np.array(pts)
        cap=base+np.array(deep)
        self.skin([base,cap],c,mat,w)
        self.fill(base,c,mat,w,True)
        self.fill(cap,c,mat,w)

    def band(self,path,r,c,mat=0,w=0,n=7,ends=True):
        line=np.array(path)
        radial=None
        rows=[]
        for j,p in enumerate(line):
            t=unit(line[min(j+1,len(line)-1)]-line[max(0,j-1)])
            if radial is None: radial=Y if abs(t[1])<.95 else X
            radial=unit(radial-np.dot(radial,t)*t)
            right=np.cross(t,radial)
            width=r(j/(len(line)-1)) if callable(r) else r
            rows.append([p+width*(radial*cos(a)+right*sin(a)) for a in cycle(n)])
        self.skin(rows,c,mat,w)
        if ends:
            self.fill(rows[0],c,mat,w,True)
            self.fill(rows[-1],c,mat,w)

    def form(self,at,rings,c,mat=0,w=0,n=16,seal=True,details=None):
        rings_out=[]
        for i,s in enumerate(rings):
            y,r=s[:2]
            z=s[2] if len(s)>2 else r
            center=np.asarray(at)+Y*y+(np.asarray(s[3]) if len(s)>3 else O)
            rings_out.append([center+(X*r*cos(a)-Z*z*sin(a))*(details(i,a) if details else 1.) for a in cycle(n)])
        self.skin(rings_out,c,mat,w)
        if seal:
            self.fill(rings_out[0],c,mat,w,True)
            self.fill(rings_out[-1],c,mat,w)

    def bead(self,at,r,c,mat=0,w=0,n=10,k=6):
        s=np.broadcast_to(r,(3,))
        self.form(at,[(s[1]*sin(a),s[0]*cos(a),s[2]*cos(a)) for a in np.linspace(-1.546,1.546,k+1)],c,mat,w,n)


# Matte silk, brass, wood, lamps, underworld light, porcelain, ink, brocade.
SILK, GOLD, WOOD, LIGHT, GHOST, PAPER, INK, EMB = range(8)
BRASS, HI, SHADE = "c48a48","eed298","774325"

def chest():
    # The cover closes towards +Z. Both long side cheeks are almost
    # straight at the two hinge mortises. The head is wider than the foot.
    block, panel, pin, twine = Mesh(), Mesh(), Mesh(), Mesh()
    # Long cedar sidewalls, broad at the head, drawn in at the foot.
    # Finish 8 is the joint, 9 the knotted ribbon, 10/11 paper and seal.
    rim = np.array([(.111,-.5),(.136,-.478),(.204,.248),(.209,.372),
                    (.195,.447),(.165,.493),(.128,.5),(-.128,.5),
                    (-.165,.493),(-.195,.447),(-.209,.372),(-.204,.248),
                    (-.136,-.478),(-.111,-.5)])
    def ring(k,z):
        return np.c_[rim*(1-k/.176,1-k/.471),np.full(len(rim),z)]
    # Rolled shoulders, hollow black lining, gilded rebate and a deep well.
    block.skin([ring(.019,-.191),ring(-.011,-.182),ring(-.011,-.154),ring(.008,-.132),ring(0,.026),ring(.004,.043)],"813d26",WOOD)
    block.fill(ring(.019,-.191),"46202a",WOOD,back=True)
    block.skin([ring(-.012,-.167),ring(-.012,-.154)],"d79b51",GOLD)
    block.skin([ring(-.004,.021),ring(-.006,.044)],"57aaa1",8)
    block.skin([ring(.004,.043),ring(.008,.047),ring(.017,.047),ring(.021,.042)],BRASS,GOLD)
    block.skin([ring(.021,.042),ring(.027,.021),ring(.035,-.101)],"57221b",WOOD)
    block.fill(ring(.035,-.101),"200e16",INK)
    block.skin([ring(.037,-.095),ring(.043,-.082),ring(.048,-.082)],"913529",GOLD)
    block.fill(ring(.048,-.081),"351325",GHOST)
    # Two projecting courses and a rounded crown. Keep the underside
    # flat where it meets the hinge housing and the raised copper rail.
    panel.skin([ring(.006,.049),ring(-.014,.055),ring(-.016,.082),ring(.0,.093),ring(.018,.11),ring(.03,.113)],"ae5a31",WOOD)
    panel.skin([ring(-.0145,.054),ring(-.0148,.061)],"e6ae57",GOLD)
    panel.fill(ring(.006,.049),"813620",WOOD,back=True)
    def crown(x):
        return .069*max(.0,1.-(x/.187)**2)
    # Deliberately separate the lid's sloping planes from the iron fittings.
    outer=ring(.03,.113)[:7]
    rows=[]
    for f in np.linspace(-1,1,21):
        rows.append([(f*x,y,z) for x,y,z in outer])
    panel.skin(rows,"a65732",WOOD,wrap=False,back=True)
    for idx in (0,-1):
        edge=[row[idx] for row in rows]
        panel.skin([edge,[(x,y,.103) for x,y,z in edge]],"79402c",WOOD,wrap=False,back=idx==0)
    panel.skin([ring(.018,.048),ring(.025,.046),ring(.033,.046)],"d4a064",GOLD,back=True)
    for k,z,rad,col in [(.014,.106,.0027,HI),(.021,.111,.0017,SHADE)]:
        ring_pts=ring(k,z)
        panel.band([*ring_pts,ring_pts[0]],rad,col,GOLD,n=5,ends=False)
    # A peony clasp, riveted scallops and pin. The moving latch clears
    # the edge before the weight of the cover turns over on the hinges.
    for s in (-1,1):
        for head in (-1,1):
            pts=[]
            for a in np.linspace(.0,pi*.5,24):
                radius=.102+.011*cos(12.*a)
                u,v=radius*cos(a),radius*sin(a)
                xx=.096-u+v*(.481 if head==1 else .054)
                yy=.469-v-.12*u
                pts.append((s*xx,head*yy,.112))
            pts.extend([(s*.088,head*.48,.112),(s*(.125 if head>0 else .118),head*.454,.112)])
            pts=np.array(pts)
            panel.coin(pts, Z*.007,BRASS,GOLD)
            panel.band(pts[:24]+Z*.007,.0023,HI,GOLD,n=5)
            for u,v in [(.0,.0),(-.055,.018),(.012,.065)]:
                panel.bead((s*(.084+u),head*(.444-v),.12),.0076,HI,GOLD,n=7,k=4)
            base_y=.419 if head>0 else -.416
            for jj,scale in enumerate([.044,.047]):
                yy=base_y+(jj-.5)*.083
                xx=.174-.13*(yy-.417) if head>0 else .145+.072*(yy+.417)
                block.band([(s*xx,yy,-.117),(s*(xx+.001),yy,.041)],.009,BRASS,GOLD,n=6)
            for i in range(3):
                yy=base_y+(.01 if i==1 else 0)
                xx=.174 if head>0 else .144
                block.bead((s*xx,yy,.005-.052*i),(.013,.043,.036),BRASS,GOLD,n=8,k=4)
                block.bead((s*(xx+.013),yy,.005-.052*i),.007,HI,GOLD,n=7,k=4)
        y=.104+s*.257
        xx=-.173-.069*y
        block.band([(xx,y-.062,.048),(xx,y+.062,.048)],.012,BRASS,GOLD,n=9)
        for f in [-1,1]:
            panel.band([(xx,y+f*.044,.048),(xx,y+f*.068,.048)],.015,HI,GOLD,n=9)
        for y0,z in [(.019,.109),(.025,.108)]:
            panel.band([(s*.016,.111+y0,z),(s*.17,.111+y0,z)],.006,SHADE,GOLD)
    # Intricate iron-burnt river: curves branch off and join the trunk.
    curves=[
      ((.004,.414),(.066,.337),(-.065,.372),(-.027,.309)),
      ((-.027,.309),(.039,.245),(-.107,.253),(.024,.143)),
      ((.019,.35),(-.102,.304),(.009,.253),(-.049,.224)),
      ((-.049,.224),(-.083,.194),(-.04,.185),(.021,.157)),
      ((-.015,.073),(.133,-.018),(-.126,-.037),(-.035,-.124)),
      ((-.035,-.124),(.017,-.187),(.114,-.233),(-.024,-.297)),
      ((-.024,-.297),(-.074,-.313),(-.006,-.371),(.011,-.399)),
      ((.012,.067),(.087,-.026),(-.11,-.029),(-.083,-.141)),
      ((-.083,-.141),(-.06,-.213),(.018,-.191),(.031,-.253)),
      ((.041,-.12),(-.074,-.093),(.111,-.188),(.066,-.244)),
      ((.066,-.244),(.015,-.319),(-.087,-.26),(-.069,-.368))]
    for j,segment in enumerate(curves):
        ribbon=np.array([(*v,.1131) for v in cubic(*segment,18)])
        panel.band(ribbon,lambda x:(.0063 if j in (1,4,5) else .0038)*(.1+.9*sin(pi*x)),"54270f",INK,n=5)
        panel.band(ribbon+X*.004,lambda x:.0019*(.09+.91*sin(pi*x)),HI,GOLD,n=4)
    for zz,size,tone in [(.115,.086,SHADE),(.12,.079,BRASS)]:
        scallop=[(size*cos(a)*(1+.12*cos(a*6)),.127+size*sin(a)*(1+.12*cos(a*6)),zz) for a in cycle(60)]
        panel.coin(scallop,.005*Z,tone,GOLD)
        panel.band(scallop+[scallop[0]],.0024,HI,GOLD,n=5)
    for a in cycle(6):
        panel.bead((.062*cos(a),.127+.062*sin(a),.126),.0067,HI,GOLD,n=6,k=4)
    pin.bead((0,.127,.144),(.032,.04,.024),HI,GOLD)
    pin.band([(0,.127,.146),(.142,.127,.141),(.191,.127,.079),(.189,.127,-.02)],.0095,BRASS,GOLD,n=9)
    pin.bead((.19,.127,.0),.017,HI,GOLD,n=8,k=4)
    # Two red bands around each end. They split at the actual joint.
    for y,x in ((.362,.211),(-.366,.147)):
        for side in (-1,1):
            block.skin([[(side*x,y+v,-.178),(side*x,y+v,.021)] for v in (-.021,.021)],
                       "af201b",9,wrap=False)
            block.bead((side*(x+.001),y,-.077),(.016,.039,.037),BRASS,GOLD,n=10,k=5)
        panel.skin([[(s*x,y+v,.122) for s in np.linspace(-.98,.98,27)] for v in (-.019,.019)],
                   "cb2115",9,wrap=False)
        for v in (-.017,.017):
            panel.band([(s*x,y+v,.122) for s in np.linspace(-.985,.985,28)],.0028,HI,GOLD,n=5)
        for side in (-1,1):
            panel.skin([[(side*x*.98,y+v,.122),(side*(x+.011),y+v,.078),(side*(x+.011),y+v,.064)] for v in (-.019,.019)],
                       "bf2419",9,wrap=False)
    # Talisman hanging down from the clasp, with a suspended ink seal
    # and a diagonally cut free end. The strokes are geometry so that
    # even the engraved close-up needs no external font or decal.
    def strip(x,y,ink=.0):
        return (x-.064*y,y,.126+ink+.043*max(.0,(-y-.205)/.132)**2)
    panel.skin([[strip(x,y+x*.137*max(.0,-y*3.)) for x in np.linspace(-.057,.057,8)]
                for y in np.linspace(.076,-.313,23)],"f5c96e",10,wrap=False,back=True)
    for side in (-1,1):
        panel.band([strip(.048*side,y,.001) for y in np.linspace(.07,-.286,28)],.0026,"981824",11,n=4)
    marks=[
        [(-.036,.032),(-.019,.003),(-.006,.027),(.014,.006),(.039,.031)],
        [(.0,.035),(-.002,-.088),(-.031,-.114),(.033,-.085)],
        [(-.035,-.039),(.036,-.028),(-.026,-.071),(.013,-.071)],
        [(.011,-.068),(.0,-.183),(.035,-.124),(-.034,-.147),(-.008,-.201)],
        [(-.032,-.121),(.03,-.166),(.019,-.191)],
        [(-.026,-.222),(.031,-.218),(.026,-.27),(-.026,-.274),(-.026,-.222)],
        [(-.012,-.235),(.016,-.234),(.0,-.249),(.012,-.258),(-.012,-.258)]]
    for seq in marks:
        pts=[strip(x,y,.0032) for x,y in seq]
        panel.band(pts,.0046,"a1171a",11,n=5)
    for mesh in (panel,pin):
        v=np.asarray(mesh.v)
        v[:,2]+=np.clip((v[:,2]-.087)/.022,0,1)*np.array([crown(p[0]) for p in v])
        mesh.v=list(v)
    # A small lacquered paper face rises from the lining. These three
    # finishes sink behind the black floor when the offering is sealed.
    def porcelain(x,y):
        return np.array([x*(.92+.135*y)*.101,.145+y*.129,
                         -.010-.061*(x*x+y*y)+.011*exp(-64*x*x-21*(y+.16)**2)])
    circle=np.linspace(0,tau,39,endpoint=False)
    features=[[porcelain(d*cos(a),d*sin(a)) for a in circle] for d in np.linspace(.002,1.,13)]
    block.skin(features,"e2e5cf",12,back=True)
    for side in (-1,1):
        for eye in (True,False):
            coords=[]
            for v in np.linspace(0,1,18):
                u=.121+.736*v
                tall=.082+.155*v-.137*sin(pi*v) if eye else .412+.121*v-.16*v*v
                coords.append(porcelain(side*u,tall)+Z*.0027)
            block.band(coords,lambda v:(.0053 if eye else .0031)*(.12+.88*sin(pi*v)),
                       "1c1021",13,n=5)
        block.band([porcelain(side*(.63+.037*sin(6*v)),.061-.44*v)+Z*.003 for v in np.linspace(0,1,15)],
                   lambda v:.0026*(1.-.94*v),"971127",13,n=4)
        # Ink from the sideburns runs into the wood.
        for j in range(3):
            strand=cubic((side*.091,.193,-.056),(side*(.14-.009*j),.06,-.031),
                         (side*(-.024+.044*j),-.069,-.04),(side*(.036+.018*j),-.311+j*.05,-.076),26)
            block.band(strand,lambda v:.0052*(1.-v*.94),"518981" if j==1 else "17141b",14,n=5)
    block.bead(porcelain(0,.657)+Z*.002,(.008,.016,.004),"ac1320",13,n=8,k=4)
    block.bead(porcelain(0,-.58)+Z*.005,(.019,.006,.005),"951122",13,n=9,k=5)
    # Hanger and eye through the cord.
    for offset,radius in [(0,.068),(.097,.044)]:
        path=[(.89*radius*cos(a) if offset==0 else 0,.5+offset+radius*sin(a),
               -.036+(0 if offset==0 else radius*cos(a))) for a in np.linspace(0,tau,29)]
        block.band(path,.014 if offset==0 else .016,BRASS,GOLD,n=8)
    # A tied knot at the head. Short ends lag behind the moving box.
    for side in (-1,1):
        tie=cubic((.0,.55,-.02),(.17*side,.639,-.002),(.132*side,.495,.011),(.0,.54,.018),16)
        block.band(tie,.019,"cf2216",9,n=7)
        cut=cubic((.02*side,.54,.0),(.221*side,.491,.0),(.30*side,.419,.018),(.264*side,.254,.033),24)
        block.skin([[p+X*w*.023 for w in (-1,1)] for p in cut],"dc2b17",9,
                   w=lambda p:max(.0,(.505-p[1])/.251),wrap=False)
    block.bead((0,.551,.019),.032,HI,GOLD,n=10,k=6)
    for i in range(3):
        twine.band([(.017*cos(tau*(i/3+u*2.9)),u,.017*sin(tau*(i/3+u*2.9))) for u in np.linspace(0,1,49)],
                   .018,["78191d","c93222","8b1a23"][i],SILK,n=6)
        for y in (.053,.932):
            twine.band([(.038*cos(a),y+.034*a/tau,.038*sin(a)) for a in np.linspace(0,tau*1.66,26)],
                       .011,"831625",SILK,n=6)
    write("wedding_chest",dict(Casket=block,Cover=panel,Clasp=pin,Braid=twine))

BONE, VERMILION, COPPER, NIGHT = "fff0d6","bd1923","c16236","1e1825"

def lantern(m,o,r,pale=False):
    # Folded lantern paper and the alternating hard ribs of its cage.
    color="ff8740" if not pale else "a3efdb"
    m.form(o,[(h*r,q*r) for h,q in [(-1.04,.57),(-.83,.83),(-.54,.992),(.56,.986),(.85,.87),(1.04,.57)]],
            color,LIGHT,n=12)
    for a in cycle(6):
        n=X*cos(a)-Z*sin(a)
        m.band([o+r*(n*q+Y*h) for h,q in [(-1,.578),(-.55,1),(.5,1),(.9,.831),(1,.59)]],r*.039,"913424",GOLD,n=4)
    for s in (-1,1):
        m.form(o,[(h*r*s,q*r) for h,q in [(1.,.716),(1.12,.69),(1.16,.49),(1.29,.35)]][::s],BRASS,GOLD,n=10)
    m.band([o+Y*1.21*r,o+Y*r*1.88],r*.049,HI,GOLD,n=5)
    m.band([o-Y*1.23*r,o-Y*r*1.77,o-Y*r*2.58],lambda t:r*(.081+.091*t),"e82f20",SILK,.25,n=5)
    m.bead(o-Y*r*1.6,r*.174,HI,GOLD,n=6,k=3)


def ribbon(m,guide,scale,color,finish,wind,fray=.0):
    # A tapered flat silk strip with its own wind weight.
    rows=[]
    tangent=X
    for j,p in enumerate(guide):
        u=j/(len(guide)-1)
        along=unit(guide[min(j+1,len(guide)-1)]-guide[max(j-1,0)])
        tangent=unit(tangent-np.dot(tangent,along)*along)
        w=scale*(.43+.55*sin(pi*(.06+.82*u)))*(1.-.84*u**9)
        rot=sin(u*6.94)*.764
        axis=tangent*cos(rot)+np.cross(tangent,along)*sin(rot)
        edge=p-w*axis
        end=p+w*axis+along*fray*u**7
        now=m.row([edge,p+Z*.005,end],color,finish,.17+wind*u)
        if rows:m.connect(rows[-1],now,False)
        rows.append(now)


def escort(job):
    # Feet dissolve into the wake, the masks and hands stay rigid.
    m=Mesh()
    bearer=job=="Porter"
    herald=job=="Standard"
    colors={"Porter":("3e2330","862521"),"Standard":("421d2a","ad2924"),
            "Lantern":("5c2936","ba3325"),"Veil":("333143","922a32")}
    coat,lapel=colors[job]
    def hem(p):return (.78*max(0,1.-p[1]/.99)**1.58)
    def pleats(j,a):return 1.+(.068*cos(9*a+.42*j)+.041*cos(4*a-.18*j))*max(0,1-j/9)
    # Lifted heels, split red lining, a hollow hem that recedes into mist.
    levels=[(-.035,.226,.118,Z*-.256),(.107,.229,.153,Z*-.117),
            (.314,.214,.164,Z*-.026),(.577,.173,.117),
            (.638,.145,.11),(.782,.203,.136),(.869,.21,.096),(.935,.096,.095)]
    m.form(O,levels,coat,SILK,hem,n=24,details=pleats)
    m.form(O,[(.54,.195,.127),(.574,.18,.126),(.622,.158,.116)],lapel,EMB,n=18)
    m.form(O,[(.55,.19,.132),(.565,.19,.132)],BRASS,GOLD,n=15)
    for side in [-1,1]:
        m.skin([[(side*x,y,z),(side*(x-.046),y,z+.006)] for x,y,z in
                [(.123,.926,.085),(.065,.83,.138),(.007,.739,.138),(-.126,.612,.082)]],lapel,EMB,0,False)
        m.band([(side*.127,.911,.09),(side*.048,.822,.142),(-side*.117,.63,.087)],.0067,HI,GOLD,n=5)
        ribbon(m,cubic((side*.071,.576,.104),(side*.086,.437,.154),(side*.16,.058,.22),(side*.204,-.104,-.293)),.053,lapel,EMB,.85,.037)
        # A bent elbow, broad floating sleeve and an unlit recess at each wrist.
        active=side==1 or bearer
        reach=.326 if active else .11
        fist=np.array((side*(.287 if not bearer else .207),(.808 if not herald else .941) if active else .492,reach))
        wrist=fist-Z*.064
        elbow=np.array([side*.304,.648 if active else .605,-.044])
        shoulder=np.array([side*.159,.839,0])
        rows=[]
        for center,rx,up,down,offset in [
            (shoulder,.071,.083,.143,.0), (elbow*.61+shoulder*.39,.087,.12,.191,-.035),
            (elbow,.114,.128,.234,-.06),(wrist*.63+elbow*.37,.099,.084,.391,-.058),
            (wrist,.078,.032,.438,-.032)]:
            rows.append([center+X*(rx*cos(a)) + Y*((up if sin(a)>0 else down)*sin(a))+
                Z*(offset+(.018*sin(5.*a)))*max(0,-sin(a)) for a in cycle(11)])
        m.skin(rows,lapel if not bearer else coat,SILK,hem)
        m.fill(rows[-1],NIGHT,INK,hem)
        m.band([*rows[-1],rows[-1][0]],.009,BRASS,GOLD,hem,n=4)
        m.bead(fist,(.035,.046,.057),BONE,PAPER,n=7,k=4)
        m.band([wrist,fist],.029,BONE,PAPER,n=6)
    # Hair, oval paper mask, narrow painted eyes and cinnabar mark.
    m.bead((0,1.013,-.012),(.145,.17,.128),NIGHT,INK,n=12,k=7)
    m.form((0,1.025,.083),[(-.133,.035,.038),(-.083,.085,.077),(.0,.108,.084),(.072,.102,.082),(.119,.047,.056)],
           "eddfce" if not bearer else "c5b49f",PAPER,n=14)
    for side in [-1,1]:
        m.band([(side*.015,1.03,.17),(side*.048,1.025,.162),(side*.084,1.044,.14)],.0078,"48151c",INK,n=5)
        m.bead((side*.058,.995,.15),(.011,.007,.009),"bf372d",INK,n=6,k=3)
        ribbon(m,cubic((side*.123,1.109,.008),(side*.18,.925,.074),
                  (side*.158,.814,-.1),(side*.271,.569,-.28)),.043,coat,SILK,.57)
    m.bead((0,1.071,.169),(.009,.026,.008),"cb2129",LIGHT,n=6,k=4)
    m.bead((0,.957,.151),(.018,.008,.009),"841725",INK,n=6,k=3)
    if bearer:
        m.form(O,[(1.06,.145),(1.08,.256),(1.136,.161),(1.257,.059)],"251921",SILK)
        m.form(O,[(1.072,.263),(1.093,.245)],BRASS,GOLD)
        m.bead((0,1.251,0),.046,VERMILION,EMB,n=7,k=4)
    elif herald:
        m.form(O,[(1.1,.159,.114),(1.164,.145,.121),(1.39,.105,.09),(1.461,.058,.051)],"171520",INK,n=9)
        m.form(O,[(1.118,.156,.134),(1.158,.156,.139)],BRASS,GOLD,n=9)
        m.bead((0,1.271,.097),(.03,.051,.012),"ed4233",LIGHT,n=7,k=4)
    else:
        m.bead((0,1.168,-.044),(.09,.094,.097),NIGHT,INK,n=10,k=5)
        m.band([(-.214,1.132,0),(.21,1.171,0)],.01,HI,GOLD,n=6)
        for i in range(5):
            m.bead((-.112+.048*cos(i*tau/5),1.134+.05*sin(i*tau/5),.076),.041,VERMILION,EMB,n=6,k=4)
        m.bead((-.109,1.129,.111),.021,HI,GOLD,n=6,k=4)
    if job=="Lantern":
        m.band([(.28,.804,.316),(.454,.911,.511)],.014,BRASS,GOLD,n=6)
        lantern(m,np.array((.446,.722,.51)),.107)
    if herald:
        m.band([(.29,.163,.324),(.29,1.829,.324)],.015,BRASS,GOLD,n=7)
        m.band([(.09,1.733,.322),(.55,1.733,.322)],.016,HI,GOLD,n=6)
        m.bead((.29,1.818,.324),(.061,.084,.053),HI,GOLD,n=8,k=4)
        # Split ceremonial streamer with a phoenix-eye motif, no text.
        for j in range(3):
            x=.29+.146*(j-1)
            w=[.014,.0,.027][j]
            ribbon(m,cubic((x,1.717,.338),(x+.041,1.59,.397),(x+.118,1.233,.333),(x+.286,1.093+w,.22)),
                   .046 if j!=1 else .113,lapel,EMB,.32,.07)
        m.bead((.356,1.468,.379),(.046,.111,.017),HI,GOLD,.25,n=7,k=4)
    return m

def china(m,focus,r,shade):
    # Thin curved petals overlap around one polished centre.
    for ring,n in enumerate((8,6)):
        for i in range(n):
            a=(i+.47*ring)*tau/n+.028*sin(3.32*i)
            vec=X*cos(a)+Y*sin(a)
            side=-X*sin(a)+Y*cos(a)
            petals=[]
            edge=[]
            for j in range(7):
                v=j/6
                w=(.071+.053*ring+.323*sin(pi*v)**.648)*(.984 if not ring else .81)
                row=[]
                for h in range(-2,3):
                    s=h*.5
                    forward=.875*v+.067-.109*s*s*v+.089*(1.-v)+.048*v*sin(4.31*i)
                    up=.046+ring*.155+.233*v*v+.147*s*s+.058*s-.084*sin(v*4.2)+.047*sin(i*1.13+v*.59)
                    reach=1.-.316*ring
                    row.append(focus+(vec*forward*reach+side*(w*s+.08*sin(v*3.))+Z*up)*r)
                petals.append(row)
            m.skin(petals,shade[ring],EMB,wrap=False,back=True)
            edge=petals[-1]+[row[-1] for row in reversed(petals[2:-1])]
            m.band(edge,(.0067 if r<.1 else .014)*r,shade[2],GOLD,n=4)
    m.bead(focus+Z*(r*.377),(r*.234,r*.208,r*.125),BRASS,GOLD,n=12,k=5)
    if r<.1:
        m.bead(focus+Z*(r*.488),(r*.196,r*.187,r*.177),"b21b13",EMB,n=14,k=7)
        m.bead(focus+(Z*.638-X*.049+Y*.05)*r,r*.031,HI,GOLD,n=6,k=4)
    for a in cycle(7):
        m.bead(focus+r*(.305*X*cos(a)+.284*Y*sin(a)+.398*Z),r*.061,BRASS,GOLD,n=6,k=3)


def gilt_blossom(m,focus,r):
    """Two tiers of raised petals around a coral bead, on the hairpin."""
    for rank,count in enumerate((8,5)):
        for i in range(count):
            a=tau*(i+.077+.417*rank)/count+.063*sin(i*4.16)
            tangent=X*cos(a)+Y*sin(a)
            normal=-X*sin(a)+Y*cos(a)
            length=(1.-.27*rank)*(1.+.105*sin(i*5.211))*(1.-.082*cos(a))
            # The stalk stays in shadow, the upper third catches the key.
            base=rgba("672115" if rank==0 else "993314")
            body=rgba(("c44928","983325")[i%2] if not rank else "db784b")
            tip=rgba("ffcb87" if rank==1 else "eb7a42")
            last=None
            arc=[]
            for j in range(10):
                u=j/9.
                width=(.015+(.286 if rank==0 else .228)*sin(pi*u**1.194)**.584)
                chord=[]
                colors=[]
                for q in range(-3,4):
                    t=q/3.
                    s=.144+length*(.902*u-.067*abs(t)*u**6-.056*t*t*u)
                    bulge=.087+.143*rank+.062*sin(3.16*i)
                    bulge+=.157*(1.-t*t)*sin(pi*u*.87)**.96+.112*u**3+.071*t*u
                    v=t*width+.058*sin((.61+.42*rank)*pi*u)
                    chord.append(focus+r*(tangent*s+normal*v+Z*bulge))
                    dye=base+(body-base)*min(1.,1.48*u)
                    dye+=(tip-body)*(.86*u**4+.384*max(.0,t)*u)
                    dye[:3]*=(1.-.56*pow(abs(t),3))*(.476+.619*u)
                    colors.append(np.rint(dye.clip(0,255)))
                now=m.row(chord,colors,EMB)
                if last is not None:m.connect(last,now,False,True)
                last=now
                arc.append(chord[-1])
            m.band(arc[2:]+chord[-2:1:-1],.0062*r,"db8245",GOLD,n=4)
    # Rounded seat and small reflection bead at the upper-left edge.
    m.bead(focus+Z*(r*.421),(r*.285,r*.258,r*.171),"f5af57",GOLD,n=16,k=7)
    m.bead(focus+Z*(r*.498),(r*.231,r*.224,r*.197),"da341d",EMB,n=18,k=9)
    m.bead(focus+(Z*.677-X*.067+Y*.057)*r,r*.027,"fff2ad",GOLD,n=7,k=4)


def jewelry():
    crown,drop,fringe,knot,bangs=Mesh(),Mesh(),Mesh(),Mesh(),Mesh()
    # Only the tiny strands below the hairpin pivot in the wind.
    for s in [-1,1]:
        origin=np.array([s*.041,.016,-.024])
        target=np.array([s*-.042,.009,-.067])
        if s==1:target=np.array([-.068,.032,-.039])
        crown.band([origin,target],.0018,BRASS,GOLD,n=7)
        crown.bead(target,.0041,HI,GOLD,n=7,k=4)
    for a in [1.73,1.985,2.36,2.71,2.99,3.43,3.89,4.19]:
        s=np.array([cos(a),sin(a),0.])
        point=s*(.039+.013*sin(a*6.)**2)-Z*.015
        crown.band([O,point],.00126,BRASS,GOLD,n=5)
        crown.bead(point,.00265,HI,GOLD,n=7,k=4)
    gilt_blossom(crown,O,.0399)
    gilt_blossom(crown,(-.029*X+.029*Y-.021*Z),.015)
    china(knot,O,.0301,["ae4b22","e58031","ffbd67"])
    for s in [-1,1]:
        knot.band([.012*s*X-Y*.014,.029*s*X-Y*.022-Z*.018],.0027,BRASS,GOLD,n=7)
    # Two strands of dyed cord loop through the clasp. The brass star
    # carries their weight, leaving a thin loose tassel below the crossbar.
    for s in [-1,1]:
        origin=O+X*.0057*s
        end=origin-Y*.092
        fringe.band([origin,end],.00179,"b5221c",EMB,n=7)
        fringe.bead(end,.0032,VERMILION,EMB,n=7,k=5)
        for y in [.046,.063,.092]:
            fringe.bead(origin-Y*y,.0026,HI,GOLD,n=6,k=4)
    for y in [.046,.063,.092]:
        fringe.band([-.0112*X-Y*y,.0112*X-Y*y],.00109,BRASS,GOLD,n=6)
    fringe.band([-Y*.088,-Y*.142],.00136,"a51a20",EMB,n=7)
    star=[]
    for k in range(12):
        phi=pi*.5+pi*k/6.
        star.append(-Y*.104+Z*.003+(cos(phi)*X+sin(phi)*Y)*(.0084 if k%2==0 else .0046))
    fringe.coin(star,Z*.00137,HI,GOLD)
    fringe.bead(-Y*.104+Z*.006,.00291,VERMILION,EMB,n=8,k=4)
    fringe.bead(-Y*.138,(.00215,.0061,.00215),"aa1719",EMB,n=8,k=4)
    drop.bead(O,.0042,VERMILION,EMB,n=9,k=5)
    drop.band([O,-Y*.098],.00124,"94131a",EMB,n=7)
    for y in [.008,.016,.026,.041,.056,.074,.097]:
        drop.bead(-Y*y,.00238 if y<.061 else .00187,BRASS,GOLD,n=7,k=5)
    china(drop,-Y*.042,.0141,["a6201b","d6342a","eda663"])
    drop.bead(-Y*.091,(.0034,.0101,.0034),VERMILION,EMB,n=7,k=6)
    for delta in [-.002,0.,.002]:
        drop.band([Y*(-.086)+X*delta,Y*(-.106)+X*delta*1.38],
                  lambda u:.0011*(1.-.45*u),"c92919",EMB,n=5)
    # Leave two locks unpinned at her temples. These coordinates are in
    # the sculpt's rest frame, before the head is rotated.
    for s in [-1,1]:
        for j in [0,1]:
            tip=np.array([s*(.072+j*.004),1.815-j*.012,.068-j*.004])
            top=np.array([s*.032,1.915,.124])
            middle=np.array([s*(.065+.005*j),1.856+.003*j,.103+.006*j])
            path=cubic(top,[s*.049,1.912,.119],[s*.053,1.883,.106],middle)
            path+=cubic(middle,[s*(.079+.003*j),1.841,.092],[s*.062,1.823,.089],tip)[1:]
            bangs.band(path,lambda u:(.00188 if not j else .00068)*(.056+(1.-u)**.76),
                       "130e16" if not j else "251923",INK,n=7)
        # A few stray hairs cross the smooth silhouette. Taper to less than
        # a pixel and bury both roots in the central wave, above the brow.
        for j in range(3):
            x=.028+.0015*j-.0023*s
            drift=-.0011*s+.0021*j
            p0=[s*(x-.016),1.911,.123]
            p1=[s*(x+.022-.008*j),1.887,.147-.003*j]
            p2=[s*(x+.005-.005*j),1.871+drift,.137-.003*j]
            p3=[s*(x+.008-.004*j),1.864+drift,.131-.0015*j]
            p4=[s*(x+.014+.002*j),1.853+drift,.119-.002*j]
            p5=[s*(x+.017-.003*j),1.843+drift+.002*j,.108-.004*j]
            p6=[s*(x+.012-.005*j),1.833+drift+.005*j,.096-.004*j]
            path=cubic(p0,p1,p2,p3,9)+cubic(p3,p4,p5,p6,8)[1:]
            bangs.band(path,lambda u:(.00162 if j==0 else .00051)*(.018+(1.-u)**1.77),
                       "1d1620" if not j else "30232b",INK,n=5)
    write("wedding_pearls",dict(Peony=crown,Drop=drop,Fringe=fringe,Buckle=knot,Wisps=bangs))

def palanquin():
    """A suspended wedding chair. UV0 packs the material channel and free
    length. UV1 is the cloth pattern in cutting-table space before pleating."""
    m=Mesh()
    m.thread={}
    DAMASK,ROOF,GAUZE,HANGING,FRILL=range(8,13)
    lacquer,deep,walnut,vermilion,saffron="841e1b","350f19","50181a","b61420","ffb264"
    old_gold,glint,ink="ac6930","f1c983","211627"
    def cord(path,r,c=old_gold,mat=GOLD,n=5,w=0):
        m.band(path,r,c,mat,w,n,False)
    def bar(a,b,r,c=walnut,mat=WOOD,n=7):
        m.band([a,b],r,c,mat,n=n)
    def point(x,y,z):
        return np.array((x,y,z),dtype=float)
    def wrap(y,x,z,chamfer=.058):
        return [point(a,y,b) for a,b in [(x-chamfer,z),(x,z-chamfer),(x,-z+chamfer),
            (x-chamfer,-z),(-x+chamfer,-z),(-x,-z+chamfer),(-x,z-chamfer),(-x+chamfer,z)]]
    def mould(y,dx,dz,h,c):
        rows=[wrap(y+h*t,dx+d,dz+d) for t,d in [(-.5,-.009),(-.33,.009),(.18,.006),(.31,-.014),(.5,.0)]]
        m.skin(rows,c,WOOD)
        for i,r in [(1,.009),(4,.006)]:cord(rows[i]+[rows[i][0]],r)
    def rose(at,r,normal):
        # Overlapping scalloped silk petals with a small gilt centre.
        ax=unit(np.cross(Y,normal))
        v=unit(np.cross(normal,ax))
        for tier in range(3):
            folds=9-2*tier
            size=(1.-tier*.275)*r
            strips=[]
            for k in range(5):
                u=k*.25
                row=[]
                for a in cycle(folds*5):
                    roll=a+.28*u+.54*tier
                    flounce=.81+.145*cos(folds*a)
                    dist=(.27+.73*u)*size*(.93+.16*sin(2*a+1))*flounce
                    raised=r*(tier*.219+.344*sin(2.32*u)+.135*u*cos(folds*a+.4))
                    row.append(at+(ax*cos(roll)+v*sin(roll))*dist+normal*raised)
                strips.append(row)
            m.skin(strips,["950a19","df1720","ff3920"][tier],EMB,back=True)
        m.bead(at+.746*r*normal,.104*r,glint,GOLD,n=7,k=4)
    def fringe(o,r,drop,c):
        # A knotted silk head and a flared, ridged skirt.
        m.bead(o,r*.77,c,EMB,n=6,k=4)
        m.form(o,[(-drop,r*1.09),(-drop*.87,r*1.11),(-drop*.28,r*.61),(-drop*.19,r*.49)],
               c,FRILL,lambda p:max(0.,(o[1]-p[1])/drop)*.24,n=12,
               details=lambda j,u:1.+(.19 if j<2 else .07)*cos(6*u))
        m.form(o,[(-drop*.28,r*.75),(-drop*.18,r*.74)],old_gold,GOLD,n=8)
    def tassel_lantern(o,r):
        # One pivot at each eave. All cage ribs, caps and silk panels use
        # the same pendulum; only the tassel swings on a second joint.
        def weight(p):return max(0.,o[1]+r*1.83-p[1])
        rings=[(-1.18,.49),(-1.04,.74),(-.73,.954),(-.38,1.),(.42,1.),(.77,.941),(1.04,.77),(1.18,.51)]
        m.form(o,[(r*y,r*a) for y,a in rings],"ffc57a",HANGING,weight,n=24,
               details=lambda j,a:1.+.033*cos(12*a))
        for a in cycle(10):
            axis=X*cos(a)+Z*sin(a)
            cord([o+r*(Y*y+axis*(s+.024)) for y,s in rings],.0048,"91251a",GOLD,4,weight)
        for sign in [-1,1]:
            cap=[(1.06,.721),(1.137,.81),(1.236,.715),(1.287,.518),(1.414,.29)]
            m.form(o,[(sign*r*y,r*s) for y,s in cap][::sign],"7c1818",WOOD,weight,n=10)
            for y,s in [(1.09,.795),(1.26,.634)]:
                loop=[o+r*(Y*y*sign+(X*cos(a)+Z*sin(a))*s) for a in cycle(12)]
                cord(loop+[loop[0]],.008,glint,GOLD,4,weight)
        cord([o+Y*r*1.31,o+Y*r*1.83],.007,old_gold,GOLD,5,weight)
        m.bead(o-Y*r*1.51,.032,glint,GOLD,weight,n=7,k=4)
        m.form(o,[(-r*2.96,.039),(-r*2.87,.045),(-r*1.76,.021),(-r*1.6,.025)],
               "d62617",FRILL,weight,n=10,details=lambda j,u:1.+.13*cos(5*u))
    # Ebon lacquer poles aligned to real shoulder joints in wedding_procession.
    # Stretcher cross braces carry a stepped base with two carved aprons.
    for d in [-1,1]:
        bar((d*.635,0.,-1.696),(d*.635,0.,1.696),.047,deep,WOOD,10)
        bar((-.711,.012,d*.438),(.711,.012,d*.438),.053,lacquer)
        for f in [-1,1]:
            joint=point(d*.635,0.,f*1.694)
            bar(joint,joint-Z*.151*f,.052,old_gold,GOLD,9)
            for z in [.022,.141,.235]:
                p=joint-f*Z*z
                bar(p,p-Z*.023*f,.057,glint if z<.15 else old_gold,GOLD)
            for z in np.linspace(.494,.84,7):
                p=point(d*.635,0.,z*f)
                bar(p,p-.029*Z*f,.054,vermilion,EMB)
            a=point(d*.53,0,f*.465)
            bar(a-Y*.174,a+Y*1.282,.054,lacquer,WOOD,10)
            for h in [.102,.332,1.014,1.166]:
                bar(a+Y*(h-.027),a+Y*(h+.024),.063,old_gold,GOLD,9)
            twine=point(d*.622,.025,f*.594)
            rose(twine,.164,unit(point(d*.62,.24,f)))
            for j in [-1,1]:
                end=twine+point((.52+.201*j)*d,-.38+.09*j,-.743-.25*j)
                path=cubic(twine,twine+point(.53*d,-.47,.05*f),end+point(-.29*d,.35,.241),end,17)
                ribbon(m,path,.073 if j==1 else .048,"c81520" if j==1 else "7f0f1d",EMB,.76,.131)
    mould(-.132,.555,.546,.069,deep)
    mould(-.012,.571,.529,.144,lacquer)
    mould(1.11,.597,.547,.094,lacquer)
    mould(1.232,.646,.642,.139,deep)
    m.fill(wrap(-.174,.551,.54),ink,INK,back=True)
    m.fill(wrap(.059,.565,.519),deep,WOOD)
    m.fill(wrap(1.246,.71,.639),ink,WOOD,back=True)
    # A dark cabin. Only diffused blue reflected light leaks through its gauze.
    m.skin([wrap(-.03,.437,.363),wrap(1.216,.458,.388)],"392132",GAUZE)
    # Rounded lattice windows, brass nailheads and cut scrollwork below them.
    for side in [-1,1]:
        def window(u,v,offset=0.):return point(side*(.51+offset),.698+v,u)
        m.skin([[window(u,v) for u in (-.46,.46)] for v in (-.624,-.29)],lacquer,WOOD,wrap=False)
        for j in [-1,1]:
            for k in range(3):
                path=[]
                for a in np.linspace(0.,pi*1.67,18):
                    r=.099*(1.-a*.131)
                    path.append(window(j*(.13*k+.097+r*cos(a)),r*sin(a)-.463,.017))
                cord(path,.007,old_gold,GOLD,5)
        for r in [.307,.353]:
            oval=[window(.99*r*cos(a),.926*r*sin(a),.013) for a in cycle(40)]
            cord(oval+[oval[0]],.019,old_gold if r<.32 else lacquer,WOOD if r>.34 else GOLD,7)
        for sign in [-1,1]:
            for j in range(-3,4):
                shift=j*.12
                height=sqrt(.31**2-.5*shift**2)*.707
                a,b=[window(t+shift*.5,(t-shift*.5)*sign*.926,.004) for t in (-height,height)]
                bar(a,b,.011,walnut,WOOD,5)
            for k in [-1,1]:
                anchor=window(.415*k,.279*sign)
                arm=window(.286*k,.036*sign)
                cord(cubic(anchor,anchor-Y*.151*sign,arm+Y*.104*sign,arm,9),.034,lacquer,WOOD,7)
                m.bead(window(.39*k,.228*sign,.026),.032,glint,GOLD,n=7,k=4)
        for v in [-.31,.332]:
            bar(window(-.476,v),window(.476,v),.032,deep)
        for f in [-1,1]:
            ribbon(m,cubic(window(f*.408,.52,.055),window(f*.354,.435,.221),window(f*.434,.272,.19),window(f*.462,-.237,.154)),.076,vermilion,SILK,.35,.073)
    for front in [-1,1]:
        for side in [-1,1]:
            # Cut the phoenix pattern in half, then gather each half onto its
            # own curved pleats. The free corners bow away from the door.
            fabric=[]
            for j in range(21):
                u=j/20.
                row=[]
                uv=[]
                for col in range(27):
                    v=col/26.
                    bell=(1.-u)**1.83
                    opening=.011+.046*bell+.016*sin(pi*u)
                    fold=cos(5.72*pi*v+.59*u+.43*sin(4*u+1.6*v)+.24*side)
                    p=.508*v+opening*(1.-v)
                    z=.531+(.026+.011*bell)*fold+.021*sin(pi*v)+.117*bell*(.86-.47*v)
                    y=.058+1.077*u+(.073*(1.-v)+.021*fold)*bell
                    row.append(point(side*p,y,front*z))
                    uv.append((.5+.5*side*v,1.-u))
                ids=m.row(row,"e7b095",DAMASK,lambda p:max(0.,(1.13-p[1]))**1.7)
                m.thread.update(zip(ids,uv))
                if fabric:m.connect(last,ids,False,side*front<0)
                last=ids
                fabric.append(row)
            def pin(p):return max(0.,(1.13-p[1]))**1.7
            for i in [0,26]:
                cord([r[i] for r in fabric],.007,old_gold,GOLD,5,pin)
            # A second, dark silk lining is visible through the lifted split.
            lining=[[point(x*.76,y-.026,z*.812) for x,y,z in r] for r in fabric[::2]]
            m.skin(lining,"681020",SILK,lambda p:pin(p)*.53,False,side*front<0)
            for t in [0,6,12,18,24]:
                anchor=fabric[0][t]
                m.bead(anchor,.012,glint,GOLD,pin,n=5,k=3)
            # Scalloped ru-yi shaped pelmet and side scarves, not straight rails.
            for level in [0,1]:
                arc=cubic((side*.012,1.242-level*.066,front*(.685-level*.045)),
                    (side*.134,.996-level*.038,front*.717),
                    (side*.456,.951-level*.047,front*.715),
                    (side*.679,1.304-level*.055,front*.673),24)
                fold=[]
                for j in range(6):
                    u=j/5.
                    fold.append([p-Y*(.102*(1.-u)*sin(pi*.923*n/24)+.038*(1.-u))+
                        Z*front*(.018*sin(2.7*pi*u+.18*n)+.015*sin(n*.8)) for n,p in enumerate(arc)])
                m.skin(fold,"cd1721" if level==0 else "731122",EMB,.028,False,front*side<0)
                cord(fold[0],.006,glint,GOLD,4,.028)
                if level:
                    for n in range(1,24,2):
                        t=fold[0][n]
                        dy=.029+.031*sin(pi*n/24)
                        cord([t,t-dy*Y],.0036,old_gold,GOLD,4)
                        m.bead(t-dy*Y,.011,glint,GOLD,n=5,k=3)
            bow=point(side*.593,1.121,front*.662)
            for tail in [-1,1]:
                path=cubic(bow,bow+point(.121*side,-.352,front*.177),
                    bow+point((.05+tail*.141)*side,-.31,front*.043),
                    bow+point((.242+tail*.121)*side,-.855+.13*tail,-.176),17)
                ribbon(m,path,.068 if tail==1 else .09,"c7191c" if tail==1 else "911422",SILK,.41,.07)
        rose(point(0,1.181,front*.704),.171,unit(point(0,.16,front)))
        # Carved openwork apron below the threshold.
        for d in [-1,1]:
            o=point(0,-.097,front*.564)
            scroll=cubic(o,o+point(.132*d,-.159,.0),o+point(.287*d,-.074,.0),o+point(.54*d,-.021,.0),16)
            cord(scroll,.024,lacquer,WOOD,7)
            cord([p+Z*front*.018-Y*.009 for p in scroll],.007,old_gold,GOLD,5)
            for k in range(3,15):
                w=scroll[k]
                bar(w,point(w[0],-.058,w[2]),.007,old_gold if k%3==0 else lacquer,GOLD if k%3==0 else WOOD,4)
        rose(point(0,-.099,.572*front),.117,unit(point(0,-.25,front)))
        fringe(point(0,-.192,.585*front),.031,.149,"94101b")

    # The four eaves turn up without rising to a toy-like cone. Separate
    # the roof planes, dark undercut, tile lips and gilt ridge caps.
    def roof(u,v,s,swap):
        shrink=(1.-v)
        x=(.79*shrink+.307*v)*u if not swap else (.79*shrink+.307*v)*s
        z=(.752*shrink+.073*v)*s if not swap else (.752*shrink+.073*v)*u
        y=1.322+.408*v**1.63+.174*abs(u)**3.6*shrink**1.8+.033*v*abs(u)**3
        # All four adjacent slopes share the corner line.
        if swap:y+=.052*v*(1.-abs(u))
        return point(x,y,z)
    for s in [-1,1]:
        for swap in [0,1]:
            # A shallow arched upper roof with lacquered half-round tiles.
            rows=[[roof(u,v,s,swap) for u in np.linspace(-1,1,33)] for v in np.linspace(0,1,10)]
            orig=rows[0]
            m.skin(rows,"432027",ROOF,wrap=False,back=s*(-1 if swap else 1)<0)
            m.skin([[p-Y*h for p in orig] for h in [.085,.046,0]],deep,WOOD,wrap=False,back=s*(1 if swap else -1)<0)
            m.skin([[p-Y*.085 for p in orig],[p*point(.724,1.,.724)-Y*.101 for p in orig]],deep,WOOD,wrap=False)
            for k in [0,2,4,6,8,10,12,14,16,18,20,22,24,26,28,30,32]:
                edge=k in [0,32]
                if edge and swap:continue
                path=[row[k] for row in rows]
                cord(path,.034 if edge else .014,old_gold if edge else "763e29",GOLD if edge else ROOF,7)
                if edge:cord([p+Y*.028 for p in path],.008,glint)
                else:m.bead(path[0],.021,"b4632b",GOLD,n=6,k=4)
            for k in range(2,32,4):
                # Carved cloud tips on the eave, following its rising edge.
                motif=[]
                for t in np.linspace(-1,1,11):
                    u=(k+t*1.78)/16.-1.
                    motif.append(roof(u,.093+.082*(.5+.5*cos(t*pi)),s,swap)+Y*.016)
                cord(motif,.006,"a36932",GOLD,4)
            for h,r,c,mat in [(.088,.016,old_gold,GOLD),(.049,.018,lacquer,WOOD),(.01,.021,"472121",ROOF)]:
                cord([p-Y*h for p in orig],r,c,mat,6)
            for k in range(2,32,2):
                p=orig[k]-Y*.089
                ht=.035+.029*(k%4==0)
                cord([p,p-Y*ht],.004,old_gold,GOLD,4)
                m.bead(p-Y*ht,.012,old_gold,GOLD,n=5,k=3)
            if not swap:
                for d in [-1,1]:
                    p=roof(d,0.,s,0)
                    f=unit(point(d,0.,s))
                    horn=cubic(p-Y*.038,p+f*.165,p+f*.169+Y*.176,p+f*.085+Y*.131)
                    cord(horn,lambda u:.041*(1.-.68*u),"773521",WOOD,8)
                    cord([a+Y*.027 for a in horn],.008,glint,GOLD,5)
                    m.bead(horn[-1],.021,"d09142",GOLD,n=7,k=4)
                    # Pendant lanterns and corner knots float clear of the windows.
                    origin=p-Y*.46-f*.051
                    bar(p-Y*.053,origin+Y*.228,.009,old_gold,GOLD)
                    tassel_lantern(origin,.125)
                    knot=point(.665*d,.446,.488*s)
                    cord([p-Y*.086,knot],.009,vermilion,EMB)
                    fringe(knot,.042,.276,"c81820")
                    m.bead(knot+Y*.065,.031,old_gold,GOLD,n=6,k=4)
    peak=[point(t,1.794+.081*abs(t/.384)**3.2,.0) for t in np.linspace(-.384,.384,28)]
    m.skin([[p+Z*z-Y*h for p in peak] for h,z in [(.095,-.083),(.0,-.058),(-.026,0.),(.0,.058),(.095,.083)]],"61231c",WOOD,wrap=False)
    for d in [-1,1]:
        cord([p+Z*.067*d for p in peak],.014,old_gold,GOLD,7)
        p=peak[0 if d<0 else -1]
        cord(cubic(p-Y*.028,p+X*.112*d,p+X*.062*d+Y*.123,p+Y*.093),lambda u:.045*(1.-.65*u),old_gold,GOLD,8)
        for s in [-1,1]:
            ribbon(m,cubic((.0,1.877,.0),(.23*d,1.907,.087*s),(.45*d,1.568,.392*s),(.825*d,1.419,.768*s),21),
                   .058,"bd1521",EMB,.029)
    rose(point(0,1.841,.086),.158,unit(point(0,.56,1)))
    return m


if __name__ == "__main__":
    import sys
    if "--sedan" in sys.argv:
        write("wedding_litter",dict(Sedan=palanquin()))
        sys.exit(0)
    chest()
    if "--chest" in sys.argv:
        sys.exit(0)
    jewelry()
    write("wedding_party", {job:escort(job) for job in ("Porter","Lantern","Standard","Veil")})
    write("wedding_litter",dict(Sedan=palanquin()))
