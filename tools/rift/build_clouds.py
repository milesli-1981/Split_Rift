"""Sculpt the three flying clouds, Y up and +Z towards the rider's toes.

Offline only. Requires numpy, scipy, scikit-image and fast-simplification.
Run python tools/rift/build_clouds.py, then run Godot with
--headless --path . --script res://tools/rift/store_clouds.gd.
"""
from pathlib import Path

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter, map_coordinates
from skimage.measure import marching_cubes
from fast_simplification import simplify


WORK = Path(__file__).resolve().parents[2] / ".rift-work" / "cloud-mesh"
ORIGIN = np.array([-1.65, -.82, -1.66])
STEP = .012
SIZE = (276, 139, 243)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1.e-8)


def join(field, part, smooth):
    # Smooth union, limited to the crease between the two masses.
    d = np.maximum(smooth - np.abs(field - part), 0.)
    field[:] = np.minimum(field, part) - (.25 / smooth) * d * d


def block(lo, hi):
    axes = []
    slices = []
    for i in range(3):
        start = max(0, int((lo[i] - ORIGIN[i]) / STEP))
        end = min(SIZE[i], int((hi[i] - ORIGIN[i]) / STEP) + 2)
        slices.append(slice(start, end))
        axes.append(np.arange(start, end, dtype='f') * STEP + float(ORIGIN[i]))
    return tuple(slices), np.ix_(*axes)


class Cloud:
    def __init__(self):
        self.field = np.full(SIZE, 1., dtype='f')

    def puff(self, at, radius, blend=.055):
        at, r = np.array(at), np.array(radius, dtype='f')
        margin = r * (1 + (blend + .06) / min(r))
        area, xyz = block(at - margin, at + margin)
        q = [(axis - float(x)) / a for axis, x, a in zip(xyz, at, r)]
        d = (np.sqrt(sum(i*i for i in q)) - 1.) * min(r)
        join(self.field[area], d, blend)

    def sweep(self, points, blend=.036):
        # A single curling stroke is swept first, then blended into the
        # previous strokes as a whole. More samples must not thicken it.
        path = np.asarray(points, dtype='f')
        bound = path[:, 3].max() + blend + .05
        area, _ = block((path[:, :3]-bound).min(0), (path[:, :3]+bound).max(0))
        stroke = np.full_like(self.field[area], 1.)
        for a, b in zip(path, path[1:]):
            margin = max(a[3], b[3]) + blend + .04
            region, xyz = block(np.minimum(a, b)-margin, np.maximum(a, b)+margin)
            local = tuple(slice(s.start-o.start, s.stop-o.start) for s, o in zip(region, area))
            q = [axis - x for axis, x in zip(xyz, a)]
            v = b - a
            t = np.clip(sum(x*d for x, d in zip(q, v)) / max(v[:3] @ v[:3], 1.e-9), 0., 1.)
            sdf = np.sqrt(sum((x - t*d)**2 for x, d in zip(q, v))) - (a[3] + t*v[3])
            np.minimum(stroke[local], sdf, out=stroke[local])
        join(self.field[area], stroke, blend)

    def trail(self, *knots):
        t = np.arange(len(knots))
        self.sweep(CubicSpline(t, knots)(np.linspace(0, t[-1], 8*t[-1]+1)), .041)

    def head(self, center, size, face, hand, angle):
        # Wind each scroll around its own outward normal. On the far bank
        # of the cloud, the open ends turn *up* towards the game camera.
        n = unit(np.array(face))
        across = unit(np.cross([0., 1., 0.], n))
        up = np.cross(n, across)
        t = np.linspace(0., 1., 62)[:, None]
        a = angle + hand * (t - 1.) * 7.57
        radius = .043 + .741*t**1.158
        depth = .83 + .102*np.sin(t*np.pi) - .49*t**3.15
        curve = across * np.cos(a) + up * np.sin(a)
        points = center + size * (curve * radius + n * depth)
        thick = size * (.11 + .308 * t**1.34)
        self.puff(center, [size*.871, size*.792, size*.87], .033)
        self.sweep(np.hstack([points, thick]), size*.104)

    def compose(self, kind):
        red, gold = kind == "bride", kind == "seal"
        # A shallow saddle. Clear the toes and the edge of the qin mat.
        self.puff((.01,-.091,-.035), (.687,.175,.532))
        self.puff((-.07,-.191,-.13), (.445,.155,.464), .095)
        self.puff((.19,-.21,.17), (.35,.12,.29))
        self.puff((-.41,-.14,.08), (.36,.156,.43))
        # Front: a high, a low and a small off-axis curl frame the hem.
        self.head((-.433,.008,.322), .304 if red else .246, (-.362,.32,1.), 1, -.84)
        self.head((.052,-.15 if red else -.108,.455), .187 if red else .271, (.08,.28,1.), -1, 3.81)
        self.head((.556,.006,.278), .23 if not gold else .189, (.57,.29,1.), -1, 3.51)
        self.puff((.383,-.093,.408), (.181,.169,.199))
        self.puff((-.201,-.176,.437), (.182,.143,.172))
        self.puff((-.156,-.027,.423),(.154,.139,.189),.031)
        self.puff((.282,.029,.379),(.142,.147,.15),.031)
        self.puff((-.457,.043,-.542),(.162,.161,.16),.027)
        self.puff((.169,-.011,-.552),(.146,.128,.172),.03)
        self.puff((.69,.102,-.315),(.176,.171,.194),.033)
        # Three-quarter rear silhouette at game elevation.
        self.head((.423,.014,-.502), .305 if not gold else .267, (.26,1.,-1.), -1, -1.22)
        self.head((-.21,-.094,-.608), .222 if red else .254, (-.14,.77,-1.), 1, -.88)
        self.head((-.681,.027,-.338), .214 if red else .262, (-.54,.86,-1.), 1, -2.74)
        self.puff((.0,-.045,-.482), (.242,.192,.248))
        self.puff((-.521,-.067,-.553), (.196,.155,.209))
        self.puff((.219,-.14,-.611), (.249,.181,.213))
        # Edge rolls have room to merge into the profile from either side.
        self.puff((.736,.019,-.152), (.255,.218,.282), .032)
        self.puff((.645,-.07,-.356), (.231,.181,.218))
        self.puff((-.802,.024,-.019), (.22,.177,.199))
        self.puff((-.677,.02,.106), (.215,.167,.204))
        self.puff((-.58,-.117,-.16), (.28,.162,.209))
        self.puff((.588,-.099,-.043), (.306,.167,.271))

        # Shingled lower shelves break up the broad flat underside.
        self.puff((.389,-.207,.189),(.236,.16,.212),.027)
        self.puff((-.184,-.229,.243),(.217,.145,.241),.031)
        self.puff((-.52,-.16,.339),(.135,.135,.196),.024)
        self.puff((.681,-.126,-.206),(.188,.128,.224),.029)
        self.puff((-.374,-.169,-.546),(.179,.164,.201),.023)
        self.head((-.786,-.032,.101),.18,(-1.,.48,.18),-1,3.52)
        self.trail((-.32,-.158,.387,.082),(-.198,-.243,.55,.074),
                   (.077,-.29,.545,.063),(.351,-.18,.562,.057),
                   (.548,-.213,.475,.044),(.686,-.151,.502,.026),
                   (.698,-.095,.51,.008))
        self.trail((.458,-.106,-.474,.112),(.671,-.09,-.553,.081),
                   (.827,.036,-.446,.062),(.964,.05,-.399,.038),
                   (1.024,.124,-.312,.006))
        if red:
            # A falling teardrop below, two tongues of rising red vapour.
            self.puff((.008,-.226,-.437), (.289,.183,.307), .09)
            self.puff((.047,-.267,-.628), (.177,.149,.196))
            self.trail((.022,-.296,-.595,.114),(-.042,-.389,-.681,.083),
                       (.041,-.48,-.784,.041),(.019,-.54,-.834,.006))
            self.head((.806,.139,-.285),.168,(.48,.35,1.),-1,2.48)
            self.trail((.599,.036,-.291,.106),(.86,.127,-.359,.073),
                       (.973,.203,-.442,.061),(1.046,.274,-.527,.041),
                       (1.011,.394,-.574,.032),(1.093,.437,-.632,.021),
                       (1.244,.378,-.704,.008))
            self.trail((-.578,.041,-.245,.128),(-.892,.103,-.385,.094),
                       (-1.012,.206,-.431,.056),(-.93,.372,-.47,.045),
                       (-.946,.482,-.578,.032),(-1.084,.518,-.617,.018),
                       (-1.17,.576,-.638,.005))
            self.puff((-.056,-.235,-.029),(.212,.16,.208),.03)
        elif gold:
            # A wider low sweep with a single flick like the end of a stroke.
            self.trail((.073,-.2,.531,.104),(.416,-.134,.543,.087),
                       (.71,-.121,.438,.071),(.992,.004,.329,.061),
                       (1.162,.029,.288,.04),(1.199,.12,.257,.032),
                       (1.154,.168,.232,.025),(1.117,.146,.254,.007))
            self.puff((-.078,-.228,-.28), (.276,.194,.327))
            self.trail((-.51,-.125,-.184,.16),(-.873,-.008,-.291,.134),
                       (-1.018,.087,-.483,.051),(-1.106,.168,-.593,.039),
                       (-1.054,.228,-.63,.008))
        else:
            # Lift along one side only. Keep the front of the board quiet.
            self.trail((-.368,-.068,-.26,.185),(-.806,.077,-.47,.139),
                       (-.98,.225,-.511,.105),(-.917,.406,-.568,.074),
                       (-1.027,.55,-.675,.056),(-1.161,.57,-.794,.032),
                       (-1.148,.724,-.886,.01))
            self.head((-.929,.226,-.437),.182,(-.119,.24,1.),-1,3.62)
            self.head((-1.104,.464,-.629),.133,(.293,.19,1.),1,-.75)
            self.trail((-.22,-.17,.43,.11),(.18,-.216,.526,.087),
                       (.622,-.13,.41,.088),(.903,-.016,.329,.043),
                       (1.144,.056,.207,.03),(1.191,.139,.169,.023),
                       (1.106,.155,.211,.006))
        # A thin wave flows under the back curls to join the banks.
        self.trail((-.607,-.109,-.42,.092),(-.33,-.201,-.72,.091),
                   (.053,-.174,-.837,.079),(.364,-.012,-.79,.062),
                   (.633,.065,-.69,.044),(.788,.003,-.79,.009))

    def bake(self, kind):
        self.compose(kind)
        sdf = gaussian_filter(self.field, .8)
        verts, tris = marching_cubes(sdf, 0., allow_degenerate=False)[:2]
        pos, tri = simplify(verts.astype('d'), tris, target_count=7100, agg=7)
        # Resample the smooth sculpt at the reduced vertices, independent
        # of the triangle size. Bake ambient occlusion in the spiral veins.
        def sample(grid, pts):
            return map_coordinates(grid, pts.T, order=1, mode="nearest")

        def normals(grid):
            return unit(np.column_stack([sample(np.gradient(grid, axis=i), pos) for i in range(3)]))

        normal = normals(gaussian_filter(sdf, .85))
        broad = normals(gaussian_filter(sdf, 3.6))
        normal = unit(normal*.84 + broad*.16)
        side = unit(np.cross(normal, np.where(np.abs(normal[:, 1:2]) < .9,
                                             [0.,1.,0.], [1.,0.,0.])))
        up = np.cross(side, normal)
        occlusion = np.zeros(len(pos))
        for angle in np.arange(12) * (np.pi / 6):
            lateral = np.cos(angle)*side + np.sin(angle)*up
            for h, weight in ((.27,.59), (.85,.41)):
                ray = unit(lateral + h*normal) / STEP
                hit = np.zeros(len(pos))
                for d in (.049,.088,.151,.241,.36):
                    clearance = sample(sdf, pos + d*ray) / d
                    hit = np.maximum(hit, np.clip(.35 - 3.1*clearance, 0., 1.) * (1. - d))
                occlusion += weight * hit / 12.
        # Signed curvature separates rounded spines from concave turns.
        ridge = sample(gaussian_filter(sdf, 3.6), pos) - sample(sdf, pos)
        ridge = np.clip(.46 + ridge*21., 0., 1.)
        # Outward normals, clockwise winding for the Godot renderer.
        a, b, c = pos[tri.T]
        det = np.einsum("ij,ij->i", np.cross(b-a,c-a), normal[tri[:,0]])
        if np.median(det) > 0.:
            tri = tri[:, ::-1]
        point = ORIGIN + STEP*pos
        if kind == "seal":
            point *= [1.105,.87,.95]
            normal = unit(normal / [1.105,.87,.95])
        if kind == "qin":
            point *= [1.095,.85,1.08]
            normal = unit(normal / [1.095,.85,1.08])
        assert np.isfinite(point).all() and np.linalg.norm(normal,axis=1).min()>.999
        assert len(tri) < 7600
        with (WORK / (kind + '.bin')).open('wb') as f:
            np.array([len(point),len(tri)],'<u4').tofile(f)
            for values in (point, normal, 1. - occlusion, ridge):
                values.astype('<f4').tofile(f)
            tri.astype('<i4').tofile(f)
        print(kind, len(point), "vertices", len(tri), "triangles", flush=True)


if __name__ == "__main__":
    WORK.mkdir(parents=True,exist_ok=True)
    for name in ("bride", "seal", "qin"):
        Cloud().bake(name)
