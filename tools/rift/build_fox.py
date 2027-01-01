"""Three-tailed companion, with hand-built volumes and a painted face.

Run blender -b --factory-startup --python-exit-code 1 -P tools/rift/build_fox.py
[-- model_directory]. Geometry faces +Z in game coordinates. UV.x encodes
an articulation group. UV.y is the distance along a tail, ear or paw, or
the distance to the eyelid crease. All three tails can bend independently.
"""
from pathlib import Path
from math import cos, sin, tau, pi, sqrt, exp
import sys
import numpy as np
from mathutils import Vector as V
import bpy

sys.path.insert(0,str(Path(__file__).resolve().parent))
from build_qin import Piece, make_material, export, rgb, mix, smooth, sat, to_blender

# Body, front/back paws, head, eyelids, ears, plumes.
HEAD, EYE, EAR, TAIL = 5, 6, 7, 9
CREAM, MILK, FAWN = 'f8dfb9','fff2db','d99c64'
COPPER, FIRE, TANGERINE = 'ae411a','ea5915','ff9027'
DARK, LINER = '36191a','641815'
H = V((0.,.139,.216))


def interp(points, t):
    i=min(int(t),len(points)-2)
    u=t-i
    p,q,r,s=(points[max(0,min(i+k,len(points)-1))] for k in [-1,0,1,2])
    return q+.5*u*(r-p+u*(2*p-5*q+4*r-s+u*(3*(q-r)+s-p)))


def palette(entries):
    stops = [(s,rgb(c)) for s,c in entries]
    def pick(t):
        for (s,start),(e,end) in zip(stops,stops[1:]):
            if t<=e:
                return mix(start,end,smooth(s,e,t))
        return stops[-1][1]
    return pick


def loft(m, rows, color, group=0, n=12, cuts=3, vertical=(1.,0.,0.), ripple=0., phase=None):
    """Parallel-transported oval sections along a curved centre line."""
    data=np.array(rows)
    rings=[]
    u=V(vertical)
    count=(len(rows)-1)*cuts
    for j in range(count+1):
        t=j/cuts
        a=interp(data,t)
        p=V(a[:3])
        tangent=V((interp(data,min(t+.01,len(rows)-1))-interp(data,max(0.,t-.01)))[:3]).normalized()
        u=(u-tangent*u.dot(tangent)).normalized()
        v=tangent.cross(u)
        row=[]
        f=j/count
        for k in range(n):
            theta=k*tau/n
            ridge=.6*sin(5.*theta+5*f)+.4*sin(8.*theta+3.*f)
            w=max(.0003,a[3])*cos(theta)
            d=max(.0003,a[4] if len(a)>4 else a[3])*sin(theta)
            q=p+(u*w+v*d)*(1.+ripple*ridge)
            col=color(f,theta,q) if callable(color) else rgb(color)
            col=col*(1.+ripple*1.25*ridge)
            influence=phase(f,q) if phase else f
            row.append(m.v(q,col,uv=(group,influence)))
        rings.append(row)
    m.skin(rings)


def tuft(m, pts, group, start=FAWN,mid=CREAM,tip=MILK, side=(0.,1.,0.), n=10, phase=None):
    shades=palette([(0.,start),(.59,mid),(1.,tip)])
    loft(m,pts,lambda f,a,p:shades(f)*(.94+.055*cos(a)),group,n,2,side,.033,phase)


def trim(m, points, widths, colors, group=HEAD, n=6):
    m.cord([H+V(q) for q in points],widths,colors,n,uv=(group,0.))


def torso(m):
    def coat(f,a,p):
        line=.032+.029*sin(p.z*13.+.77)+.012*cos(f*24.)
        saddle=smooth(line-.01,line+.019,p.y)
        tan=mix(rgb(COPPER),rgb(TANGERINE),smooth(.018,.119,p.y))
        base=mix(rgb('da9c69'),rgb(CREAM),smooth(-.14,.021,p.y))
        return mix(base,tan,saddle)
    loft(m,[
        (0.,.027,-.295,.021,.038),(0.,.005,-.254,.088,.099),
        (0.,-.014,-.18,.122,.123),(0.,-.011,-.105,.102,.097),
        (0.,-.024,-.01,.099,.110),(0.,-.029,.087,.123,.129),
        (0.,.009,.152,.131,.127),(0.,.075,.181,.112,.115),
        (0.,.134,.186,.072,.056)],coat,n=22,cuts=3,ripple=.018)
    # Forechest and layers of recurved fur under the chin.
    loft(m,[(0.,.115,.148,.118,.101),(0.,.03,.170,.138,.119),
            (0.,-.070,.158,.113,.106),(0.,-.137,.113,.048,.051),
            (0.,-.145,.075,.005,.010)],
         lambda f,a,p:mix(rgb('e5af7d'),rgb(CREAM),.16+.79*sin(f*pi)),0,18,3,ripple=.046)
    for d in (-1,1):
        tuft(m,[(d*.066,.052,.149,.068,.048),(d*.106,.025,.144,.064,.047),
                (d*.149,.033,.102,.047,.032),(d*.168,.066,.043,.005,.005)],0,
                'a83e17',TANGERINE,'ffe0a0')
        tuft(m,[(d*.081,.031,.197,.061,.046),(d*.115,-.022,.186,.055,.038),
                (d*.146,-.055,.163,.035,.026),(d*.153,-.042,.103,.002,.002)],0)
        tuft(m,[(d*.051,.040,.241,.055,.042),(d*.062,-.018,.264,.048,.041),
                (d*.106,-.063,.254,.031,.026),(d*.129,-.052,.234,.014,.016),
                (d*.129,-.033,.226,.001,.001)],0,side=(1.,0.,0.))
        tuft(m,[(d*.034,-.01,.19,.052,.046),(d*.068,-.087,.196,.042,.043),
                (d*.089,-.128,.156,.025,.019),(d*.082,-.129,.131,.002,.002)],0)
        tuft(m,[(d*.068,.04,-.215,.033,.032),(d*.096,.068,-.146,.019,.020),
                (d*.087,.069,-.09,.012,.015),(d*.088,.043,-.058,.001,.001)],0,
                COPPER,TANGERINE,'ffb348')
    tuft(m,[(0.,.031,.223,.061,.060),(0.,-.01,.264,.066,.049),
            (-.021,-.083,.274,.047,.036),(.003,-.112,.245,.016,.026),
            (.019,-.101,.239,.001,.001)],0,side=(1.,0.,0.),n=13)


def legs(m):
    for d in [-1,1]:
        for front in [True,False]:
            joint=(1 if front else 3)+(1 if d>0 else 0)
            if front:
                rows=[(.063,.021,.109,.056,.056),(.087,-.064,.094,.059,.068),
                      (.102,-.139,.104,.039,.041),(.102,-.161,.175,.030,.034),
                      (.098,-.159,.237,.031,.032),(.097,-.17,.262,.032,.033)]
            else:
                rows=[(.047,.061,-.179,.053,.056),(.073,-.027,-.169,.068,.084),
                      (.086,-.091,-.167,.056,.054),(.094,-.129,-.237,.041,.046),
                      (.105,-.101,-.304,.029,.031),(.107,-.130,-.348,.027,.032),
                      (.107,-.160,-.361,.027,.030)]
            rows=[(d*x,y+d*.018*smooth(0,4,i),z,*r) for i,(x,y,z,*r) in enumerate(rows)]
            def colors(f,a,p):
                t=f+.027*cos(5*a+f*4.)
                ginger=mix(rgb('e3531f'),rgb('ffb058'),.5+.32*cos(a))
                base=mix(rgb('dfac78'),rgb('ffe9c7'),smooth(.02,.43,t))
                if not front:
                    base=mix(rgb('e77b2c'),base,smooth(.09,.27,t+.034*sin(a*3)))
                return mix(base,ginger,smooth(.61,.71,t))
            loft(m,rows,colors,joint,n=14,cuts=4)
            toe=V(rows[-1][:3])+V((0.,-.007,.021 if front else -.017))
            m.oval(toe,(.040,.035,.055),CREAM,13,7,tag=(joint,1.))
            for i in range(-1,2):
                q=toe+V((i*.023,-.004,(.036-.005*abs(i))*(1 if front else -1)))
                m.oval(q,(.018,.023,.026),MILK,9,6,tag=(joint,1.))
                m.oval(q+V((0.,-.019,.003)),(.011,.008,.012),'c37252',7,4,tag=(joint,1.))
            m.oval(toe+V((0.,-.029,0.)),(.022,.011,.021),'b7553b',8,5,tag=(joint,1.))


# Horizontal face sections, Y, half width, depth, muzzle offset.
BROW=np.array([
    (-.148,.027,.033,.005),(-.134,.093,.096,.001),(-.100,.143,.141,.002),
    (-.060,.174,.159,.006),(-.022,.184,.163,.002),(.027,.179,.158,.0),
    (.072,.168,.146,-.005),(.116,.14,.119,-.015),(.154,.093,.084,-.018),
    (.169,.039,.044,-.022),(.173,.012,.015,-.022)])


def plane(x,y):
    u=np.interp(y,BROW[:,0],np.arange(len(BROW)))
    top=interp(BROW,u)
    return top[3]+top[2]*sqrt(max(.002,1.-(x/top[1])**2))


def skull(m):
    rings=[]
    for t in np.linspace(0.,len(BROW)-1,36):
        y,w,d,z=interp(BROW,t)
        ring=[]
        for a in np.linspace(0.,tau,49)[:-1]:
            p=V((w*sin(a),y,d*cos(a)+z))
            # Ivory blaze and eye mask, rising at the temples.
            boundary=.038+.096*exp(-((p.x/.062)**2))+.034*abs(sin(a))**6
            facial=smooth(.25,.72,cos(a))
            line=mix(-.046+.046*abs(sin(a)),boundary,facial)
            saddle=smooth(line-.015,line+.012,y)
            russet=mix(rgb('db4a12'),rgb('ff9d3e'),smooth(-.041,.171,y))
            white=mix(rgb('e4ae86'),rgb(MILK),smooth(-.151,-.054,y))
            color=mix(white,russet,saddle)*(.976+.021*sin(19*a+.79*t))
            ring.append(m.v(H+p,color,uv=(HEAD,0.)))
        rings.append(ring)
    m.skin(rings)
    for d in [-1.,1.]:
        def point(data):
            return [(H.x+d*x,H.y+y,H.z+z,r,h) for x,y,z,r,h in data]
        # Fox cheek flares are swept behind the plane of each eye.
        for n,data in enumerate([
            [(.09,.061,.019,.051,.049),(.145,.066,.012,.041,.046),
             (.205,.061,-.009,.022,.027),(.225,.091,-.052,.001,.001)],
            [(.103,.022,.017,.049,.054),(.163,.02,.020,.037,.048),
             (.206,.018,.013,.026,.038),(.239,.043,-.046,.001,.001)],
            [(.076,-.032,.056,.055,.055),(.15,-.038,.054,.057,.051),
             (.216,-.010,.014,.022,.037),(.232,.014,-.025,.001,.001)],
            [(.077,-.064,.052,.053,.048),(.133,-.069,.052,.052,.049),
             (.19,-.054,.036,.031,.032),(.231,-.032,-.013,.001,.001)],
            [(.061,-.082,.040,.042,.048),(.129,-.091,.028,.030,.039),
             (.191,-.093,-.016,.022,.028),(.214,-.074,-.059,.001,.001)]
        ]):
            col=(COPPER,TANGERINE,'ffb954') if n<2 else ('efc8a5','ffebcd',MILK)
            tuft(m,point(data),HEAD,*col,n=10)


def features(m):
    # Paint the vermilion strokes directly on the curvature of the brow.
    def stroke(path, widths, pigment, lift, layers=4):
        rows=[]
        data=np.array([(x,y,r) for (x,y),r in zip(path,widths)])
        for t in np.linspace(0.,len(path)-1,(len(path)-1)*layers+1):
            x,y,w=interp(data,t)
            v=(interp(data,min(len(path)-1,t+.02))-interp(data,max(0.,t-.02)))[:2]
            v=np.array([-v[1],v[0]])/np.linalg.norm(v)
            row=[]
            for k in (-1.,0.,1.):
                xx,yy=np.array((x,y))+v*(w*k)
                z=plane(xx,yy)+lift-.0008*abs(k)
                row.append(m.v(H+V((xx,yy,z)),pigment,uv=(HEAD,0.)))
            rows.append(row)
        for a,b in zip(rows,rows[1:]):
            m.strip(a,b,True,False)
    stroke([(0.,.034),(-.016,.071),(-.004,.098),(.014,.12),(.023,.155)],
           [.002,.011,.008,.009,.0003],'dd3917',.0039)
    stroke([(0.,.033),(.017,.058),(.019,.078),(.011,.084),(.002,.073)],
           [.001,.008,.006,.004,.0003],'d13d19',.004)
    stroke([(-.013,.073),(-.024,.092),(-.027,.115)],
           [.003,.005,.0005],'ff7c21',.0048)
    for d in [-1,1]:
        stroke([(d*x,y) for x,y in [(.031,.060),(.063,.088),(.099,.092),(.138,.078)]],
               [.001,.008,.010,.001],'ffe7bd',.0039)
        # Almond sclera, iris, tapered red eyeliner. The lines and iris all
        # fold down to the same smile-shaped arc at the peak of a blink.
        def pos(u,v):
            x=.086+.061*u
            w=max(.0001,1.-u*u)**.86
            lid=.007+.016*u
            y=lid+v*w*(.038 if v>0 else .028)
            z=plane(x,y)+.004+.0105*w*(1.-v*v)
            return V((d*x,y,z)),y-lid
        rows=[]
        for u in np.linspace(-1.,1.,42):
            line=[]
            for v in np.linspace(-1.,1.,23):
                p,fold=pos(u,v)
                dx=(abs(p.x)-.080)/.033
                dy=(p.y-.007)/.036
                radius=sqrt(dx*dx+dy*dy)
                color=mix(rgb('ef8740'),rgb('583023'),smooth(-.64,.71,dy))
                color=mix(color,rgb('3a1611'),smooth(.72,.93,radius))
                pupil=sqrt((dx/.58)**2+(dy/.75)**2)
                color=mix(rgb('210e17'),color,smooth(.84,1.11,pupil))
                white=mix(rgb('fff0d6'),rgb('b07256'),smooth(-.38,1.,v))
                color=mix(color,white,smooth(.96,1.07,radius))
                line.append(m.v(H+p,color,uv=(EYE,fold)))
            rows.append(line)
        for a,b in zip(rows,rows[1:]):
            m.strip(a,b,d>0,False)
        for u,v,r,shade in [(-.248,.29,.008,'fff9e4'),(.118,-.37,.0035,'ffc257')]:
            p,fold=pos(u,v)
            m.oval(H+p+V((0.,0.,.002)),(r,r,r*.7),shade,9,6,tag=(EYE,fold))
        for upper in [True,False]:
            rim,edge=[],[]
            for u in np.linspace(-1.,1.,25):
                p,fold=pos(u,1. if upper else -1.)
                rim.append(p)
                edge.append(fold)
            for thickness,shade,away in [(1.33,'ce3514',-.0003),(.91,DARK,.0034)]:
                line=[H+pt+V((0.,(.004 if upper else -.003)*(2.2 if thickness>1. else .53),away)) for pt in rim]
                width=[thickness*(.0025+(.0049 if upper else .0031)*sin((q**1.2)*pi)) for q in np.linspace(0.,1.,len(rim))]
                m.cord(line,width,shade,7,uv=lambda j,k:(EYE,edge[j]))
        for n in range(2):
            trim(m,[(d*.132,.032,.116),(d*.150,.033,.100),(d*.167,.043,.073),
                    (d*.188,.070-.021*n,.051)],
                 [.006,.011,.009,.0005],'c62a11' if n else '731b10',n=8)
        trim(m,[(d*x,y,plane(x,y)+.006) for x,y in [(.027,-.013),(.033,-.017),(.042,-.018)]],
             [.005,.005,.001],'b62b11')

    # Short upturned muzzle with a small heart-shaped nose.
    muzzle=np.array([(0.,.109,.311,.104,.067),(0.,.090,.358,.098,.053),
                     (0.,.085,.4,.065,.043),(0.,.093,.423,.038,.030),(0.,.098,.433,.019,.016)])
    loft(m,muzzle,lambda f,a,p:mix(rgb(CREAM),rgb(MILK),.4+.49*sin(a)),HEAD,30,6)
    loft(m,[(0.,.088,.430,.008,.008),(0.,.100,.436,.020,.013),
            (0.,.111,.437,.023,.014),(0.,.117,.431,.018,.007)],
         lambda f,a,p:mix(rgb('331716'),rgb('8b4128'),f),HEAD,15,3)
    m.oval((-.008,.111,.449),(.006,.002,.002),'ffc28e',9,5,tag=(HEAD,0.))
    for d in [-1,1]:
        # Trace the actual elliptical section of the muzzle to keep a
        # continuous smile all the way round to the cheeks.
        smile=[]
        for u in np.linspace(0.,1.,22):
            t=3.31-.65*u-1.08*u*u
            row=interp(muzzle,t)
            tangent=V((interp(muzzle,t+.01)-interp(muzzle,t-.01))[:3]).normalized()
            angle=-pi*.5+1.46*u
            p=V(row[:3])+V((1.,0.,0.))*d*(row[3]+.0014)*cos(angle)
            p+=tangent.cross(V((1.,0.,0.)))*(row[4]+.0014)*sin(angle)
            smile.append(p)
        m.cord(smile,[.0021+.0007*sin(u*pi)-.0015*u**5 for u in np.linspace(0,1,len(smile))],
               '642d1c',6,uv=(HEAD,0.))
        for x,y,z in [(.047,.094,.422),(.058,.098,.412),(.057,.086,.413)]:
            m.oval((x*d,y,z),(.002,.002,.002),'a9684b',6,4,tag=(HEAD,0.))
    m.cord([V((0.,.098,.447)),V((0.,.085,.44)),smile[0]],
           [.0021,.0017,.0023],'612414',7,uv=(HEAD,0.))


def ears(m):
    for d in [-1,1]:
        joint=EAR+int(d>0)
        def weights(f,p):
            return smooth(.20,.425,p.y)
        def fur(f,a,p):
            return mix(rgb(TANGERINE),rgb('a82c12'),smooth(.2,.99,f))
        # A curved triangular outer blade and a smaller cupped inner ear.
        data=[(.080,.207,.183,.084,.045),(.123,.260,.166,.075,.044),
              (.162,.334,.145,.053,.033),(.193,.398,.125,.023,.016),(.202,.425,.105,.001,.001)]
        loft(m,[(x*d,y,z,r,h) for x,y,z,r,h in data],fur,joint,16,4,phase=weights)
        rows=[]
        for f in np.linspace(0.,.91,19):
            x,y,z,r,h=interp(np.array(data),4.*f)
            row=[]
            for k in np.linspace(-1.,1.,9):
                q=V((d*(x+k*r*.8),y,z+h*(1.17-.16*k*k)))
                c=mix(rgb('952614'),rgb('f79170'),smooth(.0,.86,f))
                c=mix(c,rgb('ffbd67'),smooth(.6,.99,abs(k)))
                row.append(m.v(q,c,uv=(joint,weights(f,q))))
            rows.append(row)
        for a,b in zip(rows,rows[1:]):
            m.strip(a,b,d<0,False)
        for j in range(3):
            tuft(m,[(x*d,y,z,r,w) for x,y,z,r,w in [
                (.097+j*.02,.24,.209,.021,.023),(.113+j*.018,.284-j*.01,.214,.022,.021),
                (.155+j*.016,.314-j*.02,.194,.011,.016),(.171+j*.012,.354-j*.03,.166,.001,.001)]],
                joint,'bf5c32','ffcf92',MILK,(1.,0.,0.),phase=weights)


def brush(m, path, joint, paint, normals):
    """Overlapping locks follow the same curved spine and UV phase as the skin."""
    from random import Random
    rng=Random(417+joint)
    data=np.array(path)
    def section(f):
        t=7*f
        row=interp(data,t)
        tangent=V((interp(data,min(7.,t+.01))-interp(data,max(0.,t-.01)))[:3]).normalized()
        return V(row[:3]),tangent,max(.001,row[3])

    # Transport the frame through the hook so the coat never changes sides.
    axes=[]
    axis=V((1,0,0))
    for j in range(101):
        _,tangent,_=section(j*.01)
        axis=(axis-tangent*axis.dot(tangent)).normalized()
        axes.append(axis)

    for fine,count in [(False,224),(True,360)]:
        for i in range(count):
            f=.035+.81*((i+rng.random())/count)
            angle=i*2.399963+ rng.uniform(-.19,.19)
            length=min(1.-f,rng.uniform(.105,.21) if fine else rng.uniform(.16,.235))
            sweep=rng.uniform(-.25,.25)
            lift=rng.uniform(.22,.44) if fine else rng.uniform(.13,.34)
            width=rng.uniform(.018,.054) if fine else rng.uniform(.100,.196)
            tint=rng.uniform(.94,1.055)
            root=section(f)[2]
            prev=None
            for u,spread in [(0.,.64),(.36,1.),(.72,.54),(1.,.014)]:
                w=f+length*u
                center,tangent,radius=section(w)
                x=axes[round(w*100)]
                y=tangent.cross(x)
                a=angle+sweep*u
                out=x*cos(a)+y*sin(a)
                lateral=y*cos(a)-x*sin(a)
                coat=(.79+.23*smooth(0,.37,u))*radius
                coat+=root*lift*u*(1.42-.42*u)*(1.-smooth(.74,1.,w))
                p=center+out*coat
                shade=paint(w-.046*u,a,p)*tint*(.84+.23*u)
                row=[]
                for side in (-1,1):
                    q=p+lateral*(side*root*width*spread)
                    # The fractional tag interpolates across the lock for strand lighting.
                    idx=m.v(q,shade,uv=(joint+.22+.18*side,w))
                    row.append(idx)
                    # Velvet highlights roll around the brush, not each flat strip.
                    normals[idx]=to_blender((out+lateral*(side*.16)-tangent*.12).normalized())
                if prev:m.strip(prev,row,wrap=False)
                prev=row


def tails(m, normals=None):
    paths=[
        [(0.,.023,-.198,.052),(.002,.106,-.324,.068),(-.014,.285,-.41,.101),
         (-.037,.405,-.514,.109),(-.018,.466,-.663,.081),(.014,.531,-.714,.045),
         (.019,.582,-.66,.015),(.003,.593,-.612,.001)],
        [(.013,.021,-.207,.065),(.081,.058,-.353,.071),(.154,.151,-.46,.095),
         (.251,.197,-.601,.105),(.338,.143,-.756,.088),(.407,.159,-.855,.05),
         (.403,.224,-.909,.024),(.375,.281,-.875,.001)],
        [(-.019,-.002,-.213,.053),(-.116,-.044,-.331,.066),(-.191,-.013,-.456,.091),
         (-.304,-.044,-.59,.095),(-.37,-.146,-.717,.074),(-.421,-.128,-.813,.041),
         (-.401,-.066,-.862,.017),(-.355,-.017,-.859,.001)]
    ]
    tip=palette([(0.,'a13213'),(.26,'f85b0c'),(.44,'ff902c'),(.510,'ffb35c'),
                 (.558,'ffda9c'),(.604,'fff0d1'),(.82,'f6d5ab'),(1.,MILK)])
    def paint(f,a,p):
        t=f+.021*sin(6.*a+f*10.)+.018*sin(3.*a-12.*f)
        return tip(t)*(.958+.076*sin(a+.32)+.02*cos(10.*a+15.*f))
    for i,path in enumerate(paths):
        joint=TAIL+i
        if normals is not None:
            body=[(x,y,z,r*(1.+.105*sin(pi*j/7))) for j,(x,y,z,r) in enumerate(path)]
            loft(m,body,paint,joint,24,5,ripple=.036)
            brush(m,body,joint,paint,normals)
            continue
        loft(m,path,paint,joint,22,5,ripple=.051)
        # Narrow swept secondary locks break up the silhouette.
        for j in [-1,1]:
            data=[]
            for k in range(6):
                x,y,z,w=path[k+1]
                d=j*(.044 if j>0 else .041)
                data.append((x+w*j*.46,y+d*(1.+.48*sin(pi*k/5))+.028*(k==5),
                             z+.035-.033*k/5,w*(.58 if k<5 else .016)))
            loft(m,data,lambda f,a,p:paint((1.+f*5.)/7-.036,a,p),joint,9,3,ripple=.055,
                 phase=lambda f,p:(1.+5.*f)/7.)


def light_copy(companion):
    # A swarm of familiars can cross both lanes in the same tick. Decimate
    # the same painted volumes off-line, keeping the motion tags on each part.
    airy=companion.copy()
    airy.data=companion.data.copy()
    bpy.context.scene.collection.objects.link(airy)
    airy.name='FoxFire'
    bpy.context.view_layer.objects.active=airy
    reduce=airy.modifiers.new('Distant outline','DECIMATE')
    reduce.ratio=.104
    reduce.use_collapse_triangulate=True
    bpy.ops.object.modifier_apply(modifier=reduce.name)
    airy.data.validate(clean_customdata=False)
    airy.data.update()
    return airy


if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    model=Piece()
    torso(model)
    legs(model)
    skull(model)
    features(model)
    ears(model)
    # Keep the swarm decimator independent of the companion's fine outer coat.
    from copy import deepcopy
    distant=deepcopy(model)
    normals={}
    tails(model,normals)
    companion=model.finish('Linghu',make_material('Cloud fox'))
    companion.data.normals_split_custom_set_from_vertices([normals.get(i,(0.,0.,0.)) for i in range(len(model.p))])
    export([companion],'spirit_fox.glb')
    tails(distant)
    companion=distant.finish('Distant',make_material('Distant fox'))
    export([light_copy(companion)],'fox_fire.glb')
