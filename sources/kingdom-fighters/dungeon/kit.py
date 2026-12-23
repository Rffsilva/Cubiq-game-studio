"""The stones and props of the six dungeons, as voxel arrays [x, y, z] (y up, 1/16 m a voxel).
A tile is 1.6 m = 25.6 voxels, so a piece of n tiles is ceil(25.6 n) wide and neighbours overlap by less than a voxel."""
import math, numpy as np
from canvas import hash2, noise2, fbm
MATS, KIT = {}, {}                   # name -> material fields; prefab name -> (array, detail)
NAMES = ['keep', 'air']
KEEP, AIR = 0, 1
T, WALL, LOW, FL = 26, 42, 17, 4       # a tile, a wall, a south wall, the thickness of a floor (its top is the ground)
def mat(name, color, rough=.9, glow=0, var=.16, metal=False, tex=None, size=None, relief=1, round_=0, strands=None):
    n = 'dg_'+name
    if n not in MATS:
        d = dict(name=n, color=color, roughness=rough, emission=glow, variation=var, metal=metal); s = dict(relief=relief, round=round_)
        if tex: s['texture'] = tex
        if size: s['size'] = size
        if tex or round_: d['surface'] = s
        if strands: d['strands'] = strands
        MATS[n] = d; NAMES.append(n)
    return NAMES.index(n)
def tiles(n): return math.ceil(25.6*n)
class Box:
    def __init__(s, w, h, d):
        s.a = np.zeros((w, h, d), np.uint8); s.w, s.h, s.d = w, h, d
        s.X = (np.arange(w)+.5)[:, None, None]; s.Y = (np.arange(h)+.5)[None, :, None]; s.Z = (np.arange(d)+.5)[None, None, :]
    def paint(s, m, mt):
        m = np.broadcast_to(m, s.a.shape); s.a[m] = mt if np.ndim(mt) == 0 else np.broadcast_to(mt, s.a.shape)[m]; return s
    def box(s, x0, y0, z0, x1, y1, z1, mt): return s.paint((s.X > x0) & (s.X < x1) & (s.Y > y0) & (s.Y < y1) & (s.Z > z0) & (s.Z < z1), mt)
    def cyl(s, x, z, y0, y1, r, mt, r1=None):
        rr = r if r1 is None else r+(r1-r)*np.clip((s.Y-y0)/max(y1-y0, 1e-6), 0, 1); return s.paint(((s.X-x)**2+(s.Z-z)**2 < rr*rr) & (s.Y > y0) & (s.Y < y1), mt)
    def ball(s, x, y, z, r, mt, q=(1, 1, 1)): return s.paint(((s.X-x)/q[0])**2+((s.Y-y)/q[1])**2+((s.Z-z)/q[2])**2 < r*r, mt)
    def bar(s, a, b, ra, mt, rb=None):
        a, b = np.array(a, float), np.array(b, float); d = b-a; rb = ra if rb is None else rb
        t = np.clip(((s.X-a[0])*d[0]+(s.Y-a[1])*d[1]+(s.Z-a[2])*d[2])/(d@d+1e-9), 0, 1)
        return s.paint((s.X-a[0]-d[0]*t)**2+(s.Y-a[1]-d[1]*t)**2+(s.Z-a[2]-d[2]*t)**2 < (ra+(rb-ra)*t)**2, mt)
    def ring(s, x, y, z, r, t, mt, axis='y'):
        u, v, w = dict(y=(s.X-x, s.Z-z, s.Y-y), z=(s.X-x, s.Y-y, s.Z-z), x=(s.Z-z, s.Y-y, s.X-x))[axis]
        return s.paint((np.sqrt(u*u+v*v)-r)**2+w*w < t*t, mt)
    def on(s, m, mt): return s.paint(np.broadcast_to(m, s.a.shape) & (s.a > 1), mt)   # recolour what is there
def put(name, b, detail=1):
    a = b.a if isinstance(b, Box) else b
    xs = [np.flatnonzero((a > 1).any(axis=tuple(j for j in range(3) if j != i))) for i in range(3)]; assert len(xs[0]), name
    KIT['dg_'+name] = (a, detail)
def pick(n, ids): return np.array(ids, np.uint8)[np.clip((np.asarray(n)*len(ids)).astype(int), 0, len(ids)-1)]
def rnd(*k):
    h = 17
    for q in k: h = (h*31+(sum(map(ord, q))*7 if isinstance(q, str) else int(q))) & 0xffffff
    return np.random.default_rng(h)

# floors: top layer(s) of FL voxels; gaps are carved with air -----------------------------------------------------------------------
def slabs(n, seed, tints, joint, lo=10, hi=20, row=(10, 14), worn=.08, edge=None):
    """Flagstones in rows; every stone has its own tint, a few sit lower or are cracked."""
    w = tiles(n); r = rnd('slab', n, seed); a = np.full((w, FL, w), joint, np.uint8); a[:, FL-1, :] = AIR; z = 0
    while z < w:
        q = min(int(r.integers(*row)), w-z); q = w-z if w-z-q < 6 else q; x = 0
        while x < w:
            p = int(r.integers(lo, hi)); p = w-x if w-x-p < 7 else p; low = r.random() < worn; t = r.random()
            xs, zs = np.mgrid[x+1:x+p, z+1:z+q]; k = np.clip(t*.75+noise2(xs, zs, 9, seed+x)*.35, 0, .999); m = pick(k, tints)
            a[x+1:x+p, FL-2, z+1:z+q] = m; a[x+1:x+p, FL-1, z+1:z+q] = AIR if low else m
            if edge is not None and r.random() < .25: a[x+1:x+p, FL-1, z+1] = edge
            for cx, cz in ((x+1, z+1), (x+p-1, z+1), (x+1, z+q-1), (x+p-1, z+q-1)): a[cx, FL-1, cz] = AIR   # worn corners
            x += p
        z += q
    return a
def crack(a, seed, mt, count=1, depth=1):
    r = rnd('crack', seed); w = a.shape[0]
    for _ in range(count):
        x, z = r.random(2)*w; g = r.random()*6.28
        for _ in range(int(w*.55)):
            g += r.normal()*.35; x += math.cos(g); z += math.sin(g)
            if 0 <= x < w and 0 <= z < w: a[int(x), FL-depth:, int(z)] = AIR; a[int(x), FL-1-depth, int(z)] = mt
    return a
def cells(w, seed, step):
    """Voronoi cells: (id, distance to the border) per column."""
    g = w//step+3; x, z = np.mgrid[0:w, 0:w]+.5; best = np.full((w, w), 1e9); sec = best.copy(); who = np.zeros((w, w), int)
    for i in range(-1, g):
        for j in range(-1, g):
            px, pz = (i+.15+.7*hash2(i, j, seed))*step, (j+.15+.7*hash2(i, j, seed+9))*step; d = np.hypot(x-px, z-pz); m = d < best
            sec = np.where(m, best, np.minimum(sec, d)); who = np.where(m, i*97+j+500, who); best = np.minimum(best, d)
    return who, sec-best
def cobble(n, seed, stones, soil, cover, share=.55):
    w = tiles(n); x, z = np.mgrid[0:w, 0:w]; who, edge = cells(w, seed, 8); g = fbm(x, z, 22, seed)
    a = np.zeros((w, FL, w), np.uint8); a[:, :FL-1] = soil; ground = pick(fbm(x, z, 10, seed+3)*1.1-.05, cover); a[:, FL-2] = ground
    stone = (edge > 1.6) & (hash2(who, 3, seed) < np.clip(share+(g-.5)*1.6, 0, 1)); tint = pick(hash2(who, 1, seed)*.8+noise2(x, z, 6, seed)*.2, stones)
    a[:, FL-1] = np.where(stone, tint, AIR); a[:, FL-2] = np.where(stone, tint, a[:, FL-2]); up = ~stone & (g < .47); a[:, FL-1] = np.where(up, ground, a[:, FL-1]); return a
def earth(n, seed, soils, pebble, straw):
    w = tiles(n); x, z = np.mgrid[0:w, 0:w]; r = rnd('earth', n, seed); a = np.zeros((w, FL, w), np.uint8); s = pick(fbm(x, z, 26, seed)*1.5-.25+hash2(x, z, seed)*.12-.06, soils)
    a[:] = s[:, None, :]; a[:, FL-1] = np.where(fbm(x, z, 12, seed+5) < .4, AIR, s)
    for _ in range(int(w*w/330)):
        px, pz = r.integers(1, w-2, 2); a[px:px+int(r.integers(1, 3)), FL-1, pz:pz+int(r.integers(1, 3))] = pebble
    for _ in range(int(w*w/500)):
        px, pz = r.integers(3, w-4, 2); g = r.random()*6.28
        for k in range(int(r.integers(3, 6))): a[np.clip(int(px+math.cos(g)*k), 0, w-1), FL-1, np.clip(int(pz+math.sin(g)*k), 0, w-1)] = straw
    return a
def planks(n, seed, woods, gap):
    w = tiles(n); r = rnd('plank', n, seed); a = np.full((w, FL, w), gap, np.uint8); a[:, FL-1] = AIR; z = 0
    while z < w:
        q = min(int(r.integers(5, 8)), w-z); x = -int(r.integers(0, 30))
        while x < w:
            p = int(r.integers(26, 48)); xs, zs = np.mgrid[max(x+1, 0):min(x+p, w), z+1:min(z+q, w)]
            if xs.size: a[xs, FL-1, zs] = a[xs, FL-2, zs] = pick(np.clip(r.random()*.7+noise2(xs, zs*6, 14, seed)*.35, 0, .999), woods)
            x += p
        z += q
    return a
def cave(n, seed, rocks, moss, pool):
    w = tiles(n); x, z = np.mgrid[0:w, 0:w]; rim = np.clip(1-np.minimum(np.minimum(x, w-1-x), np.minimum(z, w-1-z))/9, 0, 1); f = fbm(x, z, 30, seed); f = f+rim*(np.maximum(f, .5)-f); who, edge = cells(w, seed+4, 15); k = f*1.3-.15+(hash2(who, 0, seed)-.5)*.35; a = np.zeros((w, FL, w), np.uint8)
    top = pick(np.clip(k, 0, .999), rocks); a[:] = top[:, None, :]; a[:, FL-1] = np.where((edge < 1.1) | (f < .36), AIR, top)
    g = fbm(x, z, 14, seed+8)-rim*.25; m = g > .6; a[:, FL-1] = np.where(m & (a[:, FL-1] > 1), pick(hash2(x, z, seed), moss), a[:, FL-1]); wet = f < .33
    a[:, FL-2] = np.where(wet, pool, a[:, FL-2]); a[:, FL-1] = np.where(wet, AIR, a[:, FL-1]); return a
def plates(n, seed, irons, rivet, seam, hot, share=.3):
    w = tiles(n); r = rnd('plate', n, seed); a = np.full((w, FL, w), seam, np.uint8); a[:, FL-1] = AIR; q = 13
    used = np.zeros((w//q+2, w//q+2), bool); g = w//q+(1 if w % q > 4 else 0)
    for i in range(g):
        for j in range(g):
            if used[i, j]: continue
            u = 2 if r.random() < .45 and i+1 < g and not used[i+1, j] else 1; v = 2 if r.random() < .45 and j+1 < g and not used[i:i+u, j+1].any() else 1; used[i:i+u, j:j+v] = True
            x0, z0 = i*q, j*q; x1, z1 = (w if i+u >= g else (i+u)*q), (w if j+v >= g else (j+v)*q); xs, zs = np.mgrid[x0+1:x1, z0+1:z1]
            m = pick(np.clip(r.random()*.8+noise2(xs, zs, 7, seed+i)*.3, 0, .999), irons); a[xs, FL-1, zs] = a[xs, FL-2, zs] = m
            if r.random() < share: a[x0:x1+1, FL-2, z0] = hot; a[x0, FL-2, z0:z1+1] = hot   # embers under the seam
            for cx, cz in ((x0+2, z0+2), (x1-2, z0+2), (x0+2, z1-2), (x1-2, z1-2)): a[min(cx, w-1), FL-1, min(cz, w-1)] = rivet
            if r.random() < .12: a[x0+3:x1-2:2, FL-1, z0+3:z1-2] = AIR; a[x0+3:x1-2:2, FL-2, z0+3:z1-2] = hot   # a grate
    return a
def scales(n, seed, tints, line, gold):
    """Overlapping round tiles, a gold rim on some."""
    w = tiles(n); a = np.zeros((w, FL, w), np.uint8); x, z = np.mgrid[0:w, 0:w]+.5; q = w/round(w/13); a[:] = line; done = np.zeros((w, w), bool); k = int(w/q)+2
    for j in range(2*k, -2, -1):
        for i in range(-1, k+1):
            cx, cz = (i+(.5 if j % 2 else 0)+.0)*q, j*q/2; d = np.hypot(x-cx, z-cz); m = (d < q*.56) & (z > cz-q*.1) & ~done; rim = m & (d > q*.56-1.5); done |= m; h = hash2((i % (k-2)) if 0 else i, j, seed)
            t = pick(np.clip(h*.8+noise2(x, z, 8, seed)*.25, 0, .999), tints); a[:, FL-2] = np.where(m, t, a[:, FL-2]); a[:, FL-1] = np.where(m & ~rim, t, a[:, FL-1]); a[:, FL-1] = np.where(rim, gold if h > .86 else line, a[:, FL-1])
    return a

# walls ---------------------------------------------------------------------------------------------------------------------------
def bricks(h, seed, tints, mortar, tops, course=6, length=13, inner=None):
    b = Box(T, h, T); b.a[:] = inner or mortar; r = rnd('brick', seed, h); y = 0; k = 0
    while y < h-3:
        q = min(course, h-3-y); q = h-3-y if h-3-y-q < 3 else q
        for side in range(4):
            off = (k % 2)*length//2+side*3; x = -off
            while x < T:
                p = length+int(r.integers(-2, 3)); u0, u1 = max(x, 0), min(x+p-1, T); m = tints[min(int(r.random()*len(tints)), len(tints)-1)]; dent = r.random() < .1
                if u1 > u0:
                    s = [(slice(u0, u1), slice(y, y+q-1), slice(T-2, T)), (slice(u0, u1), slice(y, y+q-1), slice(0, 2)), (slice(0, 2), slice(y, y+q-1), slice(u0, u1)), (slice(T-2, T), slice(y, y+q-1), slice(u0, u1))][side]
                    if not dent: b.a[s] = m
                x += p
        # the mortar lies a voxel back
        f = b.a[:, y:y+q, :]
        for g in (f[0], f[-1], f[:, :, 0], f[:, :, -1]): g[g == (inner or mortar)] = AIR
        y += q; k += 1
    xs, zs = np.mgrid[0:T, 0:T]; who, edge = cells(T, seed, 11); top = pick(np.clip(hash2(who, 2, seed)*.8+noise2(xs, zs, 6, seed)*.25, 0, .999), tops)
    b.a[:, h-3] = top; b.a[:, h-2] = top; b.a[:, h-1] = np.where((edge > 1.2) & (hash2(who, 7, seed) > .12), top, AIR); return b
def fence(h, seed, way, stones, moss, iron, tip):
    """Iron pickets on a mossy plinth, along x ('x'), along z ('z') or a stone post ('o')."""
    b = Box(T, h+4, T); q = 7 if h > 30 else 5; x, z = np.mgrid[0:T, 0:T]; who, edge = cells(T, seed, 9); n = fbm(x, z, 10, seed)
    if way == 'o':
        b.box(4, 0, 4, 22, h-6, 22, stones[1]); b.box(2, 0, 2, 24, 6, 24, stones[0]); b.box(2, h-6, 2, 24, h-2, 24, stones[2]); b.cyl(13, 13, h-2, h+4, 9, stones[1], 2); m = np.broadcast_to(fbm(b.X+b.Z, b.Y, 9, seed) > .58, b.a.shape); b.on(m, moss); return b
    top = pick(hash2(who, 1, seed), stones); hgt = q+(n*4).astype(int)-2; m = b.Y < hgt[:, None, :]; b.paint(m, np.broadcast_to(top[:, None, :], b.a.shape)); b.on((b.Y > hgt[:, None, :]-1.2) & (n[:, None, :] > .5), moss)
    u, v = (b.X, b.Z) if way == 'x' else (b.Z, b.X)
    b.paint((np.abs(v-13) < 1.1) & ((u % 5.2) < 1.9) & (b.Y < h-2+1.5*np.sin(u)) & (b.Y > q-3), iron); b.paint((np.abs(v-13) < 1.9) & ((np.abs(b.Y-(h-9)) < 1) | (np.abs(b.Y-q-4) < 1)) & (b.a < 2), iron)
    b.paint((np.abs(v-13) < 1.8) & ((u % 5.2) < 2.6) & (np.abs(b.Y-(h-4)) < 1), tip); return b
def stakes(h, seed, woods, tip, rope, bone=None):
    r = rnd('stake', seed, h); b = Box(T, h+4, T); q = T/4
    for i in range(4):
        for j in range(4):
            x, z = (i+.5)*q, (j+.5)*q; t = h-6+r.random()*8; m = woods[int(r.integers(len(woods)))]; b.cyl(x, z, 0, t-5, 3.7, m); b.cyl(x, z, t-5, t, 3.7, tip, .6)
    b.on((np.abs(b.Y-h*.62) < 1.4) & ((b.X < 2) | (b.X > T-2) | (b.Z < 2) | (b.Z > T-2)), rope); return b
def crag(h, seed, rocks, moss, gem=None):
    x, z = np.mgrid[0:T, 0:T]; b = Box(T, h+3, T); f = fbm(x, z, 11, seed); hgt = h-7+f*13
    n = fbm(b.X*1.0+b.Z*1.0, b.Y, 9, seed+2); cut = np.minimum(np.minimum(b.X, T-b.X), np.minimum(b.Z, T-b.Z)); m = (b.Y < hgt[:, None, :]) & (cut > (n-.35)*4*(b.Y/h))
    k = np.clip(fbm(b.X+b.Z*.7, b.Y*1.6, 12, seed+5)*1.4-.2, 0, .999); b.paint(m, pick(np.broadcast_to(k, b.a.shape), rocks)); b.on((b.Y > hgt[:, None, :]-1.5) & (fbm(x, z, 9, seed+7)[:, None, :] > .47), moss)
    if gem:
        r = rnd('gem', seed)
        for _ in range(5): c = r.random(3)*[16, h*.5, 0]+[5, h*.3, T-3]; d = np.array([r.normal()*3, 5+r.random()*4, 2]); b.bar(c, np.minimum(c+d, [T-1, h, T-.5]), 1.9, gem, .6)
    return b
def ironwall(h, seed, irons, band, hot, tops, vent=False):
    b = Box(T, h, T); b.a[:] = irons[0]; r = rnd('iron', seed, h); y = 0
    while y < h-4:
        q = 11 if h-4-y >= 17 else h-4-y
        for i in range(2):
            m = irons[int(r.integers(len(irons)))]; b.box(i*13, y, 0, i*13+13, y+q, T, m); b.box(0, y, i*13, T, y+q, i*13+13, irons[int(r.integers(len(irons)))]) if i else None
        edge = (b.X < 1) | (b.X > T-1) | (b.Z < 1) | (b.Z > T-1); b.paint(edge & ((np.abs(b.Y-y) < .6) | (((b.X % 13) < 1) & ((b.Z < 1) | (b.Z > T-1))) | (((b.Z % 13) < 1) & ((b.X < 1) | (b.X > T-1)))) & (b.Y > y-1) & (b.Y < y+q), AIR)
        b.paint(edge & (np.abs(b.Y-y-2.5) < .6) & ((((b.X-2.5) % 8) < 1) | (((b.Z-2.5) % 8) < 1)), band); y += q
    b.box(0, h-5, 0, T, h-1, T, band); x, z = np.mgrid[0:T, 0:T]; b.a[:, h-1] = pick(noise2(x, z, 5, seed), tops); b.a[3:-3, h-1, 3:-3] = AIR; b.a[3:-3, h-2, 3:-3] = pick(noise2(x, z, 5, seed+1), tops)[3:-3, 3:-3]
    if vent:
        c = h*.42; b.paint((b.Z > T-4) & (np.abs(b.X-13) < 8) & (np.abs(b.Y-c) < h*.2), hot); b.paint((b.Z > T-2) & (np.abs(b.X-13) < 8) & (np.abs(b.Y-c) < h*.2) & ((b.X % 4) < 1.6), band)
        b.paint((b.Z > T-2) & (np.abs(b.X-13) < 8) & (np.abs(b.Y-c) < h*.2) & ((b.X % 4) >= 1.6), AIR)
    return b
def ashlar(h, seed, tints, line, gold, teal, tops):
    b = bricks(h, seed, tints, line, tops, course=10, length=19)
    e = (b.X < 1) | (b.X > T-1) | (b.Z < 1) | (b.Z > T-1); b.paint(e & (b.Y > h-8) & (b.Y < h-3), teal); b.paint(e & ((np.abs(b.Y-h+8) < 1) | (np.abs(b.Y-h+3) < 1)), gold)
    b.paint((b.Y > h-1) & e, gold); return b
