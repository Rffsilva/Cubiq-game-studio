"""The voxel canvas: a big world painted with numpy, in metres.
x = east, y = up, z = south. One voxel is 1/16 m. Material 0 leaves the
place alone, AIR empties it (caves, rooms cut into the hill)."""
import numpy as np, json, os, pickle, zlib
V = 1/16
CX, CY, CZ = 256, 128, 256          # one chunk: 16 x 8 x 16 m
AIR = 255
MATS = {}                           # name -> dict(id, color, roughness, emission, variation, metal, liquid)

def mat(name, color, rough=.88, glow=0, var=.18, metal=False, liquid=False):
    """Make (or fetch) a material. Names are shared by the whole game: the same name must have the same colour."""
    if name not in MATS:
        assert len(MATS) < 250, 'too many materials in one module'
        MATS[name] = dict(id=len(MATS)+1, color=color, roughness=rough, emission=glow, variation=var, metal=metal, liquid=liquid)
    return MATS[name]['id']

class World:
    def __init__(s, only=None):
        """only = (x0, z0, x1, z1) in metres: throw away what falls outside (to build a part quickly)."""
        s.c = {}; s.only = only
    def chunk(s, k):
        if k not in s.c: s.c[k] = np.zeros((CX, CY, CZ), np.uint8)
        return s.c[k]
    def put(s, o, a, only_empty=False):
        """a: uint8 array with its low corner at voxel o."""
        o = np.array(o); e = o + a.shape
        for i in range(o[0]//CX, (e[0]-1)//CX+1):
            for j in range(o[1]//CY, (e[1]-1)//CY+1):
                for k in range(o[2]//CZ, (e[2]-1)//CZ+1):
                    b = np.array([i*CX, j*CY, k*CZ]); lo = np.maximum(o, b); hi = np.minimum(e, b+[CX, CY, CZ])
                    if s.only and (b[0]*V > s.only[2] or b[2]*V > s.only[3] or (b[0]+CX)*V < s.only[0] or (b[2]+CZ)*V < s.only[1]): continue
                    src = a[tuple(slice(l-q, h-q) for l, h, q in zip(lo, hi, o))]
                    if not src.any(): continue
                    dst = s.chunk((i, j, k))[tuple(slice(l-q, h-q) for l, h, q in zip(lo, hi, b))]
                    m = src > 0
                    if only_empty: m &= dst == 0
                    dst[m] = src[m]
    def save(s, path):
        out = {k: zlib.compress(v.tobytes(), 1) for k, v in s.c.items() if v.any()}
        pickle.dump(dict(mats=MATS, chunks=out), open(path, 'wb'), 4)
        print(f'{path}: {len(out)} chunks, {len(MATS)} materials, {os.path.getsize(path)>>20} MB')

class Brush:
    """A box of the world to paint in. X, Y, Z are voxel centres in metres (open grids, so formulas broadcast)."""
    def __init__(s, lo, hi):
        s.o = np.floor(np.array(lo)/V+1e-6).astype(int); e = np.ceil(np.array(hi)/V-1e-6).astype(int); s.n = np.maximum(e-s.o, 1)
        ax = [(np.arange(n)+q+.5)*V for n, q in zip(s.n, s.o)]
        s.X = ax[0][:, None, None].astype(np.float32); s.Y = ax[1][None, :, None].astype(np.float32); s.Z = ax[2][None, None, :].astype(np.float32)
        s.a = np.zeros(tuple(s.n), np.uint8)
    def paint(s, m, mt):
        """m: true where to paint (anything that broadcasts); mt: a material, or an array of materials."""
        m = np.broadcast_to(m, s.a.shape)
        if np.ndim(mt) == 0: s.a[m] = mt
        else: mt = np.broadcast_to(mt, s.a.shape); s.a[m] = mt[m]
    def solid(s): return (s.a > 0) & (s.a != AIR)
    def box(s, lo, hi, mt): s.paint((s.X > lo[0]) & (s.X < hi[0]) & (s.Y > lo[1]) & (s.Y < hi[1]) & (s.Z > lo[2]) & (s.Z < hi[2]), mt)
    def cyl(s, x, z, y0, y1, r, mt, r1=None):
        """Upright cylinder; r1 = radius at the top (a cone)."""
        rr = r if r1 is None else r+(r1-r)*np.clip((s.Y-y0)/max(y1-y0, 1e-6), 0, 1)
        s.paint(((s.X-x)**2+(s.Z-z)**2 < rr*rr) & (s.Y > y0) & (s.Y < y1), mt)
    def ball(s, c, r, mt, q=(1, 1, 1)): s.paint(((s.X-c[0])/q[0])**2+((s.Y-c[1])/q[1])**2+((s.Z-c[2])/q[2])**2 < r*r, mt)
    def to(s, w, **k): w.put(s.o, s.a, **k)

def capsule(w, a, b, ra, rb, mt):
    """A round bar from a to b, radius ra to rb: branches, ropes, beams, pipes."""
    a = np.array(a, float); b = np.array(b, float); r = max(ra, rb)+.1
    B = Brush(np.minimum(a, b)-r, np.maximum(a, b)+r); d = b-a; L = d@d+1e-9
    t = np.clip(((B.X-a[0])*d[0]+(B.Y-a[1])*d[1]+(B.Z-a[2])*d[2])/L, 0, 1)
    q = (B.X-a[0]-d[0]*t)**2+(B.Y-a[1]-d[1]*t)**2+(B.Z-a[2]-d[2]*t)**2
    B.paint(q < np.maximum(ra+(rb-ra)*t, .045)**2, mt); w.put(B.o, B.a)

def hash2(i, j, s=0):
    """A fixed random number 0..1 for whole numbers i, j."""
    h = (np.asarray(i).astype(np.int64)*374761393+np.asarray(j).astype(np.int64)*668265263+s*982451653) & 0xffffffff
    h = ((h ^ (h >> 13))*1274126177) & 0xffffffff; return ((h ^ (h >> 16)) & 0xffff)/65535.0
def noise2(x, z, scale, seed=0):
    """Smooth noise 0..1, bumps about `scale` metres wide."""
    x = np.asarray(x)/scale; z = np.asarray(z)/scale; i = np.floor(x); j = np.floor(z); f = x-i; g = z-j; f = f*f*(3-2*f); g = g*g*(3-2*g)
    n = lambda a, b: hash2(i+a, j+b, seed)
    return (n(0, 0)*(1-f)+n(1, 0)*f)*(1-g)+(n(0, 1)*(1-f)+n(1, 1)*f)*g
def fbm(x, z, scale, seed=0, oct=4):
    s = 0; a = .5; t = 0
    for k in range(oct): s = s+a*noise2(x, z, scale/2**k, seed+k*17); t += a; a *= .5
    return s/t
def noise3(x, y, z, scale, seed=0):
    x, y, z = (np.asarray(q)/scale for q in (x, y, z)); j = np.floor(y); g = y-j; g = g*g*(3-2*g)
    def layer(q):   # a shifted 2D slice per whole y
        return noise2((x+hash2(q, q*0+3, seed)*97)*1.0, (z+hash2(q, q*0+5, seed)*89)*1.0, 1, seed)
    return layer(j)*(1-g)+layer(j+1)*g
def pal(noise, ids):
    """Pick a material from the list by a number 0..1: mixed, natural surfaces."""
    return np.array(ids, np.uint8)[np.clip((np.asarray(noise)*len(ids)).astype(int), 0, len(ids)-1)]
def smooth(a, b, x): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def seg_dist(x, z, pts):
    """Distance to a line through points, and how far along it (0..1)."""
    best = None; al = None; n = len(pts)-1
    for k in range(n):
        (ax, az), (bx, bz) = pts[k], pts[k+1]; dx, dz = bx-ax, bz-az
        t = np.clip(((x-ax)*dx+(z-az)*dz)/(dx*dx+dz*dz), 0, 1); d = np.hypot(x-ax-dx*t, z-az-dz*t)
        if best is None: best, al = d, (k+t)/n
        else: m = d < best; al = np.where(m, (k+t)/n, al); best = np.minimum(best, d)
    return best, al
