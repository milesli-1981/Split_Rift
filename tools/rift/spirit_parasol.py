"""Rebuild the original bridal parasol. Run python -B tools/rift/spirit_parasol.py.
The hand and lacquer grip keep the source topology and UVs. A 36-rib silk
canopy, braces and lotus socket share a single authored open/closed morph.
All positions are in the same Y-up frame used by the wrist solver.
"""
import json
import struct
from math import sin, cos, tau, pi
from pathlib import Path
import numpy as np
from wedding_assets import Mesh, write, unit, X, Y, Z, O, cycle, cubic

ROOT = Path(__file__).resolve().parents[2]
MODELS = ROOT / 'rift' / 'models'
SOURCE = Path(__file__).with_name('source_parasol.glb')
RIBS = 36

def read_source():
    blob = SOURCE.read_bytes()
    end = struct.unpack_from('<I', blob, 12)[0] + 20
    doc = json.loads(blob[20:end])
    binary=blob[8+end:]
    buf=[binary[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']] for v in doc['bufferViews']]
    prim=doc['meshes'][0]['primitives'][0]
    def values(slot):
        a=doc['accessors'][slot]
        dim={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
        return np.frombuffer(buf[a['bufferView']], {5125:'<u4',5123:'<u2',5126:'<f4'}[a['componentType']],
                             a['count']*dim, a.get('byteOffset',0)).reshape(-1,dim)
    p,n,u=[values(prim['attributes'][key]) for key in ('POSITION','NORMAL','TEXCOORD_0')]
    faces=values(prim['indices']).reshape(-1,3)
    inside=(np.hypot(p[:,0],p[:,2])<.0155)&(p[:,1]<.312)
    indices=faces[inside[faces].all(axis=1)]
    used,idx=np.unique(indices.ravel(), return_inverse=True)
    return doc,buf[doc['images'][0]['bufferView']],p[used],n[used],u[used],idx.reshape(-1,3)

def radial(a):
    return X*cos(a)+Z*sin(a)

def curve(t,theta,fold):
    # Gentle facets catch the light between two bamboo ribs. Bamboo pins
    # and lantern pivots use the same endpoints as the paper at t=1.
    valley=.5-.5*cos(theta*RIBS)
    # The sheet sags between adjacent ribs and pulls in harder at the
    # outer binding. Retain both the central socket and every tip anchor.
    radius=(.255*t-.0063*valley*t**7) if not fold else (.009+.020*t-.0046*valley*(.29+.71*t))
    y=(.317-.050*t-.051*t*t-.0049*valley*t) if not fold else .317-.324*t
    return radial(theta)*radius+Y*y

class Parasol:
    def __init__(self):
        doc,image,p,n,u,f=read_source()
        self.doc=doc
        self.image=image
        self.p=list(p)
        self.fold=list(p)
        self.f=list(f)
        self.uv=list(u)
        self.loc=[(0.,0.)]*len(p)
        self.handle=n

    def point(self,loc,end=None,mat=2,uv=(.0,.0),weight=1.):
        self.p.append(loc)
        self.fold.append(loc if end is None else end)
        self.uv.append(uv)
        self.loc.append((mat,weight))
        return len(self.p)-1

    def connect(self,a,b,flip=False,wrap=False):
        for k in range(len(a) if wrap else len(a)-1):
            j=(k+1)%len(a)
            self.f.extend([(a[k],b[k],a[j]),(a[j],b[k],b[j])] if flip else [(a[k],a[j],b[k]),(a[j],b[j],b[k])])

    def tube(self,open_path,closed,width,mat=2,sides=5,guide=Y):
        prev=None
        if closed is None:closed=open_path
        for i,(a,b) in enumerate(zip(open_path,closed)):
            def tangent(path):
                return unit(path[min(i+1,len(path)-1)]-path[max(0,i-1)])
            def axis(v):
                g=unit(np.cross(v,guide))
                return g,unit(np.cross(v,g))
            u,v=axis(tangent(open_path))
            x,y=axis(tangent(closed))
            k=i/(len(open_path)-1)
            w=width(k) if callable(width) else width
            now=[]
            for h in cycle(sides):
                start=a+w*(u*cos(h)+v*sin(h))
                end=b+w*(x*cos(h)+y*sin(h))
                now.append(self.point(start,end,mat,(h/tau,k)))
            if prev is not None:self.connect(prev,now,wrap=True)
            prev=now

    def profile(self,shape,mat=3,origin=O,sides=24):
        prev=None
        for j,(r,h) in enumerate(shape):
            now=[self.point(origin+radial(a)*r+Y*h,mat=mat,uv=(a/tau,j/len(shape))) for a in cycle(sides)]
            if prev is not None:self.connect(prev,now,True,True)
            prev=now

    def paper(self):
        total=RIBS*4
        prior=None
        for j,t in enumerate([.042,.082,.154,.245,.342,.444,.551,.657,.731,.814,.892,.941,.974,.994,1.]):
            row=[]
            for k in range(total+1):
                a=k*tau/total
                row.append(self.point(curve(t,a,False),curve(t,a,True),1,(k/total,t)))
            if j:self.connect(prior,row)
            prior=row
        # Hand-bound ribs, brass ferrules, opening stretchers and paper bias tape.
        for k,a in enumerate(cycle(RIBS)):
            tip=radial(a)
            lateral=radial(a+pi/2)
            path=[.047,.157,.313,.474,.622,.765,.899,.979,1.022]
            for top in [False,True]:
                if top and k%3!=0:continue
                def strut(shut):
                    line=[]
                    for t in path:
                        pc=curve(t,a,shut)
                        pc+=((tip if shut else unit(Y+(.13+.53*t)*tip)) *
                             (-.00124 if not top else .00030))
                        line.append(pc)
                    return line
                self.tube(strut(False),strut(True),.00158 if not top else .00086,2,5,lateral)
            def endcap(shut):
                return [curve(t,a,shut)-(.00076 if not shut else .0)*Y for t in [.989,1.012,1.022,1.031,1.034]]
            self.tube(endcap(False),endcap(True),lambda k:.00232*(1.+.21*sin(pi*k)-.97*k**14),3,6,lateral)
            if k%2==0:
                def brace(shut):
                    head=Y*(.102 if shut else .209)+tip*.012
                    seat=curve(.538,a,shut)-Y*.00142
                    return [head,(head+seat)*.5-Y*.0023,seat]
                self.tube(brace(False),brace(True),.00144,2,5,lateral)
        # Sewn selvage at the oil-paper edge, dark on the underside.
        for h,t,w,mat in [(0.,1.,.00186,5),(.0008,.983,.00073,2)]:
            def hem(shut):
                return [curve(t,tau*k/total,shut)+Y*h for k in range(total+1)]
            self.tube(hem(False),hem(True),w,mat,4,Y)
        self.profile([(.006,.196),(.011,.199),(.012,.207),(.009,.222),(.005,.224)],2,sides=18)
        self.profile([(.008,.201),(.0121,.202),(.0122,.205),(.009,.206)],3,sides=18)

    def crown(self):
        # Brass calyx on a lacquered base with two tiers of chased leaves.
        self.profile([(.006,.301),(.029,.308),(.034,.312),(.031,.315),
                      (.022,.317),(.019,.325),(.014,.328),(.006,.332)],2)
        self.profile([(.030,.311),(.034,.312),(.034,.314),(.025,.318),
                      (.022,.320),(.022,.323),(.018,.325)],3)
        for rank in range(2):
            for a in cycle(9):
                a+=rank*pi/9
                base=radial(a)
                side=radial(a+pi/2)
                last=None
                edge=[]
                for t in np.linspace(.0,1.,7):
                    radius=.014+(.029 if rank==0 else .009)*t+.005*sin(t*pi)
                    h=.315+(.013 if rank==0 else .037)*t**1.45+rank*.005
                    pos=base*radius+Y*h
                    up=Y*.9-base*.32 if rank==0 else Y*.4-base*.83
                    width=(.0108 if rank==0 else .0078)*(.48*(1-t)+.94*sin(t*pi)**.76+.018)
                    row=[]
                    for u in [-1.,-.73,0.,.73,1.]:
                        pt=pos+side*width*u+up*(.004*abs(u)**2-.0016*sin(t*pi))
                        row.append(self.point(pt,mat=3,uv=((u+1)*.5,t),weight=.5+.5*abs(u)))
                    edge.append(pos-up*.00087)
                    if last is not None:self.connect(last,row)
                    last=row
                self.tube(edge,None,lambda t:.00092*(1.-.85*t*t),6,4,side)
        self.profile([(.007,.321),(.015,.328),(.017,.331),(.016,.334),(.009,.337)],3)
        # A flame-shaped piece of translucent jade in the heart of the lotus.
        last=None
        for t,(r,y,x) in enumerate([(.005,.329,.0),(.013,.335,.0),(.015,.344,-.001),
                (.012,.353,.001),(.007,.362,.003),(.004,.367,.003),(.00012,.377,-.002)]):
            row=[self.point(radial(a)*r*(1.+.083*cos(a*5+t*.54))+X*x+Y*y,
                            mat=4,uv=(a/tau,t/6)) for a in cycle(20)]
            if last:self.connect(last,row,True,True)
            last=row
        for a in cycle(3):
            direction=radial(a)
            line=[direction*r+Y*h for r,h in [(.011,.33),(.018,.344),(.019,.352),
                    (.016,.360),(.011,.362),(.010,.360)]]
            self.tube(line,None,lambda t:.00155*(1.-t*.57),3,6,radial(a+pi/2))

    def export(self):
        p,q=np.asarray(self.p),np.asarray(self.fold)
        faces=np.array(self.f,dtype=int).reshape(-1,3)
        def surface(a):
            i,j,k=a[faces.T]
            return np.cross(j-i,k-i)
        faces=faces[np.linalg.norm(surface(p),axis=1)>1e-12]
        def normals(a):
            ns=surface(a)
            result=np.zeros_like(a)
            for i in faces.T: np.add.at(result,i,ns)
            length=np.linalg.norm(result,axis=1)
            result[length<1e-12]=Y
            result/=np.maximum(1e-12,np.linalg.norm(result,axis=1)[:,None])
            result[:len(self.handle)]=self.handle
            return result
        n,m=normals(p),normals(q)
        doc,buf=self.doc,bytearray()
        doc["asset"]["generator"]="Split Rift / Soul Parasol"
        doc["bufferViews"],doc["accessors"]=[],[]
        def section(binary):
            view=dict(buffer=0,byteOffset=len(buf),byteLength=len(binary))
            doc["bufferViews"].append(view)
            buf.extend(binary)
            buf.extend(bytes(-len(buf)%4))
            return len(doc["bufferViews"])-1
        def attr(values,width=3,bounds=False):
            raw=np.array(values,dtype='<f4' if width>1 else '<u2').reshape(-1,width)
            info=dict(bufferView=section(raw.tobytes()),componentType=5126 if width>1 else 5123,
                      count=len(raw),type={1:"SCALAR",2:"VEC2",3:"VEC3"}[width])
            if bounds:info.update(min=raw.min(0).tolist(),max=raw.max(0).tolist())
            doc["accessors"].append(info)
            return len(doc["accessors"])-1
        assert len(p)<65536 and np.isfinite(p).all() and np.isfinite(q).all()
        attrs=dict(POSITION=attr(p,3,True),NORMAL=attr(n),TEXCOORD_0=attr(self.uv,2),TEXCOORD_1=attr(self.loc,2))
        primitive=dict(attributes=attrs,indices=attr(faces,1),material=0,
                       targets=[dict(POSITION=attr(q-p,3,True),NORMAL=attr(m-n))])
        doc["meshes"][0].update(name="Lotus_Canopy",primitives=[primitive])
        doc["images"][0]["bufferView"]=section(self.image)
        doc["buffers"]=[dict(byteLength=len(buf))]
        h=json.dumps(doc,separators=(',',':')).encode('utf8')
        h+=b' '*(-len(h)%4)
        (MODELS/'parasol.glb').write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(h)+len(buf),len(h),0x4e4f534a)
                     +h+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
        print('Lotus canopy',len(p),'vertices',len(faces),'triangles',len(self.handle),'grip vertices')

def hanging_lamp():
    """The pivot is on the tip of a bamboo rib. A separate swing is solved per lamp."""
    m=Mesh()
    brass,hi,wood,silk="b97937","ffda88","562222","d62b1c"
    m.band([Y*.001,Y*-.034],.00094,wood,0,n=5)
    m.bead(Y*-.004,.00244,hi,1,n=8,k=4)
    m.bead(Y*-.022,[.00233,.0034,.00233],"45c9ac",2,n=8,k=4)
    m.band([Y*-.032,Y*-.039],.0036,hi,1,n=7)
    m.form(O,[(-.067,.0091),(-.058,.0116),(-.046,.0108),(-.041,.0085)],"6ffff1",2,n=12)
    m.form(O,[(-.046,.014),(-.043,.020),(-.040,.011),(-.036,.006),(-.033,.002)],wood,0,n=6)
    m.form(O,[(-.046,.0143),(-.043,.0197),(-.042,.0196)],brass,1,n=6)
    m.form(O,[(-.074,.0021),(-.070,.010),(-.068,.0140),(-.066,.0148),(-.064,.0107)],wood,0,n=6)
    m.form(O,[(-.069,.0122),(-.067,.0151),(-.066,.0151)],brass,1,n=6)
    for a in cycle(6):
        d=radial(a)
        m.band([Y*y+d*r for y,r in [(-.035,.0044),(-.040,.010),(-.042,.016),(-.041,.020),(-.038,.023)]],
               lambda t:.00121*(1-.32*t),hi,1,n=4)
        m.band([Y*y+d*r for y,r in [(-.045,.013),(-.048,.0145),(-.059,.014),(-.067,.0118)]],
               .00139,brass,1,n=5)
        m.bead(Y*-.045+d*.019,.0017,hi,1,n=6,k=3)
    m.bead(Y*-.075,[.0038,.0041,.0038],hi,1,n=7,k=4)
    for a in cycle(5):
        d=radial(a)
        m.band([Y*-.077,Y*-.083+d*.0012,Y*-.094+d*.00246,Y*(-.103+.0021*sin(a))+d*.0049],
               lambda t:.00124*(1-.66*t**3),silk if cos(a)>.0 else "9e1c19",3,
               lambda p:max(0,(-p[1]-.077)/.028),n=4)
    return m

if __name__=="__main__":
    s=Parasol()
    s.paper()
    s.crown()
    s.export()
    write('parasol_rites',dict(Lantern=hanging_lamp()))
