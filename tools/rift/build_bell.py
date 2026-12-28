"""The tamer's double-loop, split bronze bell.

blender -b --factory-startup --python-exit-code 1 -P tools/rift/build_bell.py
[-- model_directory]. The grip is Y-up. Chime pivots at the lower link and
can swing under gravity independently of the handle in Godot.
"""
from pathlib import Path
from math import sin, cos, pi, tau, asin, sqrt, exp
import sys
import numpy as np
from mathutils import Vector as V

sys.path.insert(0,str(Path(__file__).resolve().parent))
from build_qin import Piece, make_material, export, rgb, mix, smooth, bpy

# UV.x tags the renderer's different material finishes on a single surface.
CAST, EDGE, INSIDE, THREAD, STONE = [(float(i),0.) for i in range(5)]
R = .157
CENTER = -.217
BROWN, LIGHT, GOLD, SHADE, ENAMEL = 'bb7939','eeb96a','dfa255','754022','301f1e'


def revolution(m, sections, tag, steps=40, closed=False):
    rings = []
    for y,r,col in sections:
        rings.append([m.v((r*sin(i*tau/steps),y,r*cos(i*tau/steps)),col,uv=tag)
                      for i in range(steps)])
    if closed:
        rings.append(rings[0])
    m.skin(rings,caps=not closed)


def torus(m,y,r,width,col=GOLD,tag=EDGE,steps=40,sides=8):
    profile = [(y+width*sin(a*tau/sides),r+width*cos(a*tau/sides),col) for a in range(sides)]
    revolution(m,profile,tag,steps,True)


def handle():
    m = Piece()
    # Deep red binding with four old brass collars. The metal stops shy
    # of the curled fingers. The only joint at the bottom is a free ring.
    revolution(m,[(-.119,.012,SHADE),(-.107,.026,BROWN),(-.098,.027,GOLD),
                  (-.083,.024,'64201b'),(.094,.024,'822823'),(.106,.029,BROWN),
                  (.112,.025,SHADE),(.118,.013,GOLD)],CAST,24)
    height=.184/8
    for i in range(8):
        z=-.086+i*height
        revolution(m,[(z,.024,'6a1815'),(z+.003,.0252,'a83019'),
                      (z+height*.42,.0259,'b6341d'),(z+height-.002,.0254,'8a2116'),
                      (z+height,.024,'591613')],THREAD,24)
    for i in [-1,1]:
        torus(m,i*.101,.028,.0045,LIGHT,steps=24)
        torus(m,i*.111,.024,.0033,BROWN,steps=24)
    m.oval((0.,.134,0.),(.029,.031,.029),'a82b12',20,10,tag=STONE)
    torus(m,.123,.026,.0036,GOLD,steps=24)
    torus(m,.155,.018,.0045,GOLD,steps=24)
    m.oval((0.,.165,0.),(.011,.010,.011),LIGHT,12,7,tag=EDGE)
    # Link standing perpendicular to the freely rotating bell eye.
    m.cord([(0.,-.128+.024*cos(a*tau/28),.024*sin(a*tau/28)) for a in range(29)],
           .006,GOLD,8,uv=EDGE)
    return m


def dome(m):
    # Lower shell made of four flared leaves. Model the apertures, the
    # rim and the dark return faces so the holes have parallax from below.
    radius=.029
    low=-.077
    gap=.0105
    levels=[-.1561,-.154,-.151,-.145,-.135,-.122,-.106,-.1042]
    levels += [low+radius*sin(a) for a in np.linspace(-1.17,pi*.5,15)]
    count=16
    for side in range(4):
        out, inner, ends = [],[],[[],[]]
        for y in levels:
            rad=sqrt(R*R-y*y)
            width=max(gap if y<=low else 0.,sqrt(max(0.,radius**2-(y-low)**2)))
            angle=asin(width/rad)
            outer,inside=[],[]
            for j in range(count+1):
                a=side*pi*.5+mix(angle,pi*.5-angle,j/count)
                q=V((rad*sin(a),y,rad*cos(a)))
                # Slight bevel at the cuts, a dark line just inside each rim.
                edge=min(j,count-j)==0
                color=GOLD if edge else ('bf8042' if y<-.135 else BROWN)
                o=m.v(q*(.994 if edge else 1.)+V((0.,CENTER,0.)),color,uv=CAST)
                i=m.v(q*.947+V((0.,CENTER,0.)),ENAMEL,uv=INSIDE)
                if j in (0,count):
                    ends[j//count].append([o,i])
                outer.append(o)
                inside.append(i)
            out.append(outer)
            inner.append(inside)
        for series, flip in [(out,False),(inner,True),(ends[0],True),(ends[1],False)]:
            for u,v in zip(series,series[1:]):
                m.strip(u,v,flip,False)
        m.strip(out[0],inner[0],False,False)
    # Above the four holes the body is unbroken.
    upper=[]
    for phi in np.linspace(asin((low+radius)/R),pi*.5-.045,23):
        h=R*sin(phi)
        occlusion=1.-.39*exp(-((h-.01)/.022)**2)-.21*smooth(.14,.16,h)
        upper.append((CENTER+h,R*cos(phi),rgb('ca8843')*occlusion))
    revolution(m,upper,CAST,64)
    m.oval((.0,CENTER-.035,.0),(.089,.088,.089),'37211b',18,10,tag=INSIDE)
    # Broad forged band, a patinated trough and a thin burnished edge.
    revolution(m,[(CENTER+h,r,c) for h,r,c in [
        (-.012,.154,SHADE),(-.010,.16,SHADE),(-.007,.163,LIGHT),
        (-.004,.163,GOLD),(.0,.161,SHADE),(.003,.162,'b07736'),
        (.015,.162,GOLD),(.018,.161,SHADE),(.021,.163,GOLD),
        (.024,.162,LIGHT),(.027,.157,BROWN),(.029,.152,SHADE)
    ]],CAST,64)
    torus(m,CENTER-.006,.162,.0023,LIGHT,steps=64,sides=6)
    torus(m,CENTER+.022,.161,.0026,GOLD,steps=64,sides=6)
    for i in range(16):
        a=i*tau/16
        m.oval((.162*sin(a),CENTER+.009,.162*cos(a)),(.006,.0053,.006),
               LIGHT,8,5,tag=EDGE)


def relief(m):
    # Ruyi cloud scrolls worked into the shoulders. Tangential coordinates
    # are projected onto the sphere to keep the relief in contact.
    def shell(theta,h,r=R):
        w=sqrt(r*r-h*h)
        return V((w*sin(theta),h+CENTER,w*cos(theta)))
    for i in range(6):
        axis=i*tau/6.
        for sign in [-1,1]:
            scroll=[]
            for t in np.linspace(0,1,18):
                a=pi*(-.82+2.05*t)
                arm=(1.-t*.82)
                u=.256+arm*.209*cos(a)
                h=.078+arm*.032*sin(a)
                scroll.append(shell(axis+u*sign,h))
            scroll[:0]=[shell(axis,.064),shell(axis+sign*.024,.09),shell(axis+sign*.066,.102),
                        shell(axis+.135*sign,.101),shell(axis+.16*sign,.09)]
            m.cord(scroll,[.0045-.002*(j/(len(scroll)-1))**4 for j in range(len(scroll))],
                   'e4ab57',6,uv=EDGE)
        m.oval(shell(axis,.068),(.007,.008,.007),GOLD,9,5,tag=EDGE)
        # The mini lotus stamp between two throat openings.
        arc=[shell(axis+t*.40,.039+.012*t*t) for t in np.linspace(-1,1,11)]
        m.cord(arc,.0027,GOLD,6,uv=EDGE)
    revolution(m,[(CENTER+h,r,col) for h,r,col in [(.135,.072,SHADE),(.141,.071,GOLD),
                (.147,.066,BROWN),(.154,.049,SHADE),(.167,.035,GOLD),(.172,.028,BROWN)]],
                CAST,36)
    torus(m,CENTER+.144,.069,.0048,GOLD,steps=36)
    torus(m,CENTER+.163,.04,.0045,LIGHT,steps=32)
    for i in range(8):
        a=i*tau/8
        path=[shell(a+.16*sin(t*pi),.119+.029*t) for t in np.linspace(0,1,9)]
        m.cord(path,[.002,.003,.004,.005,.006,.006,.006,.005,.004],GOLD,6,uv=EDGE)
    m.cord([(.031*sin(a*tau/36),-.03+.031*cos(a*tau/36),0.) for a in range(37)],
           .0084,GOLD,10,uv=EDGE)
    for s in [-1,1]:
        m.oval((.023*s,-.052,0.),(.014,.013,.015),LIGHT,12,6,tag=EDGE)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat=make_material('Cast bronze')
    a=handle().finish('GripRod',mat)
    m=Piece()
    dome(m)
    relief(m)
    b=m.finish('Chime',mat)
    b.location=(0.,0.,-.132)
    export([a,b],'temple_bell.glb')


if __name__=='__main__':
    build()
