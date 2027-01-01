"""Moon Eater, a coiling white fox. Build the actual in-game mesh in Blender.

blender -b --factory-startup --python-exit-code 1 -P tools/rift/build_moon_fox.py
[-- <model folder>]. Curves are in the artist's 1536 by 1024 working grid.
Positive depth faces the camera. UV2 addresses painted fur on the solid
animal. The plumes use a second set of comb coordinates in COLOR.rgb.
"""
from pathlib import Path
from math import pi, tau, sin, cos, atan2, sqrt, exp
from random import Random
import sys
import bpy
from mathutils import Vector as V
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_qin import Piece, make_material, rgb, smooth, mix, export

rng = Random(24137)
OX, OY, UNIT = 711., 410., 482.
PEARL, MILK, ICE, STEEL = 'dde6f1', 'fffdf7', 'b0c8dc', '647d9b'
INK, NIGHT, MIST, BLUE = '142137', '1c3248', '73aec3', '3689a5'
BODY, REACH, FOLD, RUFF, HAUNCH, SKULL, LID, EAR_L, EAR_R = range(9)
TAIL = 9
BLAZE, IRIS, GUARD, MOON, SLIVER, DROPS = range(18,24)
NOSE, JAW, MUZZLE = range(24,27)


def grid(p):
    x,y,z=p
    return V(((x-OX)/UNIT,(OY-y)/UNIT,z/UNIT))


def pigment(c):
    return rgb(c) if isinstance(c,str) else c


def ramp(colors):
    pc=[(f,pigment(c)) for f,c in colors]
    def at(t):
        if t<=pc[0][0]:return pc[0][1]
        for (a,A),(b,B) in zip(pc,pc[1:]):
            if t<=b:return mix(A,B,(t-a)/(b-a))
        return pc[-1][1]
    return at


def sample(rows,t):
    u=max(0.,min(1.,t))*(len(rows)-1)
    i=min(len(rows)-2,int(u))
    f=u-i
    a,b,c,d=rows[max(0,i-1)],rows[i],rows[i+1],rows[min(len(rows)-1,i+2)]
    return b+.5*f*(c-a+f*(2*a-5*b+4*c-d+f*(3*(b-c)+d-a)))


def coat_uv(p,tag,bend):
    # UV coordinates are tied to each anatomical surface in its bind
    # pose. Tuck the hidden sides under adjacent patches of the same fur,
    # so a turned head never paints eyes on the throat below.
    x,y,z=p
    # Never fold a triangle across the two eye sockets. The front and
    # reverse are distinguished by depth in the fur shader instead.
    if tag in (RUFF,BODY):
        # Neck, underside and belly stay in the throat's value family.
        if tag==RUFF:
            x+=max(0.,626.-x)*.78
            y+=max(0.,178.-y)*.35
        else:
            # Fold the hidden portion of the neck into the brushwork
            # under the chin. Keep the map continuous across the flank.
            w=(1.-smooth(550.,682.,x))*(1.-smooth(296.,444.,y))
            x+=(538.-x)*.59*w
            y+=max(.0,345.-y)*.91*w
            y+=(412.-y)*.18*smooth(734.,887.,x)
    elif tag==REACH:
        if y>=422.:
            spine=[(422,620,41),(488,578,32),(558,535,23),(610,509,14),
                   (668,501,12),(704,495,13),(733,489,15),(756,487,8)]
            mid=np.interp(y,[q[0] for q in spine],[q[1] for q in spine])
            broad=np.interp(y,[q[0] for q in spine],[q[2] for q in spine])
            x=mid+max(-.89*broad,min(.86*broad,(x-mid)*.72))
    elif tag==FOLD:
        mid=476.+(y-440.)*.268
        x+=(mid-x)*.55*(1.-smooth(491.,533.,x))*smooth(434.,474.,y)
        y+=(444.-y)*.43*smooth(490.,519.,x)*(1.-smooth(23.,77.,abs(444.-y)))
    elif tag==HAUNCH:
        x=952.+.94*(x-952.)
        y=478.+.9*(y-478.)
    return (float(x)+.5)/1536.,(float(y)+.5)/1024.


class Pelt(Piece):
    # First UV contains a joint/strength tag and the local bend distance.
    # UV2 is a continuous fur coordinate, independent of the animation.
    def __init__(self):
        super().__init__()
        self.grain=[]

    def point(self,p,tone,part=0,bend=0.,u=0.,v=0.,coat=1.):
        if self is not veil and (part in (BODY,REACH,FOLD,RUFF,HAUNCH,SKULL,GUARD)):
            u,v=coat_uv(p,part,bend)
        elif TAIL<=part<TAIL+9:
            # A wisp keeps its own width, taper, and index, but reads
            # colour along a curved section of the original illustration.
            # The offset in UV2.y distinguishes it from a solid brush.
            sheet=v>1.5
            i=int(u//2)
            a=u-2*i
            tone=np.array((a,v-2.*sheet,i/16.))
            u,v=plume_uv(part-TAIL,bend,a,i)
            if sheet:v+=2.
        self.grain.append((u,v))
        return self.v(grid(p),tone,uv=(part+min(1.,max(0.,coat))*.3125,bend))

    def mesh(self,name):
        assert np.isfinite(self.p).all() and np.isfinite(self.cols).all()
        ob=self.finish(name,make_material(name+' pigment'))
        me=ob.data
        uv=me.uv_layers.new(name='Fur')
        ids=[loop.vertex_index for loop in me.loops]
        data=np.asarray(self.grain,dtype='f')[ids]
        data[:,1]=1.-data[:,1]
        uv.data.foreach_set('uv',data.ravel())
        me.uv_layers.active_index=0
        if name.startswith('Vapour'):
            # Store linear control values, not sRGB pigments.
            values=np.ones((len(self.cols),4),dtype='f')
            values[:,:3]=self.cols
            me.color_attributes['Pigment'].data.foreach_set('color',values.ravel())
        assert not me.validate(clean_customdata=False)
        me.calc_loop_triangles()
        return ob

    def ellipsoid(self,center,radii,tone,part,phase=0.,steps=14,bands=9):
        rings=[]
        for k in range(bands+1):
            u=k/bands
            a=(u-.5)*3.069
            ring=[]
            for j in range(steps):
                b=j*tau/steps
                x,y,z=radii[0]*cos(a)*cos(b),radii[1]*sin(a),radii[2]*cos(a)*sin(b)
                col=tone(u,b,center) if callable(tone) else tone
                ring.append(self.point(V(center)+V((x,y,z)),col,part,phase,cos(b),u))
            rings.append(ring)
        self.skin(rings)

    def lock(self,path,part,color,n=12,cuts=4,phase=None,coat=1.,flute=0.,offset=0.,tip=True):
        # Elliptical loft along a spatial spine. Each local frame is
        # perpendicular to its tangent, even on a reverse curl.
        pts=np.array([(*q,q[3]*.71) if len(q)==4 else q for q in path],dtype=float)
        count=(len(pts)-1)*cuts
        rings=[]
        for j in range(count+1):
            t=j/count
            v=sample(pts,t)
            origin=V(v[:3])
            tangent=V(sample(pts,t+.0005)[:3]-sample(pts,t-.0005)[:3]).normalized()
            side=V((tangent.y,-tangent.x,0.)).normalized()
            outside=side.cross(tangent).normalized()
            r=max(.12,v[3])
            depth=max(.095,v[4])
            wave=phase(t,origin) if phase else t
            ring=[]
            for i in range(n):
                a=tau*i/n
                groove=1.+flute*(.73*sin(5*a+5*t+offset)+.43*cos(7*a-3*t-offset))
                p=origin+(side*(r*cos(a))+outside*(depth*sin(a)))*groove
                tone=color(t,a,p) if callable(color) else color
                alpha=coat(t,a,p) if callable(coat) else coat
                # A mirrored transverse coordinate does not split normals.
                ring.append(self.point(p,tone,part,wave,cos(a)*.5+.5+offset,t,alpha))
            rings.append(ring)
        self.skin(rings,flip=False,caps=tip)


    def silk(self,path,part,tint,seed,phase=None,gain=1.,split=4,across=6,guide=None):
        # A bowed, tapered sheet embedded among the deeper locks, with
        # a strand coordinate from root to tip. Keep the vanishing
        # edge on a separate transparent layer, away from the eyeballs.
        pts=np.array(path,dtype=float)
        length=(len(path)-1)*split
        rings=[]
        for i in range(length+1):
            f=i/length
            x,y,z,w=sample(pts,f)
            # The centre of an offset lock may double back in a tight
            # curve. Use the parent frame there to avoid an inverted strip.
            if guide is not None:
                t,axis,turn=guide[i]
            else:
                t=V(sample(pts,f+.0007)[:3]-sample(pts,f-.0007)[:3]).normalized()
            o=V((t.y,-t.x,0.)).normalized()
            root=V((x,y,z))
            v=phase(f,root) if phase else f
            ring=[]
            for j in range(across):
                u=j/(across-1)
                a=2.*u-1.
                p=root+o*(a*w)
                if guide is not None:
                    # Inside an elbow, the offset must stay below the
                    # radius of curvature or the ribbon crosses itself.
                    offset=(p-axis).dot(o)
                    q=max(.0,offset*turn)
                    p+=o*(offset*((1.+q**3)**(-1./3.)-1.))
                p.z+=w*(.15*(1.-a*a)+.09*a*sin(seed*2.417+f*5.7))
                c=tint(f,a,p)*(.96+.16*sin(seed+3.7*f+a*3.9))
                ring.append(self.point(p,c,part,v,u+2*(seed%47),2.+f,gain))
            rings.append(ring)
        for a,b in zip(rings,rings[1:]):
            self.strip(a,b,wrap=False,flip=True)

    def brush(self,path,part,root,mid,end,phase=None,n=7,cuts=3,coat=1.,offset=0.):
        tint=ramp([(0.,root),(.61,mid),(1.,end)])
        self.lock(path,part,lambda t,a,p:tint(t)*(.956+.045*sin(a)),n,cuts,phase,coat,.031,offset)


def tufts(m,rows,part,palette=(STEEL,PEARL,MILK),phase=None,n=10):
    for i,path in enumerate(rows):
        m.brush(path,part,*palette,phase=phase,n=n,cuts=3,offset=.617*i)


def stray(m,spines,part,colors=(ICE,PEARL,MILK),amount=4,spread=8.,phase=None):
    # Replace subpixel tubes with small tapered locks. This is a soft,
    # translucent pigment, sampled in its own coordinates as the fox turns.
    coat=ramp([(0.,colors[0]),(.63,colors[1]),(1.,colors[2])])
    for curve in spines:
        for i in range(max(1,amount//3)):
            w=rng.uniform(3.2,7.8)
            end=rng.uniform(-spread*1.31,spread*1.31)
            path=[]
            for k,q in enumerate(curve):
                t=k/(len(curve)-1)
                x,y,z=q[:3]
                path.append((x+t*end+spread*.45*sin(pi*t)*sin(t*5.+i),
                             y+spread*(.58*cos(4.*t+i)+.23*sin(t*3.))+end*t*.47,
                             z+spread*.57*sin(i*1.6+t*4.),
                             w*(.56+1.28*sin(pi*t))*(1.-.91*t)))
            target=m if part in range(TAIL,TAIL+9) else veil
            target.silk(path,part,lambda f,a,p:coat(f),rng.randrange(46),phase,.77,3)


veil=Pelt()

# The coat is painted on true volumes. The two temples differ in width
# because the adult fox looks over its right shoulder, not dead ahead.
PROFILE=np.array([
    (119,547,4,134,11,0),(128,545,23,145,38,3),(138,539,48,158,59,9),
    (154,536,74,173,74,12),(174,534,86,189,81,16),
    (194,536,85,206,77,15),(212,539,79,220,69,14),
    (228,543,66,236,62,12),(241,547,55,248,55,10),
    (252,548,45,258,49,9),(265,550,33,270,44,6),
    (280,553,23,284,38,5),(296,558,18,301,30,2),
    (306,562,15,311,24,1),(315,563,10,315,16,0),(319,564,1,319,3,0)
],dtype=float)


def front(x,y):
    _,cx,w,z,d,skew=[np.interp(y,PROFILE[:,0],p) for p in PROFILE.T]
    u=max(-.997,min(.997,(x-cx)/w))
    arch=d*sqrt(1.-u*u)
    stop=exp(-((y-242.)/12.)**2)
    hollow=stop*(exp(-((x-531.)/10.)**2)+exp(-((x-574.)/7.)**2))
    return z+skew*u+arch-5.6*hollow


def socket(m,d):
    # Set a narrow almond in a hollow of the brow. The two eyelids
    # fold over the iris; only the tiny reflected point catches moonlight.
    a,b=((541.,250.),(511.,227.)) if d<0 else ((566.,250.),(586.,227.))
    width=6.27 if d<0 else 4.85
    x0,y0=a
    x1,y1=b
    def at(u,h):
        x=x0+u*(x1-x0)
        y=y0+(y1-y0)*u+sin(pi*u)*4.05
        y+=(2.*h-1.)*width*(sin(pi*u)*.99+.01)**.72*(1.32-.68*u)
        return x,y
    for tag in (LID,IRIS):
        rows=[]
        for j in range(17):
            t=j/16.
            row=[]
            for k in range(9):
                h=k/8.
                trim=tag==IRIS
                x,y=at((.072+.751*t) if trim else t,h*.69+.192 if trim else h)
                z=front(x,y)+(5.65 if trim else 2.85)+2.4*sin(h*pi)*sin(t*pi)
                c=ICE if trim else INK
                row.append(m.point((x,y,z),c,tag,h,t,h))
            rows.append(row)
        for a,b in zip(rows,rows[1:]):
            m.strip(a,b,wrap=False,flip=d<0)
    path=[]
    for f,w in [(0.,.22),(.18,2.2),(.53,4.),(.73,3.1),(1.,.3)]:
        x,y=at(f,.0)
        y-=4.4
        path.append((x,y,front(x,y)+.38,w*.84))
    m.brush(path,SKULL,ICE,PEARL,MILK)


def ears(m,d):
    tag=EAR_L if d<0 else EAR_R
    # One ear stands much closer. Concave auricles and overlapping rim.
    if d<0:
        data=[(183,497,33,211,10),(156,493,32,210,16),(123,487,25,215,18),
              (84,481,16,221,14),(54,479,7,229,6),(26,483,.8,235,.5)]
    else:
        data=[(186,575,26,190,1),(159,588,26,190,10),(129,600,22,182,12),
              (97,615,15,178,10),(72,630,8,181,7),(43,650,.8,185,.6)]
    data=np.array(data,dtype=float)
    def at(f,u):
        y,x,w,z,k=sample(data,f)
        return V((x+1.22*w*u,y,z+k*u))
    rows=[]
    for j in range(17):
        t=j/16.
        row=[]
        for k in range(22):
            a=tau*k/22.
            u=cos(a)
            p=at(t,u)
            rim=smooth(.48,.96,abs(u))
            crown=max(.025,(1.-t)**.66)
            # A continuous concave pinna, with enough thickness at the
            # very tip for the two surfaces to remain distinct in glTF.
            p.z+=crown*(16.*rim-20.*(1.-u*u)+19.*sin(a))
            row.append(m.point(p,STEEL,tag,t,.5+.5*u,.5+.5*sin(a)))
        rows.append(row)
    m.skin(rows,flip=True)
    for j in range(8):
        u=rng.uniform(-.86,.86)
        f=rng.uniform(.047,.21)
        path=[]
        for k,w in enumerate([3.1,6.4,4.5,1.]):
            t=k/3.
            q=at(f+t*.46,u*(1.-t*.47))
            q.z+=34.+5.*sin(pi*t)
            path.append((*q,w))
        veil.silk(path,tag,lambda t,a,p:rgb(ICE),6+j,lambda t,p:f+t*.46,.59,5,4)


def face(m):
    ears(m,-1)
    ears(m,1)
    rows=[]
    for j in range(41):
        t=j/40.
        y,cx,w,z,depth,bias=sample(PROFILE,t)
        row=[]
        for k in range(38):
            a=tau*k/38.
            u=cos(a)
            x=cx+w*u
            zz=z+bias*u+depth*sin(a)
            if sin(a)>0.:
                zz-=5.6*exp(-((y-242.)/12.)**2)*(exp(-((x-531.)/10.)**2)+exp(-((x-574.)/7.)**2))
            row.append(m.point((x,y,zz),PEARL,SKULL,t,u*.5+.5,t))
        rows.append(row)
    m.skin(rows)
    # Cheek masses slope down and out under the ears. Long, sparse
    # flyaway hairs are independent of the main jaw.
    tufts(m,[
        [(501,193,183,28,29),(476,185,192,18,34),(452,178,190,9,15),(429,155,180,.3,.4)],
        [(508,211,209,40,35),(475,216,203,34,37),(445,210,182,14,18),(413,196,174,.33,.27)],
        [(518,248,193,22,36),(482,232,174,33,38),(454,241,171,13,16),(423,267,149,.29,.3)],
        [(498,248,209,19,26),(477,246,184,14,20),(455,257,155,6,12),(438,285,130,.3,.3)],
        [(572,193,174,29,34),(602,190,174,31,37),(637,165,163,11,18),(666,156,108,.41,.4)],
        [(579,233,172,25,25),(612,220,168,24,32),(653,215,144,9,16),(692,226,134,.32,.46)]
    ],SKULL,n=14)
    for d in (-1,1):socket(m,d)
    # A low black nose plane and paired whisker pads. Keep the nasal
    # bridge, lip and lower jaw in relief when the head turns sideways.
    m.lock([(562,302,330,4,4),(563,304,335,10.7,5.4),(564,308,337,10.1,6.8),
            (564,312,336,6.1,5.6),(564,315,332,1.8,2)],NOSE,INK,20,3)
    m.lock([(549,258,239,31,20),(552,274,265,23,21),(557,302,294,16,16),
            (563,316,313,11,10),(564,321,319,4,5)],JAW,'a5b7cc',18,4)
    for d in (-1,1):
        m.ellipsoid((564+5.1*d,308.9,342.47),(2.57,1.45,1.11),INK,NOSE,-1.,10,6)
        m.lock([(553+d*9,285,302,5,6),(557+d*9,296,312,8,8),
                (561+d*8,305,323,7.6,9),(564+d*6,314,325,4.5,4.4)],
               MUZZLE,PEARL,14,4)
        path=[]
        for x,y,z,r in [(0,315,332,.7),(8,316,327,.95),(13,311,322,.95),
                        (16,303,311,.8),(18,294,297,.34)]:
            path.append((564.+d*x,y,z,r,r*.8))
        m.lock(path,JAW,'25344b',6,3,phase=lambda f,p:-1.)
        for j in range(3):
            x,y=559.+d*(16-j*1.8),292.+j*3.4
            whisk=[(x,y,319.+j*3.,1.02),(x+d*24,282.+11*j,326.,1.73),
                   (x+d*59,283.+10*j,315.,1.23),(x+d*(85.+j*11),311.+14*j,295.,.21)]
            veil.silk(whisk,GUARD,lambda t,a,p:rgb('e4f9ff'),4+j,gain=.8,split=6,across=3)
    cut=[]
    for x,y,w in [(555,195,.3),(556,208,1.52),(558,218,3.55),(559,225,1.83),(559,235,.15)]:
        cut.append((x,y,front(x,y)+2.45,w,1.44))
    m.brush(cut,BLAZE,'854757','c84d49','db7558',n=9)

def trunk(m):
    # A long uphill line from the haunch to the withers and the lifted
    # nape. Guard hair covers the joints as the animal bows and twists.
    shade=ramp([(0.,'354c6e'),(.275,'879fbe'),(.46,'c5d8e8'),(.63,'d6dfea'),
                (.78,'dee5ef'),(1.,'bcd2e2')])
    def coat(t,a,p):
        return shade(t)*(.78-.14*cos(a)+.18*sin(a)+.029*cos(8.*a+4.*t))
    m.lock([(1042,514,-99,35,30),(986,491,-63,72,68),(918,453,-10,89,90),
            (834,431,33,71,74),(766,410,75,73,80),(708,385,95,105,98),
            (657,362,119,128,121),(619,301,96,118,116),
            (606,247,112,98,92),(561,227,110,83,84),(519,233,109,58,57)],
           BODY,coat,28,5,flute=.017)
    # The pale bank along the spine joins the root of the nine tails.
    paths=[]
    for i in range(3):
        p=i/2.
        paths.append([(654+14*p,282+47*p,152+34*p,11,14),
            (712,323+33*p,143+34*p,27-11*p,24),
            (792,367+21*p,95+45*p,22,18),
            (854,372+29*p,56+38*p,7,8),
            (879+43*sin(i*1.7),355+46*p,2+38*p,.36,.4)])
    tufts(m,paths,BODY,('91abc5','dfeaf4','fcfdfe'))
    stray(m,paths[::2],BODY,amount=3,spread=7.,colors=(ICE,PEARL,MILK))
    # Staggering the individual taper and wind direction avoids a scalloped edge.
    sweeps=[[(567,220,117,62,42),(637,195,113,63,61),(724,195,64,35,37),
             (795,226,14,8,11),(871,199,-18,.47,.4)],
            [(539,223,172,52,38),(650,217,172,68,85),(729,244,125,49,53),
             (783,283,69,27,28),(877,291,18,.23,.8)],
            [(595,221,153,43,33),(646,278,183,69,59),(725,310,146,34,48),
             (787,330,77,15,21),(850,329,49,.39,.31)],
            [(557,192,170,26,19),(607,166,140,41,34),(669,163,134,21,16),
             (729,156,125,8,6),(783,119,113,.48,.42)]]
    tufts(m,sweeps,RUFF,('8fa9c8','e5ecf6','f6fcff'),n=13)
    stray(m,sweeps,RUFF,amount=11,spread=27.)
    chest=[]
    for i in range(1,7,2):
        chest.append([(545+14*i,252,124+2*i,26,26),(532+17*i,327,131+1*i,33,31),
                      (532+19*i,395,119,20,21),(556+20*i,427+13*sin(i),81,10,10),
                      (556+i*19,471+26*cos(2*i),52,.3,.3)])
    tufts(m,chest,BODY,('51637f','95acc1','c2d7ea'))
    stray(m,chest[1::2],BODY,amount=4,spread=14.)

def forelegs(m):
    # Two different actions in profile. Shoulder, elbow, carpus and digits
    # are solved around their own pivots in the pose shader.
    dusk=ramp([(0.,'8995ab'),(.22,'aabaca'),(.57,'8f9eaf'),(.91,'7b8b9f'),(1.,'728698')])
    m.lock([(588,329,42,62,50),(584,399,19,53,45),(557,437,35,36,32),
            (509,435,57,17,18),(476,440,84,16,17),(481,473,92,14,14),
            (490,506,97,15,14),(499,518,100,12,11)],
           FOLD,lambda t,a,p:dusk(t)*(.876+.164*cos(a)+.08*sin(a)),16,5,flute=.028)
    chalk=ramp([(0.,'a9b9cd'),(.21,'dde5ef'),(.42,'b3c6dd'),(.55,'e1ebef'),
                (.71,'d8e4ed'),(.86,'ccdae5'),(1.,'8091a8')])
    m.lock([(619,265,155,19,20),(634,316,196,63,57),(630,372,207,52,56),
            (622,414,224,44,45),(598,473,246,37,43),(548,545,265,24,26),
            (509,603,284,16,15),(504,647,301,13,14),(492,692,319,12,12),
            (486,715,328,19,14),(488,732,339,13,8)],
           REACH,lambda t,a,p:chalk(t)*(.886+.17*cos(a)+.105*sin(a)+.039*sin(7.*a)),20,5,
           flute=.027)
    def bends(t,p):return .19+.24*t
    arms=[]
    for j in range(3):
        g=j/2.
        arms.append([(614+28*g,337,230+12*g,12,11),
                     (609+32*g,383,231+17*g,16,13),(631+31*g,418,240,10,9),
                     (658+33*g+8*sin(j*3.),406+11*g+16*sin(j*1.5),218,.4,.38)])
    tufts(m,arms,REACH,('99a9bf','bfccdb','cbd5e1'),bends,n=8)
    stray(m,arms[::2],REACH,amount=3,spread=10.,phase=bends)
    # A thin fringe catches light along the near wrist and the curve
    # of the far forearm. Its bend is sampled from the same bones as the paw.
    for i in range(4):
        a=i/3.
        path=[(602+a*14,453,273,11),(572+a*21,511,288,26),
              (534+a*15,562,295,16),(522+a*7,594,291,7),(506+12*a,639,313,.32)]
        veil.silk(path,REACH,lambda f,u,p:mix(rgb('8294ab'),rgb('f9fcff'),f),6+i,
                  lambda f,p:.37+f*.298,.72)
        path=[(559,435+a*4,47,13),(515,440-11*a,75,23),(473+a*5,437,96,18),
              (479+a*6,464,107,12),(483+a*11,497,104,.29)]
        veil.silk(path,FOLD,lambda f,u,p:mix(rgb('b8c5d6'),rgb('f1f4f9'),f),14+i,
                  lambda f,p:.29+f*.56,.91)
    for tag,cen,turn,size in [(REACH,(486,728,342),-.16,1.),(FOLD,(499,517,100),-.55,.8)]:
        for i in [-1.5,-.5,.5,1.5]:
            x=cen[0]+i*8.65*size
            y=cen[1]+(5.-3.3*abs(i))*size
            z=cen[2]+(2.5-abs(i))*size
            def toe(dx,dy,dz,w):
                return (x+size*(cos(turn)*dx-sin(turn)*dy),y+size*(cos(turn)*dy+sin(turn)*dx),
                        z+dz*size,w*size,w*size*.89)
            m.lock([toe(-.98*i,-15,-5,4.7),toe(0,0,1,5.62),toe(.35*i,8,4,4.3),
                    toe(.32*i,12,4,1.5)],tag,
                   lambda t,a,p:mix(rgb('8798ad'),rgb('d8e1e6'),.23+.21*cos(a)+.33*sin(a)),
                   7,3,lambda t,p:1.)
            m.brush([toe(.2*i,9,3,2.7),toe(.35*i,16,3,2.),toe(.43*i+1.,22,-1,.19)],
                    tag,'647484','2b4056','1a2b41',lambda t,p:1.,6,2)


def mantle(m):
    white=('737c98','edf0f8','c1dbef')
    ice=('647997','bdc9d9','c6e4e7')
    bright=('a8bace','f8f9fe','e2e8ed')
    dark=('435976','71859f','96aec5')
    def strokes(part,paths,palette=white,phase=None,count=3):
        tone=ramp([(0.,palette[0]),(.49,palette[1]),(1.,palette[2])])
        for controls in paths:
            for k in range(max(1,count-2)):
                phase_shift=rng.uniform(.0,tau)
                reach=rng.uniform(-.2,.42)
                r=rng.uniform(.32,.79) if k else 1.
                path=[]
                for j,(x,y,z,w) in enumerate(controls):
                    u=j/(len(controls)-1)
                    s=sin(pi*u)
                    drift=sin(phase_shift+u*5.3)+.47*cos(phase_shift+7.*u)
                    x+=w*(drift*.27+reach*s)+reach*u**3*49.
                    y+=w*drift*.37+u**3*reach*41.
                    z+=w*(.29+.32*sin(phase_shift+u*1.13))
                    path.append((x,y,z,max(.15,w*r)))
                m.silk(path,part,lambda f,a,p:tone(f),rng.randrange(46),phase,
                       rng.uniform(.64,.99),4)
    # Ear roots and swept temples. Their long fibres follow the skull,
    # not the crest, so the gaze stays clear through the entire strike.
    strokes(SKULL,[
        [(529,183,212,18),(510,156,211,28),(492,119,213,14),(483,104,197,8),(477,94,189,.26)],
        [(552,195,256,16),(548,165,241,23),(543,129,202,12),(551,101,155,6),(545,81,138,.4)],
        [(550,186,235,19),(562,143,218,18),(584,116,199,14),(598,101,176,7),(603,80,155,.4)],
        [(512,202,241,21),(476,191,237,24),(432,152,208,19),(411,119,198,9),(432,61,153,.4)],
        [(562,193,204,17),(598,168,220,19),(650,137,199,14),(681,127,186,7),(709,88,149,.38)]
    ],bright,count=3)
    strokes(SKULL,[
        [(503,215,240,14),(469,198,248,27),(419,191,232,22),(384,177,215,14),(381,133,190,.6)],
        [(494,204,258,15),(467,204,259,22),(428,213,237,18),(390,225,191,11),(365,268,160,.7)],
        [(497,241,248,17),(480,227,249,24),(440,226,233,23),(400,250,201,16),(393,289,191,.4)],
        [(491,245,247,13),(461,232,242,22),(432,246,213,14),(423,274,197,9),(428,314,153,.36)],
        [(583,207,268,20),(605,190,230,28),(647,178,196,21),(674,159,162,16),(727,151,127,.6)],
        [(581,235,252,14),(613,216,228,25),(668,202,197,19),(720,169,156,9),(746,159,134,.4)]
    ],ice,count=3)
    # The silver crest is carried by the neck while the narrow upper and
    # lower contours flow out along the spine in a second, slower rhythm.
    strokes(RUFF,[
        [(550,207,196,46),(635,187,227,47),(710,197,199,41),(793,209,161,22),(860,154,131,.95)],
        [(563,194,202,30),(608,169,222,31),(684,157,189,32),(755,170,159,17),(828,139,131,.77)],
        [(566,216,213,47),(647,216,249,61),(711,236,225,46),(798,275,155,21),(897,238,114,.4)],
        [(569,247,202,39),(635,246,262,58),(716,274,218,39),(784,317,171,16),(910,311,84,.66)]
    ],white,count=4)
    strokes(BODY,[
        [(620,281,192,51),(691,292,231,51),(752,355,201,44),(820,372,142,32),(927,335,127,1.)],
        [(691,316,215,53),(738,351,211,38),(849,407,145,42),(938,392,122,36),(1042,399,98,.72)],
        [(633,350,239,44),(719,385,227,51),(817,423,164,45),(951,465,148,43),(1022,536,128,.34)]
    ],white,count=5)
    strokes(BODY,[
        [(661,394,215,59),(699,453,172,37),(663,466,132,27),(655,495,108,14),(618,531,82,.37)],
        [(677,360,206,45),(750,428,197,51),(842,453,168,51),(947,478,188,44),(979,551,134,.83)],
        [(664,418,215,61),(787,433,161,44),(854,479,158,39),(879,505,154,24),(851,552,153,.28)]
    ],ice,count=4)
    strokes(BODY,[
        [(507,223,181,38),(510,273,209,54),(539,316,227,39),(563,381,203,22),(535,431,157,.53)],
        [(519,236,151,47),(507,292,203,49),(533,351,204,37),(578,379,200,27),(597,459,104,.8)],
        [(592,277,182,35),(535,316,195,39),(573,387,185,44),(612,411,165,31),(646,486,148,.7)]
    ],dark,count=3)
    strokes(HAUNCH,[
        [(835,401,114,32),(918,434,141,61),(1004,490,169,60),(1036,557,156,41),(991,631,151,.87)],
        [(826,395,123,42),(907,401,154,62),(989,421,156,53),(1058,437,131,35),(1156,410,80,.9)],
        [(868,430,104,32),(959,447,153,46),(992,498,195,36),(944,547,203,23),(818,570,175,.8)],
        [(928,473,122,39),(984,531,184,50),(932,567,198,28),(853,560,191,25),(779,578,144,.66)]
    ],ice,count=3)
    strokes(REACH,[
        [(606,280,232,42),(660,279,245,62),(718,325,239,48),(744,349,207,33),(800,360,173,.7)],
        [(592,302,220,48),(643,302,268,58),(686,339,270,37),(687,373,258,18),(740,415,201,.8)],
        [(612,294,204,32),(610,332,277,29),(619,378,289,31),(638,404,251,30),(704,429,217,.79)],
        [(648,318,215,32),(647,359,260,51),(629,401,273,39),(589,441,291,26),(553,520,277,.4)]
    ],bright,lambda u,p:.015+.36*u,4)
    strokes(REACH,[
        [(629,400,246,33),(606,452,286,38),(589,494,300,23),(564,527,303,13),(553,568,275,.98)],
        [(623,405,242,42),(626,438,256,31),(601,480,280,36),(564,503,293,22),(525,594,294,.64)]
    ],white,lambda u,p:.26+.31*u,3)


def guard_hairs(m):
    # Lock groups lead the eye out of the mass and away from the seams
    # around the jaw and elbow. Long tips are staggered in depth. These
    # are tapered three-vertex sections, not screen-space fur outlines.
    breeze=Random(10281)
    def tuft(tag,spine,amount,width,drift,gain=1.,phase=None):
        for j in range(amount):
            u=(j+.5)/amount-.5
            length=breeze.uniform(.81,1.1)
            phase0=breeze.uniform(0,tau)
            path=[]
            for idx,(x,y,z) in enumerate(spine):
                t=idx/(len(spine)-1)
                wave=sin(t*4.4+phase0)
                dx,dy=x-spine[0][0],y-spine[0][1]
                norm=max(1.,sqrt(dx*dx+dy*dy))
                dx,dy=dx/norm,dy/norm
                fall=u*drift*(.6+t)+wave*t*7.5
                point=(x+(length-1.)*(x-spine[0][0])-dy*fall,
                       y+(length-1.)*(y-spine[0][1])+dx*fall,
                       z+3.3*j+wave*4.,width*(.26+.81*sin(pi*t))*(1.-.70*t))
                path.append(point)
            tint=mix(rgb('aec6dc'),rgb('fffaf5'),breeze.uniform(.12,.92))
            m.silk(path,tag,lambda f,a,p:tint,5+j,phase,gain,4,3)
    # Beneath each eye the coat opens in three tiers. Leave the inner
    # triangle of the face clear even when the ears turn or the fox dives.
    for d in (-1,1):
        tuft(SKULL,[(542+d*33,217,274),(541+d*65,204,260),(541+d*110,180,240),
                    (541+d*146,177,209),(541+d*171,150,180)],4,8.,36.)
        tuft(SKULL,[(544+d*28,240,281),(544+d*57,231,269),(543+d*88,229,247),
                    (537+d*128,243,233),(528+d*153,278,202)],4,6.,29.)
        tuft(SKULL,[(547+d*26,251,279),(545+d*48,243,260),(543+d*76,252,242),
                    (542+d*102,285,205),(551+d*121,317,180)],5,9.,38.,.87)
        tuft(SKULL,[(538+d*16,188,263),(539+d*18,153,241),(534+d*21,118,199),
                    (536+d*28,97,169),(537+d*23,70,148)],3,5.,23.)
        tuft(SKULL,[(539+d*21,203,274),(534+d*29,168,262),(531+d*43,133,238),
                    (536+d*58,112,225),(538+d*66,81,209)],5,14.,32.)
        tuft(SKULL,[(533+d*6,198,288),(539+d*7,165,265),(548+d*11,134,252),
                    (530+d*22,114,221),(534+d*17,80,189)],5,13.,41.)
        tuft(SKULL,[(545+d*43,216,270),(535+d*63,200,249),(532+d*70,174,248),
                    (535+d*89,146,220),(540+d*102,109,185)],3,11.,20.)
    tuft(RUFF,[(551,204,192),(614,159,213),(700,159,188),(767,149,144),
               (792,108,116)],4,5.,31.)
    tuft(RUFF,[(599,224,207),(674,200,259),(778,225,211),(846,219,156),
               (892,186,98)],5,7.,26.)
    tuft(RUFF,[(594,232,202),(694,242,241),(769,293,193),(864,315,118),
               (932,277,66)],5,9.,49.)
    tuft(BODY,[(610,301,167),(641,255,244),(712,275,229),(785,320,163),
               (876,321,94)],4,7.,30.)
    tuft(BODY,[(679,364,197),(756,356,183),(820,372,146),(902,359,88),
               (995,374,68)],5,8.,34.)
    tuft(BODY,[(715,406,179),(755,430,173),(841,458,141),(873,511,98),
               (833,569,66)],4,6.,37.,.64)
    tuft(BODY,[(523,247,184),(506,305,202),(535,369,199),(537,420,156),
               (505,463,127)],5,10.,37.,.62)
    tuft(BODY,[(544,229,214),(497,284,212),(498,347,207),(520,388,181),
               (508,415,168)],4,14.,30.,.73)
    tuft(BODY,[(551,276,214),(565,339,237),(613,413,215),(639,473,199),
               (612,515,176)],5,15.,49.,.78)
    tuft(REACH,[(593,336,256),(624,401,289),(661,426,272),(705,411,247),
                (740,385,225)],4,6.,23.,.92,lambda f,p:.14+.24*f)
    tuft(REACH,[(600,424,264),(607,447,290),(586,504,292),(537,571,304),
                (539,628,315)],3,5.,21.,.85,lambda f,p:.29+.35*f)

# One true brush, two broad translucent locks and six narrower veils.
# The three exposed arcs are deliberately different in radius and height.
# Keep the gap under the front wrist and leave both firing lanes legible.
BRUSH=[
    (918,446,-46,53),(1047,436,-32,74),(1138,365,8,92),
    (1186,255,35,101),(1262,169,39,83),(1305,90,31,54),
    (1291,21,30,33),(1234,-16,35,16),(1163,-6,31,6),(1136,42,20,.6)]
WAKES=[
    [(934,437,-140,41),(824,444,-171,72),(679,483,-189,74),(522,494,-211,45),
     (367,443,-217,64),(234,367,-210,52),(105,338,-196,29),(39,381,-164,14),(61,459,-134,.3)],
    [(938,441,-101,66),(1069,450,-87,102),(1187,414,-62,107),(1302,356,-51,92),
     (1418,366,-57,83),(1487,448,-53,52),(1484,540,-64,20),(1423,624,-46,.43)],
    [(952,440,-156,66),(1054,384,-132,94),(1194,334,-170,69),(1334,277,-206,75),
     (1414,186,-166,49),(1495,124,-176,33),(1547,164,-180,21),(1517,230,-175,.38)],
    [(971,459,-107,47),(964,365,-107,90),(914,288,-112,80),(963,217,-128,58),
     (1111,171,-125,40),(1194,90,-127,21),(1195,41,-107,.39)],
    [(983,452,-79,51),(1138,519,-92,90),(1271,538,-94,90),(1356,605,-88,71),
     (1341,698,-118,44),(1225,774,-105,22),(1113,810,-115,16),(1057,871,-112,.38)],
    [(938,453,-79,44),(933,537,-83,83),(835,574,-74,79),(714,581,-55,68),
     (558,651,-102,78),(392,613,-146,71),(244,529,-154,64),(137,556,-140,39),
     (73,636,-112,17),(2,656,-90,.46)],
    [(957,442,-83,33),(1086,459,-97,100),(1139,535,-142,81),(1155,646,-127,61),
     (1098,752,-148,49),(926,825,-126,31),(823,888,-146,15),(778,955,-133,.4)],
    [(933,438,49,47),(1034,546,66,96),(1075,670,72,96),(986,751,99,80),
     (859,738,116,70),(744,731,133,86),(625,818,112,70),(488,884,96,49),
     (339,850,72,23),(253,816,53,13),(161,874,32,.45)]
]

# Centreline and half width in pixels of four distinct painted locks.
# UVs travel with the fur even if a wisp curls over the moon or the flank.
COMBS=[np.asarray(strip,dtype=float) for strip in [
    [(976,447,36),(1071,393,45),(1134,322,40),(1187,249,55),
     (1241,202,61),(1301,151,48),(1334,93,27),(1327,40,14),
     (1289,14,9),(1235,4,3),(1189,22,1)],
    [(955,446,43),(1030,520,60),(1118,614,68),(1120,721,63),(1026,785,57),
     (904,769,70),(804,752,61),(711,777,62),(626,855,49),(538,913,32),
     (454,934,14),(376,918,6),(326,861,1)],
    [(965,428,29),(1055,445,46),(1139,449,57),(1225,395,62),(1301,366,68),
     (1383,379,50),(1451,426,50),(1478,494,33),(1471,573,17),(1425,634,4)],
    [(989,477,36),(992,563,40),(894,614,40),(767,595,46),
     (648,627,31),(557,670,17),(443,638,19),(332,549,44),(237,518,36),
     (148,547,26),(106,610,17),(66,645,4)]
]]


def plume_uv(idx,f,a,seed):
    row=COMBS[[3,2,0,2,2,3,1,1,0][idx]]
    t=max(.0,min(1.,f+.021*sin(seed*.85)*sin(pi*f)))
    x,y,r=sample(row,t)
    dx,dy,_=sample(row,t+.001)-sample(row,t-.001)
    lean=0. if seed==0 else .34*cos(5.3*seed+t*3.3)
    swing=((2.*a-1.)*(.91 if seed==0 else .63)+lean)*r/max(.00001,sqrt(dx*dx+dy*dy))
    return (x+dy*swing+.5)/1536.,(y-dx*swing+.5)/1024.


def plume_spine(base,f):
    # Smooth the control polygon before deriving cross-sections. The
    # central curve passes through each endpoint but has no sharp knots.
    step=.047*smooth(.0,.084,min(f,1.-f))
    return .25*sample(base,f-step)+.5*sample(base,f)+.25*sample(base,f+step)


def guide_frame(base,f):
    # Average over a short length, independent of the sampling density
    # of the individual strands. Signed curvature faces the inside edge.
    before=plume_spine(base,f-.058)[:3]
    now=plume_spine(base,f)[:3]
    after=plume_spine(base,f+.058)[:3]
    tangent=V(after-before).normalized()
    a,b=now[:2]-before[:2],after[:2]-now[:2]
    cross=a[1]*b[0]-a[0]*b[1]
    scale=np.linalg.norm(a)*np.linalg.norm(b)*np.linalg.norm(a+b)
    return tangent,V(now),2.44*cross/max(.0001,scale)


def plumes():
    limbs=[]
    rng=Random(85703)
    for idx,path in enumerate(WAKES+[BRUSH]):
        m=Pelt()
        tag=TAIL+idx
        base=np.asarray(path,dtype=float)
        bright=idx==8
        full=idx in (1,7,8)
        level=[.46,.856,.49,.68,.65,.54,.55,.996,1.][idx]
        if bright:
            m.lock(path,tag,PEARL,
                   22,5,coat=level,flute=.024)
        # A bowed core and short secondary locks, each with its own root,
        # length and brush direction. Do not drag one flat stripe to the tip.
        for j in range(9 if full else 4):
            marks,guide=[],[]
            sign=1. if j%2 else -1.
            off=0. if j==0 else sign*rng.uniform(.21,.86)
            phase=rng.uniform(.0,tau)
            start=.0 if j<4 else rng.uniform(.02,.45)
            end=1. if j<3 else rng.uniform(max(start+.38,.66),.997)
            width=1.19 if j==0 else (rng.uniform(.42,.83) if j<4 else rng.uniform(.14,.45))
            count=68 if j==0 else (46 if full else 38)
            direction=0. if j==0 else rng.uniform(.24,.44)
            for i in range(count+1):
                f=start+(end-start)*i/count
                u=i/count
                x,y,z,r=plume_spine(base,f)
                guide.append(guide_frame(base,f))
                t=guide[-1][0]
                o=V((t.y,-t.x,0.)).normalized()
                line=V((x,y,z))
                shift=r*(off+direction*sin(u*5.9+phase))
                shift+=((11.+32.*u) if j else 5.)*sin(f*pi)*sin(phase+f*6.3)
                line+=o*shift
                line.z+=r*(.79 if bright else .39)+3.8*j+sin(phase+3.4*f)*8.
                taper=1. if j<3 else (.07+.93*sin(pi*u)**.75)
                marks.append((*line,max(.42,r*width*taper)))
            m.silk(marks,tag,lambda f,a,p:rgb(PEARL),
                   j,lambda f,p:start+f*(end-start),level,1,across=(7 if j==0 else 4),guide=guide)
        # Individual strands detach progressively from the contour in a
        # gust. The tip sweeps farther than the inner wash, leaving air
        # between tail, brush hairs and drifting vapour.
        for j in range(5 if full else 2):
            marks,guide=[],[]
            side=-1. if j%2 else 1.
            start=.13+.067*j
            end=min(1.,start+.53+.11*rng.random())
            if j<2:start,end=.54+.04*j,1.
            angle=rng.uniform(0.,tau)
            extent=rng.uniform(13.,39.)
            for i in range(31):
                u=i/30.
                f=start+(end-start)*u
                x,y,z,r=plume_spine(base,f)
                guide.append(guide_frame(base,f))
                t=guide[-1][0]
                o=V((t.y,-t.x,0.)).normalized()
                shift=side*r*(.49+.43*sin(pi*u)+.15*sin(angle+u*7.1))
                point=V((x,y,z))+o*(shift+side*extent*sin(3.6*u))
                point+=t*extent*u*u
                point.z+=r*.56+j*7.+18.
                marks.append((*point,.33+(4.+.75*j)*sin(pi*u)**1.13))
            m.silk(marks,tag,lambda f,a,p:rgb(PEARL),9+j,
                   lambda f,p:start+(end-start)*f,level,1,across=3,guide=guide)
        limbs.append(m.mesh('Vapour%02d'%idx))
    return limbs

def moon():
    # A real swept crescent. The two points meet on an arc rather than
    # being punched out by a black disk that would hide the distant tails.
    lunar=Pelt()
    rows=[]
    for i in range(73):
        t=i/72.
        a=(t-.5)*3.71
        rim=V((936+145*cos(a),151+145*sin(a),-276))
        wide=46.*max(.011,sin(pi*t))**1.34
        ring=[]
        for j in range(20):
            h=j/20.
            u=.5-.5*cos(tau*h)
            grain=sin(a*27.21+j*2.)
            x=rim.x-u*wide
            y=rim.y-12.*sin(a)*u*sin(pi*t)
            z=rim.z+wide*(.12+.39*sin(tau*h))
            col=mix(rgb('fff9d2'),rgb('d7c29c'),.64*u+.033*grain)
            ring.append(lunar.point((x,y,z),col,MOON,t,u,t))
        rows.append(ring)
    lunar.skin(rows)
    # Airborne flecks are double-sided particles. They never need solid
    # ellipsoids or caps smaller than the precision of a compressed mesh.
    for j in range(41):
        a=rng.uniform(-1.6,1.6)
        x=936+138*cos(a)-35.-rng.uniform(2,45)
        y=151+148*sin(a)
        size=rng.uniform(.86,3.16)
        z=-251.+rng.uniform(-13.,34.)
        angle=rng.uniform(-1.23,1.05)
        corners=[]
        for u,v in [(-1.,0.),(0.,.52),(1.,0.),(0.,-.52)]:
            p=(x+size*(u*cos(angle)-v*sin(angle)),y+size*(v*cos(angle)+u*sin(angle)),z)
            corners.append(lunar.point(p,'f3d4b1',SLIVER,j/41.,.5,u*.5+.5))
        lunar.f.append(tuple(corners))
    return [lunar.mesh('Crescent')]

def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    animal=Pelt()
    trunk(animal)
    forelegs(animal)
    face(animal)
    mantle(veil)
    guard_hairs(veil)
    meshes=[animal.mesh('SwallowMoon'),veil.mesh('SilverGuard')]
    meshes+=plumes()
    meshes+=moon()
    print('Nine plumes,',sum(len(ob.data.loop_triangles) for ob in meshes),'triangles')
    export(meshes,'moon_guardian.glb')


if __name__=='__main__':
    main()
