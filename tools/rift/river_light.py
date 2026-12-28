"""Light probes for canal and uplands after river_architecture.gd / ridges.gd.

python -B tools/rift/river_light.py --godot <Godot 4.5 executable> [--ridges]
Requires numpy, scipy and numba for the bake only. No GPU needed. Rays
intersect the actual triangle soup, including all bridge lamp fixtures.
"""

import argparse
import math
import struct
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from numba import njit, prange
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[2]
# Keep in sync with canal.gdshaderinc. One cell is about five centimetres.
CANAL = ((88,72,88), np.array([-2.0,-.36,-2.2]), .05)
HILLS = ((80,104,80), np.array([-2.5,-2.8125,-2.5]), .0625)


@njit
def raster(triangles, opacity, windows, lanterns):
    """Half-cell barycentric sampling. Leaves transmit some sky light."""
    for tri in triangles:
        kind = round(tri[9])
        if kind == 32:  # waterfall mist
            continue
        alpha = .17 if kind in (8,34,35,36,37) else .41 if kind == 15 else .65 if kind in (3, 9, 20) else .97
        a = tri[:3]
        b = tri[3:6] - a
        c = tri[6:9] - a
        n = max(1, math.ceil(max(np.linalg.norm(b), np.linalg.norm(c), np.linalg.norm(b-c))*2))
        for i in range(n+1):
            for j in range(n+1-i):
                x = int(a[0] + (b[0]*i + c[0]*j)/n)
                y = int(a[1] + (b[1]*i + c[1]*j)/n)
                z = int(a[2] + (b[2]*i + c[2]*j)/n)
                opacity[x,y,z] = max(opacity[x,y,z],alpha)
                if kind == 2:
                    windows[x,y,z] = max(windows[x,y,z], tri[10])
                if kind in (3,20):
                    lanterns[x,y,z] = 1.


def beams(hills):
    # Hollow hemispherical quadrature for skylight. The six lower rays
    # give the ground and the undersides of roof edges some local bounce.
    rays = []
    for i in range(30):
        y = (i+.5)/24-.25
        a = i*2.3999632297
        r = math.sqrt(1-y*y)
        rays.append((r*math.sin(a), y, r*math.cos(a)))
    # At night the banks are softly lit from the open river. In daylight
    # solve for both faces so a reflected mesh still has the same sun.
    for sign in (-1.,1.) if hills else (-1.,):
        for i in range(7):
            dx = sign*(.46 if hills else .36)+.095*math.cos(i*2.39996)
            dz = (.48 if hills else .27)+.095*math.sin(i*2.39996)
            rays.append((dx, math.sqrt(1.-dx*dx-dz*dz), dz))
    return np.asarray(rays)


@njit(parallel=True)
def trace(out, solid, rays, sources):
    nx, ny, nz = solid.shape
    for x in prange(nx):
        for y in range(ny):
            for z in range(nz):
                ambient, sun, reverse, local = 0., 0., 0., 0.
                for j in range(len(rays)):
                    a, b, c = rays[j]
                    carry = 1.
                    occlusion = 0.
                    sky = j < 30
                    # Ambient is short range and includes a distance falloff.
                    for k in range(1, 16 if sky else 78):
                        i0 = int(x+.5+k*a)
                        i1 = int(y+.5+k*b)
                        i2 = int(z+.5+k*c)
                        if not (0 <= i0 < nx and 0 <= i1 < ny and 0 <= i2 < nz):
                            break
                        blocked = carry*solid[i0,i1,i2]
                        occlusion += blocked*(7./(k+6.) if sky else 1.)
                        carry -= blocked
                        if carry < .045:
                            break
                    if sky:
                        ambient += occlusion
                    elif j < 37:
                        sun += occlusion
                    else:
                        reverse += occlusion
                for source in sources:
                    a, b, c, power, radius = source
                    dx, dy, dz = a-x, b-y, c-z
                    d2 = dx*dx+dy*dy+dz*dz
                    if d2 > 30**2:
                        continue
                    d = math.sqrt(d2)
                    strength = power*max(0., 1.-d2/900.)**2/(1.+d2/15.)
                    trans = 1.
                    for k in range(1, int(d-radius)):
                        u = k/d
                        trans *= 1.-solid[int(x+.5+dx*u),int(y+.5+dy*u),int(z+.5+dz*u)]
                        if trans < .04:
                            break
                    # A small indirect term is allowed around an occluder.
                    local += strength*(.073+.927*trans)
                out[x,y,z,0] = max(0., 1.-ambient/30.)
                out[x,y,z,1] = max(0., 1.-sun/7.)
                out[x,y,z,2] = local
                out[x,y,z,3] = max(0., 1.-reverse/7.)


def solve(file, grid, hills):
    shape, origin, step = grid
    tris = np.fromfile(file, '<f4').reshape(-1, 11).astype('f8')
    points = tris[:, :9].reshape(-1,3)
    points = (points-origin)/step
    if hills:
        # The last metres of the cliffs are submerged in cloud.
        points[:,1] = np.maximum(points[:,1],.01)
    if (points < 0).any() or (points >= shape).any():
        raise ValueError((file, points.min(0), points.max(0)))
    tris[:, :9] = points.reshape(-1,9)
    density, paper, lanterns = np.zeros((3,)+shape, dtype='f4')
    raster(tris, density, paper, lanterns)
    labels, count = nd.label(lanterns, structure=np.ones((3,3,3)))
    lights = []
    for j in range(1, count+1):
        cells = np.argwhere(labels == j)
        radius = np.linalg.norm(np.ptp(cells, axis=0))*.41
        power = np.clip(.84*radius,.71,2.46)
        lights.append([*cells.mean(0),power,radius+.8])
    out = np.zeros(shape+(4,), dtype='f4')
    trace(out, density, beams(hills), np.array(lights).reshape(-1,5))
    out[...,0] = nd.gaussian_filter(out[...,0],.71)
    out[...,1] = nd.gaussian_filter(out[...,1],.93)
    softbox = 3.6*nd.gaussian_filter(paper,2.7)+4.6*nd.gaussian_filter(paper,6.3)
    out[...,2] = 1.-np.exp(-nd.gaussian_filter(out[...,2],.77)-softbox)
    if hills:
        out[...,3] = nd.gaussian_filter(out[...,3],.93)
    else:
        # Reflected sources are a little larger than the actual flames, so
        # glints don't blink in and out between neighbouring surface normals.
        out[...,3] = 3.93*nd.gaussian_filter(lanterns,1.44)+1.3*nd.gaussian_filter(paper,1.27)
        # Reserve the first y slice for a plan of the waterline. It records
        # the physical footprint as well as the long and short penumbras.
        footprint = density[:,5:10,:].max(axis=1)
        near = nd.maximum_filter(footprint,size=3)
        out[:,0,:,0] = nd.gaussian_filter(near,1.14)
        out[:,0,:,1] = nd.gaussian_filter(near,4.39)
        out[:,0,:,2] = nd.gaussian_filter(density[:,7:,:].max(1),3.1)
        out[:,0,:,3] = nd.gaussian_filter(footprint, .49)
    print(f'{file.stem}: {len(tris)} faces, {count} lanterns',flush=True)
    # Retain the solved positions for reflected light on a passing robe.
    emitters = [[*((np.asarray(light[:3])+.5)*step+origin),light[3]] for light in lights]
    return np.rint(np.clip(out,0.,1.)*255).astype('u1'), np.array(emitters,dtype='<f4')


def bake(folder,hills):
    files = sorted(folder.glob('*.tri'),key=lambda f:int(f.stem))
    assert len(files)==(8 if hills else 12)
    grid = HILLS if hills else CANAL
    x,y,z = grid[0]
    field = np.zeros((len(files)//4*z, y*2, x*2,4), dtype='u1')
    for i, file in enumerate(files):
        assert int(file.stem) == i
        a,b,c = x*(i%2), y*((i//2)%2), z*(i//4)
        planes, lights = solve(file,grid,hills)
        field[c:c+z,b:b+y,a:a+x] = planes.transpose(2,1,0,3)
        lights.tofile(file.with_suffix('.lights'))
    with (folder/'river.bin').open('wb') as stream:
        stream.write(struct.pack('<III',*field.shape[2::-1]))
        field.tofile(stream)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default='godot')
    parser.add_argument('--ridges', action='store_true')
    args = parser.parse_args()
    command = [args.godot,'--headless','--path',str(ROOT),'--script',
               'res://tools/rift/river_light.gd']
    with tempfile.TemporaryDirectory(prefix='.river-light-',dir=ROOT) as temp:
        command.extend(['--log-file',str(Path(temp)/'bake.log'),'--'])
        if args.ridges:
            command.append('--ridges')
        subprocess.run([*command,'--gather',temp],check=True)
        bake(Path(temp), args.ridges)
        subprocess.run([*command,'--pack',temp],check=True)


if __name__=='__main__':
    main()
