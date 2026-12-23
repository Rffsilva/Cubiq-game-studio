"""Low Wick, the drowned village: crooked roofs in black water, the chapel square, the way back over ice."""
import os, sys, math, random; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from terrain import *
from mats import *
from pieces import *
# ---------------------------------------------------------------- colours of the drowned
wet_plaster = mat('wet_plaster', '#8f9384', .6); wet_plaster_b = mat('wet_plaster_b', '#6f7a72', .6); plaster_stain = mat('plaster_stain', '#a9a690', .85)
wet_stone = mat('wet_stone', '#4b5558', .5); wet_stone_b = mat('wet_stone_b', '#3d474b', .5); wet_slate = mat('wet_slate', '#2d3842', .4)
tile_a = mat('old_tile_a', '#74493c', .7); tile_b = mat('old_tile_b', '#65403a', .7); tile_c = mat('old_tile_c', '#835544', .7)
weed_a = mat('weed_a', '#2f5140', .7); weed_b = mat('weed_b', '#45683f', .7); weed_c = mat('weed_c', '#223b33', .7)
barn_a = mat('barnacle_a', '#b3b09c', .9); barn_b = mat('barnacle_b', '#8f8d7e', .9)
ghost_a = mat('ghost_bark_a', '#96a2a6', .9); ghost_b = mat('ghost_bark_b', '#7f8c92', .9); ghost_c = mat('ghost_bark_c', '#a9b3b3', .9)
net_m = mat('net', '#8b8668', .95); silt = mat('silt', '#4d5148', .9); inlay = mat('mosaic_blue', '#3f7c93', .4); inlay_b = mat('mosaic_pale', '#a9b8b4', .5)
TILE = [tile_a, tile_b, tile_c]; GHOST = [ghost_a, ghost_b, ghost_c]; WEED = [weed_a, weed_b, weed_c]
WETSTONE = [wet_stone, wet_stone_b, stone_b]
WET = np.arange(256, dtype=np.uint8)
for a, b in [(plaster_a, wet_plaster), (plaster_b, wet_plaster_b), (plaster_stain, wet_plaster_b), (wood_a, wood_wet), (wood_b, wood_dark), (wood_c, wood_wet), (stone_a, wet_stone), (stone_b, wet_stone_b), (stone_c, wet_stone),
             (slate_a, wet_slate), (slate_b, wet_slate), (slate_c, wet_slate), (rock_a, wet_stone), (rock_b, wet_stone_b), (rock_c, wet_stone), (tile_a, tile_b), (ghost_a, ghost_b), (ghost_c, ghost_b), (thatch_a, wood_c)]: WET[a] = b
# ---------------------------------------------------------------- fast noise from tables, brushes that turn and lean
_r = np.random.default_rng(7); W2 = _r.random((256, 256)).astype(np.float32); T3 = _r.random((16, 16, 16)).astype(np.float32)
def _up(a, n=8):
    for ax in range(3):
        b = np.roll(a, -1, ax); f = (np.arange(n)+.5)/n; f = f*f*(3-2*f); a = np.stack([a*(1-q)+b*q for q in f], ax+1); s = list(a.shape); s[ax:ax+2] = [s[ax]*n]; a = a.reshape(s)
    return a
T3 = _up(T3)   # 128 cubed, bumps 8 wide
def hs(i, j=0, s=0): return W2[(np.floor(i).astype(np.int32)*7+s*31+11) & 255, (np.floor(j).astype(np.int32)*13+s*57+np.floor(i).astype(np.int32)//37) & 255]
def nz(x, y, z, scale, s=0):
    """Smooth noise 0..1 with bumps `scale` metres wide."""
    k = 8/scale; f = lambda q, o: (np.floor(np.asarray(q)*k).astype(np.int32)+o) & 127
    return T3[f(x, s*37+5), f(y, s*53+9), f(z, s*71+3)]
def nn(x, y, z, scale, s=0): return nz(x, y, z, scale, s)*.62+nz(x, y, z, scale*.37, s+3)*.38

class Fr:
    """A frame that is turned (yaw, degrees) and leans (rise along u, rise along w, degrees). Origin at c."""
    def __init__(s, c, yaw=0, lean=(0, 0)):
        y, a, b = (math.radians(q) for q in (yaw, *lean)); s.c = np.array(c, float)
        Y = np.array([[math.cos(y), 0, -math.sin(y)], [0, 1, 0], [math.sin(y), 0, math.cos(y)]]); A = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]]); C = np.array([[1, 0, 0], [0, math.cos(b), math.sin(b)], [0, -math.sin(b), math.cos(b)]])
        s.R = Y@A@C
    def pt(s, u, v, w): return tuple(float(q) for q in s.c+s.R@np.array([u, v, w], float))
    def brush(s, lo, hi): return LB(s, lo, hi)
class LB(Brush):
    def __init__(s, f, lo, hi):
        P = np.array([f.pt(*(hi[q] if k >> q & 1 else lo[q] for q in range(3))) for k in range(8)]); super().__init__(P.min(0), P.max(0)); s.G = (s.X, s.Y, s.Z)
        d = [q-c for q, c in zip(s.G, f.c.astype(np.float32))]; R = f.R.astype(np.float32); s.X, s.Y, s.Z = (d[0]*R[0, k]+d[1]*R[1, k]+d[2]*R[2, k] for k in range(3))
        s.lim = (s.X > lo[0])&(s.X < hi[0])&(s.Y > lo[1])&(s.Y < hi[1])&(s.Z > lo[2])&(s.Z < hi[2])
    def shade(s, m, fn):
        """Paint mask m with fn(u, v, w) -> materials (0 = nothing there)."""
        m = np.broadcast_to(m, s.a.shape)&s.lim; q = fn(s.X[m], s.Y[m], s.Z[m]); o = s.a[m]; q = np.broadcast_to(np.asarray(q, np.uint8), o.shape); s.a[m] = np.where(q > 0, q, o)
    def bite(s, c, r, q=(1, 1, 1), seed=0, rough=.9):
        """Break a ragged hole."""
        d = np.sqrt(((s.X-c[0])/q[0])**2+((s.Y-c[1])/q[1])**2+((s.Z-c[2])/q[2])**2); m = d < r+rough*.6; k = d[m]+(nn(s.X[m], s.Y[m], s.Z[m], .7, seed)-.5)*2*rough; o = s.a[m]; o[k < r] = 0; s.a[m] = o
    def done(s, w, tide=.62, weeds=.5, seed=0):
        soak(s.a, s.G, tide, weeds, seed); w.put(s.o, s.a)
def soak(a, G, tide=.62, weeds=.5, seed=0):
    """Everything under the tide line is wet, with barnacles and weed on it."""
    X, Y, Z = G; n = int(np.searchsorted(Y.ravel(), tide+.45)); 
    if n <= 0: return
    b = a[:, :n, :]; m = (b > 0)&(b != AIR)&(b != water)&(b != gloom_glow); i, j, k = np.nonzero(m); x = X.ravel()[i]; y = Y.ravel()[j]; z = Z.ravel()[k]; q = b[i, j, k]; e0 = b == 0; sd = np.zeros_like(e0); sd[1:] |= e0[:-1]; sd[:-1] |= e0[1:]; sd[:, :, 1:] |= e0[:, :, :-1]; sd[:, :, :-1] |= e0[:, :, 1:]; up = np.ones_like(e0); up[:, :-1] = e0[:, 1:]; sd = (sd&~up)[i, j, k]
    t = tide+(nz(x, y*0, z, .9, seed)-.5)*.5; wet = y < t; q = np.where(wet, WET[q], q); f = hs(x*16, z*16+y*80, seed); p = nz(x, y, z, .55, seed+1)
    f2 = hs(x*8, z*8+np.floor(y*8)*5, seed+7); q = np.where(wet&sd&(y > t-.5)&(p > .58)&(f2 > .5), np.where(f2 > .8, barn_a, barn_b), q); g = nz(x, y*.35, z, .7, seed+2); q = np.where(wet&sd&(g > .56)&(f > .25), pal(f*.999, [weed_c, weed_a, weed_b]), q); b[i, j, k] = q
    if weeds <= 0: return
    # strands that hang from the tide line on the outside
    e = np.zeros_like(m); e[1:] |= m[:-1]; e[:-1] |= m[1:]; e[:, :, 1:] |= m[:, :, :-1]; e[:, :, :-1] |= m[:, :, 1:]; e &= b == 0; i, j, k = np.nonzero(e); x = X.ravel()[i]; y = Y.ravel()[j]; z = Z.ravel()[k]
    c = hs(x*16, z*16, seed+4); g = nz(x, x*0, z, 1.1, seed+5); top = tide+.1+.25*g; ok = (c < weeds*.6)&(g > .4)&(y < top)&(y > top-.15-1.1*c/max(weeds, .01)); b[i[ok], j[ok], k[ok]] = pal(hs(x*16, z*16, seed+6)[ok]*.999, WEED)

# ---------------------------------------------------------------- shaders
def boards(u, c, seed, wide=.24, ids=None, long=2.3):
    """Colour of boards running along u, laid side by side in c; dark joints."""
    b = np.floor(c/wide); n = hs(b, 2, seed); g = np.floor(u/long+n*3); t = hs(b, g, seed+1); q = pal(np.clip(t*.8+hs(u*5, b, seed+2)*.2, 0, .999), ids or WOOD); return np.where((c/wide-b)*wide < .055, wood_dark, q)
def laid(s, v, seed, course=.42, ids=None, d=None):
    """Colour of laid stone on a wall: s along, v up. d (depth from the face) sinks the joints."""
    r = v/course+.3*(nz(s, 0*v, 0*v, 1.3, seed)-.5); row = np.floor(r); wd = course*(1.1+.9*hs(row, 1, seed)); q = s/wd+hs(row, 7, seed)*9; col = np.floor(q); j = np.minimum(np.minimum(r-row, row+1-r)*course, np.minimum(q-col, col+1-q)*wd); n = hs(row, col, seed+2)
    o = pal(np.clip(n*.8+hs(s*16, v*16, seed+3)*.2, 0, .999), ids or STONE); gp = np.where(hs(s*4, v*4, seed+9) < .45, stone_gap, wet_stone_b); o = np.where(j < .04, gp, o)
    if d is not None: o = np.where((d < .063)&((j < .04)|(n > .78)), 0, o)
    g = hs(s*16, v*16, seed+7); return np.where((nn(s, v, 0*v, 1.1, seed+5)+(g-.5)*.16 > .66)&(j >= .04)&(o > 0), np.where(g < .3, weed_a, rock_moss), o)

def house(w, f, hx, hz, h, rise, roofc=SLATE, seed=0, lit=.35, over=.45, sag=.2, holes=(), walls=(), slates=(), rafters=(), floor=True, floorholes=(), deep=4.2, chimney=None, tide=.7, stone=False, roof=True, floor_y=0):
    """A timber house sunk to its upper floor. Local: floor at v = 0, ridge along u.
    holes: doors (face 'e','w','n','s', from, to, v0, v1); walls / slates / rafters: ragged bites (u, v, w, r)."""
    B = f.brush((-hx-over-.3, -deep, -hz-over-.3), (hx+over+.3, h+rise+1.0, hz+over+.3)); X, Y, Z = B.X, B.Y, B.Z; x = np.abs(X); z = np.abs(Z); T = .3; o = .07
    top = h+rise*(1-z/hz)-.12; shell = (x < hx+o)&(z < hz+o)&((x > hx-T)|(z > hz-T))&(Y < np.maximum(top, h if True else 0))
    def wall(u, v, q):
        dx = hx+o-np.abs(u); dz = hz+o-np.abs(q); fx = dx < dz; d = np.minimum(dx, dz); s = np.where(fx, q, u); L = np.where(fx, hz, hx); side = np.where(fx, np.sign(u)+5, np.sign(q)+9); n = np.maximum(np.round(L*2/1.9), 1); bay = 2*L/n; t = (s+L)/bay; k = np.clip(np.floor(t), 0, n-1); e = (t-k-.5)*bay
        frame = (np.abs(np.abs(e)-bay/2) < .11)|(np.abs(v) < .13)|(np.abs(v-h) < .13)|((np.abs(v-.95) < .07)&(v < h)); r = hs(k, side, seed+1)
        dia = np.where(r > .5, e, -e); frame |= (r > .3)&(np.abs(dia/bay*h*1.0-(v-h/2)) < .12)&(v > 0)&(v < h)&(hs(k, side, seed+2) > .55); frame |= (v > h)&(np.abs(((s+40) % 1.25)-.62) < .08)
        win = (np.abs(e) < .46)&(v > 1.08)&(v < 2.2)&(hs(k, side, seed+2) <= .55); rim = (np.abs(e) < .56)&(v > .98)&(v < 2.3)&(hs(k, side, seed+2) <= .55)&~win; on = hs(k, side, seed+3) < lit
        gw = (v > h+.35)&(np.abs(s) < .4)&(v < h+1.25)&fx; win |= gw; on = np.where(gw, hs(side, 3, seed) < lit*1.6, on)
        st_ = nn(s*1.6, v*.5, side, 1.0, seed+4); c = pal(np.clip(hs(s*16, v*16, seed)*.35+nz(s, v, side, 1.1, seed+5)*.65, 0, .999), [plaster_b, plaster_a, plaster_a]); c = np.where(st_+(hs(s*16, v*16, seed+12)-.5)*.16 > .7, plaster_stain, c)
        bare = nn(s, v, side, 1.2, seed+6) > .62; c = np.where(bare, np.where((np.floor(v*16) % 3 == 0), wood_dark, wood_b), c); c = np.where(bare&(d < o+.07), 0, c)
        if stone: c = laid(s+side*9, v+9, seed+3, d=d-o+.001)
        c = np.where(d < o, 0, c); tim = pal(hs(k+v*.2, side+s*.3, seed+7)*.999, [wood_b, wood_dark, wood_b, wood_a]); c = np.where(frame|rim, tim, c)
        mull = (np.abs(np.where(gw, s, e)) < .04)|(np.abs(v-np.where(gw, h+.8, 1.65)) < .04); glass = (d > .14)&(d < .22); shut = hs(k, side, seed+8) > .72
        c = np.where(win, np.where(mull&(d > .08)&(d < .24), wood_dark, np.where(on, np.where(glass&(hs(s*4, v*4, seed+9) > .13), gloom_glow, 0), np.where(shut&(d > .1)&(d < .18), np.where((np.floor(s*16) % 4) == 0, wood_dark, wood_b), 0))), c)
        return np.where(v < -.13, laid(s+side*9, v+9, seed+1, d=d-o+.001), c)
    B.shade(shell, wall)
    for fc, a, b, v0, v1 in holes:
        m = {'e': X > hx-.6, 'w': X < -hx+.6, 's': Z > hz-.6, 'n': Z < -hz+.6}[fc]; c = Z if fc in 'ew' else X; g = np.abs(c-(a+b)/2)-(b-a)/2; m = m&shell&(Y > v0)&(Y < v1+.16)&(g < .16); fr = m&((g > 0)|(Y > v1)); B.a[m] = 0; B.paint(fr, wood_dark)
    for i, b in enumerate(walls): B.bite(b[:3], b[3], b[4] if len(b) > 4 else (1, 1, 1), seed+i)
    if floor:
        B.shade((x < hx-.02)&(z < hz-.02)&(Y < floor_y)&(Y > floor_y-.2), lambda u, v, q: np.where(hs(q/.24, u/2.3, seed+20) > .985, 0, boards(u, q, seed+21))); B.shade((x < hx)&(z < hz)&(Y < floor_y-.2)&(Y > floor_y-.42)&(((X+50) % 1.3) < .16), lambda u, v, q: wood_dark)
        for i, b in enumerate(floorholes): B.bite((b[0], floor_y, b[1]), b[2], (1, 2, 1), seed+i+5, .5)
    if roof:
        HX, HZ = hx+over, hz+over; hh = lambda u, q: h+rise*(1-np.abs(q)/hz)-sag*np.cos(np.clip(u/HX, -1, 1)*1.57)*np.clip(1.2-np.abs(q)/HZ, 0, 1)
        S = np.zeros_like(B.a); keep = B.a; B.a = S; band = (x < HX)&(z < HZ)&(Y < h+rise*(1-z/hz)+.35)&(Y > h+rise*(1-z/hz)-.75)
        def slate(u, v, q):
            a = np.abs(q)/.31; row = np.floor(a); c = u/.34+hs(row, np.sign(q)*3+5, seed); col = np.floor(c); n = hs(row+np.sign(q)*60, col, seed+1); H = hh(u, q)+.08*(a-row)*-1+.06*(n > .8)+.05*(nz(u, 0*u, q, 1.4, seed)-.5); d = H-v
            m = pal(np.clip(n*.85+hs(u*16, q*16, seed)*.15, 0, .999), roofc); m = np.where((c-col < .16)|(a-row > .86), roofc[-1] if roofc is TILE else slate_c, m); m = np.where((nn(u, 0*u, q, 1.5, seed+8) > .61)&(n > .25), rock_moss, m); m = np.where(hs(u*16, q*16+3, seed+4) < .02, weed_b, m)
            m = np.where((d < .13)&(d >= 0), m, np.where((d >= .13)&(d < .2), np.where(np.floor(np.abs(q)/.2) % 1 == 0, wood_b, 0), 0)); m = np.where((n < .035)&(d < .13), 0, m); return np.where((HX-np.abs(u) < .12)&(d > 0)&(d < .3), wood_dark, m)
        B.shade(band, slate); B.shade((z < .2)&(x < HX)&(Y < h+rise+.4)&(Y > h+rise-1), lambda u, v, q: np.where((v < hh(u, q*0)+.14-np.abs(q)*.5)&(v > hh(u, q*0)-.2)&(hs(u/.45, 1, seed+6) > .07), np.where((u/.45) % 1 < .14, slate_c, roofc[1]), 0))
        for i, b in enumerate(slates): B.bite(b[:3], b[3], b[4] if len(b) > 4 else (1, 1, 1), seed+i+30, .7)
        S = B.a; B.a = np.zeros_like(keep); B.shade(band&((((X+60) % .72) < .15)|(z < .12)|(np.abs(z-hz*.52) < .08)), lambda u, v, q: np.where((hh(u, q)-v > .2)&(hh(u, q)-v < .42), wood_dark, 0))
        for i, b in enumerate(rafters): B.bite(b[:3], b[3], b[4] if len(b) > 4 else (1, 1, 1), seed+i+50, .9)
        S = np.where(S > 0, S, B.a); B.a = np.where(keep > 0, keep, S)
    if chimney:
        cu, cw, ch = chimney; m = (np.abs(X-cu) < .5)&(np.abs(Z-cw) < .45)&(Y > -deep)&(Y < ch); cap = (np.abs(X-cu) < .6)&(np.abs(Z-cw) < .55)&(Y > ch-.5)&(Y < ch-.3); br = lambda u, v, q: laid(np.where(np.abs(u-cu) > np.abs(q-cw)*1.1, q, u+3), v+9, seed+9, .2, [stone_b, tile_b, stone_a, tile_a]); B.a[m] = 0; B.shade(m, br); B.shade(cap, br); B.a[(np.abs(X-cu) < .22)&(np.abs(Z-cw) < .18)&(Y > ch-1)] = 0; B.bite((cu+.4, ch, cw+.3), .45, seed=seed, rough=.5)
    B.done(w, tide, .55, seed)
    return f

def walkway(w, pts, width=1.9, seed=0, miss=.08, rail=.35, tilt=0, posts=True):
    """Old boards on piles, from point to point (x, y, z: the walking height)."""
    r = random.Random(seed)
    for n, (a, b) in enumerate(zip(pts, pts[1:])):
        dx, dy, dz = (b[i]-a[i] for i in range(3)); L = math.hypot(dx, dz); f = Fr(a, math.degrees(math.atan2(dz, dx)), (math.degrees(math.atan2(dy, L)), tilt*r.choice((-1, 1)))); L = math.hypot(L, dy); B = f.brush((-.1, -.5, -width/2-.4), (L+.1, .12, width/2+.4)); sd = seed*13+n
        def deck(u, v, q):
            k = np.floor(u/.27); g = (u/.27-k)*.27; t = hs(k, 1, sd); e = width/2+(hs(k, 2, sd)-.5)*.5; off = (hs(k, 3, sd)-.5)*.09+(q/width)*(hs(k, 4, sd)-.5)*.1
            gone = (t < miss)&(hs(k-1, 1, sd) >= miss)&(u > .4)&(u < L-.4); m = pal(np.clip(hs(k, 5, sd)*.8+hs(k*9, q*4, sd)*.2, 0, .999), [wood_b, wood_a, wood_c, wood_wet]); return np.where((v < off)&(v > off-.13)&(np.abs(q) < e)&(g > .035)&~gone, m, 0)
        B.shade(True, deck); B.shade((np.abs(np.abs(B.Z)-width*.33) < .1)&(B.Y < -.12)&(B.Y > -.34), lambda u, v, q: wood_dark); B.done(w, .3, 0, sd)
        if posts:
            c = max(1, round(L/2.3)); up = None
            for k in range(c+1):
                for s in (-1, 1):
                    tall = r.random() < rail; p = f.pt(L*k/c+r.uniform(-.2, .2), 0, s*(width/2+.08)); t = (p[0]+r.gauss(0, .08), p[1]+(r.uniform(.8, 1.15) if tall else r.uniform(-.05, .22)), p[2]+r.gauss(0, .08)); pile(w, (p[0], -3.2, p[2]), t, .12, r.randrange(999))
                    if tall:
                        if up and up[1] == s and up[2] == k-1: rope_line(w, up[0], (t[0], t[1]-.12, t[2]), .35, .04)
                        up = ((t[0], t[1]-.12, t[2]), s, k)
def pile(w, a, b, r=.12, seed=0):
    """A round post in the water, wet and grown over at the foot."""
    a, b = np.array(a, float), np.array(b, float); q = r+.12; B = Brush(np.minimum(a, b)-q, np.maximum(a, b)+(q, .02, q)); t = (B.Y-a[1])/(b[1]-a[1]); d = np.hypot(B.X-a[0]-(b[0]-a[0])*t, B.Z-a[2]-(b[2]-a[2])*t); R = np.where(np.abs(B.Y-.28) < .3, r+.03, r); B.paint((d < R)&(t < 1), pal(hs(B.X*9, B.Z*9, seed)*.999, [wood_b, wood_a, wood_dark])); soak(B.a, (B.X, B.Y, B.Z), .5, .4, seed % 9); w.put(B.o, B.a)
def beam(w, a, b, wide=.9, thick=.4, seed=0, roll=0):
    """A fallen timber with a flat worn top to walk on; a, b = middle of the top at its ends."""
    dx, dy, dz = (b[i]-a[i] for i in range(3)); L = math.sqrt(dx*dx+dy*dy+dz*dz); f = Fr(a, math.degrees(math.atan2(dz, dx)), (math.degrees(math.asin(dy/L)), roll)); B = f.brush((-.1, -thick-.05, -wide/2-.1), (L+.1, .1, wide/2+.1)); k = hs(3, seed, 5)
    B.shade((np.abs(B.Z) < wide/2-.05*np.abs(B.Y+thick/2)/thick)&(B.Y < 0)&(B.Y > -thick), lambda u, v, q: np.where((u > .5*nz(u*0, v, q, .3, seed))&(u < L-.5*nz(u*0, v, q, .3, seed+1)), np.where(nz(u*.18, v*2.4, q*2.4, .35, seed+2) > .6, wood_dark, pal(np.clip(nz(u*.3, v*2, q*2, .5, seed+3), 0, .999), [wood_b, wood_a, wood_a, wood_c])), 0)); B.done(w, .35, .5, seed)
def boat(w, x, y, z, yaw, lean=(0, 0), L=5, bw=.95, seed=0, paint_=None, upside=False, k=1):
    f = Fr((x, y, z), yaw, lean); B = f.brush((-L/2-.2, -.2, -bw-.2), (L/2+.2, 1.75*k, bw+.2)); H = 1.0*k; bw -= 0
    if upside: B.Y = .95-B.Y
    e = np.abs(B.X)*2/L; top = H+.45*k*e**2.2; kv = .5*e**4
    def fw(t): return (bw-t)*np.clip(1-(e*(1+t*.35))**2.6, 0, 1)*np.sqrt(np.clip((B.Y-kv-t)/(H*.8), 0, 1))
    z_ = np.abs(B.Z); out = (z_ < fw(0))&(B.Y < top); inn = (z_ < fw(.12))&(B.Y > .12); ribs = inn&(((B.X+40) % .7) < .11)&(z_ > fw(.24)); c = paint_ or wood_a
    B.shade(out&~inn, lambda u, v, q: np.where((np.floor(v/.17+.3*np.abs(u*2/L)**2) % 1 >= 0)&((v/.19-.4*(np.abs(u)*2/L)**2) % 1 < .22), wood_dark, np.where(nz(u, v, q, .6, seed) > .55, wood_b, np.where(v > .62, c, wood_c)))); B.shade(ribs&(B.Y < top-.05), lambda u, v, q: wood_dark)
    B.shade((z_ < fw(0)+.07)&(z_ > fw(0)-.14)&(np.abs(B.Y-top) < .07), lambda u, v, q: wood_b)
    for s in (-.26, .22): B.shade((np.abs(B.X-s*L) < .16)&(np.abs(B.Y-.62) < .05)&(z_ < fw(.02)), lambda u, v, q: wood_c)
    B.bite((L*.1, .3, bw*.8), .45, seed=seed, rough=.5); B.done(w, .3, .5, seed); return f
def lamp_post(w, x, z, h=3, lean=(.3, .2), seed=0, y=-3):
    a = (x, y, z); b = (x+lean[0], h, z+lean[1]); capsule(w, a, b, .11, .08, iron); s = 1 if seed % 2 else -1; p = (b[0]+s*.55, h+.1, b[2]); capsule(w, b, p, .06, .05, iron)
    t = [(b[0]*(1-k)+a[0]*k, h*(1-k)+y*k, b[2]*(1-k)+a[2]*k) for k in ((h-.4)/(h-y),)][0]; B = Brush((t[0]-.25, -.5, t[2]-.25), (t[0]+.25, .7, t[2]+.25)); d = np.hypot(B.X-t[0], B.Z-t[2]); B.paint((d < .2)&(hs(B.X*16+B.Y*160, B.Z*16, seed) > .4)&(B.Y < .5+.2*nz(B.X, B.Y*0, B.Z, .3, seed)), pal(np.broadcast_to(hs(B.X*16, B.Z*16+B.Y*32, seed+1), B.a.shape)*.999, [weed_a, barn_b, weed_c, rust])); w.put(B.o, B.a)
    B = Brush((p[0]-.3, h-.75, p[2]-.3), (p[0]+.3, h+.2, p[2]+.3)); q = np.maximum(np.abs(B.X-p[0]), np.abs(B.Z-p[2])); v = B.Y-h; B.paint((q < .2)&(q > .13)&(v > -.62)&(v < -.12)&(np.minimum(np.abs(B.X-p[0]), np.abs(B.Z-p[2])) > .1), rust); B.paint((q < .22)&((np.abs(v+.62) < .06)), iron); B.paint((q < .26-np.clip(v+.16, 0, 1)*.9)&(v > -.16)&(v < .1), iron); w.put(B.o, B.a)
def ghost_tree(w, x, y, z, h=6, seed=0, lean=(0, 0)):
    """A dead tree the colour of mist."""
    r = random.Random(seed)
    def limb(p, d, L, rad, dep):
        q = p; n = 4
        for k in range(n):
            d = [d[0]+r.gauss(0, .22)+lean[0]/h*.15, d[1]+r.gauss(.02, .1), d[2]+r.gauss(0, .22)+lean[1]/h*.15]; m = math.sqrt(sum(a*a for a in d)); d = [a/m for a in d]; e = [q[i]+d[i]*L/n for i in range(3)]; capsule(w, q, e, rad*(1-k*.16), rad*(1-(k+1)*.16), r.choice(GHOST)); q = e
            if dep < 3 and k > 0:
                a = r.uniform(0, 6.283); u = .6+r.random()*.5; limb(q, [d[0]*.4+math.cos(a)*u, d[1]*.5+.2, d[2]*.4+math.sin(a)*u], L*r.uniform(.45, .65), rad*.52, dep+1)
    limb([x, y-.5, z], [lean[0]/h, 1, lean[1]/h], h*.62, max(.1, h*.042), 0)
    for k in range(6): a = k*1.05+r.random(); capsule(w, (x, y+.3, z), (x+math.cos(a)*h*.16, y-.35, z+math.sin(a)*h*.16), h*.035, .06, r.choice(GHOST))
def net(w, a, b, drop=1.6, seed=0, n=9, sag=.45):
    """A fishing net hung between two points."""
    r = random.Random(seed); a, b = np.array(a, float), np.array(b, float); G = []
    for i in range(n+1):
        t = i/n; p = a+(b-a)*t; p[1] -= sag*4*t*(1-t); D = drop*(.75+.35*math.sin(t*5+seed)); G.append([p-(0, D*j/5, 0)+np.array([r.gauss(0, .04), 0, r.gauss(0, .04)])*j for j in range(6)])
    for i in range(n+1):
        for j in range(6):
            if i < n and r.random() > .06: capsule(w, G[i][j], G[i+1][min(j+1, 5) if j % 2 else j], .035 if j else .05, .035, net_m if j else rope)
            if j < 5 and r.random() > .06: capsule(w, G[i][j], G[i][j+1], .035, .035, net_m)
    for i in range(0, n+1, 2): B = Brush(G[i][0]-.14, G[i][0]+.14); B.ball(G[i][0], .11, canvas_red if i % 4 else barn_a); B.to(w)
def islet(w, x, z, R=2.4, top=.6, seed=0, grass=True, q=1.0):
    """A small mound of silt and stone, flat enough to stand on."""
    E = R+1.8; B = Brush((x-E, -3, z-E), (x+E, top+.6, z+E)); an = np.arctan2(B.Z-z, B.X-x); d = np.hypot(B.X-x, (B.Z-z)/q); rr = R*(1+.13*np.sin(an*3+seed)+.08*np.sin(an*7+seed*2)); n = noise2(B.X, B.Z, .8, seed); f = hash2(np.floor(B.X*16), np.floor(B.Z*16), seed)
    h = np.where(d < rr*.8, top+(n-.5)*.14, top-(d-rr*.8)*1.2-(n-.5)*.3); h = np.where(h < .1, .1+(h-.1)*3.5, h); m = B.Y < h; t = h-B.Y; ids = pal(np.clip(n*.7+f*.3, 0, .999), [silt, dirt_a, rock_b, silt]); B.paint(m, np.broadcast_to(ids, B.a.shape)); g = pal(f*.999, [grass_c, grass_a, weed_a, rock_moss] if grass else [rock_b, silt, rock_moss, rock_d]); B.paint(m&(t < .13)&(B.Y > .28), g)
    if grass: B.paint((B.Y >= h)&(f > .9)&(d < rr*.95)&(d > rr*.45)&(B.Y < h+.08+.24*hash2(np.floor(B.X*16), np.floor(B.Z*16), seed+1)), pal(f*10-9, [grass_a, grass_d, weed_b]))
    soak(B.a, (B.X, B.Y, B.Z), .22, 0, seed); w.put(B.o, B.a); r = random.Random(seed)
    for k in range(5): a = k*1.256+r.random(); boulder(w, x+math.cos(a)*R*1.02, -.15, z+math.sin(a)*R*q*1.02, r.uniform(.3, .6), seed*7+k, ROCK+[wet_stone])
    if grass:
        for k in range(3):
            a = r.uniform(0, 6.28)
            for _ in range(9): px, pz = x+math.cos(a)*R*1.1+r.gauss(0, .22), z+math.sin(a)*R*q*1.1+r.gauss(0, .22); capsule(w, (px, -.8, pz), (px+r.gauss(0, .12), r.uniform(.5, 1.5), pz+r.gauss(0, .12)), .04, .03, r.choice([weed_b, thatch_b, weed_a]))
def rubble(w, x, z, n, spread, seed=0, y=-.2, s=(.25, .6), ids=None):
    r = random.Random(seed)
    for k in range(n): boulder(w, x+r.gauss(0, spread), y+r.uniform(-.1, .1), z+r.gauss(0, spread), r.uniform(*s), seed*11+k, ids or STONE)
def gothic(s, v, hw, spring):
    """Pointed arch opening: |s| from its middle, v over the floor."""
    k = hw*.75; R = hw+k; return np.where(v < spring, np.abs(s) < hw, (np.abs(s)+k)**2+(v-spring)**2 < R*R)

# ---------------------------------------------------------------- the chapel square
AX, AZ, AR, AY = -118.0, 4.0, 10.0, .5
POOLS = [(AX+6.1*math.cos(math.radians(a)), AZ+6.1*math.sin(math.radians(a))) for a in (20, 110, 200, 290)]
GATE_N, GATE_S, APSE = -92, 71, 180     # degrees: way in, way out, the wall behind the flame
def adist(a, b): return np.abs((a-b+180) % 360-180)
def arena(w):
    E = 13.4; B = Brush((AX-E, -3, AZ-E), (AX+E, 10.5, AZ+E)); dx, dz = B.X-AX, B.Z-AZ; d = np.hypot(dx, dz); an = np.degrees(np.arctan2(dz, dx)); G = (B.X, B.Y, B.Z)
    # the floor: rings of worn flags, a bell in blue stone in the middle, all on a rubble foot
    X2, Z2 = np.broadcast_arrays(B.X[:, 0, :], B.Z[:, 0, :]); D = d[:, 0, :]; A = an[:, 0, :]; rg = D/.92; ri = np.floor(rg); cnt = np.maximum(np.round(6.28*(ri+.5)*.92/1.15), 1); sg = (A/360+.5)*cnt+hs(ri, 3, 4); si = np.floor(sg); n = hs(ri*3, si % cnt, 5); arcw = 6.28*D/cnt
    j = np.minimum(np.minimum(rg-ri, ri+1-rg)*.92, np.minimum(sg-si, si+1-sg)*arcw); f = hs(X2*16, Z2*16, 6); big = fbm(X2, Z2, 3.2, 44, 3)
    fl = pal(np.clip(n*.75+f*.25, 0, .999), [stone_a, stone_b, stone_a, stone_c]); fl = np.where(big+(n-.5)*.16 < .42, pal(np.clip(n*.8+f*.2, 0, .999), [wet_stone, wet_stone_b, stone_b]), fl); fl = np.where((big+(f-.5)*.07 > .61), pal(f*.999, [rock_moss, rock_moss, weed_a]), fl); fl = np.where(j < .05, np.where(big > .5, weed_c, stone_gap), fl)
    ax_ = np.minimum(np.abs(X2-AX), np.abs(Z2-AZ)); ringm = (np.abs(D-3.55) < .16)|(np.abs(D-9.1) < .13); ray = (np.abs(((A+360+20) % 45)-22.5) < 1.6)&(D > 3.7)&(D < 9.0)&(n > .25)
    bq, bp = X2-AX, np.abs(Z2-AZ); bell = (bp < np.interp(bq, [-1.9, -1.6, -1.1, .3, .9, 1.3, 1.31, 1.55], [.3, .8, 1.0, 1.15, 1.45, 1.95, 2.0, 2.0]))&(bq > -1.9)&(bq < 1.55)&~((np.abs(bq-1.15) < .07)|(np.abs(bq+.95) < .06))|(np.hypot(bq-1.95, bp) < .42)|(np.abs(np.hypot(bq+2.2, bp)-.3) < .11); tx, tz = np.floor(X2/.1875), np.floor(Z2/.1875); te = hs(tx, tz, 9); chip = te*.4+big*.8 > .40; gro = ((np.floor(X2*16) % 3 == 0)|(np.floor(Z2*16) % 3 == 0))&(f > .35)
    fl = np.where((ringm|ray)&chip, pal(te*.999, [inlay, slate_b, inlay]), fl); fl = np.where((D < 3.4)&~bell&(big < .61)&chip, np.where(gro, wet_slate, pal(te*.999, [slate_a, inlay, slate_b, slate_a])), fl); fl = np.where(bell&chip, np.where(gro, stone_b, pal(te*.999, [inlay_b, stone_c, inlay_b, brass])), fl)
    edge = AR+1.45+.5*(noise2(X2, Z2, 1.4, 9)-.5); foot = (D[:, None, :] < edge[:, None, :]+np.clip(.5-B.Y, 0, 3)*.45+.35*(nz(B.X, B.Y, B.Z, .8, 4)-.5))&(B.Y < AY); B.paint(foot, 1); i, jj, k = np.nonzero(B.a); x, y, z = B.X.ravel()[i], B.Y.ravel()[jj], B.Z.ravel()[k]; B.a[i, jj, k] = laid(np.arctan2(z-AZ, x-AX)*11, y+9, 8, .5); B.paint(foot&(B.Y > AY-.2), fl[:, None, :])
    # pools: a dark kerb, water to the brim
    for px, pz in POOLS:
        q = np.hypot(B.X-px, B.Z-pz); B.paint((q < 1.85)&(B.Y < AY)&(B.Y > AY-.7)&(q > 1.5), np.where(np.abs(((np.degrees(np.arctan2(B.Z-pz, B.X-px))+360) % 30)-15) < 13.6, pal(hs(np.degrees(np.arctan2(B.Z-pz, B.X-px))/30+20, 1, 8)*.999, [stone_c, inlay_b, stone_c]), stone_gap)); B.paint((q < 1.5)&(B.Y < AY)&(B.Y > AY-.4), water); B.paint((q < 1.5)&(B.Y < AY-.4)&(B.Y > AY-.6), pal(hash2(np.floor(B.X*8), np.floor(B.Z*8), 3), [inlay, wet_stone_b, weed_c]))
    # the ring of the fallen chapel: windows with pointed arches, highest behind the flame, broken low toward the east
    m = (np.abs(d-(AR+.75)) < .95)&(B.Y >= AY); i, jj, k = np.nonzero(np.broadcast_to(m, B.a.shape)); x, y, z = B.X.ravel()[i], B.Y.ravel()[jj], B.Z.ravel()[k]; dd = np.hypot(x-AX, z-AZ); a = np.degrees(np.arctan2(z-AZ, x-AX)); v = y-AY; s = np.radians(a)*(AR+.75); c = dd-(AR+.75)
    N = 18; bay = 360/N; t = (a-APSE+360+bay/2) % 360; bi = np.floor(t/bay); e = (t/bay-bi-.5)*bay*math.pi/180*(AR+.75); ga = np.minimum(adist(a, GATE_N), adist(a, GATE_S)); back = np.cos(np.radians(a-APSE))*.5+.5; H = 1.0+6.6*back**1.5+2.4*(hs(bi, 1, 12)-.5)+1.7*(nn(s, 0*s, 0*s, 1.4, 3)-.5)*(1+back)+.5*(np.floor(nz(s, 0*s, c, .5, 7)*4)/4-.4)
    ap = np.minimum(bi, N-bi) < 1.5; hw = np.where(ap, 1.25, 1.02); spr = np.where(ap, 3.1, 2.3); sill = np.where(ap, .9, 1.0); H = np.where(ap, np.maximum(H, 7.2+.8*(nz(s, 0*s, 0*s, .8, 2)-.5)-1.3*np.abs(bi*(bi < 9)-(N-bi)*(bi > 9))*0), H)
    opn = gothic(e, v, hw, spr)&(v > sill); lip = gothic(e, v, hw+.2, spr)&~gothic(e, v, hw, spr)&(v > sill-.1); pier = np.abs(np.abs(e)-bay*math.pi/360*(AR+.75)) < .42; thick = np.where(pier&(v < H*.72), .68-.03*np.floor(v/1.6), np.where(lip, .52, .42)); base = (v < .5); thick = np.where(base, np.maximum(thick, .56), thick); band = np.abs(v-sill+.08) < .09; thick = np.where(band, thick+.09, thick)
    sub = np.abs(e)-hw*.5; trac = opn&(np.abs(c) < .11)&(back > .35)&((np.abs(e) < .075)&(v < spr+.75)|(gothic(sub, v, hw*.5, spr-.15)&~gothic(sub, v, hw*.5-.13, spr-.15)&(v > spr-.6))|(np.abs(np.hypot(e, v-spr-.95)-.27) < .07))&(nn(s, v, 0*s, 1.1, 14) > .4+.25*(v < spr-.8))
    ok = (np.abs(c) < thick)&(v < H)&(~opn|trac); gm = np.radians(ga)*(AR+.75); gw = gothic(gm, v, 1.7, 2.2); glip = gothic(gm, v, 2.02, 2.2)&~gw; arch = (gm < 2.75)&(v < 5.7+.9*(nn(s, 0*s, c, .9, 21)-.5))&(np.abs(c) < .58+.1*glip); ok = (ok|arch)&~gw
    mt = laid(s, v+9, 15, .44, d=np.maximum(thick-np.abs(c), 0)+.0); mt = np.where(lip|band|(glip&(gm < 2.75)), np.where((v/.5) % 1 < .1, stone_gap, pal(hs(v/.5, bi, 3)*.999, [stone_c, stone_a, stone_c])), mt); mt = np.where((v > H-.5)&(nz(x, y, z, .4, 9) > .5), rock_moss, mt)
    o = B.a[i, jj, k]; B.a[i, jj, k] = np.where(ok&(mt > 0), mt, o)
    soak(B.a, G, .62, .5, 31); w.put(B.o, B.a)
    # buttresses that still lean on the ring, fallen drums, rubble
    for q, h in ((150, 5.2), (165, 6), (195, 6), (210, 5), (236, 3.6), (125, 4)):
        a = math.radians(q); fr = Fr((AX+math.cos(a)*(AR+2.1), 0, AZ+math.sin(a)*(AR+2.1)), q); B = fr.brush((-1.3, -3, -.5), (1.4, h, .5)); lim = np.where(B.Y < h*.45, 1.25, np.where(B.Y < h*.8, .55, -.1))-.35*np.clip((B.Y-h*.3)/h, 0, 1); B.shade((B.X < lim-(.75 if 140 < q < 220 else 0))&(np.abs(B.Z) < .42), lambda u, v, z: laid(u+z, v+9, 60+int(q))); B.done(w, .6, .5, int(q))
    r = random.Random(8)
    for q, dist, L in ((-28, 9.0, 2.2), (47, 9.2, 1.6), (142, 8.9, 1.4), (-128, 9.1, 1.9)):
        a = math.radians(q); fr = Fr((AX+math.cos(a)*dist, AY+.36, AZ+math.sin(a)*dist), q+90+r.uniform(-14, 14), (r.uniform(-3, 3), 0)); B = fr.brush((-L/2, -.5, -.5), (L/2, .5, .5)); an2 = np.arctan2(B.Y, B.Z); B.shade(np.hypot(B.Y, B.Z) < .42+.035*np.cos(an2*10), lambda u, v, z: np.where(np.abs(((u+9) % 1.0)-.5) < .035, stone_gap, pal(np.clip(nz(u, v, z, .4, 3)*.7+hs(u*16, z*16, 4)*.3, 0, .999), STONE))); B.bite((L/2, .2, .1), .35, seed=int(q)+200, rough=.4); B.done(w, .55, 0, 3)
    for q in (-60, -10, 35, 118, 250): a = math.radians(q+r.uniform(-6, 6)); rubble(w, AX+math.cos(a)*(AR+2.3), AZ+math.sin(a)*(AR+2.3), 5, .8, q+300, s=(.3, .75))
    # the pedestal of the Tide flame, in the round of the apse
    x, z = FLAME[0], FLAME[2]; B = Brush((x-2.2, AY, z-2.2), (x+2.2, AY+2.4, z+2.2)); d = np.hypot(B.X-x, B.Z-z); a8 = np.cos(((np.degrees(np.arctan2(B.Z-z, B.X-x))+360) % 45-22.5)*math.pi/180); o = d*a8; v = B.Y-AY; f = hs(np.floor(B.X*16), np.floor(B.Z*16)+B.Y*48, 4)
    st3 = pal(np.broadcast_to(f, B.a.shape)*.999, STONE)
    for rr, h in ((1.75, .25), (1.25, .5)): B.paint((o < rr)&(v < h), st3); B.paint((o < rr+.01)&(o > rr-.13)&(np.abs(v-h+.04) < .05), stone_c); B.paint((np.abs(o-rr+.28) < .06)&(v < h)&(v > h-.06), inlay)
    B.paint((o < .62-.24*smooth(.5, .8, v)+.32*smooth(1.0, 1.35, v))&(v < 1.42), st3); B.paint((np.abs(v-.98) < .06)&(o < .42), inlay); B.paint((d < .46)&(v > 1.32)&(v < 1.42), 0); B.paint((d < .46)&(v > 1.24)&(v < 1.33), crystal_blue); B.paint((o < .74)&(o > .6)&(np.abs(v-1.36) < .07), inlay_b); w.put(B.o, B.a)

FLAME = (AX-7.9, AY+1.35, AZ)
TW = Fr((-139.8, 0, -1.6), 14, (-4.5, 2.5)); TH = 2.7; TB = 9.2; TS = 1.75      # the tower: frame, half width, belfry floor, stair width
def tower(w):
    f = TW; S = TH+TS; B = f.brush((-S-.5, -4, -S-.5), (S+.5, 21, S+.5)); X, Y, Z = B.X, B.Y, B.Z; x, z = np.abs(X), np.abs(Z); q = np.maximum(x, z); top = TB+4.1
    wid = TH+.14*(Y < 1.6)+.0*Y; sh = (q < wid+.16)&(q > TH-.62)&(Y < top)
    def wall(u, v, c):
        fx = np.abs(u) > np.abs(c); s = np.where(fx, c, u); o = np.where(fx, np.abs(u), np.abs(c)); d = TH+.14*(v < 1.6)-o; side = np.where(fx, np.sign(u)+2, np.sign(c)+7)
        cor = (np.abs(s) > TH-.42-.16*(np.floor(v/.42) % 2))&(v < TB-.2); crs = (np.abs(v-3.4) < .1)|(np.abs(v-6.6) < .1)|(np.abs(v-TB+.1) < .17)|(np.abs(v-top+.15) < .16)
        m = laid(s+side*11, v+9, 71, .44, d=np.maximum(d, 0)); m = np.where(d < 0, np.where(crs|(cor&(d > -.07)), 1, 0), m); m = np.where((crs|cor)&(d > -.16), pal(np.clip(hs(np.floor(v/.42), side, 4)*.7+hs(s*16, v*16, 5)*.3, 0, .999), [stone_c, stone_a, stone_c]), m)
        lan = gothic(s, v-4.1, .32, 1.1)&(v > 4.1)|gothic(s, v-.6, .3, 1.0)&(v > .9)&fx; lr = gothic(s, v-4.1, .5, 1.1)&(v > 3.95)&~lan; m = np.where(lr&(d > -.08), stone_c, m); m = np.where(lan&(d > .2)&(d < .3), np.where((np.floor(s*16) % 5 == 0)|(np.floor(v*16) % 6 == 0), wood_dark, gloom_glow), np.where(lan, 0, m))
        bel = gothic(s, v-TB, .95, 1.7)&(v > TB); br = gothic(s, v-TB, 1.2, 1.7)&(v > TB)&~bel; m = np.where(br&(d > -.1), stone_c, m); return np.where(bel, 0, m)
    B.shade(sh, wall); B.bite((TH, 7.4, -TH), 1.0, seed=3, rough=.8); B.bite((-TH, 5.6, TH), .8, seed=5, rough=.7); B.bite((TH, top+.4, TH), 1.5, seed=7, rough=.9)
    B.shade((q < TH-.55)&(Y < TB)&(Y > TB-.24), lambda u, v, c: boards(u, c, 5)); B.shade((q < TH-.5)&(np.abs(((X+9.1) % 1.3)-.65) < .1)&(Y < TB-.24)&(Y > TB-.5), lambda u, v, c: wood_dark)
    # the spire: slates over ribs, its top snapped and hanging
    sp = 5.6; R = lambda v: (TH+.55)*np.clip(1-(v-top)/sp, 0, 1)**1.12+.03; band = (Y > top-.1)&(Y < top+sp)&(q < R(Y)+.12)&(q > R(Y)-.42)
    def slate(u, v, c):
        fx = np.abs(u) > np.abs(c); s = np.where(fx, c, u); row = np.floor(v/.3); g = s/.32+hs(row, 2, 7); n = hs(row, np.floor(g)+fx*40, 8); d = R(v)-np.maximum(np.abs(u), np.abs(c))+.1*(1-(v/.3-row))-.04; return np.where((d > 0)&(d < .17)&(n > .05), np.where(((g-np.floor(g)) < .14)|(v/.3-row < .12), slate_c, pal(n*.999, SLATE)), np.where((d > .17)&(d < .32)&((np.abs(s)*16 % 11 < 2)|(np.abs(u)-np.abs(c) < .12)&(np.abs(u)-np.abs(c) > -.12)), wood_dark, 0))
    keep = B.a; B.a = np.zeros_like(keep); B.shade(band, slate); B.bite((1.6, top+2.0, 1.4), 1.15, seed=9, rough=1); B.bite((-1.2, top+3.4, .6), .6, seed=10, rough=.7); B.a[(Y > top+4.4+.3*np.floor(3*nz(X, 0*X, Z, .5, 3)))] = 0; B.a = np.where(keep > 0, keep, B.a)
    # the empty yoke where the bell hung
    B.box((-TH+.3, TB+3.3, -.16), (TH-.3, TB+3.65, .16), wood_dark); B.box((-.5, TB+3.0, -.13), (.5, TB+3.3, .13), iron); B.ball((0, TB+2.72, 0), .3, gloom_glow, (1, 1.15, 1)); B.paint((np.abs(np.hypot(X, Z)-.32) < .05)&(np.abs(Y-TB-2.72) < .4)&((np.arctan2(Z, X)*8/6.283 % 1) < .25), iron)
    # the stair of boards that winds up the outside
    m = (q > TH+.02)&(q < S)&(Y < TB+.1)&(Y > -.6)
    def steps(u, v, c):
        P = 2*(TH+TS/2); hp = P/2; east = (u > TH)&(np.abs(c) <= np.abs(u)+0*c); # once round: from the south-east corner north along the east side, west, south, and back east
        a = np.where((u > TH)&(c < TH), hp-np.clip(c, -hp, hp), np.where((c < -TH), P+hp-np.clip(u, -hp, hp), np.where(u < -TH, 2*P+np.clip(c, -hp, hp)+hp, 3*P+np.clip(u, -hp, hp)+hp))); a = np.where((u > TH)&(c >= TH), 0, a)
        tot = 3*P+hp; h = .35+np.clip(a/tot, 0, 1)*(TB-.35); st_ = np.floor(h/.22)*.22+.05; k = np.floor(a/.3); gap = ((a > P*.86-1.1)&(a < P*.86+.35))|((a > P*2.5)&(a < P*2.5+1.5)); o = np.maximum(np.abs(u), np.abs(c)); e = TH+TS-.22*hs(k, 3, 6)
        tread = (v < st_)&(v > st_-.13)&(o < e)&~gap; pole = (np.abs((a+.2) % 1.7-.12) < .09)&(((o > S-.3)&(o < S-.12)&(v < st_)&(v > st_-.5))|(np.abs(v-(st_-.3)) < .1)|(np.abs((v-st_+1.35)-(o-TH)*.85) < .1)&(v < st_-.1)); post = (np.abs((a+.2) % 1.7-.12) < .08)&(o > S-.26)&(o < S-.08)&(v > st_-.2); return np.where(tread&(a <= tot), pal(np.clip(hs(k, 5, 6)*.8+.2*hs(u*8, c*8, 3), 0, .999), [wood_b, wood_a, wood_c, wood_wet]), np.where(pole&(a <= tot), wood_dark, 0))
    keep = B.a; B.a = np.zeros_like(keep); B.shade(m, steps); B.a = np.where(keep > 0, keep, B.a); B.done(w, .8, .5, 21)

def mill(w):
    """The mill house stump with its great wheel, tilted, half in the water."""
    x, z = MILL; f = Fr((x, .62, z), -8, (1.5, 1)); house(w, f, 2.7, 2.5, 2.9, 1.8, seed=33, lit=1, stone=True, roof=False, walls=[(2.7, 3, 0, 1.7), (0, 3.0, 2.5, 2.3), (2.6, 1.6, 2.4, 2.6), (-2.7, 3.4, 2.5, 1.6)], holes=[('e', -.9, .9, 0, 2.6), ('w', -.9, .9, 0, 2.6)], tide=.75)
    g = Fr((x+.7, 1.7, z-4.0), -8, (0, 13)); R = 4.3; B = g.brush((-R-.2, -R-.2, -.75), (R+.2, R+.2, .75)); d = np.hypot(B.X, B.Y); a = np.degrees(np.arctan2(B.Y, B.X))+360; zz = np.abs(B.Z); gone = (a % 360 > 28)&(a % 360 < 62)
    wood = lambda u, v, q: pal(np.clip(nz(u, v, q*3, .5, 3)*.7+hs(u*16, v*16, 5)*.3, 0, .999), [wood_b, wood_dark, wood_a, wood_b]); rim = (zz > .48)&(zz < .64)&(d < R-.25)&(d > R-.75)&~gone; pad = ((a % 18) < 1.9)&(d > R-.8)&(d < R)&(zz < .62)&~(gone&(a % 360 > 34))&(hs(a/18, 1, 3) > .12); sp = (np.abs((a % 45)-22.5)*math.pi/180*d < .1)&(zz > .46)&(zz < .62)&(d < R-.4)&(hs(a/45, 2, 3) > .1); B.shade(rim|sp|pad, wood); B.shade((np.abs(d-R+.5) < .06)&(zz < .5)&~gone, lambda u, v, q: wood_dark); B.shade((d < .5)&(zz < .7), lambda u, v, q: wood_dark); B.shade((d < .24), lambda u, v, q: iron); B.done(w, 1.0, .7, 9)
    capsule(w, g.pt(0, 0, -.8), g.pt(0, 0, 2.6), .17, .17, wood_dark)
def grave(w, x, z, y, yaw, seed=0, h=1.0, cross=False):
    f = Fr((x, y, z), yaw, (random.Random(seed).uniform(-14, 14), random.Random(seed+1).uniform(-8, 8))); B = f.brush((-.45, -.6, -.14), (.45, h+.3, .14)); m = (np.abs(B.X) < .1)|((np.abs(B.Y-h*.72) < .1)&(np.abs(B.X) < .38)) if cross else (np.abs(B.X) < .34)&((B.Y < h-.34)|(np.hypot(B.X, B.Y-h+.34) < .34)); B.shade(m&(np.abs(B.Z) < .1)&(B.Y < h), lambda u, v, q: np.where(nz(u, v, q, .3, seed) > .62, rock_moss, pal(hs(u*16, v*16, seed)*.999, [stone_a, stone_b, stone_c]))); w.put(B.o, B.a)
def plinth(w, x, y, z, seed=0):
    """A round footing for a brazier; its top is .3 over y."""
    B = Brush((x-.9, y-.6, z-.9), (x+.9, y+.3, z+.9)); d = np.hypot(B.X-x, B.Z-z); f = hs(np.floor(B.X*16), np.floor(B.Z*16), seed); B.paint(d < np.where(B.Y < y+.12, .8, .62), pal(np.broadcast_to(f, B.a.shape)*.999, STONE)); B.paint((np.abs(d-.42) < .07)&(B.Y > y+.22), inlay); w.put(B.o, B.a)
VAULT = (-105.5, 37.5)
def vault(w):
    """The low crypt on its own mound; its door faces north and lifts when three braziers burn."""
    x, z = VAULT; islet(w, x, z+.2, 5.6, .6, 41, q=.95); f = Fr((x, .6, z+1.2), 0, (1.5, -1)); B = f.brush((-3.4, -1, -3.2), (3.4, 5.6, 3.4)); X, Y, Z = B.X, B.Y, B.Z; ax = np.abs(X)
    arc = np.where(Y < 1.7, ax < 1.75, ax**2+(Y-1.7)**2 < 1.75**2); outr = np.where(Y < 1.7, ax < 2.6, ax**2+((Y-1.7)*.93)**2 < 2.6**2)&(Z > -2.4)&(Z < 2.9); front = (ax < 2.9)&(Y < 3.5+.9*np.clip(1-ax/2.9, 0, 1)+.0)&(Z > -2.7)&(Z < -2.1); inn = arc&(Z > -2.2)&(Z < 2.3)&(Y > 0)
    st_ = lambda u, v, q: laid(np.where(np.abs(q+2.4) < .4, u, q+20), v+9, 47); B.shade(outr|front, st_); turf = outr&(Y > 2.6)&(np.hypot(ax, (Y-1.7)*.93) > 2.42); B.shade(turf, lambda u, v, q: pal(hs(u*16, q*16, 3)*.999, [grass_c, rock_moss, weed_a, grass_a])); B.paint((ax < 1.75)&(Y < 0)&(Y > -.2)&(np.abs(Z) < 2.6), pal(np.broadcast_to(hs(np.floor(X/.6), np.floor(Z/.6), 3), B.a.shape)*.999, STONE)); B.a[np.broadcast_to(inn, B.a.shape)] = AIR
    B.shade((np.abs(Z+2.72) < .1)&(ax < 1.15)&(Y < 3.0)&((ax > .8)|(Y > 2.6)), lambda u, v, q: np.where((v/.45) % 1 < .1, stone_gap, stone_c)); B.a[np.broadcast_to((ax < .8)&(Y > 0)&(Y < 2.6)&(Z > -3)&(Z < -2), B.a.shape)] = AIR; B.paint((np.abs(np.hypot(X, Y-3.35)-.3) < .06)&(Z > -2.78)&(Z < -2.6), inlay); B.paint((np.hypot(X, Y-3.35) < .12)&(Z > -2.78)&(Z < -2.6), crystal_blue); B.done(w, .5, 0, 5)
    for k, (dx, dz, c) in enumerate([(-3.6, -2.5, 0), (3.5, -2.2, 1), (4.2, .3, 0), (-4.4, .2, 1)]): grave(w, x+dx, z+dz, .55, k*13-20, k+3, 1.0, c)
HUT = (-55.0, 26.0)
def smokehouse(w):
    """A stone smokehouse at the landing; its side fell in and cracked rock fills the hole (bombs open it)."""
    x, z = HUT; y = CR['y']; f = Fr((x, y, z), 0); house(w, f, 2.5, 2.1, 2.7, 1.7, roofc=TILE, seed=51, lit=0, stone=True, deep=3, chimney=(1.5, .6, 5.6), holes=[('n', -.85, .85, 0, 2.25)], slates=[(-1.6, 3.3, 1.4, .9)], tide=.5)
    B = Brush((x-2.2, y, z-1.8), (x+2.2, y+2.7, z+1.8)); B.a[:] = AIR; w.put(B.o, B.a)
    lo, hi = CR['lo'], CR['hi']; B = Brush(lo, hi); n = nn(*np.broadcast_arrays(B.X, B.Y, B.Z), .5, 4); m = (np.abs(B.Z-(lo[2]+hi[2])/2) < .2+.18*n); B.a[:] = AIR; B.paint(m, cracked_rock); B.paint(m&(np.abs(nz(B.X, B.Y, B.Z*.3, .5, 8)-.5) < .035), AIR); w.put(B.o, B.a)
CR = dict(y=5.0625, lo=(HUT[0]-.8125, 5.0625, HUT[1]-2.375), hi=(HUT[0]+.8125, 7.25, HUT[1]-1.75))
MILL = (-102.3, 25.2)
BOAT = Fr((-82.6, -1.15, 36.4), -32, (7, 9))

# ---------------------------------------------------------------- the way through, place by place
def quay(w):
    """The old landing: steps down from the road, a stone quay, a leaning sign arch."""
    B = Brush((-57.6, -3, 8.6), (-50, 9.5, 16.6)); X, Y, Z = B.X, B.Y, B.Z; f = hash2(np.floor(X*16), np.floor(Z*16), 3); mid = np.abs(Z-12.4)
    st_ = 1.25+np.clip(np.ceil((X+54.4)/.36), 0, 99)*.3; gr = ground(X[:, 0, :], Z[:, 0, :])[:, None, :]; st_ = np.minimum(st_, np.maximum(gr+.02, 1.25)); n = noise2(X, Z, 1.1, 5); quayz = np.where(X < -54.4, 3.3+.3*n, 1.75+.3*n); inn = mid < quayz
    B.paint(inn&(Y >= st_)&(X > -57.2+.4*n), AIR); m = inn&(Y < st_)&(X > -57.3+.5*(n-.5)); gx = np.floor(X/.36); gz = np.floor(Z/.62+hs(gx, 1, 3)); top = pal(np.clip(hs(gx, gz, 4)*.75+f*.25, 0, .999), STONE); jn = ((Z/.62+hs(gx, 1, 3))-gz < .1)|((X/.36-gx) < .16); top = np.where(jn, stone_gap, np.where(noise2(X, Z, .9, 8) > .66, rock_moss, top)); i, j, k = np.nonzero(np.broadcast_to(m, B.a.shape)); B.a[i, j, k] = laid(X.ravel()[i]+Z.ravel()[k], Y.ravel()[j]+9, 4); B.paint(m&(Y > st_-.18), top)
    soak(B.a, (X, Y, Z), .5, .5, 2); w.put(B.o, B.a)
    for s in (-1, 1): stone_block(w, -54.6, 12.4+s*2.15-.25, -51.2, 12.4+s*2.15+.25, 1, 2.4, .05, 60+s); stone_block(w, -54.7, 12.4+s*2.2-.32, -54.0, 12.4+s*2.2+.32, 1, 3.0, .05, 70+s); boulder(w, -56.6, .4, 12.4+s*3.6, .8, 80+s); stone_block(w, -55.0, 12.4+s*3.05-.8, -54.5, 12.4+s*3.05+.8, 1, 2.0+.3*s, .05, 90+s); stone_block(w, -56.4, 12.4+s*3.6-.25, -54.6, 12.4+s*3.6+.25, .4, 1.9, .05, 94+s)
    # the arch of the village's name, crooked
    a, b = (-57.0, .4, 10.6), (-56.9, .4, 14.4); capsule(w, (-57.0, -2, 10.5), (-57.2, 5.5, 10.7), .16, .13, wood_b); capsule(w, (-56.9, -2, 14.4), (-56.7, 5.1, 14.6), .16, .13, wood_dark); capsule(w, (-57.3, 5.3, 10.1), (-56.6, 4.85, 15.2), .14, .12, wood_b); f = Fr((-57.05, 4.25, 12.4), 90, (-9, 0)); B = f.brush((-1.25, -.35, -.1), (1.25, .35, .1)); B.shade((np.abs(B.Z) < .07)&(np.abs(B.X) < 1.2-.1*hs(B.Y*4, 2)), lambda u, v, q: np.where(((np.abs(v) < .13)&(np.abs(((u+3) % .34)-.17) < .055+.05*(np.abs(v) < .03))&(np.abs(u) < .95)), wood_dark, boards(u, v, 3, .3, [wood_c, canvas_cream, wood_c]))); B.done(w, .2, 0); rope_line(w, (-57.1, 5.15, 11.5), f.pt(-1, .3, 0), 0, .035); rope_line(w, (-57, 5.0, 13.4), f.pt(1, .3, 0), 0, .035)
def table(w, x, y, z, yaw=0, lean=(0, 0), seed=0, L=1.5):
    f = Fr((x, y, z), yaw, lean); B = f.brush((-L/2, -.1, -.45), (L/2, .85, .45)); B.shade((B.Y > .72)&(B.Y < .82), lambda u, v, q: boards(u, q, seed)); B.paint((np.abs(np.abs(B.X)-L/2+.14) < .07)&(np.abs(np.abs(B.Z)-.33) < .07)&(B.Y < .74)&(B.Y > -.1), wood_dark); B.done(w, .3, 0)
def loom(w, x, y, z, yaw, seed=0):
    f = Fr((x, y, z), yaw, (2, -4)); P = lambda *p: f.pt(*p); r = random.Random(seed)
    for u in (-.8, .8):
        capsule(w, P(u, -.1, -.5), P(u, 1.9, -.45), .07, .07, wood_b); capsule(w, P(u, -.1, .5), P(u, 1.2, .5), .07, .06, wood_b); capsule(w, P(u, 1.15, .5), P(u, 1.8, -.45), .05, .05, wood_a)
    for v, q in ((1.85, -.45), (1.15, .5), (.4, .5)): capsule(w, P(-.95, v, q), P(.95, v, q), .07, .07, wood_c)
    for k in range(11):
        if r.random() > .25: capsule(w, P(-.62+k*.125, 1.8, -.42), P(-.62+k*.125+r.gauss(0, .03), r.choice((1.15, 1.15, .7)), .3), .03, .03, canvas_blue if k % 3 else canvas_cream)
def ferry_house(w):
    house(w, Fr((-73.4, .75, 10), 7, (1.5, -2)), 4.2, 3.5, 3.0, 2.7, seed=3, lit=.5, chimney=(1.6, -2.6, 7.4), holes=[('e', -.9, .9, 0, 2.5)], walls=[(-4.2, 1.0, -.2, 1.75), (-4.2, 2.6, .4, 1.2)], slates=[(-2.6, 4.6, 2.2, 2.1), (2.2, 4.3, -2.4, .8)], rafters=[(-3.6, 4.4, 2.4, 1.2)], roofc=SLATE)
    table(w, -72.2, .75, 12.2, 10, (0, 0), 4); barrel(w, -75.9, .72, 7.5, 1, 3); barrel(w, -75.0, .72, 7.3, .9, 4); crate(w, -71.0, .78, 7.8, .8, 5); net(w, (-76.9, 3.4, 12.9), (-73.6, 3.4, 13.2), 1.3, 3, 7, .3); capsule(w, (-74.6, .7, 8.4), (-76.4, 3.7, 11.8), .13, .1, wood_dark)
def loft(w):
    f = Fr((-89, .8, 5), -5, (-1, 1)); house(w, f, 7.3, 5.9, 3.1, 3.4, seed=12, lit=.8, roof=False, stone=False, walls=[(7.3, 1.6, 2.4, 2.4), (3.4, 2.2, -5.9, 2.7), (-2.4, 1.8, -5.9, 2.6), (7.3, 3.8, -2.5, 2.4), (-7.3, 4.2, 1.0, 2.6), (4.6, 4.8, 5.9, 2.6), (0.4, 3.9, 5.9, 1.3), (-7.3, 1.5, -2.6, 1.5), (7.3, 5.8, 1, 2.2), (-7.3, 5.8, -1, 1.6)], floorholes=[(4.6, -3.9, .75), (-5.3, 4.0, .7)])
    for u, q, h in ((-2.6, -2.2, 3.6), (2.6, -2.0, 4.2), (-2.6, 2.4, 4.3), (2.6, 2.5, 2.2)): B = f.brush((u-.2, -.1, q-.2), (u+.2, h, q+.2)); B.shade((np.abs(B.X-u) < .16)&(np.abs(B.Z-q) < .16)&(B.Y < h-.3*nz(B.X, 0*B.X, B.Z, .2, 3)), lambda a, b, c: pal(nz(a*3, b*.4, c*3, .5, 4)*.999, [wood_b, wood_dark, wood_a])); w.put(B.o, B.a)
    beam(w, f.pt(-4.4, 4.45, 2.3), f.pt(-1.2, 4.35, 2.4), .3, .3, 3); beam(w, f.pt(-2.6, 3.8, -5.4), f.pt(-2.6, 4.45, 2.9), .3, .3, 4); beam(w, f.pt(2.6, 4.3, -2.1), f.pt(4.6, .15, 1.4), .3, .3, 5)
    loom(w, *f.pt(-5.4, 0, -4.2), 20, 1); loom(w, *f.pt(.6, 0, 4.6), 178, 2); barrel(w, *f.pt(5.9, -.02, 4.7), 1, 6); crate(w, *f.pt(-6.2, 0, 1.9), .8, 7); crate(w, *f.pt(-6.3, 0, 2.8), .6, 8); net(w, f.pt(-6.9, 3.0, 2.6), f.pt(-2.7, 4.0, 2.3), 1.4, 5, 8)
def long_house(w):
    house(w, Fr((-89.7, -1.6, -10.4), -2, (1, 1.2)), 7.5, 4.4, 2.7, 3.6, seed=21, lit=.9, floor=False, chimney=(4.6, -1.0, 8.3), slates=[(5.6, 4.0, 3.4, 1.0), (-1.5, 5.0, -2.8, 1.3), (1.2, 4, 3.6, .7)], rafters=[(-1.5, 5, -2.8, .7)], deep=2.6, tide=.7+.0)
    # boards nailed up the slates: the way over the roof; a dormer; a broken mast against the eaves
    f = Fr((-91, .98, -5.9), 270, (38.5, 0)); B = f.brush((-.2, -.1, -.75), (6.1, .4, .75)); B.shade((np.abs(np.abs(B.Z)-.55) < .1)&(B.Y < .24)&(B.X < 5.9), lambda u, v, q: wood_dark); B.shade((np.abs(((B.X+.1) % .62)-.2) < .1+.03*hs(B.X/.62, 2, 3))&(np.abs(B.Z) < .72)&(B.Y > .16)&(B.Y < .3)&(hs(np.floor((B.X+.1)/.62), 4, 5) > .1), lambda u, v, q: pal(hs(u/.62, 1, 3)*.999, [wood_a, wood_c, wood_b])); w.put(B.o, B.a)
    house(w, Fr((-95.2, 1.75, -7.0), 88, (0, 2)), 1.3, .95, 1.0, .9, seed=22, lit=1, floor=False, deep=.9, over=.25, tide=.1, walls=[(-1.3, 1, 0, 1)])
    walkway(w, [(-91.2, .85, -.7), (-91.1, .85, -2.7)], 1.9, 31, miss=0); walkway(w, [(-91.0, .8, -4.2), (-90.9, .9, -6.0)], 1.9, 32, miss=0); walkway(w, [(-85.8, .72, -16.8), (-82.6, .72, -17.0)], 2.6, 33, miss=.04); barrel(w, -82.9, .7, -17.9, .9, 9); net(w, (-86.0, 2.6, -18.2), (-82.6, 2.4, -18.3), 1.4, 7, 7)
def red_house(w):
    house(w, Fr((-103.5, -1.2, -12.2), 12, (-2, -1.5)), 3.7, 3.5, 2.7, 2.4, seed=27, lit=1, floor=False, roofc=TILE, chimney=(-1.9, 1.4, 6.6), slates=[(-3.3, 3.4, 2.6, 1.6), (1.4, 3.7, 2.7, .7)], rafters=[(-4.0, 3.2, 3.2, 1.2)], deep=3)
    ys = Fr((-104.4, .72, -19.5), 3); B = ys.brush((-4.2, -.5, -3.2), (4.2, .2, 3.2)); B.shade((np.abs(B.X) < 4+.3*(hs(B.Z/.25, 3, 4)-.5))&(np.abs(B.Z) < 3)&(B.Y < 0)&(B.Y > -.14), lambda u, v, q: np.where(hs(q/.24, u/2.3, 6) < .03, 0, boards(u, q, 8))); B.shade((np.abs(((B.X+20) % 1.9)-.9) < .12)&(np.abs(B.Z) < 2.95)&(B.Y < -.13)&(B.Y > -.4), lambda u, v, q: wood_dark); B.done(w, .3, 0)
    r = random.Random(4)
    for u in (-4, -1.4, 1.4, 4):
        for q in (-3, 3): p = ys.pt(u, 0, q); pile(w, (p[0], -3, p[2]), (p[0]+r.gauss(0, .1), p[1]+r.choice((.1, .2, .9)), p[2]), .14, r.randrange(99))
    a, b, c = ys.pt(-3.6, 0, -2.8), ys.pt(0.2, 0, -2.9), ys.pt(3.7, 0, -2.6)
    for p in (a, b, c): capsule(w, (p[0], -2.5, p[2]), (p[0]+.1, 3.4, p[2]), .11, .08, wood_b)
    net(w, (a[0], 3.2, a[2]), (b[0], 3.2, b[2]), 1.9, 2, 9); net(w, (b[0], 3.2, b[2]), (c[0], 3.2, c[2]), 1.5, 9, 9); barrel(w, *ys.pt(3.3, -.02, 2.3), .95, 11); crate(w, *ys.pt(-3.4, 0, 2.4), .7, 12)
INN = Fr((-116.4, .8, -20.0), -3, (1, -1.2))
def inn(w):
    f = INN; house(w, f, 7.2, 4.9, 3.5, 3.1, seed=44, lit=.55, chimney=(3.4, -4.6, 8.6), holes=[('e', -.95, .95, 0, 2.6), ('s', -3.7, -1.9, 0, 2.6)], walls=[(2.6, 2.6, 4.9, 1.9), (-7.2, 3.4, 1.8, 1.5)], slates=[(1.8, 5, 3.0, 2.9, (1.3, 1, 1)), (-4.6, 5.4, -2.6, 1.3), (5.2, 5.2, -2.4, .9)], rafters=[(1.9, 4.6, 3.4, 1.6)], floorholes=[(4.9, 3.3, .7)])
    # the bar, tables, a stair to the little gallery where the innkeeper kept his things
    B = f.brush((-1, 0, -4.7), (3.4, 1.2, -2.6)); B.shade((B.Z > -3.4)&(B.Z < -2.9)&(B.X > -.4)&(B.X < 2.6)&(B.Y < 1.0), lambda u, v, q: np.where(v > .9, wood_c, np.where(((u+9) % .5) < .06, wood_dark, wood_b))); B.shade((B.Z < -4.35)&(B.X > -.6)&(B.X < 2.8)&((np.abs(B.Y-1.1) < .05)|(np.abs(B.Y-.6) < .05)), lambda u, v, q: wood_a); w.put(B.o, B.a)
    r = random.Random(6)
    for k in range(7): p = f.pt(-.3+k*.42, 1.14, -4.5); B = Brush((p[0]-.12, p[1], p[2]-.12), (p[0]+.12, p[1]+.4, p[2]+.12)); h = r.uniform(.2, .36); B.cyl(p[0], p[2], p[1], p[1]+h, .075, r.choice([leaf_b, inlay, stone_c, rust])); B.to(w)
    table(w, *f.pt(-4.6, 0, 3.4), 10, (0, 0), 2); table(w, *f.pt(4.6, .25, -2.6), 60, (24, 0), 3); barrel(w, *f.pt(3.2, -.02, -4.1), 1, 13); barrel(w, *f.pt(6.3, -.02, -4.0), 1, 14); crate(w, *f.pt(-6.4, 0, 3.8), .8, 15); beam(w, f.pt(.9, .3, 4.4), f.pt(3.6, 3.6, 1.0), .28, .3, 7)
    B = f.brush((-7, -.1, -4.8), (-1.4, 3.6, -1.4)); B.shade((B.X < -4.2)&(B.Z < -1.6)&(np.abs(B.Y-1.8) < .1), lambda u, v, q: boards(q, u, 9)); B.shade((B.X < -4.0)&(B.X > -4.25)&(B.Z < -1.6)&(np.abs(B.Y-1.6) < .14)|(np.abs(B.X+4.2) < .09)&(np.abs(B.Z+1.75) < .09)&(B.Y < 2.85)|(np.abs(B.X+4.2) < .05)&(B.Z < -3.2)&(B.Z > -4.8)&(np.abs(B.Y-2.75) < .06), lambda u, v, q: wood_dark)
    top = np.floor((-1.7-B.X)/.3)*.225; B.shade((B.X > -4.2)&(B.X < -1.7)&(B.Z < -1.9)&(B.Z > -3.15)&(B.Y < top+.23)&(B.Y > top-.05)&(B.Y < 1.9), lambda u, v, q: np.where(((-1.7-u)/.3) % 1 < .2, wood_dark, wood_a)); w.put(B.o, B.a)
    # its sign: a drowned lantern, over the door
    p = f.pt(7.3, 3.0, 1.9); q = f.pt(8.7, 3.2, 1.9); capsule(w, p, q, .07, .06, iron); s = Fr((q[0]-.6, q[1]-.75, q[2]), -3, (8, 0)); B = s.brush((-.5, -.5, -.1), (.5, .5, .1)); B.shade((np.abs(B.Z) < .06)&(np.hypot(B.X, B.Y) < .46), lambda u, v, c: np.where((np.abs(u) < .16)&(np.abs(v) < .22), gloom_glow, np.where(np.hypot(u, v) > .38, wood_dark, canvas_blue))); w.put(B.o, B.a)
def fore_deck(w):
    walkway(w, [INN.pt(-2.8, 0, 4.8), (-119.0, .72, -12.8)], 1.9, 51); f = Fr((-118.7, .72, -10.9), 2); B = f.brush((-3, -.5, -2), (3, .2, 2)); B.shade((np.abs(B.X) < 2.8)&(np.abs(B.Z) < 1.85+.3*(hs(B.X/.26, 2, 5)-.5))&(B.Y < 0)&(B.Y > -.14), lambda u, v, q: boards(q, u, 10, .26)); B.shade((np.abs(np.abs(B.Z)-1.3) < .12)&(np.abs(B.X) < 2.8)&(B.Y < -.13)&(B.Y > -.4), lambda u, v, q: wood_dark); B.done(w, .3, 0)
    for u in (-2.7, 0, 2.7):
        for q in (-1.7, 1.7): p = f.pt(u, 0, q); pile(w, (p[0], -3, p[2]), (p[0], p[1]+(.95 if u else .1), p[2]), .14, int(u*9+q*3))
    rope_line(w, (-121.4, 1.55, -12.6), (-121.4, 1.55, -9.2), .3); crate(w, -116.5, .7, -12.0, .7, 16)
def crossing(w):
    """The way back over the ice: small dry places 7 m apart, each with its own face."""
    a = math.radians(GATE_S); x, z = AX+18.5*math.cos(a), AZ+18.5*math.sin(a); islet(w, x, z, 2.3, .6, 1); lamp_post(w, x-1.9, z+1.2, 2.6, (-.5, .3), 3)
    mill(w); islet(w, MILL[0]+.4, MILL[1]+.6, 3.3, .35, 2, grass=False)
    x, z = -92, 28; islet(w, x, z, 2.5, .65, 3); ghost_tree(w, x-.7, .6, z+.9, 7.4, 5, (1.8, 1.2))
    house(w, Fr((-81.4, -2.6, 26), 24, (3, -4)), 2.9, 2.4, 1.7, 2.3, seed=61, floor=False, lit=0, roofc=TILE, chimney=(1.9, .2, 6.6), deep=1, slates=[(-2.3, 3, 1.6, .9)], tide=.5)
    x, z = -71.6, 22.6; islet(w, x, z, 2.8, .65, 5)
    for k, (dx, dz) in enumerate(((-1.6, -1.3), (-.2, -1.9), (1.5, -1.4), (-2.0, .5))): grave(w, x+dx, z+dz, .55, -15+k*17, k+20, .95, k == 1)
    boat(w, x+1.0, .35, z+2.0, 24, (4, 14), 3.8, .8, 4); walkway(w, [(-63.6, .6, 19.4), (-60.6, .75, 19.7), (-58.0, 1.65, 20.4)], 2.1, 61, miss=.05)
def south_corner(w):
    vault(w); islet(w, -117, 32.4, 2.4, .6, 7); plinth(w, -117, .6, 32.4, 1); islet(w, -93.6, 38, 2.3, .6, 8); plinth(w, -93.6, .6, 38, 2); plinth(w, MILL[0], .62, MILL[1]+.3, 3)
    for dx, dz, h, s in ((-1.7, .6, 3.4, 1), (1.6, -1.2, 1.3, 2), (.8, 1.8, 2.2, 3)):   # broken columns
        f = Fr((-117+dx, .3, 32.4+dz), 20*s, (s*2-4, 3-s)); B = f.brush((-.55, -1, -.55), (.55, h, .55)); an = np.arctan2(B.Z, B.X); d = np.hypot(B.X, B.Z); B.shade(((d < .36+.03*np.cos(an*10))|(B.Y < .35)&(d < .5))&(B.Y < h-.5*nz(B.X, 0*B.X, B.Z, .4, s)), lambda u, v, q: np.where(((v+.1) % .95) < .06, stone_gap, pal(np.clip(nz(u, v, q, .4, s)*.7+.3*hs(u*16, q*16+v*50, 2), 0, .999), STONE))); B.done(w, .8, .3, s)
    B = Brush((-95.6, 0, 38.2), (-93.6, 1.8, 40.2)); 
    ghost_tree(w, -94.8, .5, 39.2, 4.4, 9, (-1.5, .8))
    f = boat(w, *BOAT.c, -32, (7, 9), 9.4, 2.1, 6, canvas_blue, k=1.75); B = f.brush((-4.4, .6, -2), (4.4, 6.6, 2)); wd = 1.85*np.clip(1-(np.abs(B.X)*2/9.4)**2.6, 0, 1); B.shade((np.abs(B.Z) < wd)&(np.abs(B.Y-1.3) < .08)&((B.X > .6)|(B.X < -2.6)), lambda u, v, q: boards(u, q, 66)); w.put(B.o, B.a); capsule(w, f.pt(-.4, .2, 0), f.pt(-1.0, 6.6, .2), .17, .11, wood_b); capsule(w, f.pt(-2.7, 5.0, -.6), f.pt(1.6, 5.4, .8), .09, .08, wood_a); rope_line(w, f.pt(-1, 6.4, .2), f.pt(4.3, 2.0, 0), .5); rope_line(w, f.pt(-1, 6.4, .2), f.pt(-4.3, 2.0, 0), .7); net(w, f.pt(-2.5, 4.9, -.5), f.pt(1.4, 5.2, .7), 2.2, 11, 9, .2)
def stack(w, x, z, h, yaw=0, lean=(3, -4), seed=0):
    """A chimney that stands alone; its house is gone."""
    B = Fr((x, 0, z), yaw, lean).brush((-.7, -3, -.6), (.7, h, .6)); X, Z = B.X, B.Z; m = (np.abs(X) < .5)&(np.abs(Z) < .42)|(np.abs(X) < .62)&(np.abs(Z) < .54)&((np.abs(B.Y-h+.5) < .12)|(B.Y < .5)); B.shade(m&~((np.abs(X) < .22)&(np.abs(Z) < .16)&(B.Y > h-1)), lambda u, v, q: laid(np.where(np.abs(u) > np.abs(q)*1.1, q, u+3), v+9, seed, .2, [stone_b, tile_b, stone_a, tile_a])); B.bite((.5, h, .3), .5, seed=seed, rough=.6); B.done(w, .8, .5, seed)
def scenery(w):
    """The rest of the village: roofs nobody can reach, posts, masts, dead trees."""
    H = [(-72, -4.6, 24, (5, -3), 3.4, 3.0, -1.2, SLATE, 101), (-71.6, -15.8, -34, (-4, 5), 3.0, 2.5, -1.8, TILE, 102), (-94.6, -25.6, 8, (3, 6), 2.6, 2.3, -2.2, SLATE, 103), (-131.5, 21.5, 40, (-6, 3), 3.4, 2.9, -1.7, SLATE, 104), (-126.5, 31, -12, (4, -7), 2.6, 2.4, -2.3, TILE, 105),
         (-73.5, 33.2, 62, (3, 5), 3.0, 2.6, -2.1, SLATE, 106), (-82.5, 17.8, -20, (-7, 3), 2.2, 1.9, -2.7, SLATE, 108), (-64.8, -4.6, 70, (-4, -4), 2.0, 1.8, -1.6, TILE, 109)]
    for x, z, yaw, le, hx, hz, y, rc, sd in H:
        r = random.Random(sd); house(w, Fr((x, y, z), yaw, le), hx, hz, 2.7, hz*r.uniform(.8, 1.0), seed=sd, lit=.6, floor=False, roofc=rc, deep=2, chimney=(r.choice((-1, 1))*hx*.5, hz*.35*r.choice((-1, 1)), 2.7+hz*1.25), slates=[(r.uniform(-1, 1)*hx*.7, 3.6, r.choice((-1, 1))*hz*.6, r.uniform(.7, 1.6)), (hx*r.choice((-.9, .9)), 4, r.choice((-1, 1))*hz*.4, 1.1)], rafters=[(hx*r.choice((-1, 1)), 3.6, r.choice((-1, 1))*hz*.7, .9)], tide=.7)
    for k, (x, z, h) in enumerate(((-131.6, -14.4, 4.4), (-107.6, -29.4, 3.4), (-78.6, -11.2, 3.6), (-126.8, 25.4, 3.6), (-88.0, 41.6, 3.2), (-98.2, 11.8, 4.0))): stack(w, x, z, h, k*31, (k*2-5, 4-k), 200+k)
    for k, (x, z, h) in enumerate(((-60.8, 8.7, 3.2), (-68.4, 14.4, 2.8), (-79.6, 4.6, 3.3), (-98.6, -2.6, 2.6), (-99.6, 5.4, 3.2), (-103.6, 9.6, 2.4), (-107.6, -2.8, 3.0), (-124.6, -12.6, 3.0), (-108.0, 15.2, 2.7), (-97.4, 17.4, 2.2), (-87.4, 20.4, 2.9), (-76.6, 27.6, 2.6), (-128.4, 17.0, 2.8))): r = random.Random(k); lamp_post(w, x, z, h, (r.uniform(-.9, .9), r.uniform(-.8, .8)), k)
    for k, (x, z, h) in enumerate(((-101.6, .4, 7.5), (-79.8, -5.6, 6.5), (-124.5, 21.6, 6), (-65.4, 4.6, 5), (-110.2, 28.8, 4.6), (-126, -18.4, 6), (-99, 32.4, 5), (-88.2, 13.6, 5.2), (-139.4, 10.4, 6.6))): ghost_tree(w, x, -1.9, z, h+2, k+40, (random.Random(k).uniform(-2, 2), random.Random(k+9).uniform(-2, 2)))
    for x, z, yaw, le, sd in ((-66.3, 15.2, 40, (14, 10), 1), (-101.0, -17.6, 80, (-10, 14), 2), (-103.2, 13.0, 15, (16, -6), 3), (-78.8, 13.4, -30, (-18, 8), 5)): boat(w, x, -.65, z, yaw, le, 4.6, .9, sd, [canvas_red, canvas_blue, canvas_cream][sd % 3])
    for k, (x, z) in enumerate(((-83.6, -1.8), (-99.4, -20.8), (-128.6, -8.8), (-106.4, 20.2), (-88.6, 32.6), (-76.8, 20.4))):  # fallen timbers, sticking out
        r = random.Random(k+60); a = r.uniform(0, 6.28); beam(w, (x, -1.4, z), (x+math.cos(a)*2.6, r.uniform(1.0, 2.6), z+math.sin(a)*2.6), .3, .3, k)
def build(w):
    quay(w); walkway(w, [(-56.6, 1.22, 12.4), (-60.4, .95, 12.2), (-63.4, .72, 11.6)], 2.3, 11); walkway(w, [(-65.0, .72, 11.3), (-69.4, .78, 10.4)], 2.3, 12, tilt=3)
    ferry_house(w); beam(w, (-77.4, .72, 9.3), (-82.2, .82, 6.4), 1.15, .5, 3); long_house(w); loft(w); red_house(w); inn(w); fore_deck(w); arena(w); tower(w); crossing(w); south_corner(w); smokehouse(w); scenery(w)

_a = math.radians(GATE_S); _l = (AX+18.5*math.cos(_a), .65, AZ+18.5*math.sin(_a)); _b = TW.pt(0, TB, 0)
def _g(*p): return [tuple(round(float(c), 2) for c in q) for q in p]
def _gl(n, *p): return dict(kind='glimmers', name=n, pos=_g(p[0])[0], points=_g(*p))
PLACES = [
    dict(kind='sign', name='lowwick_sign', pos=(-55.9, 1.25, 10.2), yaw=0, text='LOW WICK. Mind the step. (Someone has scratched below: all of them.)'),
    dict(kind='lamp', name='lw_shore', pos=(-55.6, 1.25, 14.8), yaw=180), dict(kind='lamp', name='lw_loft', pos=(-94.0, .8, 2.2), yaw=0), dict(kind='lamp', name='lw_netyard', pos=(-101.5, .72, -18.3), yaw=180),
    dict(kind='lamp', name='lw_square_gate', pos=(-116.8, .72, -10.0), yaw=270, note='right before the boss'), dict(kind='lamp', name='lw_square', pos=(AX+4.9, AY, AZ+6.6), yaw=235, after='bellringer', note='at the arena edge, lit after the fight'), dict(kind='lamp', name='lw_ice', pos=(_l[0]+.9, .6, _l[2]+1.0), yaw=250),
    dict(kind='boss_arena', name='chapel_square', pos=(AX, AY, AZ), radius=9.4, boss='bellringer', pools=[(round(a, 2), AY, round(b, 2)) for a, b in POOLS], pool_radius=1.5, gates=_g((AX+11*math.cos(math.radians(GATE_N)), AY, AZ+11*math.sin(math.radians(GATE_N))), (AX+11*math.cos(_a), AY, AZ+11*math.sin(_a)))),
    dict(kind='flame', name='tide_flame', what='tide', pos=FLAME, yaw=0, after='bellringer'),
    dict(kind='enemy', name='lw_g1', group='loft', pos=(-90.5, .8, 6.0), what=['gloomling']*3, spots=_g((-90.5, .8, 7.0), (-92.5, .8, 4.2), (-88.0, .8, 3.2))),
    dict(kind='enemy', name='lw_g2', group='netyard', pos=(-104.8, .72, -19.4), what=['spitter', 'gloomling', 'gloomling'], spots=_g((-106.4, .72, -20.2), (-103.4, .72, -19.0), (-104.8, .72, -18.2))),
    dict(kind='enemy', name='lw_g3', group='inn', pos=(-117.5, .8, -19.5), what=['spitter', 'spitter', 'gloomling', 'gloomling'], spots=_g((-121.6, .8, -18.4), (-120.2, .8, -20.6), (-115.9, .8, -19.4), (-114.4, .8, -18.2))),
    dict(kind='enemy', name='lw_g4', group='vault', pos=(-105.5, .6, 34.0), what=['husk'], spots=_g((-105.5, .6, 34.0))),
    dict(kind='enemy', name='lw_g5', group='tree_islet', pos=(-91.4, .65, 27.0), what=['spitter'], spots=_g((-91.4, .65, 27.0))),
    dict(kind='enemy', name='lw_g6', group='graves', pos=(-71.6, .65, 22.6), what=['gloomling', 'gloomling', 'spitter'], spots=_g((-70.6, .65, 22.0), (-72.6, .65, 23.2), (-71.9, .65, 21.8))),
    dict(kind='chest', name='lw_raft', pos=(-84.3, .72, -16.9), yaw=180, item='glimmers', note='behind the long house roof, dry'), dict(kind='chest', name='lw_gallery', pos=INN.pt(-6.0, 1.9, -2.6), yaw=0, item='oil'),
    dict(kind='chest', name='lw_belfry', pos=TW.pt(-1.1, TB, -.4), yaw=14, item='glimmers'), dict(kind='chest', name='lw_boat', pos=BOAT.pt(2.7, 1.4, 0), yaw=148, item='page'),
    dict(kind='chest', name='lw_vault', pos=(VAULT[0], .6, VAULT[1]+2.4), yaw=270, item='heart'), dict(kind='chest', name='lw_smokehouse', pos=(HUT[0], CR['y'], HUT[1]+1.2), yaw=270, item='glimmers', note='behind cracked rock, for later'),
    dict(kind='brazier', name='lw_br1', group='low_vault', pos=(MILL[0], .92, MILL[1]+.3)), dict(kind='brazier', name='lw_br2', group='low_vault', pos=(-117, .9, 32.4)), dict(kind='brazier', name='lw_br3', group='low_vault', pos=(-93.6, .9, 38)),
    dict(kind='door', name='lw_vault_door', group='low_vault', pos=(VAULT[0], .6, VAULT[1]-1.35), yaw=270, size=(1.6, 2.6), model='stone slab'),
    dict(kind='crack', name='lw_crack', pos=tuple((a+b)/2 for a, b in zip(CR['lo'], CR['hi'])), size=tuple(b-a for a, b in zip(CR['lo'], CR['hi']))),
    _gl('lw_t1', (-59, 1.7, 12.3), (-62, 1.5, 11.9), (-64.2, 2.0, 11.4), (-67, 1.5, 10.9)), _gl('lw_t2', (-79, 1.4, 8.4), (-80.6, 1.4, 7.4)), _gl('lw_t3', (-91.1, 1.9, -3.4), (-91, 2.4, -7), (-91, 4.0, -9), (-93.5, 5.5, -10.3), (-96.5, 5.5, -10.4), (-99.5, 5.9, -10.7)),
    _gl('lw_t4', (-104, 4.8, -11.4), (-103.4, 3.6, -13.8), (-103.2, 2.2, -16.0)), _gl('lw_t5', (-119.3, 1.5, -14.2), (-118.6, 1.5, -11), (-118.4, 2.0, -8.2)), _gl('lw_raft_hint', (-87, 3.4, -13.2), (-85.6, 2.0, -15.4)),
    _gl('lw_ice1', (-114.0, 1.3, 15.6), (-113.2, 1.3, 17.4)), _gl('lw_ice2', (-108.6, 1.3, 22.4), (-106.4, 1.3, 23.8), (-97.6, 1.3, 26.4), (-95.8, 1.3, 27.0)), _gl('lw_ice3', (-88, 1.3, 27.4), (-85.8, 1.3, 26.9), (-77.4, 1.3, 24.8), (-75.4, 1.3, 23.8), (-67.4, 1.3, 21.4), (-65.4, 1.3, 20.4)),
    _gl('lw_stair', TW.pt(3.4, 1.2, 1), TW.pt(1, 3.6, -3.4), TW.pt(-3.4, 5.6, 0), TW.pt(0, 8.2, 3.4)),
    dict(kind='sound', name='lw_s1', what='water', pos=(-70, .5, 6), radius=14), dict(kind='sound', name='lw_s2', what='creak', pos=(-90, 3, 0), radius=12), dict(kind='sound', name='lw_s3', what='creak', pos=(-116.4, 3, -20), radius=10), dict(kind='sound', name='lw_s4', what='drips', pos=(-105.5, 2, 38), radius=8), dict(kind='sound', name='lw_s5', what='water', pos=(-102, .5, 22), radius=14), dict(kind='sound', name='lw_s6', what='wind', pos=_b, radius=12),
    dict(kind='fall_back', name='lw_fall_1', pos=(-66, -1.5, 8), size=(18, 2, 24), to=(-57, 1.25, 12.4)), dict(kind='fall_back', name='lw_fall_2', pos=(-88, -1.5, 2), size=(22, 2, 26), to=(-94, .8, 3)), dict(kind='fall_back', name='lw_fall_3', pos=(-110, -1.5, -17), size=(28, 2, 14), to=(-102, .72, -18.6)),
    dict(kind='view', name='lw_view_shore', pos=(-52, 6.5, 14), look=(-110, 2, 0)), dict(kind='view', name='lw_view_roofs', pos=(-87, 7.6, -9.5), look=(-125, 2, 3)), dict(kind='view', name='lw_view_square', pos=(-106, 5.5, 8), look=(-130, 4, 1)),
]
if __name__ == '__main__':
    import time; t = time.time(); w = World()
    for f in (build,): f(w)
    w.save(os.path.dirname(os.path.abspath(__file__))+'/../out/lowwick.pkl'); print(f'{time.time()-t:.0f} s')
