"""Rootdeep, the old mine in the eastern hill, and the broken bridge before it.
All caves are one formula: `field(x, y, z)` is about the distance in metres to the nearest rock face (below 0 = open air).
Halls and tunnels are listed in CAVES, rock put back into them in ROCKS; `carve` turns that into voxels, chunk by chunk.
Levels: yard 15, first hall 10, flooded gallery 5, high cavern 4, husk halls -4 / -5, low cavern and furnace -6, lake -11."""
from terrain import *
from mats import *
from pieces import *
import math, random

# ---------------------------------------------------------------- colours of the mine
deep_a = mat('deep_a', '#79828e', .92); deep_b = mat('deep_b', '#656e7b', .92); deep_c = mat('deep_c', '#8b949f', .92); deep_d = mat('deep_d', '#515a66', .92)
ochre_a = mat('ochre_a', '#957a5f', .92); ochre_b = mat('ochre_b', '#816a53', .92)
coal_a = mat('coal_a', '#25272d', .55); coal_b = mat('coal_b', '#33353c', .6); coal_c = mat('coal_c', '#191b20', .45)
burnt_a = mat('burnt_a', '#6f625e', .9); burnt_b = mat('burnt_b', '#574d4c', .9); burnt_c = mat('burnt_c', '#857064', .9)
floor_a = mat('minefloor_a', '#8f806b', .95); floor_b = mat('minefloor_b', '#7d6f5e', .95); floor_c = mat('minefloor_c', '#a3937c', .95)
ember = mat('ember_glow', '#ff7a30', .8, glow=.8, var=.1); ember_low = mat('ember_low', '#c23d18', .8, glow=.45, var=.15)
crystal_deep = mat('crystal_deep', '#2c78b4', .3, glow=.22, var=.1); root_a = mat('root_bark', '#6d5a45', .9); root_glow = mat('root_glow', '#c4e27e', .7, glow=.5, var=.08)
foam = mat('foam', '#cfe6ee', .5, glow=.06); fall_a = mat('fall_a', '#8fc0d4', .25, glow=.05); fall_b = mat('fall_b', '#6aa3bd', .25, glow=.04)
brick_a = mat('brick_a', '#7a4a3a', .9); brick_b = mat('brick_b', '#693f33', .9); brick_c = mat('brick_c', '#8a5846', .9)
DEEP = [deep_d, deep_b, deep_a, deep_c]; FLOOR = [floor_b, floor_a, floor_c]; COAL = [coal_c, coal_a, coal_b]; BURNT = [burnt_b, burnt_a, burnt_c]; BRICK = [brick_a, brick_b, brick_c]
OLDWOOD = [wood_b, wood_a, wood_dark, wood_c]

# ---------------------------------------------------------------- the caves as formulas
def spline(pts, step=.8):
    P = [np.array(p, float) for p in pts]; P = [2*P[0]-P[1]]+P+[2*P[-1]-P[-2]]; o = []
    for k in range(1, len(P)-2):
        a, b, c, d = P[k-1:k+3]; n = max(2, int(np.linalg.norm(c-b)/step))
        for i in range(n):
            t = i/n; q = .5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3); q[1] = b[1]+(c[1]-b[1])*t; o.append(q)
    o.append(P[-2]); o = np.array(o); y = o[:, 1]; k = np.ones(5)/5; o[:, 1] = np.convolve(np.pad(y, 2, 'edge'), k, 'valid'); return o
def near(X, Z, P):
    """Distance on the map to a path P (n x 3) and the path's height there."""
    best = np.full(np.broadcast(X, Z).shape, 1e9, np.float32); y = np.zeros_like(best)
    for a, b in zip(P, P[1:]):
        dx, dz = b[0]-a[0], b[2]-a[2]; t = np.clip(((X-a[0])*dx+(Z-a[2])*dz)/(dx*dx+dz*dz+1e-9), 0, 1); d = (X-a[0]-dx*t)**2+(Z-a[2]-dz*t)**2
        m = d < best; best = np.where(m, d, best); y = np.where(m, a[1]+(b[1]-a[1])*t, y)
    return np.sqrt(best), y
def strata(X, Y, Z): return np.floor((Y+X*.07-Z*.05)/.62)
class Tunnel:
    def __init__(s, name, pts, hw=2.1, h=3.8, style=0, amp=.8, p=2.6, bed=.0):
        s.name, s.pts, s.P, s.hw, s.h, s.style, s.amp, s.p = name, pts, spline(pts), hw, h, style, amp, p; m = hw+amp+1.2
        s.lo = s.P.min(0)-[m, 1.2, m]; s.hi = s.P.max(0)+[m, h+amp+1.2, m]
    def e(s, X, Y, Z, N, M):
        d, fy = near(X, Z, s.P); v = np.maximum(Y-fy, 0)+.0; q = ((d/s.hw)**s.p+(v/s.h)**s.p)**(1/s.p)
        a = (q-1)*s.hw+N*s.amp+M*.45; return np.maximum(a, fy+.4*smooth(-.75, .1, a)+M*.1-Y)
class Hall:
    """An oval hall; floor(X, Z) may be a number or a formula."""
    def __init__(s, name, c, rx, rz, floor, h, style=0, amp=1.5, p=3.2, pv=2.2, down=0):
        s.name, s.c, s.rx, s.rz, s.floor, s.h, s.style, s.amp, s.p, s.pv, s.down = name, c, rx, rz, floor, h, style, amp, p, pv, down; m = amp+1.2; f = floor if not callable(floor) else -14
        s.lo = np.array([c[0]-rx-m, f-1.2, c[1]-rz-m]); s.hi = np.array([c[0]+rx+m, (f if not callable(floor) else 14)+h+m, c[1]+rz+m])
    def e(s, X, Y, Z, N, M):
        fl = s.floor(X, Z) if callable(s.floor) else s.floor; an = np.arctan2(Z-s.c[1], X-s.c[0]); w = 1+.07*np.sin(an*3+s.c[0])+.05*np.sin(an*5+s.c[1])
        r = np.sqrt(((X-s.c[0])/s.rx)**2+((Z-s.c[1])/s.rz)**2)/w; v = np.maximum(Y-fl, 0)/s.h; q = (r**s.p+v**s.pv)**(1/2.6); a = (q-1)*min(s.rx, s.rz, s.h)+N*s.amp+M*.6+(hash2(strata(X, Y, Z), 3)-.5)*.35
        return np.maximum(a, fl+.75*smooth(-1.3, .2, a)+M*.12-Y)
class Shaft(Hall):
    """Upright round shaft, narrowing at the top."""
    def __init__(s, name, c, r, y0, y1, style=0): Hall.__init__(s, name, c, r, r, y0, y1-y0, style); s.r = r; s.y1 = y1
    def e(s, X, Y, Z, N, M):
        d = np.hypot(X-s.c[0], Z-s.c[1]); a = d-s.r+np.maximum(Y-(s.y1-3.5), 0)*.95+N*.6+M*.35; return np.maximum(a, np.maximum(s.floor+M*.1+.5*smooth(-.9, 0, a)-Y, Y-s.y1))
class Cavern(Hall):
    """The great cavern: an egg, widest at y = -2, from the lake bed up."""
    def e(s, X, Y, Z, N, M):
        an = np.arctan2(Z-s.c[1], X-s.c[0]); w = 1+.06*np.sin(an*3+.6)+.04*np.sin(an*7); r = np.hypot((X-s.c[0])/s.rx, (Z-s.c[1])/s.rz)/w; yc = -2.0; v = np.where(Y > yc, (Y-yc)/15.5, (yc-Y)/15.0)
        a = ((r**2.5+v**2.5)**(1/2.5)-1)*13+N*2.6+M*.8+(hash2(strata(X, Y, Z), 3)-.5)*.6; return np.maximum(a, -13.8+M-Y)

C0 = (112.5, 2.0)      # middle of the great cavern
SH = (78.5, 30.0)      # the winding shaft
CAVES = [
    Tunnel('way in', [(75, 15, 22), (80, 15, 22), (85, 13.6, 21.4), (90, 11, 21.6), (95, 10, 22)], 2.3, 4.1),
    Hall('first hall', (101, 22), 8.8, 8.2, 10, 7.6),
    Tunnel('nook way', [(98, 10, 17.6), (95, 10.1, 16), (92.9, 10.2, 14.9)], 1.35, 2.7, 0, .3),
    Hall('first nook', (92.9, 14.9), 2.6, 2.3, 10.2, 3.4, amp=.4),
    Tunnel('down', [(107, 10, 23), (113, 9, 25), (118.5, 7.4, 31), (119.5, 5.9, 38), (117.5, 5, 43)], 2.1, 3.8, 1),
    Tunnel('flooded gallery', [(119.5, 1.2, 43.5), (112, 1.2, 45.4), (104, 1.2, 44), (97, 1.2, 45.2), (90, 1.2, 43.4)], 4.2, 8.6, 1, 1.3),
    Hall('drowned nook', (99.6, 51.2), 3.0, 2.9, 4.9, 3.8, 1, .5),
    Tunnel('to the lamp room', [(92, 5, 43.4), (88.6, 4.6, 40.5), (88.5, 3.5, 34.5)], 2.0, 3.7, 1),
    Hall('lamp room', (90.6, 31), 6.0, 5.7, 3.5, 5.3, 0, .8),
    Tunnel('door way', [(90, 3.5, 27), (90.4, 3.5, 22), (92, 3.8, 16), (95, 4, 11), (99, 4, 7.5)], 2.0, 3.7),
    Cavern('great cavern', C0, 15.8, 13.8, -13.8, 28, 2),
    Hall('behind the fall', (113.2, -13.4), 3.0, 2.4, -6, 3.6, 1, .4),
    Tunnel('ore ramp', [(123, 4, 3), (128, 4, 4), (133.5, 2.5, 9), (134.6, .3, 16), (133, -2.2, 23), (127, -4, 29.5)], 2.3, 4.2),
    Tunnel('ramp nook way', [(134.5, .5, 14.8), (136.5, .8, 14.7), (138.3, .9, 14.4)], 1.45, 2.8, 0, .3),
    Hall('ramp nook', (138.3, 14.4), 2.9, 2.3, .9, 3.4, 0, .4),
    Hall('husk hall', (121, 32), 8.7, 8.0, -4, 7.2),
    Tunnel('low neck', [(115, -4, 32.4), (111, -4.6, 31.6), (107, -5, 31.4)], 2.1, 3.9),
    Hall('sorting hall', (103, 31), 8.6, 7.8, -5, 7.0, 3),
    Tunnel('to the lake', [(103, -5, 26), (103.4, -5.5, 20), (105.8, -6, 14.5), (107, -6, 11)], 2.1, 3.7, 1),
    Tunnel('last way', [(100.5, -6, -4), (95.5, -6, -6), (92, -6, -10.6), (87, -6, -12.2), (83.6, -6, -9), (83.5, -6, -2)], 2.2, 3.9, 3),
    Hall('furnace hall', (83.5, 6), 10.6, 10.4, -6, 9.8, 4, 1.3, 3.6, 2.6),
    Hall('flame room', (84, 19.6), 3.9, 3.9, -5.6, 5.4, 4, .5),
    Tunnel('to the flame', [(84, -6, 13), (84, -5.6, 17), (84, -5.6, 20)], 1.9, 3.8, 4),
    Tunnel('blast gallery', [(84.1, -5.6, 21), (84.6, -5.8, 24.5), (87, -6, 28), (87.2, -6, 35.6)], 2.5, 4.4, 3),
    Tunnel('shaft door', [(81, -6, 30.6), (84, -6, 30.6), (87, -6, 30.6)], 1.9, 3.7, 3, .3), Tunnel('old blast', [(98.4, 10, 26.5), (98.4, 10, 28.5), (98.4, 10, 30.3)], 2.1, 3.9, 0, .3),
    Hall('blast nook', (87.4, 39.8), 2.6, 2.5, -6, 3.4, 2, .4),
    Shaft('winding shaft', SH, 4.7, -6, 14.6, 3),
    Tunnel('quick way', [(81.8, 10, 30), (87, 10, 30.6), (93, 10, 33.6), (97.6, 10, 33.4), (98.4, 10, 30.5)], 1.9, 3.5),
]
CAVE = {c.name: c for c in CAVES}
# rock put back: each gives a distance, below 0 inside the rock
def shelf(edge, top, thick=2.6, slope=0):
    """A ledge: rock where edge(X, Z) < 0, flat on top, thinning towards its rim."""
    return lambda X, Y, Z, N, M: np.maximum(np.maximum(edge(X, Z)+N*1.6+M*.4+np.maximum(top-.5-Y, 0)*.45, Y-top-M*.08), top-thick-6+edge(X, Z)*-0-Y)
def pillar(X, Y, Z, N, M):
    d = np.hypot(X-111, Z-2); r = 2.75+np.maximum(4-Y, 0)**.8*.07-1.2*smooth(1.5, -2, np.abs(Y+1.5)-1); return np.maximum(d-r+N*1.0+M*.5, Y-4-M*.06)
def island(X, Y, Z, N, M): d = np.hypot((X-110.6), (Z-2.2)*1.08); return np.maximum(d-6.6-np.maximum(-6-Y, 0)*.5+N*1.6+M*.4, Y+6-M*.08)
def bank(X, Y, Z, N, M, x0, x1):  # shores of the flooded gallery: flat, then down to the water
    a = np.minimum(X-x0, x1-X); top = 5-.75*smooth(1.6, .1, a); return np.maximum(-(a+M*.5)-np.maximum(4.2-Y, 0)*.35, Y-top-M*.05)
ROCKS = [
    ('great cavern', shelf(lambda X, Z: np.maximum(X-101.2, 3.4-Z), 4, 2.4)),
    ('great cavern', shelf(lambda X, Z: np.maximum(122.0-X, np.maximum(-2.4-Z, Z-9)), 4, 2.4)),
    ('great cavern', pillar), ('great cavern', island),
    ('great cavern', shelf(lambda X, Z: np.maximum(9.4-Z, np.maximum(101-X, X-113)), -6, 9)),           # low south shore
    ('great cavern', shelf(lambda X, Z: np.maximum(X-102.6, Z-.2), -6, 9)),                             # low west shore
    ('great cavern', shelf(lambda X, Z: np.maximum(np.maximum((.8-np.hypot((X-C0[0])/15.8, (Z-C0[1])/13.8))*13, Z+2), X-116.5), -6, 9)),               # the narrow ledge to the fall
    ('flooded gallery', lambda X, Y, Z, N, M: bank(X, Y, Z, N, M, 114.6, 130)), ('flooded gallery', lambda X, Y, Z, N, M: bank(X, Y, Z, N, M, 80, 93.4)),
    ('flooded gallery', lambda X, Y, Z, N, M: bank(X, Y, Z, N, M, 101.4, 106.4)),
    ('drowned nook', lambda X, Y, Z, N, M: np.maximum(np.maximum(48.2-Z, Y-4.9+.6*smooth(1.2, 0, Z-48.2)), np.abs(X-99.6)-4)),
]
# walls that a bomb breaks: name, middle of the box, size, the way through (axis)
CRACKS = [
    ('lesson', (84.4, -4.1, 24.3), (3.0, 3.0, 1.25), 'z'),
    ('nook', (87.3, -4.6, 36.9), (2.75, 2.75, 1.25), 'z'),
    ('shaft', (84.0, -4.5, 30.6), (1.25, 3.0, 3.0), 'x'),
    ('first hall', (98.4, 11.5, 30.9), (3.0, 3.0, 1.25), 'z'),
]
CRACKS = [(n, tuple(round(q/V)*V for q in p), s, a) for n, p, s, a in CRACKS]
def plugs(e, X, Y, Z):
    """Rock right round each cracked wall, so that the box is the only way."""
    for n, p, s, a in CRACKS:
        ex = [q/2 for q in s]; w = .7 if n == 'shaft' else 2.6; t = [w, w, w]; t['xyz'.index(a)] = -.12; b = np.maximum(np.maximum(np.abs(X-p[0])-ex[0]-t[0], np.abs(Y-p[1])-ex[1]-t[1]), np.abs(Z-p[2])-ex[2]-t[2]); e = np.maximum(e, -b)
    return e
WATERS = [((91, 39.6, 117, 49.6), 1, 4.4), ((94, -16, 131, 20), -13.9, -11.0)]     # box on the map, from y, surface

def field(X, Y, Z, N=None, M=None, style=False):
    """The rock's distance at any points (arrays that broadcast)."""
    X, Y, Z = (np.asarray(q, np.float32) for q in (X, Y, Z))
    if N is None: N = noises(X, Y, Z, 0); M = noises(X, Y, Z, 1)
    lo = [float(q.min()) for q in (X, Y, Z)]; hi = [float(q.max()) for q in (X, Y, Z)]; e = np.full(np.broadcast(X, Y, Z).shape, 9., np.float32); st = np.zeros(e.shape, np.uint8)
    for c in CAVES:
        if any(lo[k] > c.hi[k] or hi[k] < c.lo[k] for k in range(3)): continue
        q = c.e(X, Y, Z, N, M)
        for n, f in ROCKS:
            if n == c.name: q = np.maximum(q, -f(X, Y, Z, N, M))
        m = q < e; st = np.where(m, c.style, st); e = np.where(m, q, e)
    e = plugs(e, X, Y, Z); return (e, st) if style else e
def noises(X, Y, Z, k): return (noise3(X, Y, Z, 3.4, 11)-.5) if k == 0 else (noise3(X, Y, Z, 1.05, 23)-.5)
def grow(a, f, ax):
    """Finer grid by straight lines: n nodes become (n-1)*f+1."""
    a = np.moveaxis(a, ax, 0); i = np.arange((a.shape[0]-1)*f+1); k = np.minimum(i//f, a.shape[0]-2); t = ((i-k*f)/f).astype(np.float32).reshape(-1, *[1]*(a.ndim-1)); return np.moveaxis(a[k]*(1-t)+a[k+1]*t, 0, ax)
def halves(a):
    """Nodes every second voxel edge -> values at voxel centres."""
    for ax in range(3):
        a = np.moveaxis(a, ax, 0); b = np.empty((2*(a.shape[0]-1),)+a.shape[1:], np.float32); b[0::2] = a[:-1]*.75+a[1:]*.25; b[1::2] = a[:-1]*.25+a[1:]*.75; a = np.moveaxis(b, 0, ax)
    return a

def carve(w):
    """All caves, chunk by chunk: air, water, and a painted skin of rock round them."""
    lo = np.min([c.lo for c in CAVES], 0); hi = np.max([c.hi for c in CAVES], 0); T = [(range(int(lo[k]//d), int(hi[k]//d)+1)) for k, d in ((0, 16), (1, 8), (2, 16))]
    for i in T[0]:
        for k in T[2]:
            for j in T[1]:
                if j < -2: continue
                if w.only and ((i*16 > w.only[2]) or (k*16 > w.only[3]) or (i*16+16 < w.only[0]) or (k*16+16 < w.only[1])): continue
                b = np.array([i*16, j*8, k*16], float)
                if not any(all(b[q]-.5 < c.hi[q] and b[q]+[16, 8, 16][q]+.5 > c.lo[q] for q in range(3)) for c in CAVES): continue
                ax = lambda n, o, st: (o+np.arange(n+1)*st).astype(np.float32)
                N = noises(ax(32, b[0], .5)[:, None, None], ax(16, b[1], .5)[None, :, None], ax(32, b[2], .5)[None, None, :], 0).astype(np.float32)
                M = noises(ax(64, b[0], .25)[:, None, None], ax(32, b[1], .25)[None, :, None], ax(64, b[2], .25)[None, None, :], 1).astype(np.float32)
                for q in range(3): N = grow(N, 4, q); M = grow(M, 2, q)
                e, st = field(ax(128, b[0], .125)[:, None, None], ax(64, b[1], .125)[None, :, None], ax(128, b[2], .125)[None, None, :], N, M, True)
                if e.min() > .5: continue
                paint_chunk(w, b, halves(e), st[:-1, :-1, :-1].repeat(2, 0).repeat(2, 1).repeat(2, 2))
def paint_chunk(w, b, e, st):
    a = np.zeros(e.shape, np.uint8); air = e < 0; a[air] = AIR; o = np.round(b/V).astype(int)
    xs, ys, zs = ((np.arange(n)+q+.5)*V for n, q in zip(e.shape, o))
    for (x0, z0, x1, z1), y0, y1 in WATERS:
        s = (slice(*np.searchsorted(xs, [x0, x1])), slice(*np.searchsorted(ys, [y0, y1])), slice(*np.searchsorted(zs, [z0, z1])))
        if a[s].size: q = a[s]; q[q == AIR] = water
    I = np.nonzero((e >= 0) & (e < .42)); X, Y, Z = xs[I[0]], ys[I[1]], zs[I[2]]; S = st[I]
    n = noise2(X+Y*.7, Z-Y*.6, .55, 5); g = hash2(I[0]+o[0]+(I[1]+o[1])*917, I[2]+o[2], 6); lay = strata(X, Y+(noise2(X, Z, 2.2, 8)-.5)*1.1, Z); r = hash2(lay, np.floor((X-Z)/1.6+lay*.41), 9); band = hash2(lay, 1, 10)
    mix = np.clip(r*.5+n*.32+g*.18, 0, .999); c = pal(mix, DEEP); c = np.where((band > .78) & (n > .25), pal(mix, [ochre_b, ochre_a]), c)                                # warm seams in the grey rock
    c = np.where((band < .10) & (S != 4), pal(g, COAL), c)
    wet = (S == 1) | ((S == 2) & (Y < -4)); c = np.where(wet & (noise2(X+Y, Z, 1.3, 14) > .6) & (g > .25), rock_moss, c)
    burn = S == 4; c = np.where(burn, pal(mix, BURNT), c)
    v3 = np.abs(noise3(X, Y, Z, 2.3, 31)-.5); w3 = noise3(X, Y, Z, 7.5, 33); cut = noise2(X+Y*1.7, Z-Y*1.3, .8, 34)
    c = np.where((S == 2) & (v3 < .035*(cut-.62)) & (w3 > .48), np.where(g > .35, crystal_blue, crystal_deep), c); c = np.where((S < 2) & (v3 < .035*(cut-.70)) & (w3 > .55), crystal_deep, c)
    c = np.where(burn & (v3 < .05*(cut-.55)) & (w3 > .42), np.where(g > .5, ember, ember_low), c)
    # floors: trodden earth, small stones
    up = np.zeros(len(X), bool); full = I[1] < CY-3; up[full] = air[I[0][full], I[1][full]+3, I[2][full]]; up[~full] = (g[~full] >= 0) & (field(X[~full], Y[~full]+.2, Z[~full]) < 0) if (~full).any() else False
    f = np.clip(noise2(X, Z, 1.9, 41)*.55+n*.2+g*.25, 0, .999); stones = hash2(np.floor(X/.3+n*.4), np.floor(Z/.3+n*.4), 42) > .86
    fc = np.where(stones, pal(g, [deep_a, deep_c]), pal(f, FLOOR)); fc = np.where(burn, np.where(stones, burnt_c, pal(f, [coal_b, burnt_b, burnt_a, coal_a])), fc); fc = np.where(wet & (f > .62), rock_moss, fc)
    fc = np.where((S == 3) & (noise2(X, Z, 1.3, 44) > .66), pal(g, COAL), fc)
    c = np.where(up & (n > .08), fc, c); a[I] = c; w.put(o, a)

# ---------------------------------------------------------------- asking the caves
def ceiling(x, y, z, far=26):
    t = np.arange(0, far, .08); e = field(np.full_like(t, x), y+t, np.full_like(t, z)); k = np.argmax(e > 0); return y+t[k] if e[k] > 0 else None
def floor_at(x, y, z, far=20):
    t = np.arange(0, far, .06); e = field(np.full_like(t, x), y-t, np.full_like(t, z)); k = np.argmax(e > 0); return float(y-t[k]) if e[k] > 0 else None
def wall(p, an, far=20):
    """The point where a level line from p in direction `an` (degrees) meets rock."""
    t = np.arange(0, far, .08); c, s = math.cos(math.radians(an)), math.sin(math.radians(an)); e = field(p[0]+c*t, np.full_like(t, p[1]), p[2]+s*t); k = np.argmax(e > 0); return (p[0]+c*t[k], p[1], p[2]+s*t[k])

# ---------------------------------------------------------------- things
def bar(w, a, b, wd=.2, ht=.2, ids=None, seed=0, up=(0, 1, 0), rough=.02):
    """A squared beam from a to b, with grain; wd sideways, ht upwards."""
    a = np.array(a, float); b = np.array(b, float); u = b-a; L = np.linalg.norm(u)+1e-9; u /= L; s = np.cross(u, up)
    if np.linalg.norm(s) < .1: s = np.cross(u, (1, 0, 0))
    s /= np.linalg.norm(s); n = np.cross(s, u); r = np.abs(s)*wd/2+np.abs(n)*ht/2+.08; B = Brush(np.minimum(a, b)-r, np.maximum(a, b)+r); X, Y, Z = B.X-a[0], B.Y-a[1], B.Z-a[2]
    p = X*u[0]+Y*u[1]+Z*u[2]; q = X*s[0]+Y*s[1]+Z*s[2]; h = X*n[0]+Y*n[1]+Z*n[2]; ids = ids or OLDWOOD
    g = hash2(np.floor(p/.55+hash2(np.floor(q/.07), np.floor(h/.07), seed)*3), np.floor(q/.07)*7+np.floor(h/.07), seed)
    B.paint((p > 0)&(p < L)&(np.abs(q) < max(wd/2, .035)-rough*(g > .8))&(np.abs(h) < max(ht/2, .035)-rough*(g > .8)), pal(np.clip(g, 0, .999), ids) if len(ids) > 1 else ids[0]); w.put(B.o, B.a)
def chain(w, x, y1, y0, z, m=None):
    n = int((y1-y0)/.19)
    for k in range(n):
        y = y1-k*.19; d = (.055, 0) if k % 2 else (0, .055)
        for s in (-1, 1): capsule(w, (x+d[0]*s, y, z+d[1]*s), (x+d[0]*s, y-.15, z+d[1]*s), .03, .03, m or iron)
def lantern(w, x, y, z, lit=True, ch=None):
    """A miner's lantern, y = its foot; ch = the height its chain hangs from."""
    B = Brush((x-.2, y, z-.2), (x+.2, y+.6, z+.2)); d = np.maximum(np.abs(B.X-x), np.abs(B.Z-z)); v = B.Y-y
    B.paint((d < .17)&(v < .07), iron); B.paint((d < .145)&(v < .38)&(v > .06), lamp_glow if lit else slate_c); B.paint((np.abs(B.X-x) > .12)&(np.abs(B.Z-z) > .12)&(d < .2)&(v < .4), brass if lit else rust); B.paint((d < .18-(v-.36)*.7)&(v > .36)&(v < .52), iron); w.put(B.o, B.a)
    if ch: chain(w, x, ch, y+.5, z)
def frame(w, p, an, hw=1.9, h=3.3, seed=0, lamp=None, brace=True, t=.3):
    """A timber set across a tunnel that runs in direction `an` (degrees): two props, a cap, wedges."""
    r = random.Random(seed); c, s = math.cos(math.radians(an+90)), math.sin(math.radians(an+90)); P = lambda q, y: (p[0]+c*q, p[1]+y, p[2]+s*q); l = r.uniform(-.12, .12)
    for sd in (-1, 1):
        bar(w, P(sd*(hw+r.uniform(0, .12)), -.4), P(sd*(hw-.12)+l, h+.05), t, t, seed=seed+sd); 
        if brace and r.random() < .75: bar(w, P(sd*(hw-.05), h-.95), P(sd*(hw-.85), h+.02), t*.6, t*.6, seed=seed+5)
        if r.random() < .5: bar(w, P(sd*(hw+.18), -.3), P(sd*(hw+.12), r.uniform(.4, 1.1)), .3, .34, seed=seed+9)
    bar(w, P(-hw-.55, h+.15+l*.5), P(hw+.55, h+.15-l*.5), t*1.1, t*1.1, seed=seed+3)
    if r.random() < .6: bar(w, P(-hw-.4, h+.45), P(hw*r.uniform(.2, 1), h+.45+l), t, .16, seed=seed+4)
    if lamp is not None: q = r.choice((-1, 1))*hw*.45; lantern(w, *P(q, h-.85), lit=lamp, ch=p[1]+h)
def along(P, s):
    """Point and heading at s metres along a path (n x 3)."""
    d = np.hypot(np.diff(P[:, 0]), np.diff(P[:, 2])); c = np.concatenate([[0], np.cumsum(d)]); s = np.clip(s, 0, c[-1]-1e-6); k = min(np.searchsorted(c, s, 'right')-1, len(d)-1); t = (s-c[k])/d[k]; q = P[k]*(1-t)+P[k+1]*t; return q, math.degrees(math.atan2(P[k+1][2]-P[k][2], P[k+1][0]-P[k][0]))
def length(P): return float(np.hypot(np.diff(P[:, 0]), np.diff(P[:, 2])).sum())
def frames(w, name, s0, s1, step=3.6, seed=0, lamps=(), hw=None, h=None, skip=()):
    c = CAVE[name]; n = int((s1-s0)/step)
    for k in range(n+1):
        if k in skip: continue
        p, a = along(c.P, s0+k*step); frame(w, p, a, (hw or c.hw-.35), (h or c.h-.62), seed*31+k, lamp=(True if k in lamps or (k+1) % 3 == 0 else (False if k % 4 == 1 else None)))
def rails(w, P, s0=0, s1=None, seed=0, broken=.06, lift=.0):
    """A mine track: sleepers and two rails."""
    r = random.Random(seed); s1 = s1 or length(P); s = s0
    while s < s1:
        p, a = along(P, s); c, d = math.cos(math.radians(a+90)), math.sin(math.radians(a+90)); j = r.uniform(-.06, .06)
        if r.random() > broken: bar(w, (p[0]-c*(.78+j), p[1]+.05+lift, p[2]-d*(.78+j)), (p[0]+c*(.78-j), p[1]+.05+lift, p[2]+d*(.78-j)), .2, .13, seed=seed+int(s*9))
        s += .62
    n = int((s1-s0)/.9)
    for k in range(n):
        p, a = along(P, s0+k*.9); q, b = along(P, s0+(k+1)*.9+.04)
        for sd in (-.45, .45):
            f = lambda o, t: (o[0]+math.cos(math.radians(t+90))*sd, o[1]+.17+lift, o[2]+math.sin(math.radians(t+90))*sd)
            if r.random() > broken*.5: bar(w, f(p, a), f(q, b), .075, .13, ids=[iron, iron, rust], seed=seed+k, rough=0)
def cart(w, x, y, z, yaw=0, load='ore', seed=0, roll=0.):
    """An ore cart: tub of iron-bound boards on four wheels. roll tips it over (degrees)."""
    B = Brush((x-1.4, y-.2, z-1.4), (x+1.4, y+2.1, z+1.4)); c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)); u = (B.X-x)*c+(B.Z-z)*s; q = -(B.X-x)*s+(B.Z-z)*c; h = B.Y-y
    if roll: cr, sr = math.cos(math.radians(roll)), math.sin(math.radians(roll)); q, h = q*cr+(h-.45)*sr, -q*sr+(h-.45)*cr+.55
    fl = .05*np.clip(h-.4, 0, 1)/.75*2; hl, hwd = .72+fl*1.3, .48+fl; tub = (h > .38)&(h < 1.18)&(np.abs(u) < hl)&(np.abs(q) < hwd); ins = (h > .5)&(np.abs(u) < hl-.09)&(np.abs(q) < hwd-.09)
    g = hash2(np.floor(h/.2), np.floor(u/.7), seed); B.paint(tub, pal(np.broadcast_to(g, B.a.shape), [wood_b, wood_a, wood_dark])); B.paint(tub&((h < .46)|(h > 1.1)|(np.abs(np.abs(u)-hl+.05) < .05)|(np.abs(u) < .05)), pal(np.broadcast_to(hash2(np.floor(u/V), np.floor(h/V), seed), B.a.shape), [iron, iron, rust])); B.paint(tub&ins, AIR if load is None else 0)
    if load:
        n = noise2(B.X*1.0+B.Y, B.Z-B.Y*.6, .16, seed); top = 1.0+.3*(1-(u/.8)**2-(q/.6)**2)+(noise2(B.X, B.Z, .22, seed)-.5)*.25; ids = {'ore': [deep_b, ochre_a, deep_c, brass], 'coal': COAL, 'crystal': [crystal_deep, crystal_blue, deep_c, deep_b]}[load]; B.paint((np.abs(u) < hl-.09)&(np.abs(q) < hwd-.09)&(h > .5)&(h < top), pal(np.broadcast_to(np.clip(n, 0, .999), B.a.shape), ids))
    for a in (-.42, .42): B.paint(((u-a)**2+(h-.2)**2 < .2**2)&(np.abs(np.abs(q)-.45) < .06), iron); B.paint(((u-a)**2+(h-.2)**2 < .05**2)&(np.abs(q) < .5), rust)
    B.paint((np.abs(u) < .82)&(np.abs(np.abs(q)-.3) < .06)&(h > .28)&(h < .4), wood_dark); w.put(B.o, B.a)
def shard(w, p, d, L, r, seed=0, ids=None):
    """One six-sided crystal growing from p in direction d."""
    d = np.array(d, float); d /= np.linalg.norm(d); p = np.array(p, float)-d*.2; e = p+d*L; m = r+.1; B = Brush(np.minimum(p, e)-m, np.maximum(p, e)+m); X, Y, Z = B.X-p[0], B.Y-p[1], B.Z-p[2]; t = X*d[0]+Y*d[1]+Z*d[2]
    s = np.cross(d, (.3, .2, 1)); s /= np.linalg.norm(s); n = np.cross(d, s); a, b = X*s[0]+Y*s[1]+Z*s[2], X*n[0]+Y*n[1]+Z*n[2]; f = [np.abs(a*math.cos(k)+b*math.sin(k)) for k in (0, 1.047, 2.094)]; q = np.maximum(np.maximum(f[0], f[1]), f[2])
    R = r*np.minimum(1, (L-t)/(L*.3)); g = hash2(np.floor(a/.09)*5+np.floor(b/.09), np.floor(t/.5), seed); ids = ids or [crystal_blue, crystal_blue, crystal_deep]; B.paint((t > 0)&(t < L)&(q < np.maximum(R, .03)), pal(np.where(t < L*.22, .99, g*.95), ids)); w.put(B.o, B.a)
def crystals(w, p, d, s=1., n=6, seed=0):
    s *= 1.35; n += 2
    r = random.Random(seed); d = np.array(d, float); d /= np.linalg.norm(d)
    for k in range(n):
        q = d+np.array([r.gauss(0, .42) for _ in range(3)]); o = np.array([r.gauss(0, .2*s) for _ in range(3)]); o -= d*(o@d); shard(w, np.array(p)+o, q, s*r.uniform(.45, 1.25)*(1.25 if k == 0 else .9), s*r.uniform(.10, .21), seed*7+k)
def roots(w, x, y, z, L=2.5, n=4, seed=0, glow=True):
    """Hanging roots with glowing ends: what the hill's name comes from."""
    r = random.Random(seed)
    for k in range(n):
        p = [x+r.gauss(0, .35), y+.25, z+r.gauss(0, .35)]; l = L*r.uniform(.45, 1.1); m = 6; a = r.uniform(0, 6.28); rad = r.uniform(.05, .1)
        for i in range(m):
            q = [p[0]+math.cos(a)*.13+r.gauss(0, .07), p[1]-l/m, p[2]+math.sin(a)*.13+r.gauss(0, .07)]; a += r.gauss(0, .9); rr = rad*(1-i/m*.7); capsule(w, p, q, rr, rr*.88, root_a if i % 3 else bark_b)
            if glow and i > 2 and r.random() < .55: B = Brush([v-.16 for v in q], [v+.16 for v in q]); B.ball(q, r.uniform(.05, .10), root_glow); w.put(B.o, B.a)
            p = q
        if glow: B = Brush([v-.2 for v in p], [v+.2 for v in p]); B.ball(p, r.uniform(.09, .15), root_glow, (1, 1.4, 1)); w.put(B.o, B.a)
def drip(w, x, y, z, L=1.4, r=.3, seed=0, up=False, ids=None):
    """A stone icicle hanging from y, or (up) standing on it."""
    B = Brush((x-r-.1, y-(.4 if up else L), z-r-.1), (x+r+.1, y+(L if up else .4), z+r+.1)); t = (B.Y-y)/L if up else (y-B.Y)/L; n = noise2(B.X+B.Y, B.Z, .3, seed); R = r*np.maximum(1-np.maximum(t, 0), 0)**1.4*(1+.25*np.sin(t*17+seed))+.03
    B.paint((np.hypot(B.X-x, B.Z-z) < R)&(t < 1), pal(np.broadcast_to(np.clip(n*.7+hash2(np.floor(B.Y/.12), 1, seed)*.3, 0, .999), B.a.shape), ids or DEEP)); w.put(B.o, B.a)
def drips(w, c, rx, rz, y, n, seed, L=(.6, 2.2), up=.3, avoid=None, ids=None):
    r = random.Random(seed)
    for k in range(n):
        a = r.uniform(0, 6.28); q = r.uniform(.35, .97); x, z = c[0]+math.cos(a)*rx*q, c[1]+math.sin(a)*rz*q; t = ceiling(x, y, z)
        if t is None or t-y < 2.2: continue
        l = min(r.uniform(*L), t-y-2.6)
        if l > .3: drip(w, x, t+.1, z, l, l*.18+.08, seed+k, ids=ids)
        if q > .8 and r.random() < up:
            f = floor_at(x, y, z)
            if f: drip(w, x, f, z, r.uniform(.4, 1.3), r.uniform(.2, .4), seed+k, True, ids)
def heap(w, x, y, z, r, h, seed=0, ids=None, hot=0, lump=.28):
    """A heap of lumps; hot = how much of it glows deep inside."""
    ids = ids or COAL; B = Brush((x-r*1.2, y-.5, z-r*1.2), (x+r*1.2, y+h*1.2+.3, z+r*1.2)); an = np.arctan2(B.Z-z, B.X-x); d = np.hypot(B.X-x, B.Z-z)/(r*(1+.16*np.sin(an*3+seed)+.08*np.sin(an*7))); n = noise2(B.X, B.Z, lump, seed)
    top = h*np.clip(1-d, 0, 1)**.85*(.8+.4*noise2(B.X, B.Z, r*.6, seed+3))+(n-.45)*.3; ok = (B.Y-y < top)&(d < 1); i = hash2(np.floor(B.X/lump+n)+np.floor(B.Y/lump)*13, np.floor(B.Z/lump+n), seed); B.paint(ok, pal(np.broadcast_to(np.clip(i*.75+hash2(np.floor(B.X/V)+np.floor(B.Y/V)*7, np.floor(B.Z/V), seed)*.25, 0, .999), B.a.shape), ids))
    if hot: q = np.abs(noise3(B.X, B.Y, B.Z, .45, seed)-.5); B.paint(ok&(q < .03+.03*hot)&(noise2(B.X, B.Z, 1.1, seed+9) > 1-hot), ember)
    w.put(B.o, B.a)
def boulders(w, L, seed=0, ids=None):
    for k, (x, y, z, s) in enumerate(L): boulder(w, x, y, z, s, seed+k, ids or DEEP)
def rubble(w, x, y, z, r, n, seed=0, ids=None):
    q = random.Random(seed)
    for k in range(n): a = q.uniform(0, 6.28); d = r*q.random()**.6; boulder(w, x+math.cos(a)*d, y, z+math.sin(a)*d, q.uniform(.1, .32), seed*3+k, ids or DEEP)
def plank_bridge(w, a, b, wd=2.0, sag=.35, seed=0, miss=(), rail=True, posts=True, lamps=()):
    """Boards on two ropes from a to b (the tops of its ends); miss = stretches (from, to) in metres without boards."""
    r = random.Random(seed); a, b = np.array(a, float), np.array(b, float); D = b-a; L = math.hypot(D[0], D[2]); u = D/L; s = np.array([-u[2], 0, u[0]]); y = lambda t: a[1]+D[1]*t-sag*4*t*(1-t); P = lambda t, q, h=0: (a[0]+D[0]*t+s[0]*q, y(t)+h, a[2]+D[2]*t+s[2]*q); n = int(L/.27)
    for k in range(n):
        t = (k+.5)/n; q = t*L
        if any(m0 < q < m1 for m0, m1 in miss): continue
        j = r.uniform(-.1, .1); g = r.uniform(-.015, .015); bar(w, P(t, -wd/2+j, -.06+g), P(t, wd/2+j, -.06-g), .235, .12, seed=seed*7+k, ids=[r.choice(OLDWOOD[:2]+[wood_c]), r.choice(OLDWOOD)])
    for sd in (-1, 1):
        m = 14
        for k in range(m):
            t, v = k/m, (k+1)/m; capsule(w, P(t, sd*(wd/2-.12), -.16), P(v, sd*(wd/2-.12), -.16), .06, .06, rope)
            if rail: capsule(w, P(t, sd*(wd/2+.02), .95-.25*math.sin(t*math.pi)), P(v, sd*(wd/2+.02), .95-.25*math.sin(v*math.pi)), .045, .045, rope)
            if rail and k: capsule(w, P(t, sd*(wd/2+.02), .95-.25*math.sin(t*math.pi)), P(t, sd*(wd/2-.05), -.15), .035, .035, rope)
        if posts:
            for t, o in ((0, -.15), (1, .15)): e = P(t, sd*(wd/2+.08)); bar(w, (e[0]+u[0]*o, e[1]-.9, e[2]+u[2]*o), (e[0]+u[0]*o, e[1]+1.35+r.uniform(-.1, .2), e[2]+u[2]*o), .24, .24, seed=seed+k)
    for t, sd in lamps: e = P(t, sd*(wd/2+.02), 0); lantern(w, e[0], e[1]+.28, e[2])
def masonry(B, m, u, seed=0, course=.42, ids=None, moss=True):
    """Paints laid stone where m is true; u runs along the wall."""
    ids = ids or STONE; r = B.Y/course+.35*(noise2(u, B.Y*0+3, 1.5, seed)-.5); row = np.floor(r); wd = course*(1.2+.9*hash2(row, 1, seed)); q = u/wd+hash2(row, 7, seed)*9; col = np.floor(q); j = np.minimum(np.minimum(r-row, row+1-r)*course, np.minimum(q-col, col+1-q)*wd)
    n = hash2(row*31, col, seed); g = hash2(np.floor(B.X/V)+np.floor(B.Y/V)*13, np.floor(B.Z/V), seed+3); B.paint(m, pal(np.broadcast_to(np.clip(n*.75+g*.25, 0, .999), B.a.shape), ids)); B.paint(m&(j < .04), stone_gap)
    if moss: B.paint(m&(noise2(u, B.Y, .9, seed+5) > .72)&(g > .2), rock_moss)
    return n

def crack_wall(w, n, p, s, ax):
    """A wall of cracked rock in a timber doorway. The box holds only cracked_rock and air."""
    lo = [p[k]-s[k]/2 for k in range(3)]; hi = [p[k]+s[k]/2 for k in range(3)]; B = Brush(lo, hi); d = B.X-p[0] if ax == 'x' else B.Z-p[2]; u = B.Z if ax == 'x' else B.X; seed = int(abs(p[0]*7+p[2]))
    # big broken blocks: cells whose faces stand at different depths, with deep joints between
    pts = np.random.default_rng(seed).random((15, 2)); U = (u-(p[2] if ax == 'x' else p[0]))/(s[2] if ax == 'x' else s[0])+.5; W = (B.Y-p[1])/s[1]+.5; W = W+.05*(noise2(u, B.Y, .3, seed)-.5); U = U+.05*(noise2(u, B.Y, .3, seed+1)-.5)
    D = np.stack(np.broadcast_arrays(*[np.sqrt((U-a)**2+(W-b)**2) for a, b in pts])); o = np.sort(D, 0); i = np.argmin(D, 0); gap = o[1]-o[0]; t = s[0 if ax == 'x' else 2]/2; depth = t-.04-.26*np.random.default_rng(seed+1).random(15)[i]-.1*noise2(u, B.Y, .25, seed+2)
    B.paint(True, AIR); B.paint((np.abs(d) < np.maximum(depth-.25*(gap < .035), .2)), cracked_rock); w.put(B.o, B.a)
    # the doorway of old timbers just outside the box
    for sd in (-1, 1):
        for f in (-1, 1):
            q = f*(t+.05); hw = (s[2] if ax == 'x' else s[0])/2+.17; P = (lambda a, y: (p[0]+q, y, p[2]+a)) if ax == 'x' else (lambda a, y: (p[0]+a, y, p[2]+q))
            bar(w, P(sd*hw, lo[1]-.3), P(sd*hw, hi[1]+.1), .34, .34, seed=seed+sd)
            if sd > 0: bar(w, P(-hw-.45, hi[1]+.2), P(hw+.45, hi[1]+.2), .36, .38, seed=seed+4)

# ================================================================ outside: the bridge, the climb, the yard
YARD = 15.0
CLIMB = spline([(57.6, .7, 39.8), (60, 2.2, 39.6), (62.4, 3.8, 38.4), (65, 5.7, 36), (67.7, 7.5, 33.0), (69.1, 9.6, 28), (69.2, 11.8, 23.3), (69.6, 13.8, 18.6), (72.4, 15, 16)])
CAMP = (64.0, 29.4, 7.3); PAD2 = (70.6, 39.9, 7.2)
def yard_edge(X, Z):
    """Below 0 inside the yard."""
    dx = np.abs(X-76.2)-4.7; dz = np.abs(Z-22.6)-11.4; q = np.minimum(np.maximum(dx, dz), 0)+np.hypot(np.maximum(dx+2, 0), np.maximum(dz+2, 0))-2*((dx > -2)&(dz > -2)); q = np.where((dx > -2)&(dz > -2), np.hypot(dx+2, dz+2)-2, np.maximum(dx, dz))
    return q+.7*(noise2(X, Z, 3.1, 61)-.5)
WEST = spline([(34, 8.0, 37.4), (38.5, 6.0, 39.0), (43.2, 3.0, 39.9), (44.4, 3.0, 39.9)])
def new_height(X, Z):
    """Ground height after the miners' work (the natural ground where they did nothing) and how much is theirs."""
    H = ground(X, Z); h = H.copy(); near_ = np.zeros_like(h)
    for (x, z, y), r in ((CAMP, 3.2), (PAD2, 2.8)): m = smooth(r+2.4, r, np.hypot(X-x, Z-z)+(noise2(X, Z, 2, 62)-.5)); h = h*(1-m)+y*m; near_ = np.maximum(near_, m)
    d, y = near(X, Z, WEST); d = d+.6*(noise2(X, Z, 1.7, 63)-.5); m = smooth(5.0, 2.2, d)*(X > 34.2)*(X < 43.9); h = h*(1-m)+y*m; near_ = np.maximum(near_, m*(d < 2))
    d, y = near(X, Z, CLIMB); d = d+.6*(noise2(X, Z, 1.7, 63)-.5); m = smooth(4.6, 1.9, d); h = h*(1-m)+y*m; near_ = np.maximum(near_, smooth(2.5, 1.7, d))
    q = yard_edge(X, Z); h = np.where(q < 0, YARD, h); near_ = np.where(q < 0, 1, near_)
    p = (X > 80.4)&(X < 86); h = np.where(p&(q >= 0), np.maximum(h, 21.6*smooth(6.5, 3.5, np.abs(Z-22))), h); return H, h, near_, q
def land(w):
    for x0 in range(32, 88, 8):
        for z0 in range(8, 48, 8):
            if x0 == 48 or (x0 < 48 and z0 < 32): continue
            B = Brush((x0, -4, z0), (x0+8, 26, z0+8)); X, Z = B.X[:, 0, 0][:, None], B.Z[0, 0][None, :]; H, h, nr, q = new_height(X, Z)
            if np.abs(h-H).max() < .02: continue
            n = noise2(X, Z, 1.9, 41); n2 = noise2(X, Z, .45, 64); g = hash2(np.floor(X/V), np.floor(Z/V), 65); h = h+np.where(nr > .4, (n2-.5)*.07, (n2-.5)*.16); L = lambda a: np.broadcast_to(a[:, None, :], B.a.shape)
            Hs, hs = L(H), L(h); ch = L((np.abs(h-H) > .03)|(nr > .4)); f = np.clip(n*.55+n2*.2+g*.25, 0, .999)
            stones = hash2(np.floor(X/.34+n2*.4), np.floor(Z/.34+n*.4), 66) > .84; top = np.where(stones, pal(g, [stone_b, rock_a]), pal(f, PATH+DIRT)); top = np.where((nr < .5)&(n*.6+g*.4 > .42), pal(g, GRASS), top)
            top = np.where((q < 0)&(noise2(X, Z, 2.4, 67) > .66)&(g > .35), pal(g, COAL), top)
            lay = np.floor((B.Y+L(n)*.8)/.5); body = pal(np.clip(hash2(lay, np.floor((B.X-B.Z)/1.1+lay*.4), 12)*.7+L(g)*.3, 0, .999), [rock_d, rock_b, dirt_a, rock_a, dirt_b])
            B.paint(ch&(B.Y > hs)&(B.Y < Hs+1.2), AIR); B.paint(ch&(B.Y < hs)&(B.Y > np.minimum(Hs, hs)-.7), body); B.paint(ch&(B.Y < hs)&(B.Y > hs-.2), L(top)); w.put(B.o, B.a)
def clear_yard(w):
    """No tunnel roof may hang over the open yard."""
    B = Brush((70, YARD+.12, 10), (81.4, 22, 35)); q = yard_edge(B.X[:, 0, 0][:, None], B.Z[0, 0][None, :]); B.paint((q < 0)[:, None, :], AIR); w.put(B.o, B.a)
def yard_wall(w):
    """Timber cribbing that holds the yard up over the climb: posts, logs, stone between."""
    r = random.Random(4); zs = np.arange(13.5, 34.4, 1.9); pts = []
    for z in zs:
        xs = np.arange(68, 76, .05); q = yard_edge(xs[:, None], np.array([[z]]))[:, 0]; k = int(np.argmax(q < 0)); pts.append((float(xs[k])-.08, z))
    for (x, z) in pts:
        y = float(new_height(np.array([[x-.7]]), np.array([[z]]))[1][0, 0])
        if YARD-y > .8: bar(w, (x-.28, y-.6, z), (x+.02, YARD+r.uniform(.05, .5), z), .34, .34, seed=int(z*7))
    for (a, b), (c, d) in zip(pts, pts[1:]):
        y = float(new_height(np.array([[a-.7]]), np.array([[b]]))[1][0, 0])
        for k in range(int((YARD-y)/.42)+1):
            f = YARD-.15-k*.42; bar(w, (a+.12, f+r.gauss(0, .03), b-.15), (c+.12, f+r.gauss(0, .03), d+.15), .3, .36, seed=k*17+int(b*3), ids=[r.choice(WOOD), wood_dark, wood_wet])
def broken_bridge(w):
    """Four metres wide, one side still standing out over the water, the other fallen into a slope of slabs."""
    zc = 39.8; r = random.Random(8)
    for side, xs, xe in ((0, 42.4, 49.0), (1, 56.9, 61.6)):
        B = Brush((xs, -4, zc-2.9), (xe, 5.2, zc+2.9)); q = B.Z-zc; t = (B.X-43.6)/(48.8-43.6) if side == 0 else (60.4-B.X)/(60.4-57.2); y0 = 3.0 if side == 0 else 2.35; an = np.abs(q)
        cell = np.floor(B.X/.8+np.floor(q/.9)*.37); fall = y0-(y0-.0)*np.clip(t, 0, 1.2)**1.1+(hash2(cell, np.floor(q/.9), 5)-.5)*.16; edge = 46.9 if side == 0 else 58.6; jag = (noise2(B.Z, B.Y, .7, 6)-.5)*1.1
        stand = (q < -.55+jag*.35)&((B.X < edge+jag) if side == 0 else (B.X > edge+jag)); top = np.where(stand, 3.0 if side == 0 else np.maximum(3.0-.0*q, fall), fall); top = np.where(B.X > 60.2, np.minimum(top, 2.5), top)
        m = (an < 2.3)&(B.Y < top)&((np.abs(B.X-(xe if side else xs)) >= 0)); arch = stand&(((B.X-(49.3 if side == 0 else 56.0))/3.4)**2+((B.Y+.4)/2.75)**2 < 1); masonry(B, m&~arch, np.where(an > 2.1, B.X, B.X+B.Z), 3+side); s = hash2(cell, np.floor(q/.9), 7); B.paint(m&(B.Y > top-.13), pal(np.broadcast_to(s, B.a.shape), STONE)); B.paint(m&(B.Y > top-.13)&((B.X/.8-np.floor(B.X/.8) < .07)|(q/.9-np.floor(q/.9) < .06)), stone_gap)
        # parapets, broken off
        for sd in (-1, 1):
            lim = (46.3 if sd < 0 else 44.9) if side == 0 else (59.0 if sd < 0 else 59.9); base = 3.0 if side == 0 else np.where(B.X > 60.2, 2.5, 3.0); wal = (np.abs(q-sd*2.12) < .2)&(B.Y < base+.95+.12*np.sin(B.X*3)-(noise2(B.X, B.Y*0, .8, 9)*.9)*smooth(1.6, 0, np.abs(B.X-lim)))&(B.Y > -1)&((B.X < lim+jag) if side == 0 else (B.X > lim+jag)); masonry(B, wal, B.X, 21+sd)
        w.put(B.o, B.a)
        for sd in (-1, 1): stone_block(w, (43.0 if side == 0 else 61.0)-.42, zc+sd*2.2-.42, (43.0 if side == 0 else 61.0)+.42, zc+sd*2.2+.42, 1.4, 3.1, .1, 4+sd+side); lantern(w, 43.0 if side == 0 else 61.0, 4.5, zc+sd*2.2, lit=False)
    # the pier in the middle, drowned to the waist, and slabs in the water round it
    B = Brush((50.6, -4.5, 36.2), (55.2, 3.4, 39.4)); q = np.maximum(np.abs(B.X-52.9)-1.0, np.abs(B.Z-37.7)-.95); top = 2.0+1.6*(noise2(B.X, B.Z, .8, 4)-.5)-.5*(B.X-52.9)+.5*(38-B.Z); masonry(B, (q < 0)&(B.Y < top), B.X+B.Z, 31); masonry(B, (q < .3)&(B.Y < .5+.4*(noise2(B.X, B.Z, .5, 3)-.5)), B.X+B.Z, 32); w.put(B.o, B.a)
    for k, (x, y, z, a) in enumerate([(50.6, -.55, 42.9, .3), (54.6, -.4, 42.8, -.4), (55.8, -.6, 37.2, .5), (49.9, -.5, 37.4, -.2)]): bar(w, (x-1, y-.5+a, z-.3), (x+1, y+.5-a, z+.4), 1.5, .45, STONE, seed=k)
    boulders(w, [(62.6, 2.6, 42.6, .9), (59.7, .2, 42.9, .8), (45.3, .5, 43.2, .8), (46.2, -.3, 36.4, .9), (60.0, .6, 36.3, .8)], 3, ROCK)
def climb(w):
    """Log steps across the steep parts, a rail on the outer side, a cart that never made it."""
    s = 9.; r = random.Random(3)
    while s < length(CLIMB)-3:
        p, a = along(CLIMB, s); c, d = math.cos(math.radians(a+90)), math.sin(math.radians(a+90)); bar(w, (p[0]-c*1.7, p[1]+.0, p[2]-d*1.7), (p[0]+c*1.7, p[1]+.02, p[2]+d*1.7), .24, .22, seed=int(s*10)); s += r.uniform(1.2, 1.7)
    P = [along(CLIMB, q) for q in np.arange(14.6, length(CLIMB)-2.5, 1.9)]; Q = []
    for p, a in P: c, d = math.cos(math.radians(a-90)), math.sin(math.radians(a-90)); Q.append((p[0]+c*2.15, p[1], p[2]+d*2.15))
    for q in Q: bar(w, (q[0], q[1]-.6, q[2]), (q[0]+r.gauss(0, .06), q[1]+1.05, q[2]+r.gauss(0, .06)), .17, .17, seed=int(q[2]*9))
    for k, (p, q) in enumerate(zip(Q, Q[1:])):
        if k in (3, 6): continue
        for f in (.5, .92): bar(w, (p[0], p[1]+f, p[2]), (q[0], q[1]+f+r.gauss(0, .04), q[2]), .1, .12, seed=k)
def hut(w, x, y, z, hx, hz, h, yaw, seed, ridge='x'):
    """A miners' cabin: log walls that lean, one small window, a door, a stone chimney."""
    r = random.Random(seed); B = Brush((x-hx-.5, y-1.5, z-hz-.5), (x+hx+.5, y+h+2.2, z+hz+.5)); v = B.Y-y; lean = .05*v*(1 if seed % 2 else -1); dx, dz = np.abs(B.X-x-lean)-hx, np.abs(B.Z-z)-hz; d = np.maximum(dx, dz); u = np.where(dx > dz, B.Z, B.X); row = np.floor(v/.27); rnd = .05*np.cos((v/.27-row-.5)*3.0)
    rise = hx*.75 if ridge == 'z' else hz*.75; g = (1-np.abs(B.Z-z)/hz) if ridge == 'x' else (1-np.abs(B.X-x)/hx); topw = h+np.where((dx > dz) if ridge == 'x' else (dz > dx), np.clip(g, 0, 1)*rise, 0); m = (d < rnd)&(d > -.24)&(v < topw)
    n = hash2(row, np.floor(u/1.7+row*.4), seed); B.paint(m, pal(np.broadcast_to(np.clip(n*.7+hash2(np.floor(u/.2), row, 3)*.3, 0, .999), B.a.shape), [wood_b, wood_dark, wood_a, wood_wet])); B.paint(m&((v/.27-row) < .17), wood_dark); masonry(B, (d < .1)&(d > -.3)&(v < .35), u, seed)
    B.paint((d < -.24)&(v < h)&(v > 0), wood_dark)
    fx, fz = {0: (1, 0), 90: (0, 1), 180: (-1, 0), 270: (0, -1)}[yaw]; f = (B.X-x)*fx+(B.Z-z)*fz; q = (B.X-x)*fz+(B.Z-z)*fx; ho = hx if fx else hz; front = f > ho-.35
    B.paint(front&(d < .13)&(np.abs(q+.35) < .72)&(v < 2.2)&(v > -.1)&(d > -.3), wood_dark); B.paint(front&(d < .06)&(np.abs(q+.35) < .58)&(v < 2.05)&(v > 0)&(d > -.3), pal(np.broadcast_to(hash2(np.floor((q+9)/.2), 1, seed), B.a.shape), WOOD)); B.paint(front&(d < .1)&(np.abs(q-.0) < .05)&(np.abs(v-1) < .06)&(d > -.1), brass)
    if ho > 0: B.paint(front&(d < .12)&(d > -.1)&(np.abs(q-.95) < .42)&(np.abs(v-1.45) < .36), wood_dark); B.paint(front&(d < .06)&(d > -.1)&(np.abs(q-.95) < .3)&(np.abs(v-1.45) < .25)&(np.abs(q-.95) > .04), window_glow if seed == 8 else slate_c)
    w.put(B.o, B.a); roof(w, x+.05*h*(1 if seed % 2 else -1), z, y+h, hx, hz, rise, ridge, 'slate', .4, .16, seed)
    cx, cz = x-hx*.55*(1 if fx >= 0 else -1), z-hz*.5; stone_block(w, cx-.32, cz-.32, cx+.32, cz+.32, y+h, rise+.9, .05, seed)
def headframe(w):
    """The broken winding tower over the old shaft: two legs stand, one has snapped, the wheel hangs."""
    x, z = SH; y = YARD; T = 9.6; r = random.Random(2)
    # the collar and its grate: boards and iron over the drop, moonlight falls between them
    B = Brush((x-2.6, 12.2, z-2.6), (x+2.6, y+.5, z+2.6)); q = np.maximum(np.abs(B.X-x), np.abs(B.Z-z)); masonry(B, (q < 2.3)&(q > 1.55)&(B.Y < y+.34), np.where(np.abs(B.X-x) > np.abs(B.Z-z), B.Z, B.X), 7); B.paint((q < 1.55), AIR); g = np.floor((B.X-x)/V+800).astype(int) % 6; B.paint((q < 1.6)&(B.Y > y-.1)&(B.Y < y+.02)&((g < 2)|(np.abs(np.abs(B.Z-z)-.9) < .08)), iron); w.put(B.o, B.a)
    bar(w, (x-1.9, y+.12, z-.8), (x+1.8, y+.14, z-.45), .34, .1, seed=3); bar(w, (x-1.9, y+.12, z+.9), (x+1.9, y+.12, z+.5), .4, .1, seed=4)
    tops = {}
    for i, (sx, sz) in enumerate([(-1, -1), (1, -1), (1, 1), (-1, 1)]):
        a = np.array((x+sx*2.55, y-.5, z+sz*2.45)); b = np.array((x+sx*.85+.35, y+T, z+sz*.8)); tops[i] = (a, b)
        if i == 2: bar(w, a, a+(b-a)*.42, .42, .42, seed=i); bar(w, a+(b-a)*.40+[.25, 0, .15], a+(b-a)*.40+[1.7, -2.6, 2.0], .36, .36, seed=9)   # snapped
        else: bar(w, a, b, .44, .44, seed=i)
    P = lambda i, t: tops[i][0]+(tops[i][1]-tops[i][0])*t
    for t in (.3, .56, .8):
        for i, j in ((0, 1), (3, 0), (1, 2), (2, 3)):
            if 2 in (i, j) and t > .35: 
                if j == 3 or i == 1: k = 3 if j == 3 else 1; q = P(2, t); bar(w, P(k, t), P(k, t)+(q-P(k, t))*.45+[0, -.35, 0], .24, .26, seed=i+int(t*10))
                continue
            bar(w, P(i, t), P(j, t), .26, .28, seed=i+int(t*10))
    for i, j, a, b in ((0, 1, .3, .56), (1, 0, .56, .8), (3, 0, .3, .56), (0, 3, .56, .8), (0, 1, .04, .3), (0, 3, .04, .3)): bar(w, P(i, a), P(j, b), .18, .2, seed=i*3+j)
    bar(w, P(0, 1)+[-.9, 0, 0], P(1, 1)+[.9, 0, 0], .36, .4, seed=1); bar(w, P(3, 1)+[-.9, 0, 0], P(3, 1)+[1.5, -.25, .1], .36, .4, seed=6)
    # the wheel, half off its axle
    c = np.array((x+.4, y+T-.1, z+.1)); n = np.array((.16, .42, 1.)); n /= np.linalg.norm(n); B = Brush(c-2.1, c+2.1); X, Y, Z = B.X-c[0], B.Y-c[1], B.Z-c[2]; h = X*n[0]+Y*n[1]+Z*n[2]; d = np.sqrt(np.maximum(X*X+Y*Y+Z*Z-h*h, 0)); an = np.arctan2(Y, X)
    rim = (np.abs(d-1.72) < .15)&(np.abs(h) < .13)&~((an > -1.2)&(an < -.75)); B.paint(rim, pal(np.broadcast_to(hash2(np.floor(an*6), 1, 3), B.a.shape), [rust, iron, rust])); B.paint(rim&(np.abs(h) < .05)&(d > 1.78), 0); sp = np.abs(((an/6.2832*8) % 1)-.5)*d*6.2832/8; B.paint((d < 1.65)&(np.abs(h) < .06)&(sp > d*6.2832/16-.06), iron); B.paint((d < .26)&(np.abs(h) < .22), iron); w.put(B.o, B.a)
    bar(w, c-n*.9, c+n*.9, .16, .16, ids=[iron], rough=0); chain(w, x+.4, y+T-1.9, y+3.1, z+.2); B = Brush((x-.2, y+2.0, z-.4), (x+1, y+3.2, z+.8)); d = np.hypot(B.X-x-.4, B.Z-z-.2); B.paint((d < .46)&(d > .37)&(B.Y < y+2.95), pal(np.broadcast_to(hash2(np.floor(np.arctan2(B.Z-z-.2, B.X-x-.4)*3), 1, 2), B.a.shape), OLDWOOD)); B.paint((d < .46)&(B.Y < y+2.12), wood_dark); B.paint((np.abs(d-.44) < .06)&((np.abs(B.Y-y-2.25) < .05)|(np.abs(B.Y-y-2.8) < .05)), iron); w.put(B.o, B.a)
    # a light still burns up there: seen from the crossroads
    for o in (0, .34): lantern(w, x-1.75+o, y+T-1.15, z-.85+o, True); chain(w, x-1.75+o, y+T-.1, y+T-.65, z-.85+o)
    # the drum house
    bar(w, (x-2.2, y+.1, z+3.2), (x+2.2, y+.1, z+3.2), .3, .3, seed=11); B = Brush((x-1.5, y, z+2.5), (x+1.5, y+1.7, z+4.1)); d = np.hypot(B.Y-y-.85, B.Z-z-3.3); B.paint((d < .5)&(np.abs(B.X-x) < 1.1), pal(np.broadcast_to(np.floor((B.X+100)/.1) % 2*.5, B.a.shape), [rope, thatch_b])); B.paint((d < .75)&(np.abs(np.abs(B.X-x)-1.15) < .09), wood_b); B.paint((d < .13)&(np.abs(B.X-x) < 1.5), iron); w.put(B.o, B.a)
def mouth(w):
    """The great timber frame of the way in."""
    x, z, y = 80.3, 22, YARD; r = random.Random(1)
    for k, xx in enumerate((79.6, 81.0)):
        for sd in (-1, 1): bar(w, (xx, y-.5, z+sd*2.55), (xx+.1, y+4.4, z+sd*2.2), .56, .56, seed=k*3+sd); bar(w, (xx, y+3.0, z+sd*2.2), (xx, y+4.4, z+sd*1.15), .32, .32, seed=k+sd)
        bar(w, (xx, y+4.55, z-3.5), (xx, y+4.7, z+3.4), .6, .6, seed=k+20)
    bar(w, (79.4, y+5.15, z-2.8), (79.4, y+5.15, z+2.9), .5, .42, seed=31)
    for k in range(9): q = -3.3+k*.8; bar(w, (78.4, y+5.05+r.gauss(0, .03), z+q), (82.6, y+5.95, z+q), .7, .13, seed=40+k)          # a little roof of boards
    for sd in (-1, 1): bar(w, (78.6, y+4.95, z+sd*3.0), (79.6, y+3.5, z+sd*2.55), .22, .22, seed=50+sd); stone_block(w, 79.0, z+sd*3.35-.55, 80.4, z+sd*3.35+.55, y-.2, 1.5, .15, 9+sd)
    # name board with a carved lamp
    B = Brush((79.0, y+4.25, z-1.5), (79.32, y+5.0, z+1.5)); e = (np.abs(B.Z-z) < 1.42+.05*np.sin(B.Y*30))&(np.abs(B.Y-y-4.62) < .33); B.paint(e, pal(np.broadcast_to(hash2(np.floor(B.Y/.12), np.floor(B.Z/.9), 3), B.a.shape), [wood_c, wood_a])); u = (B.Z-z)/.31; k = np.floor(u+4); f = u+4-k; s = hash2(k*3+np.floor(f*3), np.floor((B.Y-y-4.4)/.11), 5) > .38; B.paint(e&(B.X < 79.1)&(np.abs(B.Z-z) < 1.2)&(np.abs(B.Y-y-4.62) < .2)&(f > .14)&(f < .86)&s, brass); w.put(B.o, B.a)
    lantern(w, 78.75, y+3.6, z-1.5, lit=False, ch=y+5); lantern(w, 78.75, y+3.6, z+1.5, lit=True, ch=y+5)
    boulders(w, [(81.2, y+.1, 26.3, 1.4), (80.9, y+.1, 17.6, 1.5), (82.2, y+4.7, 25.0, 1.3), (82.5, y+5.0, 19.3, 1.4), (80.6, y+.0, 27.9, .8)], 40, ROCK)
def yard(w):
    y = YARD; rails(w, spline([(74.2, y, 14.6), (74.6, y, 18.0), (76.6, y, 21.2), (80, y, 22)]), 0, seed=2); cart(w, 74.45, y+.24, 16.9, 80, 'ore', 3); cart(w, 73.4, y+.1, 20.6, 20, None, 4, roll=62)
    heap(w, 72.6, y-.1, 13.2, 2.0, 1.7, 5, ROCK+[ochre_b], lump=.34); heap(w, 78.3, y-.1, 13.0, 2.3, 2.3, 6, [deep_d, ochre_b, rock_b, rock_d], lump=.38); heap(w, 73.0, y-.1, 27.6, 1.2, .8, 7, COAL)
    hut(w, 77.6, y, 17.3, 1.35, 1.5, 2.4, 180, 5, 'z')
    for x, z, s in ((79.3, 24.9, 1), (78.7, 25.6, .85), (72.6, 23.6, 1), (76.0, 15.2, .9)): barrel(w, x, y, z, s, int(z*7))
    crate(w, 73.0, y, 24.9, .85, 1); crate(w, 73.1, y+.85, 24.8, .6, 2); crate(w, 72.7, y, 25.9, .7, 3)
    for k in range(6): bar(w, (74.0+k*.05, y+.15+(k//3)*.3, 32.0+.33*(k % 3)), (77.4, y+.15+(k//3)*.3, 32.4+.33*(k % 3)), .3, .28, seed=70+k)    # pit props, stacked
    r = random.Random(9)
    for a, b in (((72.0, 22.5), (72.2, 29.5)), ((72.4, 30.5), (76.5, 33.2))): fence(w, [a, b], 1.0, int(a[1]), lambda x, z: YARD)
    capsule(w, (79.1, y, 20.0), (79.45, y+1.5, 19.6), .035, .035, wood_c); bar(w, (79.2, y+1.45, 19.3), (79.7, y+1.5, 19.85), .08, .1, ids=[iron])                                     # a pick against the frame
    # spoil below the yard, on the hill's flank
    for x, z, rr, hh, s in ((66.0, 20.4, 2.6, 2.2, 11), (70.5, 9.6, 3.2, 2.6, 12), (74.5, 37.4, 2.8, 1.9, 13)): heap(w, x, float(ground(x, z))-.4, z, rr, hh, s, [rock_d, ochre_b, rock_b, dirt_a], lump=.4)
def camp(w):
    x, z, y = CAMP; hut(w, 63.9, y, 26.0, 1.7, 1.45, 2.3, 90, 8, 'x'); hut(w, 71.3, 7.2, 41.4, 1.9, 1.6, 2.4, 180, 11, 'z')
    fx, fz = 64.3, 30.6
    for k in range(9): a = k*.7; boulder(w, fx+math.cos(a)*.62, y+.02, fz+math.sin(a)*.62, .2, 60+k, ROCK)
    heap(w, fx, y-.05, fz, .5, .16, 3, [coal_a, stone_b, coal_b], lump=.1)
    for a in (.4, 2.4, 4.5): bar(w, (fx+math.cos(a)*.5, y+.08, fz+math.sin(a)*.5), (fx-math.cos(a)*.1, y+.3, fz-math.sin(a)*.1), .13, .13, ids=[coal_a, wood_dark], seed=int(a*9))
    for a, b in (((62.6, 31.5), (63.4, 32.5)), ((62.7, 29.2), (62.8, 30.7))): bar(w, (a[0], y+.2, a[1]), (b[0], y+.2, b[1]), .42, .4, seed=int(b[1]*5))                                 # log seats
    for s in (-1, 1): bar(w, (fx+s*.95, y-.2, fz+.1*s), (fx+s*.9, y+1.25, fz), .09, .09, seed=s+3)
    bar(w, (fx-1.05, y+1.2, fz), (fx+1.05, y+1.22, fz), .08, .08); chain(w, fx, y+1.2, y+.85, fz); B = Brush((fx-.3, y+.4, fz-.3), (fx+.3, y+.95, fz+.3)); d = np.hypot(B.X-fx, B.Z-fz); B.paint((d < .22)&(d > .15)&(B.Y < y+.86), iron); B.paint((d < .22)&(B.Y < y+.52), iron); w.put(B.o, B.a)
    barrel(w, 66.6, y, 26.5, .9, 3); crate(w, 62.4, y-.1, 27.6, .7, 4); cart(w, 68.9, 7.2, 38.1, 60, 'coal', 9); lantern(w, 62.55, y+1.75, 27.9, True); bar(w, (62.55, y+2.35, 27.2), (62.55, y+2.35, 28.05), .08, .08)
    for a in range(5): bar(w, (61.9, y+.1+.0*a, 28.6+a*.2), (63.0, y+.16, 28.5+a*.22), .16, .16, seed=a+80)

# ================================================================ inside
def wcrystals(w, c, an, dy=0, s=1., n=6, seed=0, tilt=.35):
    """A cluster growing from the wall seen from c in direction an."""
    p = wall(c, an); a = math.radians(an); crystals(w, (p[0], p[1]+dy, p[2]), (-math.cos(a), tilt, -math.sin(a)), s, n, seed)
def croots(w, x, y, z, L=2., n=4, seed=0):
    t = ceiling(x, y, z)
    if t: roots(w, x, t, z, min(L, max(.5, t-y-1.2)), n, seed)
def clamp(w, x, y, z, up=2.4, lit=True):
    """A lantern on a chain from the roof, `up` metres above y."""
    t = ceiling(x, y, z); lantern(w, x, y+up, z, lit, ch=(t or y+up+1)+.2)
def way_in(w):
    P = CAVE['way in'].P; frames(w, 'way in', 7.2, 19, 3.3, 1, lamps=(0, 1, 3)); rails(w, P, 2.5, 18.5, 3); croots(w, 84.2, 16, 22.4, 1.3, 3, 4); croots(w, 88.4, 13, 20.4, 1.4, 3, 5); rubble(w, 87.5, 12.2, 23.4, .7, 7, 3)
def first_hall(w):
    y = 10; rails(w, spline([(95, y, 22), (100, y, 22.4), (104, y, 22.8), (108, y, 23)]), 0, seed=5); cart(w, 101.6, y+.25, 22.6, 4, 'crystal', 7); cart(w, 104.8, y+.1, 18.8, 40, 'ore', 8, roll=70)
    drips(w, (101, 22), 8, 7.4, 12, 22, 5)
    # two great props with braces to the roof
    for x, z in ((98.6, 18.4), (103.8, 26.4)):
        t = ceiling(x, 12, z); bar(w, (x, y-.3, z), (x+.1, t+.3, z), .46, .46, seed=int(x)); bar(w, (x-1.6, t-.2, z), (x+1.6, t-.1, z), .4, .4, seed=int(x)+1)
        for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)): bar(w, (x, t-1.7, z), (x+a*1.2, t-.2, z+b*1.2), .2, .2, seed=a+b*2)
        lantern(w, x+.42, y+2.3, z, x < 100); bar(w, (x, y+3.0, z), (x+.6, y+3.0, z), .1, .1); chain(w, x+.42, y+3.0, y+2.75, z)
    for x, z, k in ((95.6, 27.0, 2), (106.5, 27.6, 1), (107.3, 18.0, 2)):
        for q in range(k): crate(w, x+q*.95, y, z+q*.2, .85, k+q)
    barrel(w, 94.9, y, 25.9, 1, 1); barrel(w, 105.6, y, 28.3, 1, 2); barrel(w, 106.9, y, 19.2, .9, 3)
    wcrystals(w, (101, 11.2, 22), 312, 0, 1.0, 7, 3); wcrystals(w, (101, 13.5, 22), 60, 0, .8, 6, 4); wcrystals(w, (101, 14.6, 22), 200, 0, .6, 5, 5)
    croots(w, 97.5, 12, 24.8, 2.2, 5, 6); croots(w, 103, 12, 19, 2.6, 5, 7); croots(w, 106, 12, 24.5, 1.6, 4, 8); rubble(w, 101.5, y, 15.4, 1.4, 12, 6); rubble(w, 100.7, y, 29.3, .8, 8, 7, [cracked_rock, deep_b, deep_a]); heap(w, 105.0, y-.1, 15.8, 1.3, 1.0, 9, [ochre_a, deep_b, deep_c, ochre_b])
    # boards half across the way to the nook
    bar(w, (96.0, y-.1, 15.2), (96.3, y+2.7, 15.4), .32, .1, seed=1); bar(w, (95.6, y+2.1, 15.0), (96.1, y+1.9, 17.6), .28, .08, seed=2)
    wcrystals(w, (92.9, 11.2, 14.9), 170, 0, .5, 4, 9)
def down(w):
    P = CAVE['down'].P; frames(w, 'down', 2.4, 21, 3.6, 2, lamps=(2,)); rails(w, P, 1, 19, 6, broken=.16); wcrystals(w, (113.5, 10, 25.4), 60, 0, .6, 5, 11); wcrystals(w, (119.4, 7.4, 35.5), 200, 0, .7, 5, 12); croots(w, 117, 8.6, 29.6, 1.4, 4, 13); croots(w, 119.3, 7, 38, 1.4, 4, 14)
def flooded(w):
    wl = 4.4
    # landings of boards on piles, the middle one half drowned
    for x0, z0, x1, z1, s in ((114.4, 42.0, 116.8, 45.9, 1), (91.5, 41.9, 94.0, 45.5, 2), (102.2, 42.4, 105.5, 45.4, 3)):
        planks(w, x0, z0, x1, z1, 5.06, 'x', .13, s, OLDWOOD, worn=.08)
        for x in (x0+.2, x1-.2):
            for z in (z0+.2, z1-.2): bar(w, (x, 1, z), (x, 5.0+(.9 if (x, s) in ((x0+.2, 1), (x1-.2, 2)) else .0), z), .24, .24, seed=int(x+z), ids=[wood_wet, wood_dark])
    lantern(w, 114.6, 5.9, 42.2, True); lantern(w, 93.8, 5.9, 45.3, True); cart(w, 104.4, 5.0, 45.9, 25, 'ore', 12, roll=35); barrel(w, 102.9, 5.05, 42.9, .9, 5)
    # drowned props, chains, crystals under and over the water
    for k, (x, z, t) in enumerate(((112.3, 48.0, .12), (110.0, 42.2, -.1), (107.9, 47.4, .2), (100.0, 41.0, .1), (97.0, 48.2, -.15), (95.4, 41.4, .1))):
        c = ceiling(x, 5.2, z)
        if c: bar(w, (x, 1, z), (x+t*4, c+.2 if k % 3 else 6.3, z+t), .3, .3, seed=k, ids=[wood_wet, wood_dark, wood_b])
    for an, y, s, k in ((290, 6.2, 1.0, 1), (75, 7.2, .8, 2)): wcrystals(w, (110, y, 45), an, 0, s, 6, 20+k)
    for an, y, s, k in ((265, 6.6, .9, 3), (120, 4.6, 1.0, 4)): wcrystals(w, (97.5, y, 45), an, 0, s, 7, 20+k)
    for x, z in ((111, 45), (99.3, 44.2), (107.6, 44.5)): croots(w, x, 6, z, 2.4, 5, int(x))
    clamp(w, 104.2, 5, 44.0, 2.9); drips(w, (105, 44.8), 12, 3.4, 6, 26, 8, (.4, 1.5), .0)
    for x, z in ((108.8, 44.0), (98, 46.3)): t = ceiling(x, 6, z); chain(w, x, t+.1, 5.4, z)
    for x, z, s in ((115.8, 47.2, 1.0), (92.3, 47.0, .8), (105.8, 41.2, .8)): boulder(w, x, 4.4, z, s, int(x), DEEP)
    wcrystals(w, (99.6, 6, 51), 100, 0, .8, 6, 31); wcrystals(w, (99.6, 5.6, 51), 20, 0, .5, 4, 32)
def bulkhead(w, x, z, y, half, top, seed=1):
    """A stone wall across a tunnel with an opening for the door (2.6 wide, 3 high)."""
    B = Brush((x-half, y-.4, z-.36), (x+half, top, z+.36)); e = field(B.X, B.Y, B.Z); o = (np.abs(B.X-x) < 1.3)&(B.Y < y+3.0)&(B.Y > y-.02); m = (e < .35)&~o; masonry(B, m, B.X, seed); w.put(B.o, B.a)
    for f in (-.36, .36):
        for sd in (-1, 1): bar(w, (x+sd*1.44, y-.2, z+f), (x+sd*1.44, y+3.1, z+f), .3, .24, seed=sd+5)
        bar(w, (x-1.9, y+3.17, z+f), (x+1.9, y+3.17, z+f), .24, .34, seed=8)
def plinth(w, x, y, z, r=.55, h=.0): B = Brush((x-1, y-.7, z-1), (x+1, y+.12, z+1)); d = np.hypot(B.X-x, B.Z-z); masonry(B, (d < r)&(B.Y < y), np.arctan2(B.Z-z, B.X-x)*r, int(x*3+z), .28, moss=False); w.put(B.o, B.a)
LEDGE = (95.0, 5.3, 33.6)       # where the third brazier stands
DOOR = (90.2, 3.5, 23.6)
def lamp_room(w):
    frames(w, 'to the lamp room', 1.5, 7.5, 3, 4, lamps=(0,)); bulkhead(w, DOOR[0], DOOR[2], DOOR[1], 3.0, 8.4)
    x, y, z = LEDGE; stone_block(w, x-.9, z-.9, x+1.9, z+1.0, 2.8, y-2.8, .25, 6, [deep_a, deep_b, rock_a, ochre_b], .5); boulders(w, [(x-1.1, 3.3, z+.9, .7), (x-.9, 3.3, z-1.2, .8), (x+.2, 3.4, z-1.6, .9)], 77); 
    for p in PUZZLE: plinth(w, *p)
    # shelves of dead lamps on the wall: here the miners took their light
    for k, a in enumerate((150, 178, 205)):
        p = wall((90.6, 4.8, 31), a); c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        for h in (4.4, 5.3): b = (p[0]-c*.25, h, p[2]-s*.25); bar(w, (b[0]-s*1.0, h, b[2]+c*1.0), (b[0]+s*1.0, h, b[2]-c*1.0), .42, .09, seed=k); [lantern(w, b[0]+s*q, h+.05, b[2]-c*q, lit=(k == 1 and q == 0 and h > 5)) for q in (-.65, 0, .62)]
    t = ceiling(90.6, 5, 31); bar(w, (84.6, t-.45, 31), (96.6, t-.4, 31), .4, .42, seed=4); clamp(w, 90.0, 3.5, 31, 2.6)
    croots(w, 93, 5, 28, 1.3, 4, 3); croots(w, 87.5, 5, 34.2, 1.4, 4, 4); wcrystals(w, (90.6, 5.2, 31), 320, 0, .7, 6, 5); crate(w, 86.6, 3.5, 28.2, .8, 6); barrel(w, 87.5, 3.5, 27.5, .9, 7); heap(w, 94.0, 3.4, 28.8, 1.0, .7, 8, COAL)
    # table of the lamp keeper
    bar(w, (88.6, 4.35, 32.6), (90.8, 4.35, 33.4), .9, .09, seed=2); [bar(w, (a, 3.4, b), (a, 4.35, b), .1, .1) for a, b in ((88.8, 32.4), (88.6, 32.9), (90.6, 33.6), (90.8, 33.1))]
    frames(w, 'door way', 6.8, 22, 3.8, 6, lamps=(1, 3)); wcrystals(w, (91.6, 5, 17), 20, 0, .7, 5, 8); wcrystals(w, (94.5, 5, 11.6), 150, 0, .6, 5, 9)
def cavern(w):
    # high way
    plank_bridge(w, (100.4, 4.02, 6.0), (108.9, 4.02, 3.1), 2.2, .3, 3, lamps=((.33, -1),)); plank_bridge(w, (113.0, 4.02, 1.7), (122.6, 4.02, 2.6), 2.2, .42, 4, miss=((4.3, 5.8),), lamps=((.8, 1),))
    # low way: from the south shore to the island, and on to the west shore
    plank_bridge(w, (107.6, -5.96, 10.2), (109.8, -5.96, 7.2), 2.4, .06, 5, posts=True); plank_bridge(w, (105.4, -5.96, -.2), (101.7, -5.96, -3.0), 2.2, .12, 6)
    # the pillar: ladder of old beams, ropes, lights to be seen from the high way
    for k in range(5): a = 1.1+k*1.25; bar(w, (111+math.cos(a)*2.2, -6.4, 2+math.sin(a)*2.2), (111+math.cos(a)*3.0, -1.6+(k % 2)*1.2, 2+math.sin(a)*3.0), .28, .28, seed=k)
    for a, y, s in ((.6, -4.2, 1.0), (2.6, -1.0, .9), (4.4, -4.6, 1.2), (5.3, -.4, .8), (3.5, -.2, .7)): crystals(w, (111+math.cos(a)*2.7, y, 2+math.sin(a)*2.7), (math.cos(a), .4, math.sin(a)), s, 7, int(a*9))
    # a hoist on the island, its hook over the lake
    x, y, z = 114.8, -6, 5.2
    for a, b in (((x-1, y-.2, z), (x+.3, y+4.4, z)), ((x+1.2, y-.2, z-.4), (x+.4, y+4.4, z)), ((x+.2, y+4.3, z-1.2), (x+.6, y+4.6, z+3.1))): bar(w, a, b, .26, .26, seed=int(a[0]*9))
    chain(w, x+.58, y+4.5, -9.6, z+2.9); barrel(w, 113.6, y, 6.0, .9, 4); crate(w, 107.0, y, -.4, .8, 5); crate(w, 106.9, y, .6, .6, 6)
    # crystal gardens on the walls and in the lake
    for k, (an, yy, s) in enumerate(((20, -3, 1.8), (55, 1, 1.4), (100, -1, 1.3), (128, 6, 1.4), (160, 0, 1.5), (208, 5, 1.6), (232, -2, 1.7), (318, -5, 2.0), (340, 3, 1.5), (292, 8, 1.3), (75, 8, 1.3), (250, 9, 1.2))): wcrystals(w, (C0[0], yy, C0[1]), an, 0, s, 9, 40+k)
    for k, (x, z, s) in enumerate(((118.5, -5.5, 2.2), (104, 4.6, 1.8), (120.5, 9.2, 2.0), (106, -5.8, 1.6))): crystals(w, (x, -12.6, z), (.1, 1, .1), s, 9, 60+k)
    for k, (x, z, L) in enumerate(((106, 7, 4.5), (117, 6, 5), (113, -4, 4), (103, 0, 3.5), (119, -2, 4), (109, 9, 3.5))): croots(w, x, 5, z, L, 7, 70+k)
    drips(w, C0, 14, 12, 6, 34, 9, (1, 4), .2)
    for x, z, y1 in ((107, 0, -3.4), (116.5, 8, -2.5), (118, -6, -8)): chain(w, x, ceiling(x, 6, z)+.1, y1, z)
    fall(w); posts = [(98.6, 4, 9.6), (124.4, 4, 6.9)]
    for k, (x, y, z) in enumerate(posts): bar(w, (x, y-.4, z), (x, y+2.7, z), .22, .22, seed=k); bar(w, (x, y+2.6, z), (x+.8, y+2.6, z), .14, .14); lantern(w, x+.7, y+1.9, z, True); chain(w, x+.7, y+2.6, y+2.35, z)
    clamp(w, 107.0, -6, 13.2, 2.6); lantern(w, 105.6, -4.7, -1.6); bar(w, (105.6, -6.4, -1.6), (105.6, -4.7, -1.6), .2, .2)
    boulders(w, [(103.4, -6.2, 11.6, 1.0), (111.8, -6.3, 12.2, 1.2), (98.3, -6.2, -8.4, 1.1), (124.8, 3.9, -1.0, 1.0), (98.6, 3.9, 4.2, .8)], 50)
def fall(w):
    """The waterfall: out of a cleft high in the north wall, over the narrow ledge, into the lake."""
    x = 112.6; p = wall((x, 7.0, C0[1]), 270); zt = p[2]; zb = -7.6; B = Brush((x-2.6, -11.6, min(zt, -12)-1.2), (x+2.6, 9.4, -5.2)); t = np.clip((7.6-B.Y)/7, 0, 1.6); z = zt+.1+(zb-zt)*np.sqrt(np.clip(t, 0, 1)); hw = 1.35+.35*t+.18*np.sin(B.Y*1.3)+.25*(noise2(B.X*0, B.Y, 1.4, 3)-.5)
    st = noise2(B.X*3+np.sin(B.Y*.6)*.5, B.Y*.32+B.Z*0, .55, 5); th = .13+.22*st; hole = (noise2(B.X, B.Y*.30, .42, 7) > .74)&(B.Y < 4)
    B.paint((np.abs(B.X-x) < hw)&(np.abs(B.Z-z) < th)&(B.Y < 7.6)&(B.Y > -11.2)&~hole, pal(np.broadcast_to(np.clip(st*1.25-.12+.2*(hash2(np.floor(B.X/V), np.floor(B.Y/.3), 4)-.5), 0, .999), B.a.shape), [fall_b, fall_a, fall_a, foam]))
    B.paint((np.abs(B.X-x) < 1.5)&(B.Y > 7.0)&(B.Y < 7.65)&(B.Z < zt+.35)&(B.Z > zt-1.6), fall_a); B.paint((np.abs(B.X-x) < 1.5)&(B.Y > 7.65)&(B.Y < 9-.6*(B.X-x)**2*.5)&(B.Z < zt+.6)&(B.Z > zt-1.6), AIR); w.put(B.o, B.a)
    B = Brush((x-3.4, -11.4, zb-2), (x+3.4, -9.9, zb+3)); d = np.hypot((B.X-x)/1.35, B.Z-zb-.3); n = noise2(B.X, B.Z, .4, 8); B.paint((B.Y < -11+.75*np.clip(1-d/1.5, 0, 1)*(.4+n))&(d < 1.7), pal(np.broadcast_to(np.clip(n, 0, .999), B.a.shape), [fall_a, foam, foam])); B.paint((np.abs(B.Y+11) < .05)&(d < 2.5)&(np.abs((d*2.2+n*.8) % 1-.5) < .13), foam); w.put(B.o, B.a)
def ore_ramp(w):
    P = CAVE['ore ramp'].P; frames(w, 'ore ramp', 5.6, 33, 3.4, 8, lamps=(1, 4, 7)); rails(w, P, 3.5, 34, 9, broken=.03); cart(w, *(lambda p: (p[0], p[1]+.24, p[2]))(along(P, 6.2)[0]), along(P, 6.2)[1], 'coal', 1)
    p, a = along(P, 31.5); cart(w, p[0]+.9, p[1]+.1, p[2]+1.1, a+50, None, 2, roll=80); rubble(w, p[0]+1.2, p[1], p[2]+1.2, .9, 9, 4)
    # the nook: boards nailed over most of it
    for k in range(2): bar(w, (136.5+k*.05, .5, 13.3+k*.4), (136.6, 3.4, 13.2+k*.43), .34, .09, seed=k)
    bar(w, (136.4, 2.75, 12.7), (136.45, 2.9, 16.6), .1, .24, seed=5); wcrystals(w, (138.3, 2, 14.4), 330, 0, .6, 5, 6)
    for x, y, z in ((134, 1.6, 12.5), (133.4, -1, 21.5)): croots(w, x, y+.6, z, 1.3, 4, int(z))
    wcrystals(w, (134.4, 1.2, 17.6), 180, 0, .8, 6, 7); wcrystals(w, (131, -2, 25.5), 60, 0, .7, 5, 8)
def husk_hall(w):
    y = -4; drips(w, (121, 32), 8, 7.4, -2, 24, 12); P = spline([(127, y, 29.5), (122, y, 31), (116, y, 32.2), (111, -4.6, 31.6), (107, -5, 31.4), (103, -5, 30.6)]); rails(w, P, 0, seed=12, broken=.12)
    for x, z in ((117.4, 28.0), (124.6, 35.6)):
        t = ceiling(x, -2, z); bar(w, (x, y-.3, z), (x-.1, t+.3, z), .44, .44, seed=int(x)); bar(w, (x-1.4, t-.2, z), (x+1.4, t-.15, z), .38, .38, seed=int(x)+1); [bar(w, (x, t-1.6, z), (x+a*1.1, t-.2, z), .2, .2) for a in (-1, 1)]; lantern(w, x+.4, y+2.2, z, True); bar(w, (x, y+2.9, z), (x+.5, y+2.9, z), .1, .1); chain(w, x+.4, y+2.9, y+2.7, z)
    clamp(w, 121.4, y, 30.2, 3.0); clamp(w, 117.0, y, 34.6, 3.0)
    # carts in a line, a wreck
    cart(w, 119.0, y+.1, 37.0, 10, 'ore', 13); cart(w, 121.0, y+.1, 37.4, 12, None, 14); cart(w, 124.0, y+.05, 27.0, 70, 'ore', 15, roll=50); heap(w, 114.9, y-.1, 36.0, 1.6, 1.3, 16, [ochre_a, deep_b, deep_c]); heap(w, 127.2, y-.1, 34.6, 1.5, 1.2, 17, COAL)
    wcrystals(w, (121, -1.5, 32), 110, 0, 1.2, 8, 18); wcrystals(w, (121, 0, 32), 250, 0, 1.0, 7, 19); wcrystals(w, (121, -3, 32), 20, 0, 1.0, 7, 20)
    for x, z in ((119, 30), (124, 31), (121, 36)): croots(w, x, -2, z, 2, 5, int(x))
    for x, z in ((120.6, 33.4), (116.3, 34)): t = ceiling(x, -2, z); chain(w, x, t+.1, -.6, z)
def sorting_hall(w):
    y = -5; drips(w, (103, 31), 8, 7, -3, 18, 13)
    # the sorting floor: two raised decks where spitters stand, a chute, heaps
    for x0, z0, x1, z1 in ((96.0, 26.2, 99.2, 29.4), (100.8, 35.2, 104.6, 37.8)):
        planks(w, x0, z0, x1, z1, y+1.5, 'x', .16, int(x0), OLDWOOD, worn=.04)
        for x in (x0+.2, x1-.2):
            for z in (z0+.2, z1-.2): bar(w, (x, y-.3, z), (x, y+1.4, z), .28, .28, seed=int(x+z))
        bar(w, (x0, y+1.28, z0+.15), (x1, y+1.28, z0+.15), .2, .24); bar(w, (x0, y+1.28, z1-.15), (x1, y+1.28, z1-.15), .2, .24)
    for k in range(5): bar(w, (99.3+k*.42, y+1.3-k*.3, 26.9), (99.3+k*.42, y+1.3-k*.3, 28.7), .42, .12, seed=k)          # steps up
    for k in range(5): bar(w, (101.8, y+1.3-k*.3, 35.0-k*.42), (103.6, y+1.3-k*.3, 35.0-k*.42), .42, .12, seed=k+9, up=(0, 1, 0))
    heap(w, 107.6, y-.1, 36.0, 1.7, 1.4, 21, COAL); heap(w, 108.4, y-.1, 27.0, 1.5, 1.2, 22, [ochre_a, deep_c, deep_b, crystal_deep]); heap(w, 96.6, y-.1, 33.6, 1.7, 1.6, 23, COAL); cart(w, 104.4, y+.24, 30.8, 8, 'coal', 24); crate(w, 98.2, y+1.5, 26.8, .7, 5); barrel(w, 101.3, y+1.5, 37.2, .9, 6)
    wcrystals(w, (103, -2.5, 31), 160, 0, 1.0, 7, 25); wcrystals(w, (103, -1.5, 31), 40, 0, .9, 7, 26); wcrystals(w, (103, -2, 31), 300, 0, .8, 6, 27)
    clamp(w, 103.4, y, 30.4, 3.0); clamp(w, 107.0, y, 33.4, 2.8); clamp(w, 100.0, y, 34.0, 2.8); clamp(w, 98.0, y+1.5, 28.2, 2.4); croots(w, 106, -3, 33, 2, 5, 4); croots(w, 99.6, -3, 33.4, 1.8, 5, 5)
    frames(w, 'low neck', 1.6, 6, 3, 14, lamps=(0,)); frames(w, 'to the lake', 1.5, 15, 3.6, 15, lamps=(1, 3)); wcrystals(w, (103.4, -4.4, 20.4), 0, 0, .7, 6, 28); wcrystals(w, (104.6, -4.2, 16.4), 200, 0, .7, 6, 29); croots(w, 103.3, -4, 22, 1.2, 4, 6)
def last_way(w):
    frames(w, 'last way', 3.2, 26, 3.7, 16, lamps=(0, 2, 4, 5), ); rails(w, CAVE['last way'].P, 8, 26, 17, broken=.2); wcrystals(w, (95, -4.6, -6.3), 250, 0, .7, 5, 30); heap(w, 88.8, -6.1, -13.6, 1.1, .8, 31, COAL, .3); heap(w, 90.6, -6.1, -9.2, .9, .6, 32, COAL); barrel(w, 85.0, -6, -13.2, .9, 7)
    rubble(w, 82.2, -6, -10.4, .8, 8, 33, BURNT); crate(w, 91.9, -6, -12.4, .8, 8)
def furnace_hall(w):
    x0, z0 = 83.5, 6; y = -6; drips(w, (x0, z0), 9.6, 9.4, -2, 26, 15, (.5, 1.8), .25, ids=BURNT)
    # the great furnace in the west wall: a bottle of brick bound with iron, its mouth full of embers
    cx, cz = 74.9, 6; B = Brush((cx-3.4, y-.4, cz-3.4), (cx+3.6, 5.4, cz+3.4)); d = np.hypot(B.X-cx, B.Z-cz); h = B.Y-y; R = 2.95-1.55*smooth(2.6, 7.2, h)+.12*np.sin(h*2.1); an = np.arctan2(B.Z-cz, B.X-cx); m = d < R+.07*(noise2(an*3, B.Y, .6, 4)-.5); masonry(B, m, an*2.4, 41, .24, BRICK, moss=False); soot_ = noise2(an*2, B.Y, 1.2, 9)*.6+hash2(np.floor(an*30), np.floor(B.Y/V), 2)*.4 > .62; B.paint(m&soot_, pal(np.broadcast_to(np.clip(noise2(an*9, B.Y, .2, 3), 0, .999), B.a.shape), [burnt_b, coal_b]))
    for k in (.35, 2.95, 4.5, 6.3): B.paint((d < R+.13)&(d > R-.2)&(np.abs(h-k) < .13), iron)
    q = B.Z-cz; arch = (np.abs(q) < 1.05)&(h < 1.35+np.sqrt(np.clip(1.05**2-q*q, 0, 9)))&(h > .45); B.paint((d < R+.18)&(B.X > cx+1)&(np.abs(q) < 1.4)&(h < 1.35+np.sqrt(np.clip(1.4**2-q*q, 0, 9)))&~arch&(h > -.2), stone_gap); B.paint(arch&(B.X > cx+.4), AIR); n = noise3(B.X, B.Y, B.Z, .3, 6); B.paint(arch&(B.X > cx-.2)&(B.X < cx+2.5)&(h < .95+.5*(n-.3)+.35*(cx+1.5-B.X)), pal(np.clip(n*1.2-.1, 0, .999), [ember, lamp_glow, lamp_glow, ember, ember_low])); B.paint((np.abs(B.X-cx-2.6) < .06)&arch&((np.floor(q/.1+90) % 4) == 0)&(h < 1.0), iron); w.put(B.o, B.a)
    for sd in (-1, 1): bar(w, (cx+1.6, y+3.5, cz+sd*2.2), (cx+1.0, y+9.8, cz+sd*3.6), .5, .5, ids=[iron, rust], seed=sd)
    # coal heaps round the rim, some still burning; cinders on the floor
    for k, (a, r, s, hh, hot) in enumerate(((28, 9.3, 1.9, 1.7, .5), (58, 9.6, 1.6, 1.2, .0), (122, 9.4, 1.7, 1.4, .5), (150, 9.5, 1.5, 1.2, 0), (212, 9.5, 1.6, 1.3, .4), (238, 9.4, 1.7, 1.5, 0), (305, 9.6, 1.7, 1.3, .5), (335, 9.4, 1.9, 1.8, 0), (2, 9.8, 1.4, 1.1, .4))): a = math.radians(a); heap(w, x0+math.cos(a)*r, y-.1, z0+math.sin(a)*r*.96, s, hh, 100+k, COAL, hot, .32)
    for k, a in enumerate((44, 136, 224, 318)):                                                              # four leaning buttresses of timber
        a = math.radians(a); p = (x0+math.cos(a)*9.0, y-.3, z0+math.sin(a)*8.8); q = (x0+math.cos(a)*7.2, y+7.6, z0+math.sin(a)*7.0); t = ceiling(q[0], y+2, q[2]) or q[1]; bar(w, p, (q[0], t+.3, q[2]), .5, .5, seed=k, ids=[wood_dark, wood_b, coal_b]); s, c = math.sin(a), math.cos(a); bar(w, (q[0]-s*1.8, t-.1, q[2]+c*1.8), (q[0]+s*1.8, t-.1, q[2]-c*1.8), .42, .42, seed=k+5)
    for k, (a, r) in enumerate(((75, 5.5), (195, 5.0), (285, 5.6), (350, 5.2))): a = math.radians(a); xx, zz = x0+math.cos(a)*r, z0+math.sin(a)*r; t = ceiling(xx, -3, zz); chain(w, xx, t+.1, y+5+(k % 2)*.7, zz); B = Brush((xx-.6, y+4, zz-.6), (xx+.6, y+6, zz+.6)); d = np.hypot(B.X-xx, B.Z-zz); yy = y+4.55+(k % 2)*.7; B.paint((np.abs(d-.42) < .07)&(np.abs(B.Y-yy) < .12), iron); B.paint((d < .4)&(np.abs(B.Y-yy) < .07), pal(np.broadcast_to(noise2(B.X, B.Z, .15, k), B.a.shape), [ember, lamp_glow, ember, coal_a])); B.paint((d < .45)&(np.abs(d-(yy+.5-B.Y)*.9) < .05)&(B.Y > yy)&(np.abs(np.sin(np.arctan2(B.Z-zz, B.X-xx)*1.5)) < .22), iron); w.put(B.o, B.a)
    for a, r in ((30, 5.4), (135, 5.6), (235, 5.8), (310, 2.5)): a = math.radians(a); xx, zz = x0+math.cos(a)*r, z0+math.sin(a)*r; t = ceiling(xx, -3, zz); [lantern(w, xx+o, y+4.6+.25*abs(o), zz+o*.4) for o in (-.35, 0, .35)]; chain(w, xx, t+.1, y+5.4, zz); bar(w, (xx-.45, y+5.3, zz-.18), (xx+.45, y+5.3, zz+.18), .1, .1, ids=[iron])
    for a in (75, 105, 200, 256, 284, 340): a = math.radians(a); xx, zz = x0+math.cos(a)*8.9, z0+math.sin(a)*8.7; basket(w, xx, floor_at(xx, -4.6, zz) or y, zz)
    cracks_glow(w)
def basket(w, x, y, z, h=1.9):
    """A tall iron fire basket full of embers."""
    for a in (0, 2.1, 4.2): bar(w, (x+math.cos(a)*.42, y-.2, z+math.sin(a)*.42), (x+math.cos(a)*.1, y+h*.72, z+math.sin(a)*.1), .09, .09, ids=[iron], rough=0)
    B = Brush((x-.6, y+h*.6, z-.6), (x+.6, y+h+.6, z+.6)); d = np.hypot(B.X-x, B.Z-z); v = (B.Y-y-h*.66)/(h*.34); R = .2+.24*np.clip(v, 0, 1); an = np.arctan2(B.Z-z, B.X-x); n = noise3(B.X, B.Y, B.Z, .16, 5); B.paint((d < R)&(d > R-.09)&(v > 0)&(v < 1)&((np.floor(an*4+40) % 2 == 0)|(np.abs(v-.95) < .1)|(v < .15)), iron); B.paint((d < R-.08)&(v > .1)&(v < .8+.5*n), pal(np.clip(n, 0, .999), [coal_a, ember, lamp_glow, lamp_glow, ember])); w.put(B.o, B.a)
def cracks_glow(w):
    """Fire under the floor: thin glowing cracks between plates, brightest near the furnace."""
    B = Brush((74, -6.5, -4), (93, -5.4, 16)); X, Z = B.X[:, 0, 0][:, None], B.Z[0, 0][None, :]; wx, wz = X+1.1*(noise2(X, Z, 1.6, 3)-.5), Z+1.1*(noise2(X, Z, 1.6, 4)-.5); i, j = np.floor(wx/2.6), np.floor(wz/2.6); D = []
    for a in (-1, 0, 1):
        for b in (-1, 0, 1): D.append(np.hypot(wx-(i+a+.15+.7*hash2(i+a, j+b, 5))*2.6, wz-(j+b+.15+.7*hash2(i+a, j+b, 6))*2.6))
    D = np.sort(np.stack(D), 0); gap = D[1]-D[0]; keep = noise2(X, Z, 3.4, 9)+.35*smooth(12, 3, np.hypot(X-75, Z-6)); wide = .10*np.clip((keep-.52)/.3, 0, 1); m = (gap < wide)&(np.hypot(X-83.5, Z-6) < 9)
    e = field(B.X, B.Y, B.Z); g = hash2(np.floor(X/V/2), np.floor(Z/V/2), 7); B.paint((e > 0)&(e < .2)&m[:, None, :], np.where(g > .45, ember, ember_low)[:, None, :]); B.paint((e > 0)&(e < .07)&m[:, None, :], AIR); w.put(B.o, B.a)
FLAME = (84.0, -5.0, 20.2)
def flame_room(w):
    x, y, z = FLAME; B = Brush((x-1.8, -6.3, z-1.8), (x+1.8, y+.1, z+1.8)); d = np.hypot(B.X-x, B.Z-z); an = np.arctan2(B.Z-z, B.X-x); masonry(B, (d < 1.5)&(B.Y < -5.4), an*1.5, 51, .3, moss=False); masonry(B, (d < .62-.1*np.sin((B.Y+5.4)*5))&(B.Y < y), an*.6, 52, .3, moss=False); B.paint((d < .66)&(np.abs(B.Y-y+.08) < .07), brass); B.paint((np.abs(d-1.1) < .05)&(np.abs(B.Y+5.42) < .05), ember_low); w.put(B.o, B.a)
    for a in (35, 145, 200, 340): a = math.radians(a); shard(w, (x+math.cos(a)*3.0, -5.6, z+math.sin(a)*2.9), (-math.cos(a)*.3, 1, -math.sin(a)*.3), 1.5, .2, int(a*9), [coal_a, coal_b, coal_c])
    for sd in (-1, 1): lantern(w, x+sd*2.0, -4.3, 17.4, True); bar(w, (x+sd*2.0, -6, 17.4), (x+sd*2.0, -4.3, 17.4), .22, .22)
def blast_gallery(w):
    frame(w, (86.7, -6, 27.4), 60, 2.1, 3.6, 3, lamp=True); heap(w, 88.9, -6.1, 30.0, .9, .7, 1, COAL); croots(w, 86.2, -4, 27.6, 1.5, 5, 2); croots(w, 87.6, -4, 33.4, 1.5, 5, 3); wcrystals(w, (87, -4, 33.6), 10, 0, .7, 6, 4); clamp(w, 87.6, -6, 32.4, 2.6)
    barrel(w, 88.8, -6, 34.6, .9, 5); crate(w, 85.5, -6, 34.6, .8, 6); [wcrystals(w, (87.4, -4.6, 39.8), a, 0, .9, 7, a) for a in (40, 100, 160)]
def shaft(w):
    """The way up: boards winding one and a half times round the old winding shaft."""
    x, z = SH; T0, T1 = 180., 720.; Y0, Y1 = -6., 10.; N = 100; B = Brush((x-5, -6.2, z-5), (x+5, 10.3, z+5)); d = np.hypot(B.X-x, B.Z-z); an = np.degrees(np.arctan2(B.Z-z, B.X-x)) % 360
    for turn in range(3):
        a = an+360*turn; k = np.floor((a-T0)/(T1-T0)*N); ok = (a >= T0)&(a < T1); y = Y0+(k+1)/N*(Y1-Y0); g = hash2(k, 1, 3); edge = ((a-T0)/(T1-T0)*N-k); m = ok&(d > 1.95-.12*g)&(d < 4.9)&(B.Y < y)&(B.Y > y-.13)&(edge*.30*d/3 > .03); B.paint(m, pal(np.broadcast_to(np.clip(g*.7+hash2(np.floor(d/.5), k, 4)*.3, 0, .999), B.a.shape), [wood_b, wood_a, wood_c, path_a])); st = ok&(np.abs(d-2.25) < .1)&(B.Y < y-.1)&(B.Y > y-.42); B.paint(st, wood_dark); st = ok&(np.abs(d-4.0) < .1)&(B.Y < y-.1)&(B.Y > y-.42); B.paint(st, wood_dark)
    a = np.where(an > 180, an-360, an); B.paint((np.abs(a+4) < 30)&(d > 1.9)&(d < 5.0)&(B.Y < Y1)&(B.Y > Y1-.16)&(np.floor(B.Z/.26)*.26+.03 < B.Z), pal(np.broadcast_to(hash2(np.floor(B.Z/.26), 1, 5), B.a.shape), OLDWOOD)); w.put(B.o, B.a)
    Q = []
    for k in range(3, N, 6):
        a = math.radians(T0+(k+.5)/N*(T1-T0)); y = Y0+(k+1)/N*(Y1-Y0); c, s = math.cos(a), math.sin(a); bar(w, (x+c*2.05, y-.2, z+s*2.05), (x+c*2.05, y+1.0, z+s*2.05), .12, .12, seed=k); Q.append((x+c*2.05, y+.95, z+s*2.05))
        if k % 18 == 9: lantern(w, x+c*2.05, y+1.0, z+s*2.05)
        if y > -4.4: bar(w, (x+c*2.4, y-.35, z+s*2.4), (x+c*4.9, y-1.7, z+s*4.9), .2, .2, seed=k)
    for p, q in zip(Q, Q[1:]): capsule(w, p, q, .045, .045, rope)
    chain(w, x, 13.2, -3.2, z); B = Brush((x-.6, -4.4, z-.6), (x+.6, -3, z+.6)); d = np.hypot(B.X-x, B.Z-z); B.paint((d < .52)&(d > .4)&(B.Y < -3.2)&(B.Y > -4.2), pal(np.broadcast_to(hash2(np.floor(np.arctan2(B.Z-z, B.X-x)*3), 1, 2), B.a.shape), OLDWOOD)); B.paint((d < .52)&(B.Y < -4.05)&(B.Y > -4.2), wood_dark); B.paint((d < .54)&(d > .44)&(np.abs(B.Y+3.5) < .06), iron); w.put(B.o, B.a)
    heap(w, x+.3, -6.1, z+.3, 1.5, .8, 6, [deep_b, deep_a, wood_dark]); 
    for a, y, s in ((250, -4.5, 1.0), (60, -1.5, .9), (200, 2.2, .9), (320, 5.0, .9), (110, 8.2, .8)): wcrystals(w, (x, y, z), a, 0, s, 6, a)
    for a, y in ((180, 0), (0, 4.4), (180, 9.4)): p = wall((x, y+2, z), a); q = .5 if a == 180 else -.5; bar(w, (p[0]-q*.6, y+2.5, z), (p[0]+q, y+2.5, z), .12, .12); lantern(w, p[0]+q*.9, y+1.75, z); chain(w, p[0]+q*.9, y+2.5, y+2.2, z)
    frames(w, 'quick way', 2.6, 15.5, 3.3, 21, lamps=(0, 2)); croots(w, 90, 11, 31.8, 1.2, 4, 5); wcrystals(w, (94.5, 11.4, 33.6), 80, 0, .7, 5, 6)
def nooks(w):
    wcrystals(w, (113.2, -4.6, -13.4), 250, 0, .9, 8, 1); wcrystals(w, (113.2, -5, -13.4), 330, 0, .7, 6, 2); croots(w, 112.2, -5, -13.6, 1, 4, 3)

PUZZLE = [(87.2, 3.62, 30.0), (92.9, 3.62, 27.6), (94.7, LEDGE[1]+.02, 33.2)]
def build(w):
    land(w); carve(w); clear_yard(w)
    for f in (broken_bridge, yard_wall, climb, camp, yard, headframe, mouth, way_in, first_hall, down, flooded, lamp_room, cavern, ore_ramp, husk_hall, sorting_hall, last_way, furnace_hall, flame_room, blast_gallery, shaft, nooks): f(w)
    for c in CRACKS: crack_wall(w, *c)

# ================================================================ what the game stands here
def on(x, y, z):
    """x, z with the floor's height under y."""
    f = floor_at(x, y+1.0, z, 4); return (x, round(f if f is not None else y, 2), z)
MINE_LIGHT = dict(fog_m=2500, fog_height=0, ambient=5, ambient_colour='#8f97a8', glow=5, exposure=1.35)    # what the night's light should change to inside the hill
def P_(kind, name, pos, yaw=0, **k): return dict(kind=kind, name=name, pos=tuple(pos), yaw=yaw, **k)
def trail(name, pts): return P_('glimmers', name, pts[0], points=[tuple(p) for p in pts], n=len(pts))
def up1(*p): return [(x, round(on(x, y, z)[1]+1.0, 2), z) for x, y, z in p]
PLACES = [
    # ---- outside
    P_('sign', 'mine_bridge_sign', (41.6, round(float(new_height(np.array([[41.6]]), np.array([[37.9]]))[1][0, 0]), 2), 37.9), 180, text='The bridge fell in the spring storms. The water is black at night. Do not swim.'),
    P_('glimmers', 'mine_ice_trail', (48.6, 1.0, 40.8), points=[(48.6, 1.1, 40.8), (50.8, 1.0, 40.7), (53.0, 1.0, 40.6), (55.2, 1.0, 40.5), (57.6, 1.7, 40.2)], n=5),
    P_('npc', 'tam', (65.0, 7.35, 32.0), 45, who='tam'),
    P_('chest', 'mine_hut_chest', (73.0, 15.02, 11.9+4.0), 0, item='glimmers', note='behind the hoist house'),
    P_('lamp', 'mine_mouth_lamp', (77.0, 15.02, 25.3), 180, note='outside, by the way in'),
    trail('mine_climb_trail', [tuple(round(float(v), 2) for v in along(CLIMB, s)[0]+[0, 1, 0]) for s in (9, 13, 17, 21, 25, 29)]),
    P_('sign', 'mine_name_sign', (77.6, 15.02, 19.4), 180, text='ROOTDEEP. Mind the roots. Take a lamp in, bring it out again.'),
    P_('sound', 'mine_yard_creak', (78.5, 22, 30), 0, what='creak', radius=22), P_('sound', 'mine_channel_water', (52.5, 0, 40), 0, what='water', radius=18),
    # ---- the first hall
    trail('mine_in_trail', up1((83.5, 14.4, 21.8), (87, 12.7, 21.4), (90.5, 11, 21.6), (94, 10.2, 22))),
    P_('lamp', 'mine_first_hall_lamp', on(96.8, 10, 21.0), 0),
    P_('enemy', 'mine_first_gloomlings', on(103.5, 10, 21.0), 180, what='gloomling', count=3, radius=2.5, wakes='near'),
    P_('sign', 'mine_crack_sign', on(97.4, 10, 28.4), 300, text='CRACKED. Needs blasting. (Somebody has added: with what?)'),
    P_('chest', 'mine_first_nook_chest', on(92.3, 10.2, 14.4), 40, item='oil', note='low crawl behind boards, left of the way in'),
    # ---- down to the water
    P_('enemy', 'mine_gallery_gloomlings', on(118.0, 5, 42.6), 240, what='gloomling', count=2, radius=1.5),
    trail('mine_down_trail', up1((110.5, 9.5, 24), (115, 8.6, 27), (118.4, 7.4, 31), (119.4, 6.4, 36))),
    P_('glimmers', 'mine_flooded_trail', (112.4, 5.6, 45.0), points=[(112.4, 5.6, 45.0), (109.6, 5.5, 44.6), (106.8, 5.5, 44.0), (100.2, 5.5, 44.4), (97.2, 5.5, 44.8), (94.4, 5.7, 44)], n=6),
    P_('chest', 'mine_drowned_chest', on(99.8, 5, 52.0), 270, item='heart', note='only over the ice'),
    P_('sound', 'mine_flooded_drips', (104, 6, 45), 0, what='drips', radius=20),
    # ---- the lamp room and its door
    P_('lamp', 'mine_lamp_room_lamp', on(89.0, 3.6, 35.0), 270),
    P_('enemy', 'mine_lamp_room_gloomlings', on(90.8, 3.5, 30.4), 90, what='gloomling', count=2, radius=2), P_('enemy', 'mine_lamp_room_spitter', on(92.8, 3.5, 30.2), 130, what='spitter', count=1),
    *[P_('brazier', f'mine_brazier_{k+1}', p, 0, group='mine_door') for k, p in enumerate(PUZZLE)],
    P_('door', 'mine_door', DOOR, 270, group='mine_door', size=(2.6, 3.0), model='iron-bound planks'),
    P_('sign', 'mine_lamp_room_sign', on(88.4, 3.5, 26.2), 90, text='LAMP ROOM. Three fires burn or nobody goes down. Company rule.'),
    trail('mine_door_trail', up1((90.4, 3.5, 21.5), (91.3, 3.7, 18), (93, 3.9, 14.2), (95.4, 4, 10.6))),
    # ---- the great cavern, high way
    P_('lamp', 'mine_cavern_lamp', on(98.0, 4, 8.6), 340),
    P_('enemy', 'mine_pillar_gloomlings', on(111.0, 4, 2.0), 180, what='gloomling', count=2, radius=1.2), P_('enemy', 'mine_ledge_spitter', on(124.6, 4, 3.2), 180, what='spitter', count=1),
    P_('glimmers', 'mine_high_trail', (102.6, 4.9, 5.2), points=[(102.6, 4.9, 5.2), (106.4, 4.9, 3.9), (111, 5.1, 2.2), (115.2, 4.8, 1.9), (118.0, 5.3, 2.2), (121, 4.9, 2.5)], n=6),
    P_('fall_back', 'mine_high_fall', (112.3, -.9, 2.0), size=(31, 1.2, 28), to=on(99.0, 4, 7.0)),
    P_('sound', 'mine_fall_water', (112.6, -4, -8), 0, what='water', radius=26),
    # ---- the ore ramp and the husks
    trail('mine_ramp_trail', [tuple(round(float(v), 2) for v in along(CAVE['ore ramp'].P, s)[0]+[0, 1.1, 0]) for s in (9, 14, 19, 24, 29)]),
    P_('chest', 'mine_ramp_chest', on(139.2, 1, 14.6), 180, item='page', note='behind nailed boards, half way down the ore ramp'),
    P_('lamp', 'mine_husk_lamp', on(126.2, -4, 31.6), 180),
    P_('enemy', 'mine_husk_alone', on(117.8, -4, 32.6), 0, what='husk', count=1),
    P_('enemy', 'mine_sorting_husk', on(102.0, -5, 31.6), 0, what='husk', count=1), P_('enemy', 'mine_sorting_spitters', (97.4, -3.46, 27.6), 20, what='spitter', count=2, points=[(97.4, -3.46, 27.6), (102.8, -3.46, 36.6)]),
    # ---- the low way
    P_('lamp', 'mine_lake_lamp', on(105.4, -6, 12.2), 20),
    P_('enemy', 'mine_island_gloomlings', on(110.2, -6, 5.8), 100, what='gloomling', count=3, radius=1.5), P_('enemy', 'mine_shore_spitter', on(99.4, -6, -4.6), 30, what='spitter', count=1),
    P_('glimmers', 'mine_low_trail', (107.4, -5, 10.6), points=[(107.4, -5, 10.6), (108.8, -4.9, 8.6), (107.0, -5, 4.2), (105.8, -5, .4), (103.4, -5, -1.7), (100.8, -5, -3.6)], n=6),
    P_('chest', 'mine_fall_chest', on(113.8, -6, -14.0), 100, item='heart', note='behind the waterfall, along the narrow ledge'),
    P_('glimmers', 'mine_ledge_glimmers', (102.6, -5, -6.2), points=[tuple(p) for p in up1((102.6, -6, -6.2), (105.4, -6, -8.4), (108.6, -6, -9.6), (112.2, -6, -10.6))], n=4),
    P_('fall_back', 'mine_lake_south', (113, -10.4, 7.5), size=(36, 1.6, 14), to=on(106.0, -6, 12.6)), P_('fall_back', 'mine_lake_north', (113, -10.4, -7.5), size=(36, 1.6, 16), to=on(106.0, -6, 12.6)),
    # ---- the boss
    P_('lamp', 'mine_furnace_lamp', on(87.6, -6, -11.4), 90, note='right before the arena'),
    P_('boss_arena', 'mine_arena', (84.4, -6.0, 6.0), 270, radius=8.2, boss='cinder', spawn=(79.6, -6.0, 6.0), door=(83.5, -6, -4.4)),
    P_('flame', 'mine_blast_flame', FLAME, 270, what='blast'),
    P_('sound', 'mine_furnace_fire', (76.5, -5, 6), 0, what='fire', radius=16),
    # ---- the way back with the bombs
    *[P_('crack', f'mine_crack_{n.replace(" ", "_")}', p, 90 if a == 'z' else 0, size=s, axis=a) for n, p, s, a in CRACKS],
    P_('sign', 'mine_lesson_sign', on(82.6, -5.6, 21.9), 270, text='Blasting face. Light it, throw it, stand well back.'),
    P_('enemy', 'mine_blast_gloomlings', on(87.4, -6, 31.8), 270, what='gloomling', count=3, radius=1.5),
    P_('chest', 'mine_blast_chest', on(87.5, -6, 40.6), 270, item='glimmers', amount=60, note='behind the second cracked wall'),
    P_('glimmers', 'mine_shaft_trail', (75.4, -3, 30), points=[(round(SH[0]+3.2*math.cos(math.radians(180+540*t)), 2), round(-6+16*t+1, 2), round(SH[1]+3.2*math.sin(math.radians(180+540*t)), 2)) for t in (.08, .24, .4, .56, .72, .88)], n=6),
    P_('enemy', 'mine_shaft_spitter', on(94.0, 10, 33.6), 180, what='spitter', count=1),
    # ---- pictures
    P_('view', 'mine_outside', (57, 9, 47), look=(77, 18, 24)), P_('view', 'mine_cavern', (99.8, 6.2, 8.0), look=(113, 0, -4)), P_('view', 'mine_furnace', (90.5, -2.4, 2), look=(76, -3.5, 8)),
]

if __name__ == '__main__':      # python3 mine.py [x0 z0 x1 z1] [out.pkl]: all of it, or only a corner
    import time; t = time.time(); a = sys.argv[1:]; only = tuple(map(float, a[:4])) if len(a) >= 4 else None; w = World(only); build(w); w.save(a[-1] if a and a[-1].endswith('.pkl') else os.path.dirname(os.path.abspath(__file__))+'/../out/mine.pkl')
    for p in PLACES: print(p['kind'], p['name'], p['pos'])
    print(f'{time.time()-t:.0f} s')
