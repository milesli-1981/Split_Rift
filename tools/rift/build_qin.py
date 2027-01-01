"""Re-cut the standing qin costume and author the seated playing rig, in Blender.

Run Blender in background with --factory-startup --python-exit-code 1 -P
tools/rift/build_qin.py [-- <model folder> [<optional editable .blend>]].
The source qin.glb and zither.glb are never overwritten. Lengths and playing
landmarks are in metres in the game's Y-up, +Z-forward coordinate frame.
"""
from pathlib import Path
from math import sin, cos, pi, tau, exp, sqrt
import struct
import sys
import json

import bpy
import numpy as np
from mathutils import Vector

ARGS = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
OUT = Path(ARGS[0]).resolve() if ARGS else Path(__file__).resolve().parents[2]/'rift/models'
ELBOW = .420
PALM = .637
# Matches the material coordinates in drapery.gd. Detached from the
# forearm hierarchy so gravity can keep the lower part of each panel down.
LOOM_X, LOOM_Y = .205, 1.495
STEP = .065
ROWS, COLS = 11, 7
V = Vector

def to_blender(a):
    return a[0], -a[2], a[1]

def sat(a):
    return max(0., min(1., a))

def smooth(lo, hi, x):
    u = sat((x-lo)/(hi-lo))
    return u*u*(3-2*u)

def mix(a, b, u):
    return a+(b-a)*u

def rgb(code):
    return np.array([int(code[j:j+2],16)/255. for j in (0,2,4)])

def linear(a):
    return np.where(a < .04045, a/12.92, ((a+.055)/1.055)**2.4)

def read_costume():
    raw = (OUT/'qin.glb').read_bytes()
    size, = struct.unpack_from('<I', raw, 12)
    meta = json.loads(raw[20:20+size])
    def data(key):
        a = meta['accessors'][key]
        v = meta['bufferViews'][a['bufferView']]
        offset = size+28+v.get('byteOffset',0)+a.get('byteOffset',0)
        dim = dict(SCALAR=1,VEC3=3,VEC2=2,VEC4=4)[a['type']]
        dtype = {5125:'I',5123:'H',5121:'B',5126:'f'}[a['componentType']]
        return np.frombuffer(raw, dtype=dtype, count=a['count']*dim, offset=offset).reshape(-1,dim)
    mesh = meta['meshes'][0]['primitives'][0]
    p, uv = [data(mesh['attributes'][k]) for k in ('POSITION','TEXCOORD_0')]
    faces = data(mesh['indices']).reshape(-1,3)
    assert len(p)==11528 and len(faces)==9035, 'Use the original qin.glb from build_models.py'
    xyz, index, inv = np.unique(np.round(p,5), axis=0, return_index=True, return_inverse=True)
    return p[index].astype(float), uv[faces], inv.ravel()[faces]

def islands(points, faces):
    # Connected triangles, with coincident texture seams welded.
    keys = list(range(len(points)))
    def find(k):
        while keys[k] != k:
            keys[k] = keys[keys[k]]
            k = keys[k]
        return k
    for face in faces:
        i, j, k = map(find, face)
        keys[i] = keys[j] = keys[k] = min(i,j,k)
    return np.unique([find(i) for i in range(len(points))], return_inverse=True)[1]

def node(name, data):
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    return obj

def make_material(name, texture=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    shader = nt.nodes.get('Principled BSDF')
    shader.inputs['Roughness'].default_value = .76
    if texture:
        src = nt.nodes.new('ShaderNodeTexImage')
        src.image = bpy.data.images.load(str(OUT/'qin_qin_Albedo.jpg'))
        src.image.pack()
    else:
        src = nt.nodes.new('ShaderNodeVertexColor')
        src.layer_name = 'Pigment'
    src.location = (-370,340)
    nt.links.new(src.outputs['Color'], shader.inputs['Base Color'])
    return mat

def bind(o, arm, weights):
    groups = {b.name:o.vertex_groups.new(name=b.name) for b in arm.data.bones}
    for i, w in enumerate(weights):
        if type(w)==str:
            w = {w:1.}
        w = {k:v for k,v in w.items() if v>1e-5}
        assert 0<len(w)<=4, (i,w)
        for k,v in w.items():
            groups[k].add([i], v/sum(w.values()), 'REPLACE')
    o.modifiers.new('Playing rig', 'ARMATURE').object = arm
    o.parent = arm

class Piece:
    """Lofts with linear vertex pigments, and tagged UVs for live motion."""
    def __init__(self):
        self.p, self.f, self.cols, self.uv, self.w = [], [], [], [], []
    def v(self, p, col, weight='Hips', uv=(0.,0.)):
        self.p.append(to_blender(p))
        self.cols.append(rgb(col) if isinstance(col,str) else col)
        self.w.append(weight)
        self.uv.append(uv)
        return len(self.p)-1
    def strip(self, a, b, flip=False, wrap=True):
        for i in range(len(a) if wrap else len(a)-1):
            k = (i+1)%len(a)
            f = (a[i], a[k], b[k], b[i])
            self.f.append(f[::-1] if flip else f)
    def skin(self, rows, flip=False, caps=True):
        for a,b in zip(rows,rows[1:]):
            self.strip(a,b,flip)
        if caps:
            self.f.extend([rows[0] if flip else rows[0][::-1], rows[-1][::-1] if flip else rows[-1]])
    def cord(self, points, width, color, n=7, joint='Hips', uv=(0.,0.)):
        coords = [V(a) for a in points]
        rings, ortho = [], None
        for i,p in enumerate(coords):
            axis = (coords[min(len(coords)-1,i+1)]-coords[max(0,i-1)]).normalized()
            if ortho is None:
                ortho = axis.orthogonal().normalized()
            ortho = (ortho - axis*ortho.dot(axis)).normalized()
            cross = axis.cross(ortho)
            w = width[i] if isinstance(width,list) else width
            col = color[i] if isinstance(color,list) else color
            ring = []
            for k in range(n):
                a = k*tau/n
                ring.append(self.v(p+(ortho*cos(a)+cross*sin(a))*w, col, joint,
                                   uv(i,k) if callable(uv) else uv))
            rings.append(ring)
        self.skin(rings)
    def oval(self, center, radius, color, n=14, layers=8, joint='Hips', tag=(0.,0.)):
        rows = []
        for j in range(layers+1):
            t = (j/layers-.5)*3.04
            row = []
            for k in range(n):
                a = tau*k/n
                p = (center[0]+radius[0]*cos(a)*cos(t),center[1]+radius[1]*sin(t),
                     center[2]-radius[2]*sin(a)*cos(t))
                row.append(self.v(p, color, joint, tag))
            rows.append(row)
        self.skin(rows)
    def finish(self, label, mat, arm=None):
        mesh = bpy.data.meshes.new(label)
        mesh.from_pydata(self.p,[],self.f)
        mesh.update()
        mesh.polygons.foreach_set('use_smooth', np.ones(len(mesh.polygons), dtype=bool))
        uv = mesh.uv_layers.new()
        ids = [v.vertex_index for v in mesh.loops]
        arr = np.asarray(self.uv,dtype='f')[ids]
        arr[:,1] = 1.-arr[:,1]
        uv.data.foreach_set('uv', arr.ravel())
        cl = mesh.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='POINT')
        rgba = np.ones((len(self.p),4),dtype='f')
        rgba[:,:3] = linear(np.clip(np.array(self.cols),0,1))
        cl.data.foreach_set('color',rgba.ravel())
        ob = node(label,mesh)
        mesh.materials.append(mat)
        if arm:
            bind(ob,arm,self.w)
        return ob

# A slight fan at the knuckles. The hand's local X points outwards, the
# back is +Y. Finger 3 is the ring finger that stops the left-hand note.
WRIST = np.array([PALM,1.56,0.])
FINGERS = [
    ((.026,-.006,.022),(.039,.028,.023), .77, .0118),
    ((.081, .002,.026),(.040,.025,.020), .115,.0103),
    ((.085, .003,.007),(.044,.028,.022), .012,.0108),
    ((.082, .001,-.012),(.041,.026,.020),-.091,.0101),
    ((.074,-.003,-.030),(.033,.021,.018),-.254,.0083),
]
def finger_rest(s, k):
    start, lengths, spread, radius = FINGERS[k]
    root = WRIST+np.array(start)
    along = np.array([cos(spread),0.,sin(spread)])
    return np.array([root+along*l for l in np.cumsum([0.,*lengths])])*[s,1,1]

def leg(s):
    # The shins pass one above the other and end under the opposite knee.
    return [np.array(p) for p in ((s*.076,.934,-.008), (s*.342,.944,.276),
            (-s*.091,.858+.050*s,.367+.023*s), (-s*.234,.838+.037*s,.249))]

def long_sleeve(x):
    return float(np.interp(x,[.14,.355,.559],[.14,ELBOW,PALM]))

def armature():
    arm = node('Qin',bpy.data.armatures.new('Qin'))
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    def add(name, a, b, parent=None):
        bone = arm.data.edit_bones.new(name)
        bone.head, bone.tail, bone.parent = to_blender(a), to_blender(b), parent
        return bone
    hip = add('Hips',(0,.84,0),(0,1.,0))
    low = add('Spine',(0,1.,0),(0,1.2,0),hip)
    high = add('Spine2',(0,1.2,0),(0,1.46,0),low)
    head = add('Head',(0,1.58,0),(0,1.83,0),high)
    add('Beard',(0.,1.733,.084),(0.,1.548,.096),head)
    add('Pin',(-.134,1.92,.046),(-.134,1.784,.046),head)
    train = add('Train',(0,.841,-.169),(0,.70,-.402),hip)
    add('KneeHem',(.082,.879,.458),(.12,.746,.482),hip)
    for s,side in ((1,'Left'),(-1,'Right')):
        add(side+'Hem',(s*.156,.885,-.218),(s*.146,.713,-.352),train)
        up = add(side+'Arm',(s*.148,1.565,0),(s*ELBOW,1.562,0),high)
        wrist = WRIST*[s,1,1]
        fore = add(side+'ForeArm',(s*ELBOW,1.562,0),wrist,up)
        hand = add(side+'Hand', wrist,(s*(PALM+.083),1.56,0),fore)
        for k in range(5):
            p = finger_rest(s,k)
            parent = hand
            for j in range(3):
                parent = add(f'{side}F{k}_{j}', p[j], p[j+1], parent)
        for r in range(ROWS):
            for c in range(COLS):
                x,y = s*(LOOM_X+STEP*c),LOOM_Y-STEP*r
                add(f'SleeveSilk{side[0]}_{r}_{c}',(x,y,0),(x,y+.038,0),hip)
        h,k,a,b = leg(s)
        thigh = add(side+'Thigh',h,k,hip)
        shin = add(side+'Shin',k,a,thigh)
        add(side+'Foot',a,b,shin)
    bpy.ops.object.mode_set(mode='OBJECT')
    assert len(arm.data.bones)<=256
    return arm

def fit_leg(p, s, side):
    x,y,z = p
    h,k,a,b = leg(s)
    # Map the actual shoes and leggings, including the two crossed ankle
    # straps, around a bent centre line instead of hiding the standing legs.
    if y >= .515:
        u = sat((.955-y)/.44)
        P,Q = h,k
        cx,cz = .06,mix(.012,-.027,u)
        bone = 'Thigh'
    elif y >= .087:
        u = sat((.515-y)/.428)
        P,Q = k,a
        cx,cz = mix(.06,.048,u),mix(-.027,-.056,u)
        bone = 'Shin'
    else:
        u = sat((z+.056)/.17)
        P,Q = a,b
        cx,cz = mix(.047,.077,u),-.056
        bone = 'Foot'
    if bone=='Foot':
        f = (Q-P)/np.linalg.norm(Q-P)
        across = np.cross([0.,1,0],f)
        out = mix(P,Q,u)+across*(x-s*cx)+np.array([0.,y-.08,0.])*.78
    else:
        along = (Q-P)/np.linalg.norm(Q-P)
        across = np.cross([0.,1,0],along)
        across /= np.linalg.norm(across)
        out = mix(P,Q,u)+across*(x-s*cx)+np.cross(along,across)*(z-cz)
    out = mix(mix(P,Q,u),out,.66)
    out[1] = max(.776,out[1])
    return out, side+bone

def pendant(x,y,z):
    # Rotate the original cords and jade from the waist onto the lap.
    across = smooth(1.18,.56,y)
    Y = np.interp(y,[.61,.77,.87,.92,1.02,1.105,1.17],[1.052,1.064,1.084,1.09,1.111,1.128,1.17])
    Z = z+.18*across+.021*smooth(1.19,.64,y)
    Y += .468*(z-.111)*smooth(1.14,.91,y)
    if Z>.179:
        Y = min(Y,1.102)
    return np.array([x*(1.+.42*across),mix(Y,y,smooth(1.112,1.168,y)),Z])

# The skirt follows the entire seated footprint. Each horizontal course
# goes from the top of the crossing shin to the two knees and around the
# back. The last courses turn under the shins to put the silk on the mat.
_SEAT = np.array([
    (0.,.443),(.139,.451),(.248,.424),(.345,.39),(.411,.334),
    (.429,.253),(.396,.152),(.315,.033),(.213,-.076),(.109,-.145),
    (0.,-.171),(-.109,-.145),(-.216,-.082),(-.321,.035),
    (-.397,.152),(-.427,.251),(-.412,.336),(-.343,.385),
    (-.223,.409),(-.135,.420)])
_HUE = {
    'pine': rgb('364932'),
    'fern': rgb('666943'),
}

def cubic(controls,t,closed=False):
    n = len(controls)
    j = int(np.floor(t))
    q = t-j
    a,b,c,d = (controls[k % n if closed else min(n-1,max(k,0))] for k in (j-1,j,j+1,j+2))
    return b+.5*q*(c-a+q*(2*a-5*b+4*c-d+q*(3*(b-c)+d-a)))

def robe_point(a,t,extra=0.):
    """Return a shared cloth landmark, tonal value and skin binding."""
    ca,sa = cos(a),sin(a)
    x,z = cubic(_SEAT,a*len(_SEAT)/tau,True)
    dx,dz = x/.423,z/.454
    outer = abs(dx)
    front = smooth(-.24,.94,dz)
    back = smooth(.08,-.167,z)
    knee = smooth(.36,.91,outer)*smooth(.03,.23,z)
    # Pressure on the two supports flattens the weave at the knees.
    cross = .019*sin(1.17*dx+.25)*front
    h = 1.024+.023*knee+.012*outer+.011*max(.0,dx)-.061*back
    ring = np.array([
        [.079*sa,1.249,.057*ca],
        [.104*sa,1.195,.082*ca],
        [.115*sa,1.118,.102*ca],
        [.49*x+.015*sa,1.066+.003*outer-.036*back,(.46+.246*back)*z+.003*ca],
        [.677*x,h+.018+.012*back,(.652+.155*back)*z],
        [.853*x,h+.006*cross-.007*front,(.841+.050*back)*z],
        [.961*x,h-.023+cross,.962*z],
        [x,.934+.014*knee+cross+.01*front,z],
        [.99*x,.872+.023*knee+cross*1.29,.983*z],
        [.913*x,.811+.031*knee+cross*.68,.94*z],
        [.731*x,.773+.006*knee,.807*z],
        [.494*x,.766,.624*z]])
    p = cubic(ring,t)
    # The upper shin leads from the left knee across the right ankle.
    lap = smooth(2.25,4.75,t)*(1.-smooth(5.35,7.4,t))
    p[1] -= lap*(.056*(1.-knee)*front+.012*back)
    p[1] += .017*knee*lap
    diagonal = t - (7.32-.97*dx)
    crease = exp(-((diagonal-.65)/.39)**2)
    ridge = .019*exp(-(diagonal/.69)**2)-.014*crease
    p[2] += ridge*front*(1.-.74*knee)
    # Tension lines fan from the sash. Around the ankles, long diagonal
    # ridges replace the tightly gathered vertical pleats of standing cloth.
    fade = smooth(.0,2.75,t)*(1.-smooth(8.4,10.7,t))
    gathered = 1.-smooth(3.37,6.77,t)
    lower = smooth(4.38,6.92,t)
    phi = 12*a + 1.46*sin(3*a+.31*t) + .31*t
    wave = .57*cos(phi)+.32*sin(21*a-.53*t)+.11*sin(30*a-.46*t)
    u = t+2.84*dx*front-.87*dz-.29*sin(4*a+t*.53)
    roll = .64*sin(u*3.99)+.32*cos(u*5.24+.65)+.24*sin(u*1.81)
    shadow = .5*cos(6*a+1.24*t)+.5*sin(11*a-.67*t)
    compress = 1.-.79*knee*smooth(2.6,3.9,t)*(1.-smooth(5.0,6.2,t))
    amount = fade*compress
    ridge = amount*(wave*(.007+.009*gathered)+lower*(.005*roll+.005*shadow))
    lift = smooth(1.6,3.65,t)*(1.-smooth(5.35,6.99,t))*(1.-.84*back)
    v = cos(pi*.5*lift)
    normal = np.array([sa*v,sin(pi*.5*lift),ca*v])
    p += normal*ridge
    # Bias the lower course away from the legs, including the undercut.
    under = .78*smooth(7.,9.9,t)
    if p[2]>.143 and p[1]>1.05:
        p[1] -= smooth(.143,.191,p[2])*(p[1]-1.05)*.72
    p += normal*extra*cos(under)
    p[1] -= extra*sin(under)
    p[1] += .0069*shadow*amount+.0045*lower*roll*fade
    # Broad folds turn from the outside of the thigh into the crook
    # between the two shins. The exposed side of each knee is rounded.
    outside = smooth(.35,.9,outer)*smooth(-.06,.14,z)*smooth(4.7,6.4,t)
    across = t-.97*(abs((a+pi)%tau-pi)-1.19)-.25*sin(5*a)
    channel = .011*sin(3.86*across-.77)+.004*sin(7.1*across)
    p += normal*outside*(channel-.007)*(1.-smooth(8.,9.35,t))
    # Contact takes precedence over the micro folds.
    pressure = (1.-smooth(.055,.108,abs(abs(p[0])-.287)))*(1.-smooth(.078,.127,abs(p[2]-.310)))
    if p[1]>1.036:
        p[1] -= pressure*(p[1]-1.036)*.54
    if p[2]>.19:
        p[1] = min(p[1],1.066+.80*extra)
    trunk = smooth(1.,1.24,p[1])*(1.-smooth(1.3,3.12,t))
    color = .91+amount*(.097*wave+.063*shadow+.077*roll*lower)
    color *= 1.-.27*front*crease
    color *= (1.-.21*smooth(8.32,10.58,t))*(1.-.24*pressure)
    return p,color,{'Hips':1.-trunk,'Spine':trunk}

def lining(m):
    rows = []
    n = 92
    for t in (0.,1.,1.6,2.,2.5,3.,3.6,4.,4.48,4.86,5.21,5.53,5.85,6.18,
              6.47,6.73,6.96,7.21,7.43,7.68,7.9,8.12,8.34,8.61,8.85,9.14,9.53,10.,11.):
        row = []
        for j in range(n):
            a = tau*j/n
            p,value,w = robe_point(a,t)
            hue = mix(_HUE['pine'],_HUE['fern'],.49+.18*cos(3*a+.5*t)+.11*sin(6*a))
            row.append(m.v(p,hue*value,w,(.28,t/11)))
        rows.append(row)
    m.skin(rows,True,False)
    m.f.append(rows[-1][::-1])

def panels(m,thread):
    # These islands on the original 1024px cloth atlas hold the pale
    # mountain embroidery, lacquer green silk and the embroidered border.
    def painted(kind,u,v):
        if kind=='silk':
            y = mix(560.,328.,v**1.49)
            x0 = np.interp(y,[331.,347.,394.,468.,560.],[659.,648.,629.,623.,618.])
            x = mix(690.,x0,u)
        elif kind=='lining':
            x = mix(218.,239.,u)
            y = mix(736.,922.,v)
        elif kind=='leaf':
            x = mix(6.,mix(48.,34.,v),u)
            y = mix(610.,817.,v)
        else:
            x = mix(91.,163.,u)
            y = mix(611.,743.,v)
        return x/1024.,y/1024.

    border = {}
    def panel(kind,side,steps):
        # u follows the hemline and v runs down from the sash. The panels
        # share the lining's angle and course coordinates (a, t).
        mantle = kind=='mantle'
        tail = kind in ('tail','leaf')
        pale = kind=='silk'
        inner = kind=='lining'
        center = kind=='tail'
        sign = 1 if not side else side
        cuts = [i/steps for i in range(1,steps)]
        cuts = [0.,.014]+[u for u in cuts if .024<u<.976]+[.986,1.]
        lines = [i/26 for i in range(23)]+[.87,.892,.923,.946,.969,.986,1.]
        prev = None
        borders = [[],[],[]]
        for v in lines:
            row = []
            for u in cuts:
                if mantle or inner:
                    a0 = mix(.24,2.306,u)
                    a1 = mix(.304 if side>0 else .228,2.38,u)
                    a1 += (.18 if side>0 else .41)*sin(v*pi)*(.54-u)
                    length = 7.08+1.85*sin(pi*u+.02)+.42*cos(4.61*pi*u+.83*side)
                    length += .27*side-.44*cos(5.32*u)
                    if inner:
                        a0 += .285*(1.-u)
                        a1 += .352*(1.-u)
                        length = 8.48+1.03*sin(4.67*u+.04)-.59*cos(7.6*u+.51*side)
                        length -= 1.27*(1.-smooth(.0,.189,u))
                    depth = .031 if mantle else .014
                elif pale:
                    a0 = mix(-.47,.53,u)
                    a1 = mix(-.416,.506,u)+.058*sin(v*tau-.52)
                    length = 9.71-3.91*sqrt((u-.703)**2+.0026)+.131*sin(7.13*u+.21)
                    depth = .015
                elif center:
                    a0 = pi+mix(-.75,.84,u)
                    a1 = pi+mix(-.58,.55,u)
                    length = 9.85-4.53*abs(.39-u)+.13*sin(10.*u)
                    depth = .056
                else:
                    a0 = mix(1.93,3.00,u)
                    a1 = mix(2.184,2.988,u)
                    length = 9.0-3.21*abs(.48-u)-.19*sin(6.9*u+.84)+.24*side
                    depth = .045
                a = sign*mix(a0,a1,smooth(.09,.85,v))
                t = mix(.54,length,v)
                free = smooth(4.78,9.4,t)
                curve = smooth(.75,2.51,t)
                rib = .71*cos(15.*a-1.14*t)+.29*cos(23*a+.76*t+.32*sin(4*a))
                fold = .58*cos(4.33*pi*u+2.1*v+.34*sin(7*u))+.42*sin(7.1*pi*u-.92*v)
                tuck = smooth(.79,1.,v)
                lip = smooth(.033,.0,min(u,1-u))
                offset = depth+.0035*lip+.003*tuck+(.0025+.002*free)*rib
                p,_,w = robe_point(a,t,mix(-.018,offset,curve))
                if tail:
                    # Carry the train over the rim before letting the free
                    # ends fall away. Pleats narrow towards each leaf tip.
                    bend = smooth(3.76,8.86,t)
                    drop = smooth(5.52,9.91,t)
                    sweep = mix(0.,-.218 if center else -.146,bend)
                    p[2] += sweep+(.016*fold+.009*rib)*bend
                    p[2] -= (.068 if center else .047)*smooth(6.58,10.18,t)
                    p[1] += (.035*fold-.023)*bend-.061*drop
                    p[0] *= 1.-.25*drop
                    p[0] += .053*drop
                    if not center:
                        p[0] += side*.027*bend
                        p[1] += .021*(1.-u)*bend
                    fall = smooth(5.58,8.92,t)
                    if fall:
                        slip = 0. if center else smooth(6.51,9.11,t)
                        side_bone = 'LeftHem' if side>0 else 'RightHem'
                        w = {'Hips':1.-fall,'Train':fall*(1.-slip),side_bone:fall*slip}
                elif pale:
                    drape = smooth(7.34,9.71,t)
                    p[2] += drape*(.048+.009*fold)
                    p[1] -= drape*(.032+.009*fold)
                    p[2] += .009*fold*smooth(4.61,7.5,t)
                    p[1] += .008*fold*smooth(1.6,4.75,t)
                    p[0] += .025*tuck*sin(3.8*v+6.24*u)
                    if t>7.98:
                        tip = smooth(7.98,9.6,t)
                        w = {'Hips':1.-tip,'KneeHem':tip}
                else:
                    p[1] -= .006*free*sin(5*u+.65)
                    p[0] += side*.005*tuck
                    p[1] = max(p[1],.773)
                row.append(m.v(p,'ffffff',w,painted(kind,u,v)))
                # The brocade turns with the bias cut. Face-corner UVs let
                # the painted binding use its own island on the same mesh.
                if pale and v>=.87:
                    h = (v-.87)/.13
                    # Turn the brush strokes along the extended fold.
                    y = mix(459.,317.,u)
                    x = mix(686.,np.interp(y,[317.,369.,413.,459.],[661.,640.,627.,624.]),h)
                    border[row[-1]] = (x/1024.,y/1024.)
                elif not inner and v>=.946:
                    h = (v-.946)/.054
                    span = (u if center else abs(2.*u-1.))
                    border[row[-1]] = ((532.+17.*h)/1024.,(622.+138.*span)/1024.)
                if u==0. or u==1. or v==1.:
                    along = np.array([sin(a),-.08,cos(a)])*.0011
                    if u==0.:borders[0].append((p+along,w))
                    if u==1.:borders[1].append((p+along,w))
                    if v==1.:borders[2].append((p+along,w))
            if prev is not None:
                m.strip(prev,row,sign>0,False)
            prev = row
        # Soft twisted gold cord sewn into the selvedge.
        for seam in borders:
            prev = None
            for i,(p,w) in enumerate(seam):
                axis = V(seam[min(i+1,len(seam)-1)][0]-seam[max(i-1,0)][0]).normalized()
                ortho = axis.orthogonal().normalized() if prev is None else (ortho-axis*ortho.dot(axis)).normalized()
                cross = axis.cross(ortho)
                r = .00155 if pale else .00186
                row = []
                for j,col in enumerate(('887040','c2a35e','b9a16b','604827')):
                    offset = ortho*cos(j*tau/4)+cross*sin(j*tau/4)
                    row.append(thread.v(V(p)+offset*r,col,w,(.29,0.)))
                if prev is not None:
                    thread.strip(prev,row)
                prev = row
    panel('silk',0,34)
    for s in (-1,1):
        panel('lining',s,32)
        panel('mantle',s,39)
        panel('leaf',s,23)
    panel('tail',0,26)
    return border

def hang_jade(m,x,y,z):
    """Small jade drop, an oval brass link and a weighted silk knot."""
    start = len(m.f)
    jade, reed, pine = (921,86),(783,509),(1006,545)
    brass, glint, bark = (837,83),(857,1),(108,17)
    def dye(t):
        return ((t[0]+.5)/1024.,(t[1]+.5)/1024.)
    def point(dx,d,dz,t):
        return m.v((x+dx,y-d,z+dz),'ffffff',silk_weights(x,y-d),dye(t))
    m.oval((x,y-.013,z),(.012,.016,.011),'ffffff',12,6,silk_weights(x,y-.013),dye(jade))
    rings = []
    for i in range(18):
        a = tau*i/18
        row = []
        for j in range(6):
            b = tau*j/6
            r = .0024*cos(b)
            row.append(point((.013+r)*cos(a),.043-(.018+r)*sin(a),-.0024*sin(b),
                             [brass,bark,brass,glint,brass,glint][j]))
        rings.append(row)
    m.skin(rings+rings[:1],caps=False)
    # The strands fan out below the ferrule and share the local cloth
    # weights. Their tips can lag the corner as it turns.
    rows = []
    for d,r,col in ((.057,.003,bark),(.062,.006,brass),(.067,.009,pine),
                    (.074,.008,glint),(.077,.008,brass),(.103,.011,pine),(.123,.014,pine)):
        row = []
        for i in range(16):
            a = i*tau/16
            edge = d>.08 and i%2
            w = r*(.78 if edge else 1.)
            row.append(point(w*cos(a),d+(.003*cos(3*a) if d>.12 else 0.),w*sin(a),
                             reed if edge else col))
        rows.append(row)
    m.skin(rows)
    # Triangulate the four end caps before the mesh reaches glTF.
    faces = m.f[start:]
    del m.f[start:]
    for face in faces:
        if len(face)<=4:
            m.f.append(face)
        else:
            for j in range(1,len(face)-1):
                m.f.append((face[0],face[j],face[j+1]))


def elbow_turn(outer,x,z):
    # The inside of the elbow travels a shorter arc. Transfer its
    # facing to the forearm earlier so it cannot wrap over the guard.
    return mix(outer,smooth(.314,ELBOW,abs(x)),smooth(-.010,.032,z))

def silk_weights(x,y,z=0.):
    side = 'Left' if x>=0 else 'Right'
    row = min(ROWS-1,max(0.,(LOOM_Y-y)/STEP))
    col = min(COLS-1,max(0.,(abs(x)-LOOM_X)/STEP))
    # Blend across the armpit in both directions, so it gathers
    # when the elbow bends instead of stretching a single edge.
    seam = sqrt((abs(x)-.190)**2+(y-1.469)**2)
    # Give the inner face an extra 8 mm to slide past the elbow.
    release = 1.428+.008*smooth(-.004,.015,z)
    arm = max(smooth(release,1.509,y),smooth(.084,.015,seam))
    w = {}
    r,c = int(row),int(col)
    u,v = col-c,row-r
    if row<3.:
        # The upper rows share their four influences with the arm.
        # Barycentric weights follow the diagonal without abruptly
        # dropping one of four cloth corners as the elbow turns.
        cross = max(0.,u+v-1.)
    else:
        cross = u*v
    for a,b,k in ((0,0,1.-u-v+cross),(1,0,u-cross),(0,1,v-cross),(1,1,cross)):
        if k>1.e-6:
            w[f'SleeveSilk{side[0]}_{r+b}_{c+a}'] = k*(1.-arm)
    if arm:
        fore = elbow_turn(smooth(.361,.461,abs(x)),x,z)
        w[side+'Arm'] = arm*(1.-fore)
        w[side+'ForeArm'] = arm*fore
    return dict(sorted(w.items(),key=lambda pair:-pair[1])[:4])

def hem_height(u):
    # The brass ring lies at the low point, 73.5% along the curved hem.
    return .951+.159*max(0.,1.-u/.735)**1.63+.085*max(0.,(u-.735)/.265)**1.72

def cut_silk(verts,weights,silk,faces,uv,remap):
    """A single hollow sleeve per arm. One rim at the wrist, two faces
    sharing the folds, and a rolled edge where the two faces meet."""
    # Source edge, armpit to wrist, over the wrist and back to the body.
    seams = (
        [4476,4566,4609,4700,4775,4789,4801,4840,4863,4977,4988,4974,4962,
         4955,4954,4941,4908,4822,4802,4791,4779,4684,4550],
        [747,828,734,591,517,500,490,451,427,309,299,316,329,335,341,351,
         385,471,491,501,513,611,720])
    # Deliberately uneven spacing. The two narrow strips on the bias
    # take the old gold and moss bindings without an overlay at runtime.
    span = [0.,.054,.137,.153,.29,.44,.596,.735,.864,.954,1.]
    levels = [0.,.046,.10,.15,.21,.275,.34,.41,.48,.55,.62,.69,.76,
              .819,.873,.925,.944,.98,1.]
    def vertex(x,y,z):
        i = len(verts)
        silk.append(i)
        verts.append(to_blender((s*x,y,z)))
        weights.append(None)
        return i
    def paint(zone,u,v):
        if zone=='brocade':
            y = mix(541.,310.,v**1.18)
            x0 = np.interp(y,[310.,331.,347.,394.,468.,560.],[658.,656.,648.,629.,623.,618.])
            x = mix(x0,689.,u)
        elif zone=='gold':
            x,y = 602.4+u*.7,762.3+v*.4
        elif zone=='leaf':
            x,y = mix(533.,548.,u),mix(618.,770.,v)
        elif zone=='shadow':
            x,y = 969.+u,622.+v
        else:
            x,y = mix(219.,233.,u),mix(744.,914.,v)
        return (x/1024.,y/1024.)
    def quad(a,b,c,d,zone='green',u=0.,v=0.,u1=1.,v1=1.):
        tex = [paint(zone,h,k) for h,k in ((u,v),(u1,v),(u1,v1),(u,v1))]
        for j in ((0,1,2),(0,2,3)):
            ids = j if s==1 else j[::-1]
            faces.append([(a,b,c,d)[k] for k in ids])
            uv.append([tex[k] for k in ids])
    falls, cuffs, edge = [], [], {}
    for s,seam in zip((1,-1),seams):
        cut = remap[seam].tolist()
        silk.extend(cut)
        verts[cut[9]] = to_blender((s*.514,1.451,-.051))
        # Space the five shoulder-side landmarks around the actual
        # centre of the striped wrist binding. Its largest radius is 32 mm.
        for i,(y,z) in zip(cut[10:15],((1.522,-.058),(1.589,-.048),(1.619,.0),
                                      (1.589,.048),(1.522,.062))):
            verts[i] = to_blender((s*.514,y,z))
        verts[cut[15]] = to_blender((s*.503,1.451,.069))
        turn = [vertex(.522,1.45,-.012),vertex(.517,1.45,.038)]
        top = cut[:10]+turn+cut[15:]
        assert len(top) == 2*(len(span)-1) == 20, 'Unexpected qin cuff layout'
        # Face the opening onto itself so the thickness of the silk
        # remains visible even looking along the forearm.
        rim = cut[9:16]+turn[::-1]
        prev = rim
        cuffs.append(rim)
        for delta,shrink,zone in ((.005,1.,'green'),(.008,.975,'gold'),
                                   (.009,.932,'green'),(.007,.885,'shadow'),(-.003,.80,'green')):
            row = []
            for i in rim:
                x,b,y = verts[i]
                row.append(vertex(abs(x)+delta,mix(1.56,y,shrink),-b*shrink))
            for k,i in enumerate(prev):
                j = (k+1)%len(prev)
                quad(i,prev[j],row[j],row[k],zone)
            cuffs.append(row)
            prev = row
        # Splay slightly over the knee. Broad, continuous warp folds and
        # a curved bias cut leave room for the pendant on the low point.
        prev = top
        for v0,v in zip(levels,levels[1:]):
            row = []
            for k,i in enumerate(top):
                u = span[min(k,20-k)]
                x0,b0,y0 = verts[i]
                x = .205+.318*u+.086*v*(1.-u)+(.013-.024*u)*sin(pi*v)
                hem = hem_height(u)
                # Let adjacent courses settle before the deep bias of
                # the hem. Carrying its slope up to the shoulder doubles
                # the narrow inside panel back across itself.
                y = mix(1.454,1.014,v)+(y0-1.454)*(1.-smooth(.0,.272,v))+(hem-1.014)*v*v
                wave = .020*sin(tau*(1.66*u-.105*v+.047))-.009*cos(tau*(2.26*u+.054*v))
                wave -= .012*smooth(.32,.01,u)
                wave += .012*sin(tau*v+.18)*smooth(.60,.93,u)
                thick = (.004+.023*(1.-v)**1.9+.010*sin(pi*v))*(sin(pi*u)**.54)
                z = wave+(-thick if k<10 else thick)
                relax = smooth(.0,.46,v)
                row.append(vertex(mix(abs(x0),x,relax),y,mix(-b0,z,relax)))
                if v>=.69:edge[row[-1]] = (u,v)
            for k,i in enumerate(prev):
                j = (k+1)%20
                h = k if k<10 else 19-k
                a,b = span[h:h+2]
                zone = 'brocade'
                if v0>=.944:
                    zone = 'green' if v0<.98 else 'shadow'
                elif v0>=.925:
                    zone = 'gold'
                elif h<2:
                    zone = 'leaf'
                    a,b = a/.137,b/.137
                elif h in (2,9):
                    zone = 'green'
                else:
                    a,b = (a-.153)/.801,(b-.153)/.801
                if k>=10:a,b=b,a
                quad(i,prev[j],row[j],row[k],zone,a,v0,b,v)
            prev = row
        # Join the inner face and outer face at the turned hem. Collapse
        # the two corner quads to one triangle apiece.
        for k in range(10):
            poly = [prev[k],prev[k+1],prev[-k-1],prev[-k]]
            if k==0:poly.pop()
            if k==9:poly.pop(2)
            if len(poly)==4:quad(*poly,'shadow')
            else:
                faces.append(poly[::s])
                uv.append([paint('shadow',i%2,i//2) for i in range(3)])
        falls.append((prev[7],prev[-7]))
    return falls,cuffs,edge

def weave_sleeves(verts, weights, free, faces, uv, cuffs, edge):
    """Refine the hanging silk only. Share geometry across texture seams,
    but split each face's UVs independently to retain the painted border."""
    edges = np.unique(np.sort(np.vstack([faces[:,[k,(k+1)%3]] for k in range(3)]),axis=1),axis=0)
    edges = edges[free[edges].all(1)]
    mid = {tuple(e):i+len(verts) for i,e in enumerate(edges)}
    p = np.asarray(verts)
    # Use the same rounded profile for each turn of the wrist binding.
    # Move the corners in the rim plane, leaving the edge midpoints on
    # the original tangent. This preserves the spacing of the piping.
    original = p.copy()
    for ring in cuffs:
        loop = p[ring,1:]
        p[ring,1:] += .123*(np.roll(loop,-1,axis=0)+np.roll(loop,1,axis=0)-2.*loop)
    p = np.vstack((p,p[edges].mean(1)))
    for ring in cuffs:
        for a,b in zip(ring,ring[1:]+ring[:1]):
            p[mid[min(a,b),max(a,b)]] = .5*(original[a]+original[b])
    # Follow the curved cut on both faces and through the binding.
    # Keep the long folds in the silk above the border undisturbed.
    for (a,b),m in mid.items():
        if a in edge and b in edge:
            u,v = edge[a]
            r,t = edge[b]
            h = .5*(v+t)
            p[m,2] += (hem_height(.5*(u+r))-.5*(hem_height(u)+hem_height(r)))*h*h*smooth(.69,.98,h)
    free = np.r_[free,np.ones(len(edges),dtype=bool)]
    weights.extend([None]*len(edges))
    triangles, patches = [], []
    for ids, patch in zip(faces,uv):
        a,b,c = ids
        ab,bc,ca = [mid.get((min(i,j),max(i,j))) for i,j in ((a,b),(b,c),(c,a))]
        if ab is None and bc is None and ca is None:
            triangles.append(ids)
            patches.append(patch)
        elif ab is not None and bc is not None and ca is not None:
            x,y,z = patch
            xy,yz,zx = .5*(x+y),.5*(y+z),.5*(z+x)
            triangles.extend(((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)))
            patches.extend(((x,xy,zx),(xy,y,yz),(zx,yz,z),(xy,yz,zx)))
        else:
            # Only the edge shared with the last full sleeve triangle.
            k = next(i for i,m in enumerate((ab,bc,ca)) if m is not None)
            a,b,c = np.roll(ids,-k)
            x,y,z = np.roll(patch,-k,axis=0)
            m = (ab,bc,ca)[k]
            triangles.extend(((a,m,c),(m,b,c)))
            patches.extend(((x,(x+y)*.5,z),((x+y)*.5,y,z)))
    tri = np.asarray(triangles)
    # Relax the transition from the shoulder into the new cut. Preserve
    # both the turned binding and the narrow painted edges of the hem.
    ed = np.unique(np.sort(np.vstack([tri[:,[k,(k+1)%3]] for k in range(3)]),axis=1),axis=0)
    sa,sb = np.vstack((ed,ed[:,::-1])).T
    count = np.maximum(1,np.bincount(sa,minlength=len(p)))[:,None]
    movable = np.clip((1.502-p[:,2])/.086,0.,1.)*np.clip((p[:,2]-1.20)/.134,0.,1.)*free
    for strength in (.52,.46,.39):
        avg = np.zeros_like(p)
        np.add.at(avg,sa,p[sb])
        p += (avg/count-p)*movable[:,None]*strength
    for i in np.flatnonzero(free):
        x,_,y = p[i]
        lap = smooth(1.504,1.401,y)*smooth(1.185,1.32,y)
        # The opening turns inward over the knee. The facing settles
        # flatter here than the loose fold on the shoulder side.
        p[i,1] *= 1.-mix(.33,.62,smooth(.398,.493,abs(x)))*lap
        weights[i] = silk_weights(x,y,-p[i,1])
    # Maintain a little air around the fitted, striped wrist binding.
    # Gradually open the turned edge, retaining the spacing of its layers.
    for i in np.flatnonzero(abs(p[:,0])>.394):
        x,b,y = p[i]
        radius = sqrt((y-1.56)**2+b*b)
        if 0.<radius<.058 and abs(x)<.495:
            lift = 1.+.56*(.058-radius)*smooth(.394,.457,abs(x))/radius
            p[i,1:] = (b*lift,1.56+(y-1.56)*lift)
    return p.tolist(),tri.tolist(),np.asarray(patches,dtype='f')

def costume(arm,details):
    p,tex,f = read_costume()
    groups = islands(p,f)
    low = islands(p,f[p[f,1].max(1)<1.44])
    sleeves = [low[np.argmin(np.linalg.norm(p-[s*.37,.46,.07],axis=1))] for s in (1,-1)]
    assert len(np.unique(groups))==51 and np.isin(low,sleeves).sum()==689
    # The original mitts and their forearm inserts are separate components.
    keep = ~np.isin(groups,[0,50])
    # Retain the sash and upper robe. Replace both hanging skirt panels
    # below the sash rather than compressing their standing silhouette.
    keep &= ~(((groups==9)&(p[:,1]<1.08)) | ((groups==1)&(low==316)&(p[:,1]<1.14)))
    # Open the pinched, doubled cuff down to the elbow. Each side of
    # the source has an inside pocket sharing one non-manifold edge with
    # the robe. Extract the liner on the original welded vertex indices.
    keep &= ~(np.isin(low,sleeves)&(p[:,1]<1.42))
    keep[[422,433,425,411,4869,4857,4868,4882]] = False
    cut = islands(p,f[keep[f].all(1)])
    facing = np.isin(cut,cut[[5117,175]])
    assert facing.sum()==34
    keep &= ~facing
    used = keep[f].all(1)
    remap = np.cumsum(keep)-1
    verts, weights, silk = [], [], []
    for i,(x,y,z) in enumerate(p):
        if not keep[i]:
            continue
        g = groups[i]
        t = abs(x)
        s = 1 if x>=0 else -1
        side = 'Left' if s==1 else 'Right'
        pt = np.array([x,y,z])
        if g in [16,36]:
            pt, w = fit_leg(pt,s,side)
        elif g in [5,11,13,14,18,21,23,24,27,28,30,31,33,34,40] or y>1.684 and t<.155:
            # Never let the hairpin follow the upper arm's weights.
            w = 'Pin' if g==11 else 'Head'
        elif g==1 and t<.037 and 1.531<y<1.737 and z>.072:
            free = smooth(1.737,1.66,y)*smooth(.072,.085,z)
            pt[2] += free*.006
            pt[1] -= free*smooth(1.62,1.545,y)*.028
            w = {'Beard':free,'Head':(1.-free)*smooth(1.56,1.63,y),
                 'Spine2':(1.-free)*(1.-smooth(1.56,1.63,y))}
        elif g==1 and (low[i] in sleeves or (1.437<y<1.542 and t>.195)):
            # Shape the original fitted sleeve for the seated pose. The
            # new hanging panel will share its lower edge at the elbow.
            silk.append(len(verts))
            pt[0] = s*long_sleeve(t)
            pt[1] += .376*max(0.,1.49-y)
            pt[2] = (z+.038)*1.23
            follow = smooth(1.395,1.546,y)
            pt[1] += (.25*(y-1.578)-.018)*follow
            pt[2] -= .005*follow
            w = None  # bind after refining the panels
        elif (g==1 and (y<1.255 or (y<1.45 and t<.14))) or g in [9,15,22,32,37,43]:
            if g not in (1,9) and y<1.205:
                pt = pendant(x,y,z)
            elif y<1.205:
                pt[[0,2]] *= mix(.62,1.,smooth(1.08,1.204,y))
            trunk = smooth(1.0,1.24,y)
            w = {'Hips':1.-trunk,'Spine':trunk}
        else:
            head = smooth(1.555,1.63,y)*(1.-smooth(.076,.116,t))
            b = smooth(.121,.213,t)*(1.-head)
            fore = smooth(.309,.393,t)
            if g==1 and .14<t and y<1.635:
                fix = smooth(.143,.234,t)
                pt[0] = s*long_sleeve(t)
                pt[1] += (.25*(y-1.578)-.018)*fix
                pt[2] += (.041+.21*z)*fix
                fore = elbow_turn(fore,pt[0],pt[2])
            if g in [2,42,3,4,6,7,8,46,47,48,49]:
                pt[0] += s*.042*smooth(.16,.31,t)
                # Tuck the inside tip of the leaf facing closer to the
                # upper arm when the wrist folds back over the sleeve.
                tip = smooth(.215,.288,abs(pt[0]))*smooth(-.005,.032,z) if g in (2,42) else 0.
                pt[0] -= s*.016*tip
                pt[2] -= .006*tip
                b *= .61+.28*tip
            chest = smooth(1.19,1.37,y)
            w = {'Head':head,side+'Arm':b*(1.-fore),side+'ForeArm':b*fore,
                 'Spine':(1.-head-b)*(1.-chest),'Spine2':(1.-head-b)*chest}
        verts.append(to_blender(pt))
        weights.append(w)
    faces, uv = remap[f[used]].tolist(), tex[used].tolist()
    falls,cuffs,edge = cut_silk(verts,weights,silk,faces,uv,remap)
    mask = np.zeros(len(verts),dtype=bool)
    mask[silk] = True
    verts,triangles,patches = weave_sleeves(verts,weights,mask,np.asarray(faces),np.asarray(uv),cuffs,edge)
    # Re-use the original brocade atlas and the existing draw call.
    wrap = Piece()
    border = panels(wrap,details)
    finial = len(wrap.p)
    for a,b in falls:
        x,z,y = .5*(np.asarray(verts[a])+verts[b])
        hang_jade(wrap,x,y,-z)
    extra = [[i+len(verts) for i in face] for face in wrap.f]
    mesh = bpy.data.meshes.new('Cloud mantle')
    mesh.from_pydata(verts+wrap.p,[],triangles+extra)
    mesh.update()
    mesh.polygons.foreach_set('use_smooth',np.ones(len(mesh.polygons),dtype=bool))
    loops = mesh.uv_layers.new()
    sewn = []
    for face in wrap.f:
        # A tassel facet stays on one atlas swatch. Interpolating between
        # jade and brass coordinates would cross unrelated UV islands.
        if face[0]>=finial:
            sewn.extend([wrap.uv[face[0]]]*len(face))
            continue
        patch = border if all(i in border for i in face) else wrap.uv
        sewn.extend(patch[i] for i in face)
    a = np.concatenate((patches.reshape(-1,2),np.asarray(sewn,dtype='f')))
    a[:,1] = 1.-a[:,1]
    loops.data.foreach_set('uv',a.ravel())
    mesh.materials.append(make_material('Embroidered leaves',True))
    robe = node('Costume0',mesh)
    bind(robe,arm,weights+wrap.w)
    return robe

def sleeves_and_hands(m,s,side):
    def joint(suffix):
        return side+suffix
    # A fitted inner cuff peeks through the loose outer silk. It ends
    # just before the wrist hinge, with a pair of woven gold threads.
    inner = []
    for x,r,col in [(.404,.027,'5d482b'),(.437,.028,'987143'),(.455,.030,'746440'),
                    (.471,.032,'4d5c38'),(.479,.031,'9e9258'),(.484,.031,'3c492f'),
                    (.493,.029,'9a935d'),(.504,.029,'4a5333'),(.509,.032,'b7a366'),
                    (.512,.031,'4e5434'),(.518,.03,'40452d'),(.53,.026,'293121'),
                    (.533,.027,'d8b362'),(.536,.027,'555234'),(.54,.026,'333b2a'),
                    (.542,.020,'3e3422')]:
        row = []
        for j in range(16):
            a = tau*j/16
            y = (r+.0012*cos(5*a+90*x))*cos(a)*.95
            z = (r+.001*sin(5*a+77*x))*sin(a)*s
            row.append(m.v((s*long_sleeve(x),1.56+y,z),rgb(col)*(.90+.087*cos(5*a)),joint('ForeArm')))
        inner.append(row)
    m.skin(inner)
    # Sections through forearm, narrow wrist, palm and knuckles.
    skin = rgb('e2af90')
    rows = []
    for x,r,h,high,z,light in [
            (.37,.023,.021,0,0,.56),(.416,.024,.023,0,0,.65),(.475,.023,.021,0,0,.80),
            (.514,.021,.019,0,0,.87),(.54,.020,.017,-.001,0,.96),
            (.559,.023,.017,0,0,.98),(.579,.028,.017,.001,.002,1.0),
            (.594,.035,.018,.001,.003,1.0),(.62,.039,.016,0,.003,.96),
            (.634,.038,.013,0,.001,.98),(.642,.034,.010,0,0,.95),
            (.646,.024,.006,-.001,0,.93)]:
        w = smooth(.536,.582,x)
        x = x+PALM-.559 if x>=.559 else long_sleeve(x)
        row = []
        for j in range(16):
            a = tau*j/16
            v = z+r*sin(a)*s
            u = x-.008*smooth(PALM+.061,PALM+.086,x)*smooth(-.012,-.03,v)
            y = 1.56+high+h*cos(a)*(.96+.04*sin(4*a))
            row.append(m.v((s*u,y,v),skin*(light+.055*cos(a)-.047*max(0.,min(1.,(u-PALM)/.02))),
                        {joint('ForeArm'):1.-w,joint('Hand'):w}))
        rows.append(row)
    m.skin(rows)
    for k in range(5):
        r = FINGERS[k][3]
        knots = finger_rest(s,k)
        end = knots[3]
        forward = V(end-knots[0]).normalized()
        up = V((0.,1.,0.))
        normal = forward.cross(up)
        nail_bone = f'{side}F{k}_2'
        rows = []
        sections = [(-.22,.82),(.0,1.),(.22,.99),(.81,.86),(1.,.96),
                    (1.21,.89),(1.78,.76),(2.,.83),(2.3,.82),(2.63,.77),(2.87,.58),(2.99,.22)]
        for u,t in sections:
            l = int(max(0,min(2,u)))
            center = V(mix(knots[l],knots[l+1],u-l))
            at = round(u)
            weights = {}
            for j in (-1,0):
                idx = at+j
                key = joint('Hand') if idx<0 else f'{side}F{k}_{min(idx,2)}'
                w = smooth(-.195,.195,u-at)
                weights[key] = weights.get(key,0)+(w if j==0 else 1-w)
            row = []
            for i in range(8):
                a = tau*i/8
                pt = center+(up*(.94*cos(a))+normal*sin(a))*r*t
                tint = mix(skin,rgb('dfa18a'),smooth(1.6,2.91,u)*.66)
                row.append(m.v(pt,tint*(.936+.069*cos(a)+.035*cos(u*tau)),weights))
            rows.append(row)
        m.skin(rows)
        # Rounded, slightly lighter nail plate inset on the dorsal side.
        cap = []
        for t,w,h in [(.14,.20,.794),(.27,.53,.815),(.65,.49,.767),(.84,.30,.627),(.92,.08,.524)]:
            c = V(mix(knots[2],end,t))
            cap.append([m.v(c+up*(r*(h-.13*o*o))+normal*(w*r*o),
                            'ffe2c4' if t>.8 else 'f6cdb6',nail_bone) for o in [-1.,0.,1.]])
        for a,b in zip(cap,cap[1:]):
            m.strip(a,b,False,False)

def shalwar(m, s, side):
    # Two broad draped knees. The outer folds follow separate thighs before
    # the pant legs turn diagonally in opposite directions over the ankles.
    h,k,a,b = leg(s)
    for shin in (False,True):
        P,Q = (k,a) if shin else (h,k)
        along = V(Q-P).normalized()
        across = V((0,1,0)).cross(along).normalized()
        rise = along.cross(across)
        rows = []
        count = 20
        for j in range(16):
            t = j/15
            u = mix(-.10,1.03,t) if shin else mix(-.16,1.20,t)
            c = V(mix(P,Q,u))
            close = smooth(.83,1.216,u) if not shin else smooth(.54,.99,u)
            r = mix(.062,.029,close) if shin else .077*(1.-close*.69)
            r *= .72+.28*smooth(-.18,.053,u)
            if shin:
                c.y -= .013*sin(t*pi)
            row = []
            for i in range(count):
                w = tau*i/count
                waves = w+.36*u+.13*sin(7.*u+2.*w)
                seam = 6*w+14*u+s*sin(8.*u)
                fold = .54*sin(7.*waves)+.23*cos(10.*waves)+.32*cos(seam)
                width = r*(1.+.139*fold)
                height = width*(.90 if shin else .943)
                pt = c+across*(width*cos(w))+rise*(height*sin(w))
                pt.y = max(.775,pt.y)
                if pt.y>1.052:
                    pt.y = 1.052+(pt.y-1.052)*.36
                pale = (sin(w+s*.41)*.5+.5)**2
                color = mix(rgb('2c3628'),rgb('747544') if not shin else rgb('81805a'),pale)
                color *= .776+.215*fold+.08*cos(seam-1.2)
                if shin and j in [14,16]:
                    color = mix(color,rgb('cab06b'),.66 if j==16 else .28)
                row.append(m.v(pt,color,side+('Shin' if shin else 'Thigh'),(.18,0.)))
            rows.append(row)
        m.skin(rows)
    # A silk and woven-rush cushion. The stitched piping continues round
    # the back, where it is read from the actual playing camera.
    if s<0:
        return
    rows = []
    for j,(h,wide,col) in enumerate([
            (.667,.64,'1d241e'),(.679,.89,'393c26'),(.694,.976,'664e2e'),
            (.704,.993,'957243'),(.71,1.,'403a20'),(.733,1.01,'76562d'),
            (.742,1.005,'968251'),(.748,1.00,'b69856'),(.754,.97,'655c34'),
            (.761,.92,'605d36'),(.769,.8,'605136'),(.77,.48,'332d1d')]):
        row = []
        for i in range(112):
            a = tau*i/112
            r = wide*(1.+.007*cos(14*a))
            p = (.421*r*cos(a),.771+(h-.771)*.63+.003*cos(14*a),.125-.327*r*sin(a))
            c = rgb(col)*(.888+.077*sin(14*a)+.065*((i+j)%2))
            row.append(m.v(p,c,'Hips',(.43,0.)))
        rows.append(row)
    m.skin(rows)
    # Soft folded pads on the knees, compressed flat underneath the qin.
    for d in (-1.,1.):
        rows = []
        for t,w,col in [(.986,.41,'22251a'),(1.026,.84,'41432d'),(1.048,.99,'2a493f'),
                        (1.061,1.02,'48644c'),(1.066,1.,'d7ad70'),(1.074,.961,'233b30'),
                        (1.078,.95,'846341'),(1.084,.99,'40543a'),
                        (1.099,1.,'385345'),(1.117,.91,'292b20'),(1.125,.72,'241e17')]:
            row = []
            for k in range(24):
                a = tau*k/24
                dx, dz = cos(a),-sin(a)
                r = w*(abs(dx)**4+abs(dz)**4)**(-.25)
                row.append(m.v((.287*d+.070*dx*r,t,.310+dz*r*.091),rgb(col)*(.90+.09*cos(a*8+74*t))))
            rows.append(row)
        m.skin(rows)

def export(objs, file):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=str(OUT/file),export_format='GLB',
        use_selection=True,export_animations=False,export_skins=True,export_morph=False,
        export_image_format='AUTO',export_normals=True,export_tangents=False,
        export_vertex_color='ACTIVE',export_cameras=False,export_lights=False)
    print('Built',file,[(o.name,len(o.data.vertices)) for o in objs if o.type=='MESH'])

def instrument():
    m = Piece()
    # Fuxi-inspired waisted outline, convex soundboard and a flat back.
    # UV.x tags distinguish varnish, engraved brass, free silk and strings.
    body = (1.,0.)
    inlay = (2.,0.)
    bronze, amber, pale = '986532','ddb565','ffe3a0'
    jade = '508273'
    sections = [
        (-.503,.078),(-.501,.092),(-.494,.102),(-.48,.109),(-.456,.11),
        (-.451,.11),(-.438,.11),(-.425,.11),(-.401,.111),(-.394,.111),
        (-.386,.107),(-.375,.104),(-.357,.098),(-.328,.096),(-.301,.099),
        (-.28,.107),(-.257,.111),(-.20,.11),(-.11,.108),(.10,.104),(.30,.099),
        (.44,.095),(.522,.093),(.535,.092),(.551,.086),(.569,.081),(.59,.08),
        (.62,.084),(.642,.09),(.674,.09),(.69,.089),(.715,.089),(.724,.089),
        (.756,.089),(.766,.087),(.779,.081),(.785,.072)]
    def wid(x):
        return float(np.interp(x,*zip(*sections)))
    def top(x,z):
        return -.0116-.016*(z/wid(x))**2
    rows = []
    for x,w in sections:
        cap = x<=-.456 or x>=.724
        tint = (rgb('39554a') if cap else rgb('6f321e'))
        if x in [-.494,-.456,.724,.766]:
            tint = rgb(amber)
        row = []
        # Walk from near edge to far edge for a +X loft.
        for k in range(21):
            z = (k/10-1)*w*.966
            color = tint*(.92+.065*sin(k*39+x*12)+.06*cos(k*97-x*3))
            row.append(m.v((x,top(x,z),z),color,'Hips',inlay if cap else body))
        for y,r,col in [(-.028, .99,'563324'),(-.032,1.,'91512c'),(-.035,1.,'ae7840'),
                         (-.039,1.,'84472c'),(-.058,.998,'401f1a'),(-.067,.991,'291c19'),
                         (-.07,.977,'815032'),(-.072,.94,'9d7241'),(-.075,.886,'281916'),
                         (-.075,-.89,'2e2019'),(-.072,-.94,'946136'),(-.07,-.977,'744637'),
                         (-.067,-.991,'251512'),(-.058,-.998,'4c241a'),(-.039,-1.,'80442a'),
                         (-.035,-1.,'b27637'),(-.032,-1.,'914e2c'),(-.028,-.99,'583320')]:
            row.append(m.v((x,y,r*w),mix(rgb(col),tint,.65 if cap else .0),'Hips',inlay if cap else body))
        rows.append(row)
    m.skin(rows)
    for d in (-1,1):
        points = [(x,top(x,d*w*.93)+.001,d*w*.93) for x,w in sections[1:-1]]
        m.cord(points,.0017,'bb8542',5,uv=inlay)
    # Gilded cloud curls and leaves on the narrow shoulders.
    def carve(points,width,color):
        m.cord([(x,top(x,z)+.0016,z) for x,z in points], width,color,5,uv=inlay)
    for s,x0,q in [(1,-.462,1.),(-1,.742,.71)]:
        for d in (-1,1):
            vine = [(x0+s*q*u,d*v) for u,v in [(0,.083),(.032,.094),(.061,.091),
                    (.078,.081),(.099,.074),(.151,.070),(.176,.078),(.196,.091)]]
            carve(vine,[.001,.003,.003,.0042,.004,.003,.002,.001],amber)
            for u,v,r in ((.028,.082,.012),(.016,.061,.013),(.108,.080,.009),(.166,.084,.009)):
                curl = []
                for i in range(19):
                    t = i/18
                    curl.append((x0+q*s*(u+r*(1.-t*.87)*cos(7.4*t)),
                                 d*(v+r*(1.-t*.87)*sin(7.4*t))))
                carve(curl,.0023,amber)
            for i in range(4):
                mid = x0+s*q*(.076+i*.022)
                vv = .067+.005*cos(i*1.18)
                a,b,c = (mid-s*.021*q,d*vv),(mid,d*(vv-.015)),(mid+s*.024*q,d*vv)
                leaf = []
                for j in range(9):
                    t = j/8.
                    x = mix(a[0],c[0],t)
                    z = mix(a[1],b[1],sin(pi*t))
                    width = sin(pi*t)*.005+.00015
                    leaf.append([m.v((x,top(x,z)+.0014+.0024*(1.-abs(k)),z+k*width),
                                       'b7ac6a' if k==0 else '476448','Hips',inlay) for k in (-1,0,1)])
                for j in range(len(leaf)-1):
                    m.strip(leaf[j],leaf[j+1],False,False)
    # Yue shan (the tall bridge at the player's right), and the low tail.
    head, tail = -.396,.697
    for x,w in [(head,.088),(tail,.078)]:
        for shift,r,c in [(0.,.009,'29231b'),(-.004,.005,amber),(.004,.005,'998047')]:
            m.cord([(x+shift,-.009-.013*(j/10)**2,w*j/10) for j in range(-10,11)],r,c,8,uv=inlay)
    for k in range(7):
        z = .019*(3-k)
        y = -.001-.013*(z/.088)**2
        radius = .0019-.000103*k
        length = 40
        m.cord([(mix(head,tail,i/length),y,z) for i in range(length+1)],radius,
               'f5d998',5,uv=lambda j,r:(4.+k,j/length))
        for x,d,end in [(head,-1,-.496),(tail,1,.78)]:
            m.cord([(x,y,z),(x+d*.011,y-.005,z),(end,-.013,z*.96),
                    (end+d*.004,-.042,z*.96)],radius,'cb9856',5,uv=inlay)
            m.oval((x-.013*d,y-.003,z),(.0035,.004,.0038),pale,7,4,tag=inlay)
    # The 13 hui mark simple harmonic divisions. There are no frets.
    for i,f in enumerate([1/8,1/6,1/5,1/4,1/3,2/5,1/2,3/5,2/3,3/4,4/5,5/6,7/8]):
        x = mix(head,tail,f)
        z = wid(x)*.753
        r = .0062 if i==6 else .0045
        m.oval((x,top(x,z)+.0007,z),(r,.0019,r),'fff6cc',10,4,tag=inlay)
    # A knotted celadon silk tassel at the player's right.
    def silk(a): return (3.,sat((-a-.066)/.308))
    center = -.465
    for j in range(5):
        x = center+.008*(j-2)
        m.cord([(x,-.068,.032),(center,-.112,.032)],.0021,'c39757',5,
                uv=lambda i,k:silk(-.068-.044*i))
    for y,r,c in [(-.104,.012,amber),(-.119,.017,jade),(-.132,.011,'aad3a2'),(-.14,.009,bronze),
                  (-.185,.011,amber),(-.202,.02,jade),(-.221,.017,'9b9a51')]:
        m.oval((center,y,.032),(r,r,r),c,12,7,tag=silk(y))
    ring = [(center+.022*cos(tau*j/28),-.162+.022*sin(tau*j/28),.032) for j in range(29)]
    m.cord(ring,.0038,amber,7,uv=lambda i,k:silk(ring[i][1]))
    rows = []
    for j,h in enumerate([-.218,-.228,-.25,-.29,-.34,-.369,-.376]):
        radius = [.014,.021,.023,.026,.032,.036,.037][j]
        row = []
        for i in range(42):
            a = tau*i/42
            r = radius*(1.+.049*sin(a*13))
            c = rgb('648b58' if j<3 else '426444')*(.74+.26*sin(a*13))
            y = h+.003*cos(7*a) if j==6 else h
            row.append(m.v((center+r*cos(a),y,.032+r*sin(a)),c,'Hips',silk(y)))
        rows.append(row)
    m.skin(rows)
    return m.finish('Guqin',make_material('Vermilion lacquer'))

def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.context.preferences.filepaths.file_preview_type = 'NONE'
    arm = armature()
    details = Piece()
    robe = costume(arm,details)
    for s,side in [(1,'Left'),(-1,'Right')]:
        shalwar(details,s,side)
        sleeves_and_hands(details,s,side)
    lining(details)
    paint = make_material('Hand pigments')
    details_ob = details.finish('Seated',paint,arm)
    export([arm,robe,details_ob],'qin_seated.glb')
    prop = instrument()
    export([prop],'qin_seven.glb')
    prop.location = to_blender((0.,1.19,.31))
    if len(ARGS)>1:
        bpy.ops.wm.save_as_mainfile(filepath=str(Path(ARGS[1]).resolve()),compress=True)

if __name__ == '__main__':
    build()
