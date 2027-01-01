"""Build the original transverse bamboo flute, ceremonial hair and portrait in model space.

Run with Python 3 and numpy. No external geometry, images or random data.
The neck pivots at the seated rig's Head. The embouchure is the local origin.
The six tone holes match the contact coordinates in duet_player.gd. UV.x selects strand or finish.
"""
import json
import math
import struct
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parents[2]/'rift/models/qin_duet.glb'
TAU = math.tau
V = lambda *a: np.array(a, dtype=float)
up, right, front = np.eye(3)[[1, 0, 2]]
def unit(v):
    return v/max(1e-10, np.linalg.norm(v))

class Surface:
    def __init__(self):
        self.p,self.n,self.c,self.u,self.i = [],[],[],[],[]

    def grid(self, points, dye, tag=0, loop=True):
        rows = np.array(points)
        r,k,_ = rows.shape
        idx = len(self.p)
        along = np.gradient(rows,axis=0)
        across = np.roll(rows,-1,axis=1)-np.roll(rows,1,axis=1) if loop else np.gradient(rows,axis=1)
        nn = np.cross(along,across)
        # An outward hint for axial solids (the ends can be almost flat).
        if loop and np.sum((rows-rows.mean(axis=1,keepdims=True))*nn)<0: nn *= -1
        if not loop and nn[:,:,2].mean()<0:nn *= -1
        nn /= np.maximum(.00000000001,np.linalg.norm(nn,axis=2,keepdims=True))
        self.p.extend(rows.reshape(-1,3))
        self.n.extend(nn.reshape(-1,3))
        colors = np.broadcast_to(dye,(r,k,3))
        self.c.extend((np.clip(colors/255.,0.,1.)**2.2).reshape(-1,3))
        self.u.extend([(tag,1-i/(r-1)) for i in range(r) for j in range(k)])
        for i in range(r-1):
            for j in range(k if loop else k-1):
                a = idx+i*k+j
                b = idx+i*k+(j+1)%k
                if np.dot(np.cross(rows[i+1,j]-rows[i,j],rows[i,(j+1)%k]-rows[i,j]),nn[i,j])>0:
                    self.i.extend([a,a+k,b,b,a+k,b+k])
                else:
                    self.i.extend([a,b,a+k,b,b+k,a+k])

    def bead(self, centre, size, dye, tag=0, rot=0., sides=10, rings=7, tilt=0.):
        # Elliptical volumes rolled across the portrait and tilted along Z.
        c,d = math.cos(rot),math.sin(rot)
        M = np.array([[c,-d,0],[d,c,0],[0,0,1.]])
        c,d = math.cos(tilt),math.sin(tilt)
        M=M@np.array([[1.,0,0],[0,c,-d],[0,d,c]])
        ph=np.linspace(-1.562,1.562,rings)[:,None]
        az=np.arange(sides)*TAU/sides
        xyz = np.stack(np.broadcast_arrays(np.cos(ph)*np.sin(az),np.sin(ph),np.cos(ph)*np.cos(az)),axis=2)
        self.grid(centre+(xyz*size)@M.T, dye, tag)

    def vein(self, points, radius, dye, tag=0, flat=1., sides=7, segments=0, pole=front):
        # Catmull-Rom path with parallel transported local section.
        p = np.array(points)
        rr = np.broadcast_to(radius,(len(p),))
        if segments:
            start=np.arange(len(p)-1)
            a,b,c,d = [p[np.clip(start+n,0,len(p)-1)] for n in [-1,0,1,2]]
            t=np.arange(segments)[None,:,None]/segments
            path=b[:,None]+.5*t*((c-a)[:,None]+t*((2*a-5*b+4*c-d)[:,None]+t*((-a+3*b-3*c+d)[:,None])))
            p=np.vstack([path.reshape(-1,3),p[-1]])
            rr=np.interp(np.linspace(0,len(rr)-1,len(p)),np.arange(len(rr)),rr)
        ring=np.arange(sides)*TAU/sides
        tangent = np.gradient(p,axis=0)
        sections=[]
        for at,vec,width in zip(p,tangent,rr):
            direction=unit(vec)
            cross=np.cross(direction,pole)
            if np.linalg.norm(cross)<1e-5:cross=np.cross(direction,up)
            x=unit(cross)
            pole=unit(np.cross(x,direction))
            sections.append(at+width*(np.cos(ring)[:,None]*x+np.sin(ring)[:,None]*pole*flat))
        self.grid(sections,dye,tag)

jade=(87,221,188)
gold=(246,179,80)
sun=(255,230,155)
ink=(25,18,36)
hair=(39,29,49)
lit=(76,54,72)
lip=(178,38,44)
silk=(255,203,161)

def portrait():
    m=Surface()
    B,T=m.bead,m.vein
    B((0,.032,0),(.061,.096,.061),silk,sides=18)
    # Jaw narrowing into a small chin; the cheeks, eyes and nose all live
    # on the same loft so the silhouette stays clear in three-quarter view.
    contour=np.array([
        [.062,.012,.015,.067],[.072,.041,.045,.051],[.087,.067,.073,.034],
        [.110,.091,.092,.019],[.132,.102,.100,.014],[.161,.110,.111,.008],
        [.180,.113,.114,.005],[.204,.114,.118,.005],[.239,.112,.122,.001],
        [.275,.100,.107,-.004],[.307,.076,.087,-.014],[.324,.022,.021,-.012]])
    row=np.linspace(.062,.324,36)
    angle=np.arange(42)*TAU/42
    w,r,z=[np.interp(row,contour[:,0],col)[:,None] for col in contour.T[1:]]
    y=row[:,None]*np.ones_like(angle)
    x=w*np.sin(angle)
    z=z+r*np.cos(angle)
    def wash(a,b,c,d):
        return np.exp(-((abs(x)-a)/c)**2-((y-b)/d)**2)*np.clip(np.cos(angle)*2,0,1)
    z+=.025*wash(0,.137,.012,.016)+.013*wash(0,.16,.016,.036)-.004*wash(.05,.174,.03,.013)
    skin=np.array(silk)+wash(.07,.144,.045,.019)[:,:,None]*V(7,-50,-38)+wash(.052,.179,.049,.016)[:,:,None]*V(-18,-52,-27)
    m.grid(np.stack([x,y,z],axis=2),skin)
    B((0,.106,.113),(.024,.0045,.005),lip,rot=.04)
    B((0,.102,.113),(.016,.004,.005),(247,102,88))
    B((0,.231,.126),(.0044,.010,.0035),lip,rot=.04)
    B((0,.259,-.038),(.134,.124,.15),ink,sides=24,rings=16)
    B((0,.33,-.088),(.115,.108,.127),hair,tilt=.31,sides=24,rings=16)
    B((0,.39,-.096),(.068,.087,.095),ink,tilt=.55,sides=22,rings=15)
    for d in [-1,1]:
        def side(points):return [(d*x,y,z) for x,y,z in points]
        eye=side([(.022,.169,.119),(.041,.164,.112),(.061,.163,.102),(.078,.168,.089),(.093,.178,.074)])
        T(eye,[.001,.0038,.0049,.004,.0005],ink,segments=4)
        T(side([(.021,.193,.121),(.044,.201,.118),(.069,.204,.103),(.089,.203,.084)]),
          [.001,.005,.004,.0004],hair,segments=3)
        B((d*.11,.158,-.006),(.018,.034,.019),silk,rot=-d*.08)
        # Two looped black coiffures, raking gold pin, flower and pendant.
        T(side([(.0,.31,.103),(.048,.278,.112),(.106,.249,.068),(.127,.206,.009),(.112,.18,-.056),(.088,.24,-.111)]),
          [.028,.039,.035,.024,.042,.023],hair,segments=5,sides=12)
        T(side([(.004,.296,.131),(.069,.269,.134),(.119,.235,.081),(.127,.182,.044),(.119,.123,.059),(.132,.06,.023),(.156,.044,.0)]),
          [.004,.021,.018,.011,.008,.004,.0009],ink,3,flat=.64,segments=5)
        T(side([(.005,.282,.136),(.052,.245,.139),(.105,.235,.09),(.121,.186,.038)]),
          [.002,.004,.004,.001],lit,segments=5)
        T(side([(.012,.368,-.076),(.082,.446,-.068),(.135,.421,-.082),(.139,.356,-.102),(.068,.305,-.125),(.0,.32,-.097)]),
          [.026,.034,.029,.04,.036,.02],hair,segments=5,sides=13)
        T(side([(.0,.314,.085),(.057,.339,.057),(.104,.358,.004),(.121,.398,-.081)]),
          [.009,.006,.007,.002],gold,1,segments=4)
        for j in range(4):
            T(side([(.036*j,.297+.006*j,-.061),(.067+.018*j,.22,-.121),(.127+.013*j,.094,-.186),
                    (.135+.039*j,-.105,-.212),(.248+.023*j,-.292,-.249),(.334+.035*j,-.35,-.309),(.42+.065*j,-.54+.026*j,-.37)]),
              [.04,.051,.046,.045,.037,.018,.001],ink if j%2 else hair,3,flat=.51,segments=4,sides=8)
        T(side([(.062,.269,-.011),(.11,.29,.021),(.17,.36,.041),(.23,.401,.055)]),
          [.004,.006,.005,.001],gold,1,segments=3)
        for j in range(5):
            a=j*TAU/5
            B((d*(.117+.025*math.cos(a)),.301+.025*math.sin(a),.05),(.027,.014,.009),sun if j%2 else gold,1,d*a,sides=7)
        B((d*.12,.30,.067),(.014,.014,.012),lip,1)
        for j in [0,1]:
            x0=d*(.158+.036*j)
            y0=.145+.04*j
            T([(x0,.363+.013*j,.043),(x0,y0,.038)],.0024,gold,2,sides=5)
            for a in [.0,.028,.079]:
                B((x0,y0+a,.038),(.006,.011,.006),sun,2,sides=6,rings=4)
            B((x0,y0-.03,.038),(.010,.028,.01),jade,2)
        B((d*.123,.136,.015),(.012,.013,.012),gold,1)
        B((d*.124,.096,.017),(.009,.027,.009),sun,2)
        # Floating outer silk, separate from the hair and pulled by the wind.
        T(side([(.116,.325,-.033),(.15,.191,-.127),(.219,.096,-.183),(.334,-.015,-.271),
            (.461,.006,-.35),(.536,.095,-.38),(.603,.068,-.397),(.629,-.055,-.401)]),
          [.009,.018,.025,.029,.025,.023,.014,.001],(255,124,81),4,.16,8,5)
    return m

def dizi():
    # Hollow cane with a slightly swollen ivory-lined foot, smoked bands,
    # a membrane hole and six finger holes, and two loose silk tassels.
    m=Surface()
    B,T=m.bead,m.vein
    wood=(234,148,48)
    dark=(75,28,23)
    shell=(255,224,144)
    def tube(x0,x1,r,dye,tag=0):
        T([(x0,0,0),(x1,0,0)],r,dye,tag,sides=20)
    tube(-.544,.164,.0156,wood)
    for j in range(9):
        a=TAU*j/9
        y,z=.01537*math.sin(a),.01537*math.cos(a)
        T([(-.526,y,z),(-.27,y,z),(.145,y,z)],[.00031,.00096,.00029],(255,206,98),0,sides=5)
    for direction,x in [(-1,-.544),(1,.164)]:
        tube(x-direction*.024,x,.018,shell,1)
        tube(x-direction*.045,x-direction*.024,.0178,dark)
        for j in [.023,.044,.049]:
            tube(x-direction*j,x-direction*(j+.003),.0184,gold,1)
        B((x,0,0),(.0014,.018,.018),sun,1,sides=18)
        B((x+direction*.0013,0,0),(.0017,.0125,.0125),ink,0,sides=18)
    for x in [-.428,-.367,-.24,-.117,.054,.091]:
        tube(x-.006,x+.006,.0167,dark)
        for j in [-.006,.004]:
            tube(x+j,x+j+.002,.017,gold,1)
    for i,x in enumerate([0.,-.071,-.145,-.172,-.199,-.268,-.295,-.322,-.391,-.407]):
        B((x,.0151,0),(.0074,.0024,.0075),dark)
        B((x,.0163,0),(.0061,.0021,.0062),silk if i==1 else ink)
    # The embouchure is just below the lower lip.
    for i in [-1,1]:
        x=-.467+i*.007
        end=x+.011*i
        T([(x,.014,0),(x,0,.016),(x,-.019,0),(end,-.057,0),(end,-.092,.003)],.0027,lip,3,segments=4)
        B((end,-.09,.003),(.009,.014,.009),jade,3)
        B((end,-.109,.003),(.008,.007,.008),gold,3)
        for j in range(7):
            a=TAU*j/7
            v=.014*math.sin(a)
            z=.011*math.cos(a)
            T([(end,-.108,.003),(end+v*.34,-.14,z*.55),(end+v,-.21+i*.019,z),
               (end+v*1.22,-.255+i*.021+.016*math.sin(a*5),z*1.2)],
              [.003,.0046,.0039,.00041],lip if j%2 else (242,66,22),3,segments=3,sides=5)
    return m


def export(path):
    blob=bytearray()
    doc={'asset':{'version':'2.0'},'bufferViews':[],'accessors':[],'nodes':[], 'meshes':[],
         'scene':0, 'scenes':[{'nodes':[0,1]}]}
    def attr(items,kind):
        a=np.asarray(items,dtype='<u4' if kind=='SCALAR' else '<f4')
        assert np.isfinite(a).all()
        entry={'buffer':0,'byteOffset':len(blob),'byteLength':a.nbytes}
        blob.extend(a.tobytes())
        i=len(doc['accessors'])
        doc['bufferViews'].append(entry)
        doc['accessors'].append({'bufferView':i,'componentType':5125 if kind=='SCALAR' else 5126,
           'count':len(a),'type':kind,'min':np.atleast_1d(a.min(axis=0)).tolist(),'max':np.atleast_1d(a.max(axis=0)).tolist()})
        return i
    for name,m in [('ZhiYin',portrait()),('QuDi',dizi())]:
        print(name,len(m.p),len(m.i)//3)
        primitive={'attributes':{'POSITION':attr(m.p,'VEC3'),'NORMAL':attr(m.n,'VEC3'),'COLOR_0':attr(m.c,'VEC3'),
                                'TEXCOORD_0':attr(m.u,'VEC2')},'indices':attr(m.i,'SCALAR')}
        doc['nodes'].append({'name':name,'mesh':len(doc['meshes'])})
        doc['meshes'].append({'name':name,'primitives':[primitive]})
    doc['buffers']=[{'byteLength':len(blob)}]
    js=json.dumps(doc,separators=(',',':')).encode()
    js+=b' '*(-len(js)%4)
    path.write_bytes(struct.pack('<4s4I',b'glTF',2,28+len(js)+len(blob),len(js),0x4e4f534a)+js+
                     struct.pack('<I4s',len(blob),b'BIN\0')+blob)

if __name__=='__main__':
    export(OUT)
