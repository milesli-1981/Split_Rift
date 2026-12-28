"""Make the free-standing upper body for 一剑当年. Requires NumPy.

Lengths use logical pixels at the z=0 plane of the local stage.
The head is a closed loft with a sculpted nose, cheekbones, jaw, ears
and separate bun. Its UVs use the original portrait as a paint source.
The rest of the costume, hands, sword, hair and silk are geometric.
Run once from the project root, then import with Godot 4.5.1.
"""
import json
import struct
from pathlib import Path
from math import cos, sin, pi, exp, sqrt
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'rift' / 'models' / 'prime.glb'
PAINT, INK, SILK, GOLD, SKIN, HAIR, STRIPE, EDGE, WOOD, JADE, FINE, WHITE = range(12)
TAU = 2*pi
V = lambda *p: np.array(p, dtype=float)
unit = lambda p: p / max(1.e-8, np.linalg.norm(p))
data = bytearray()
doc = dict(asset=dict(version="2.0", generator="Split Rift / prime_model.py"),
           nodes=[], meshes=[], accessors=[], bufferViews=[], scenes=[dict(nodes=[])], scene=0)

def emit(array, width):
    a = np.array(array, dtype='<f4' if width > 1 else '<u4')
    view = dict(buffer=0, byteOffset=len(data), byteLength=a.nbytes,
                target=34962 if width > 1 else 34963)
    attr = dict(bufferView=len(doc['bufferViews']), componentType=5126 if width > 1 else 5125,
                count=len(a), type='SCALAR' if width == 1 else 'VEC'+str(width))
    if width == 3:
        attr.update(min=a.min(axis=0).tolist(), max=a.max(axis=0).tolist())
    data.extend(a.tobytes())
    doc['bufferViews'].append(view)
    doc['accessors'].append(attr)
    return len(doc['accessors'])-1

class Part:
    def __init__(self, name):
        self.name = name
        self.v, self.n, self.st, self.mode, self.tri = [], [], [], [], []

    def grid(self, nu, nv, fn, style, tone=1., loop=False, flip=False):
        start=len(self.v)
        grid=[[fn(i/nu,j/nv) for i in range(nu+1)] for j in range(nv+1)]
        vs=np.array([[a[0] for a in row] for row in grid])
        # Keep the longitudinal seams smooth, but never smooth over a bevel.
        ds=np.gradient(vs,axis=1)
        dt=np.gradient(vs,axis=0)
        if loop:
            ds[:,0]=ds[:,-1]=.5*(vs[:,1]-vs[:,-2])
        ns=np.cross(ds,dt)*(-1 if flip else 1)
        ns=ns/np.maximum(1e-7,np.linalg.norm(ns,axis=-1,keepdims=True))
        self.v.extend(vs.reshape(-1,3))
        self.n.extend(ns.reshape(-1,3))
        for j,row in enumerate(grid):
            for i,value in enumerate(row):
                self.st.append(value[1] if len(value)>1 else [i/nu,j/nv])
                self.mode.append([style/24.,(value[2] if len(value)>2 else tone)/4.])
                if i==nu or j==nv:continue
                a=start+j*(nu+1)+i
                b=a+nu+1
                faces=[a,a+1,b,b,a+1,b+1]
                self.tri.extend(faces[::-1] if flip else faces)

    def finish(self):
        for a in (self.v,self.n,self.st,self.mode):assert np.isfinite(a).all()
        attrs={"POSITION":emit(self.v,3),"NORMAL":emit(self.n,3),
               "TEXCOORD_0":emit(self.st,2),"TEXCOORD_1":emit(self.mode,2)}
        mesh=dict(name=self.name,primitives=[dict(attributes=attrs,indices=emit(self.tri,1))])
        doc['scenes'][0]['nodes'].append(len(doc['nodes']))
        doc['nodes'].append(dict(name=self.name,mesh=len(doc['meshes'])))
        doc['meshes'].append(mesh)
        print(self.name,len(self.v),'verts',len(self.tri)//3,'faces')

    def ellipse(self,p,r,style,tone=1.,nx=18,ny=12,axis=None):
        def f(u,v):
            a=(v-.5)*(pi-.008)
            q=V(cos(a)*sin(u*TAU),sin(a),cos(a)*cos(u*TAU))*r
            if axis is not None:q=axis@q
            return (q+p,)
        self.grid(nx,ny,f,style,tone,True)

    def cord(self,points,radii,style,tone=1.,detail=5,sides=9,flat=1.):
        points=np.array(points)
        count=(len(points)-1)*detail
        pos=np.array([sample(points,i/count) for i in range(count+1)])
        tt=np.gradient(pos,axis=0)
        x=V(0,0,1)
        if abs(unit(tt[0])[2])>.92:x=V(1,0,0)
        axes=[]
        for j in range(count+1):
            z=unit(tt[j])
            y=unit(np.cross(z,x))
            x=np.cross(y,z)
            axes.append((x,y))
        def f(u,v):
            i=round(v*count)
            x,y=axes[i]
            r=radii if np.isscalar(radii) else np.interp(v,np.linspace(0,1,len(radii)),radii)
            return (pos[i]+r*(x*cos(TAU*u)*flat+y*sin(TAU*u)),)
        self.grid(sides,count,f,style,tone,True)

def sample(table,t):
    f=max(0.,min(1.,t))*(len(table)-1)
    i=min(int(f),len(table)-2)
    a,b,c,d=table[max(i-1,0)],table[i],table[i+1],table[min(i+2,len(table)-1)]
    x=f-i
    return b+.5*x*((c-a)+x*((2*a-5*b+4*c-d)+x*(3*(b-c)+d-a)))

def profile(rows,j):
    return sample(np.array(rows),j)

def write():
    doc['buffers']=[dict(byteLength=len(data))]
    head=json.dumps(doc,separators=(',',':')).encode('utf8')
    head+=b' '*(-len(head)%4)
    glb=struct.pack('<4sIII4s',b'glTF',2,28+len(head)+len(data),len(head),b'JSON')
    OUT.write_bytes(glb+head+struct.pack('<I4s',len(data),b'BIN\0')+data)

def head():
    m=Part('Visage')
    # y, left/right silhouette, back-to-front depth and centreline of the jaw
    # in the original 1254-square portrait. Bind-space faces three quarters.
    skull=[
        (145,604,642,28,1),(153,581,676,59,2),(175,552,698,88,2),
        (195,535,710,98,0),(221,526,716,101,1),(244,531,710,100,5),
        (264,538,711,99,7),(286,544,708,97,9),(305,553,703,94,11),
        (323,561,696,89,12),(345,574,688,77,19),(363,585,683,70,23),
        (384,607,673,55,30),(406,627,664,34,43),(415,638,656,18,48),
        (421,645,652,7,53)]
    def sculpt(x,y,z):
        def g(cx,cy,rx,ry):
            return exp(-((x-cx)/rx)**2-((y-cy)/ry)**2)
        bridge=648+.253*(y-271)
        z+=36*g(bridge,322,14,49)+25*g(670,351,13,10)
        z+=17*g(663,340,29,24)+5*g(652,365,29,12)
        z-=9*(g(610,285,22,11)+g(689,285,19,10))
        z+=9*g(592,307,24,19)+7*g(604,259,30,12)+8*g(651,392,17,16)
        return V(x-620,421-y,z)*.541
    def rings(rows,steps,n,offset,hair=False):
        outline=np.array(rows)
        def front(u,v):
            y,l,r,d,c=sample(outline,1-v)
            a=(u-.5)*pi
            x=(l+r)*.5+sin(a)*(r-l)*.5
            depth=c+cos(a)*d
            z=depth+offset
            pt=V(x-620,421-y,z)*.541 if hair else sculpt(x,y,z)
            return pt,[x/1254,y/1254],.99
        def back(u,v):
            y,l,r,d,c=sample(outline,1-v)
            a=(u-.5)*pi
            x=(l+r)*.5-sin(a)*(r-l)*.5
            z=c-.93*d*cos(a)+offset
            return (V(x-620,421-y,z)*.541 if hair else sculpt(x,y,z),)
        m.grid(n,steps,front,PAINT)
        m.grid(22,steps//2,back,HAIR if hair else INK)
    rings(skull,49,46,0.)
    # Glossy knot and the separate loop of brocade that binds it.
    top=[(6,608,647,26,0),(19,583,668,49,2),(48,545,686,68,3),
         (69,535,687,71,1),(88,542,683,63,0),(109,565,669,42,0),
         (119,566,661,43,0),(135,553,674,53,0),(152,582,654,38,0),(165,590,644,32,1)]
    rings(top,21,29,-18,True)
    for lr in (-1,1):
        # Elven swept ear tips and the bright strand above each temple.
        cx=545 if lr<0 else 702
        edge=485 if lr<0 else 734
        def ear(u,v):
            x=cx+(edge-cx)*u
            cy=(288 if lr<0 else 279)-34*u
            h=(25 if lr<0 else 17)*(1-u)**.77
            y=cy+h*(1.-2*v)
            z=(23 if lr<0 else -11)+14*sin(pi*v)-37*u
            return V(x-620,421-y,z)*.541,(x/1254,y/1254)
        m.grid(11,7,ear,PAINT,flip=lr<0)
    for k in range(5):
        x=(k-2)*2.
        m.cord([(13+x,19,67),(14+x,12,64),(16+x*.69,4,60),(16+x*.22,-5.+abs(x),55)],
               [2.5,2.7,1.9,.13],HAIR,1.1,3,6)
    m.cord([(-20,151,-4),(5,147,17),(22,153,3),(3,158,-28),(-20,151,-4)],2.7,GOLD,1.,3)
    m.cord([(-49,149,-7),(-34,151,-6),(35,154,-7),(57,155,-9)],[.19,1.8,2.2,.32],GOLD,1.,4)
    m.ellipse((38,154,-7),(5.,4.,4.),JADE)
    m.finish()
def torso():
    m=Part('Mantle')
    # y, transverse and sagittal radii, centre of the spinal curve.
    cloth=np.array([(-415,173,93,-26),(-359,136,83,-19),(-301,100,71,-9),
        (-245,92,67,-4),(-205,91,68,0),(-165,99,68,0),
        (-118,114,77,-2),(-78,128,77,-3),(-31,136,79,-3),
        (12,150,74,-4),(38,142,67,-8),(54,107,58,-11),
        (64,71,50,-9),(73,40,39,1)])
    def coat(u,v):
        y,rx,rz,oz=sample(cloth,v)
        a=u*TAU
        drape=sin(9*a+.024*y)+.71*sin(15*a-.013*y)+.39*cos(24*a+.009*y)
        pressure=1.-exp(-((y+235.)/31.)**2)
        x=(rx+drape*6*pressure)*sin(a)
        z=(rz+4*drape*pressure)*cos(a)+oz
        return V(x,y,z),[u,v],1.+.14*drape
    m.grid(97,37,coat,INK,loop=True)
    m.ellipse((1,80,1),(33,71,37),SKIN,.67,27,18)

    def bib(u,v):
        x=(u*2-1)*(10.+v*58.)
        y=-166+195*v+v*51*abs(2*u-1)
        return V(x,y,71.+16*sin(v*pi)-.011*x*x),[u,v],.92+.04*sin(4.*pi*u+v*13)
    m.grid(26,22,bib,INK)
    def collar(u,v):
        a=u*TAU
        return (V((52.-v*9)*sin(a),43.+51*v-(1.-v*.12)*31.*cos(a),(61.-v*24.)*cos(a)),)
    m.grid(42,5,collar,SILK,.94,True)

    for lr in (-1,1):
        # Two overlapping panels, with different folds and edging on each.
        top=lr>0
        path=np.array([[lr*41,89,12,6],[lr*38,34,63,21],[lr*30,-42,86,32],
                       [-lr*8,-110,103,34],[-lr*46,-175,89,27],[-lr*63,-231,36,18]])
        if not top:
            path[2:,2]-=[9,19,33,46]
            path[2:,1]+=(-3,-7,-4,1)
        def lapel(u,v):
            x,y,z,width=sample(path,1.-v)
            q=2*u-1
            bump=5*sin(pi*u)+1.14*sin(pi*5*u-v*3.)
            p=V(x+lr*q*width,y-q*width*.42,z+bump-q*2.6)
            return p,[u,v],.77+.12*sin(3*pi*u-.72*v)+.07*cos(11*pi*u)
        m.grid(21,38,lapel,SILK,flip=lr<0)
        for u,w in [(0.,1.42),(.065,.55),(.904,.76),(.994,1.88)]:
            pts=np.array([lapel(u,k/14.)[0] for k in range(15)])
            m.cord(pts+V(0,0,1.2),w,GOLD,1.31,2,6)

        panel=np.array([[lr*42,89,-2,8],[lr*63,52,46,20],[lr*81,9,79,32],
                        [lr*87,-53,78,32],[lr*90,-116,66,30],[lr*83,-179,46,25],[lr*82,-239,35,14]])
        def vest(u,v):
            x,y,z,width=sample(panel,1.-v)
            q=2*u-1
            p=V(x+lr*q*width,y-q*11,z+7*sin(u*pi)-q*13.+2.3*sin(9*u+5*v))
            return p,[u,v],.78+.12*sin(pi*u*5.+v*4.)
        m.grid(19,32,vest,STRIPE,flip=lr<0)
        for u,w in [(0.,2.1),(.11,.56),(.88,1.),(.98,1.77)]:
            pts=np.array([vest(u,k/14.)[0] for k in range(15)])
            m.cord(pts+V(0,0,1.),w,GOLD,1.4,2,6)
        # A double outer fold crosses the deltoid.
        for j in range(3):
            m.cord([(lr*34,63,20),(lr*62,60-j*5,45),(lr*99,48-j*9,49),
                    (lr*133,34-j*7,24),(lr*152,3-j*7,7)],[3,6-j,9-j,6-j,.66],
                   GOLD if j==1 else INK, .82 if j==1 else 1.39,4,8)

    for i in range(4):
        def belt(u,v):
            a=u*TAU
            r=sin(v*pi)
            return (V((103.+r*3.+2*sin(a*6+i))*sin(a),
                     -259+17*i+18*v+10*sin(a+3+.13*i)+4.*sin(a*4+i),
                     (89+5*r)*cos(a)),)
        m.grid(48,6,belt,STRIPE if i in (0,3) else INK,1.2,True)
    for i in range(2):
        def edge(u,v):
            a=u*TAU
            return (V(105*sin(a),-251+54*i+3.*v+9*sin(a+2.9),96*cos(a)),)
        m.grid(64,1,edge,GOLD,1.14,True)
    m.ellipse((-27,-222,98),(27,17,7),GOLD,.88,18,8)
    m.ellipse((-27,-222,105),(18,13,5),JADE,1.08,18,9)
    m.finish()

def sword():
    # Sword space: origin at the palm, Y follows the long axis and Z faces
    # out of the broad flat. The guard, blade and grip never scale separately.
    m=Part('Longsword')
    def spindle(y0,y1,r0,r1,style,tone,ax=1.,az=1.):
        def f(u,v):
            a=u*TAU
            r=r0*(1.-v)+r1*v
            return (V(r*ax*sin(a),y0+(y1-y0)*v,r*az*cos(a)),)
        m.grid(21,2,f,style,tone,True)
    spindle(-86,51,10.2,11.6,WOOD,1.)
    for i in range(13):
        y=-79+i*10
        spindle(y,y+2.,11.9,12.,GOLD,.98)
    for y,w in [(-85,7),(-73,3),(36,9),(48,6),(67,2)]:
        spindle(y,y+w,14.,13.,GOLD,1.)
    spindle(-99,-83,17,14,GOLD,1.33)
    spindle(-102,-99,12,17,GOLD,.7)
    m.ellipse((0,-101,0),(13,8,13),JADE,1.25)
    for lr in (-1,1):
        m.cord([(0,50,0),(19*lr,54,0),(38*lr,51,0),(54*lr,42,0),(59*lr,33,0)],
               [9,10,7,4,.46],GOLD,1.2,5,11,1.22)
        m.cord([(8*lr,66,1),(22*lr,61,1),(40*lr,56,1),(58*lr,42,1)],
               [6,5,2.3,.1],GOLD,1.65)
        m.cord([(12*lr,43,2),(23*lr,36,3),(37*lr,35,3),(46*lr,41,3),(41*lr,45,3)],
               [4,4,3,2,.3],GOLD,1.17)
        m.ellipse((0,54,12*lr),(15,16,6),GOLD,1.1)
        m.ellipse((0,54,18*lr),(9.3,10,4),JADE,1.4)
    spindle(56,70,17.,16.,GOLD,.77,1.13,.68)
    # A lenticular fuller, steep bevels and a triangular point.
    stations=np.array([[67.,15.3,5.1],[82.,15.2,5.8],[124.,14.2,5.5],
                       [234.,12.8,5.1],[371.,10.8,3.8],[419.,9.8,3.1],[438.,5.,1.6],[455.,.06,.07]])
    for lr in (-1.,1.):
        for lo,hi,z0,z1 in [(-1.,-.79,0.,.42),(-.79,-.09,.42,1.),(-.09,0.,1.,.91),
                            (0.,.09,.91,1.),(.09,.79,1.,.42),(.79,1.,.42,0.)]:
            def facet(u,v):
                y,r,z=stations[round(v*(len(stations)-1))]
                x=lo*(1.-u)+hi*u
                return V(x*r,y,lr*z*(z0*(1.-u)+z1*u)),[(x+1)*.5,(y-67)/388]
            m.grid(2,len(stations)-1,facet,EDGE,flip=lr<0.)
        m.cord([(0,69,lr*7),(0,93,lr*6),(0,121,lr*6.1),(0,169,lr*6.4)],
               [3.,2.6,1.27,.04],GOLD,1.2,3,6)
    # Seat the hilt diagonally in the palm. Turn guard and blade as
    # one piece so the cutting edge leads the arc at contact.
    a=78.*pi/180.
    turn=np.array([[cos(a),0,sin(a)],[0,1,0],[-sin(a),0,cos(a)]])
    m.v=np.asarray(m.v)@turn.T
    m.n=np.asarray(m.n)@turn.T
    m.finish()

def hands():
    # Right fist on the hilt. +Y goes to the guard, +Z to the knuckles
    # and +X is the inside (thumb pad). Match WRIST in prime_motion.gd.
    m=Part('Grip')
    wrist=V(0,-24,-38)
    m.ellipse(wrist,(15.8,17.7,16.4),SKIN,.86,18,12)
    # Slope from the heel of the hand to the index knuckle. The heel
    # turns at the wrist, without a rigid forearm poking out of the cuff.
    palm=np.array([[0,-29,-47,12,13],[0,-24,-38,15.4,18.1],
                   [-2,-15,-29,17.,22.],[-6,-7,-21,18.,28.],
                   [-13,-4,-12,13.,31.],[-17,-4,-3,9.,31.],
                   [-18,-3,5,7.4,28.],[-16,-2,10,5.,22.]])
    def hand(u,v):
        x,y,z,rx,ry=sample(palm,v)
        a=TAU*u
        return (V(x+rx*cos(a),y+ry*sin(a),z),)
    m.grid(24,25,hand,SKIN,.94,True)
    # Stagger the joints, close the last two fingers more tightly and
    # seat the thumb across the index and middle phalanges.
    for i,(y,size,reach) in enumerate([(20.,1.,2.),(5.,1.04,-3.),(-10.,.97,-2.),(-23.,.82,3.)]):
        z=3.-i*1.3
        joints=[(-15,y-6,-16),(-20,y-3,z),(-16,y,13),
                (-6,y+1,18.6),(9,y,16.5),(16,y-2,10),(17,y-3,reach)]
        r=np.array([9.2,8.8,8.2,7.8,7.4,7.,6.3])*size
        tone=1.-i*.043
        m.cord(joints,r,SKIN,tone,4,12)
        for j in (1,2,4,6):
            m.ellipse(joints[j],r[j]*V(1.05,.99,1.07),SKIN,tone,11,7)
    m.cord([(0,-15,-30),(9,1,-21),(18,16,-12),(22,21,2),
            (21,19,15),(15,12,23),(8,7,24)],
           [14.,13.,11.,9.7,9.,8.2,7.2],SKIN,1.03,5,12)
    m.ellipse((8,7,24),(7.3,7.2,7.2),SKIN,1.03,14,9)
    m.ellipse((10,8,30.2),(5.6,4.5,1.5),SKIN,1.26,12,6)
    m.finish()

    # The fitted inner cuff follows the forearm into the hanging silk.
    # Its local origin is the wrist and its negative Z runs to the elbow.
    m=Part('Liner')
    def band(rows,style,tone):
        def tube(u,v):
            z,r=rows[round(v*(len(rows)-1))]
            a=TAU*u
            return (V(r*cos(a),1.09*r*sin(a),z),)
        m.grid(24,len(rows)-1,tube,style,tone,True)
    band([(-126,30),(-82,26),(-42,22),(-14,18.9),(-5,18.6),(-2,17.8),(-2,10)],INK,1.18)
    band([(-43,22.7),(-34,22),(-18,20),(-8,19.4)],STRIPE,.96)
    band([(-41,23.2),(-39,23.1)],GOLD,.88)
    band([(-13,20.4),(-10,20.3)],GOLD,1.05)
    m.finish()
    m=Part('Mudra')
    m.ellipse((0,-14,0),(17.,21.,13.),SKIN,.87,16,12)
    m.ellipse((1,9,2),(21.,18.,11.),SKIN,1.,14,12)
    m.cord([(0,-22,0),(0,-9,0),(0,11,0),(-1,22,1)],[15,18,22,20],SKIN,1.,4,12,.59)
    for i in range(2):
        x=-13.+i*12.4
        y=75.+i*6
        m.cord([(x,12,0),(x,21,1),(x+.4,40,2),(x,57,1),(x+.66,y,.6)],
               [7,7.3,6.5,5.4,4.1],SKIN,1.05,4)
        m.ellipse((x+.66,y,.6),(4.1,4.3,4.1),SKIN,1.,9,7)
    for i in range(2):
        x=i*10+8
        m.cord([(x,11,0),(x,22,1),(x,30,15),(x-2,23,23),(x-3,9,21)],
               [7,6,6.3,6,4.6],SKIN,.96,3)
    m.cord([(-10,-1,4),(-16,5,12),(-7,14,22),(7,13,26),(16,12,25)],
           [9,9,7.6,6.4,4],SKIN)
    m.finish()

def garment():
    # The sleeve, its lining and the binding all share a control surface.
    # The actual positions are generated from shoulder/elbow/wrist in
    # prime_silk.gdshader. Duplicated vertices keep the cuff edge sharp.
    m=Part('Sleeve')
    for tex,rows,start,end in [(0,42,0.,1.),(1,9,.82,1.),(2,2,1.,1.)]:
        def tube(u,v):
            a=u*TAU
            radius=80-tex*4
            return V(radius*cos(a),-290*v,radius*sin(a)),(u,start+v*(end-start)),v
        m.grid(54,rows,tube,tex,flip=tex==1,loop=True)
    m.finish()
    m=Part('Locks')
    # Each lock has independent curvature, thickness and inertia.
    for i in range(31):
        def strand(u,v):
            a=u*TAU
            return V(1.7*cos(a),100*v,1.7*sin(a)),(u,v),(i+.5)/9
        m.grid(9 if i<7 else 5,29,strand,0,loop=True)
    m.finish()

if __name__=='__main__':
    head()
    torso()
    sword()
    hands()
    garment()
    write()
