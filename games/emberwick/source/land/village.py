"""Wickhaven: the village square, the cottages, the harbour, the mill and the beach where the story starts.
Houses are painted straight in a small world of their own (front to +z, floor at y 0) and then `place`d: turned to any
angle, leaning and bent a little, so nothing in the village is square to anything else."""
from terrain import *
from mats import *
from pieces import *
import math, random
R = random.Random(11)
# ---------------------------------------------------------------- our own colours
warm = [mat('hearthstone_a', '#8f8472'), mat('hearthstone_b', '#7b7161'), mat('hearthstone_c', '#9d927f')]
lime = {'cream': PLASTER, 'ochre': [mat('lime_ochre', '#c3a067'), mat('lime_ochre_b', '#b08e58')], 'rose': [mat('lime_rose', '#bd8f7b'), mat('lime_rose_b', '#a97e6c')],
        'blue': [mat('lime_blue', '#94a7ad'), mat('lime_blue_b', '#83969e')], 'sage': [mat('lime_sage', '#9fa88a'), mat('lime_sage_b', '#8e977b')]}
sand_wet = mat('sand_wet', '#94825f', .6); grime = mat('grime', '#7f7660'); tar = mat('wood_tar', '#2a201a', .8); glass = mat('glass_dark', '#1c2935', .2); dim = mat('window_dim', '#d08a44', .8, glow=.3, var=.08); curtain = mat('curtain', '#a8653c', .9, glow=.12)
AMBER = mat('lantern_glow', '#ffb866', .8, glow=1., var=.05); ember = mat('ember_glow', '#ff7a2c', .8, glow=.9, var=.2); coal = mat('coal', '#24201f', .95); brick_a = mat('brick_a', '#8b5340'); brick_b = mat('brick_b', '#774638')
sh_g = mat('paint_green', '#3f6a55', .8); sh_b = mat('paint_blue', '#3f6585', .8); sh_r = mat('paint_red', '#94402f', .8); sh_y = mat('paint_mustard', '#b28a3c', .8); white = mat('paint_white', '#dcd6c6', .85)
fl_r = mat('flower_red', '#c9483c'); fl_y = mat('flower_yellow', '#e0b34a'); fl_p = mat('flower_pink', '#d98ba0'); ivy_a = mat('ivy_a', '#3d6b42'); ivy_b = mat('ivy_b', '#2c5236'); weed = mat('sea_weed', '#3e5a40')
bread = mat('bread', '#c98f48'); bread_b = mat('bread_b', '#a96f34'); fish = mat('fish', '#94a9b4', .35); pumpkin = mat('pumpkin', '#cf7a2c'); apple = mat('apple', '#a8392c'); cloth_w = mat('linen', '#e2dccb'); net = mat('net', '#7f8a6c'); bottle = mat('bottle', '#4f7d5e', .25)
FLOW = [fl_r, fl_y, fl_p, white]; BRICK = [brick_a, brick_b]; DARKW = [wood_dark, tar, wood_b]
STRIPE = dict(red=(canvas_red, canvas_cream), blue=(canvas_blue, canvas_cream), must=(sh_y, canvas_cream))

# ---------------------------------------------------------------- the shape of the ground here
SQ = (0, 94); SQ_Y = 4.0; TER_Y = 5.0; KN = (29, 73); KN_Y = 7.6; QY = 2.2; MILL = (-44, 88); MILL_Y = 6.4; ISLET = (33.5, 147)
def sup(x, z, c, rx, rz, p=4): return (np.abs((x-c[0])/rx)**p+np.abs((z-c[1])/rz)**p)**(1/p)
def outline(c, rx, rz, p=4, n=40):
    o = []
    for k in range(n+1):
        a = 2*math.pi*k/n; u, v = math.cos(a), math.sin(a); r = (abs(u)**p+abs(v)**p)**(-1/p); o.append((c[0]+rx*r*u, c[1]+rz*r*v))
    return o
STAIRS = [  # foot, head, width, y foot, y head
    ((0, 109.2), (0, 104.0), 6.4, 2.62, SQ_Y), ((-10.4, 93.4), (-12.5, 93.4), 3.6, SQ_Y, TER_Y),
    ((10.6, 80.2), (18.9, 75.9), 3.0, 4.0, KN_Y), ((24.4, 92.4), (25.6, 89.2), 0, 0, 0)][:3]
LANES = [  # points, half width, kind (1 round cobbles, 4 trodden earth)
    ([(0, 84.5), (0, 78), (1.6, 70)], 1.9, 1), ([(0, 108.6), (0, 117)], 2.6, 1), ([(-1, 109.8), (-7, 106.2), (-14, 110.4), (-22, 116)], 1.6, 1),
    ([(-9, 86.5), (-15, 82.2), (-24, 82.6), (-34, 86), (-40.5, 87.5)], 1.25, 4), ([(10, 97.6), (17, 98.8), (25, 99.4), (32, 101), (35, 106.5), (33, 113), (25, 120)], 1.4, 1),
    ([(6.5, 85.5), (9, 82.2), (11, 80)], 1.6, 1), ([(26.5, 99), (28.2, 92), (27.2, 85)], .9, 4), ([(10, 109), (5, 110.5), (1, 111)], 1.5, 4), ([(1.8, 67), (5.6, 66.3)], .7, 1), ([(1, 74), (-6, 74)], .7, 1), ([(-22, 116), (-30, 121)], 1.5, 4),
    ([(-24.5, 111.2), (-23, 114)], .7, 1), ([(-10, 109), (-11.5, 113)], .7, 1), ([(-29, 80), (-29, 83.5)], .7, 1), ([(-31, 94), (-31.5, 86)], .7, 4), ([(18.8, 75.9), (21.4, 74.2), (23.6, 71)], 1.5, 1)]
def shore(x, z):
    """The beach of the start: sand carried out over the bay."""
    zs = 127.6+1.6*(noise2(x, x*0, 7, 5)-.5)+.004*(x+38)**2*0; q = zs-z
    return np.where(q > 0, np.minimum(.10*q, 1.15), .34*q)-7*smooth(9, 17, np.abs(x+39))
def vg(x, z):
    """Our ground height: the island's, with the village's terraces, stairs and mounds."""
    x = np.asarray(x, np.float32); z = np.asarray(z, np.float32); h = ground(x, z)
    h = np.maximum(h, shore(x, z)); d = np.hypot(x-MILL[0], z-MILL[1])+1.2*(noise2(x, z, 5, 9)-.5); h = h+(np.maximum(MILL_Y, h)-h)*smooth(10.5, 4.3, d)
    e = sup(x, z, SQ, 12.6, 10.6); h = np.where(e < 1, SQ_Y, np.where(z < 94, h+(SQ_Y-h)*smooth(1.35, 1, e), h))
    h = np.where(sup(x, z, (-20.4, 93), 8.4, 8.8, 9) < 1, TER_Y, h); h = np.where(sup(x, z, KN, 11, 10) < 1, KN_Y+.25*(noise2(x, z, 4, 3)-.5)*0, h)
    h = np.where((x > -6.2)&(x < 29)&(z > 117)&(z < 126.2), QY, h); q = smooth(114, 117, z)*(z <= 117.01)*(x > -6.2)*(x < 29); h = h+(QY-h)*q
    d = np.hypot(x-ISLET[0], z-ISLET[1])+.8*(noise2(x, z, 1.6, 4)-.5); h = np.maximum(h, 1.0-.09*d*d-1.2*np.maximum(d-2.6, 0))
    for (ax, az), (bx, bz), wd, ya, yb in STAIRS:
        L = math.hypot(bx-ax, bz-az); dx, dz = (bx-ax)/L, (bz-az)/L; t = (x-ax)*dx+(z-az)*dz; s = np.abs(-(x-ax)*dz+(z-az)*dx); n = round((yb-ya)/.19); st = ya+(yb-ya)*np.clip(np.floor(t/L*n)+1, 0, n)/n
        h = np.where((s < wd/2)&(t > 0)&(t < L+.25), st, h)
    return h
def voro(a, b, sa, sb, seed=0):
    """Rounded cells: distance to the nearest middle, how much farther the next one is, a random number for the cell."""
    a = np.asarray(a)/sa; b = np.asarray(b)/sb; i = np.floor(a); j = np.floor(b); f1 = f2 = None; idn = None
    for p in (-1, 0, 1):
        for q in (-1, 0, 1):
            u, v = i+p, j+q; d = np.hypot(a-u-.18-.64*hash2(u, v, seed), b-v-.18-.64*hash2(u, v, seed+1)); n = hash2(u, v, seed+2)
            if f1 is None: f1, f2, idn = d, np.full(d.shape, 9.), n
            else: c = d < f1; f2 = np.where(c, f1, np.minimum(f2, d)); idn = np.where(c, n, idn); f1 = np.where(c, d, f1)
    return f1, f2-f1, idn
def paint_ground(w):
    """Everything that differs from the island's plain ground, 16 m at a time."""
    for x0 in range(-64, 48, 16):
        for z0 in range(48, 160, 16):
            g = np.arange(256)*V+.5*V; X = (x0+g)[:, None]; Z = (z0+g)[None, :]; H = vg(X, Z); G = ground(X, Z); n = noise2(X, Z, .6, 31); m1 = noise2(X, Z, 2.4, 32); f = hash2(np.floor(X/V), np.floor(Z/V), 33)
            kind = np.zeros(H.shape, np.uint8)
            for pts, hw, k in LANES:
                d, _ = seg_dist(X, Z, pts); kind[(d < hw+(n-.5)*.7+(m1-.5)*.5)] = k
            e = sup(X, Z, SQ, 12.6, 10.6); kind[e < 1.0] = 2; kind[(e >= 1)&(e < 1.1)&(Z < 94)&(m1 > .3)&(kind == 0)] = 1
            kind[(sup(X, Z, (-20.4, 93), 8.4, 8.8, 9) < 1)&(X > -17.5)] = 3; kind[(X > -6.2)&(X < 29)&(Z > 116.6)&(Z < 126.4)] = 3; kind[(H > 0)&(np.abs(X+39) < 17)&(shore(X, Z)+.12 > H)&(H < 1.4)] = 5
            for (ax, az), (bx, bz), wd, ya, yb in STAIRS:
                L = math.hypot(bx-ax, bz-az); dx, dz = (bx-ax)/L, (bz-az)/L; t = (X-ax)*dx+(Z-az)*dz; s = np.abs(-(X-ax)*dz+(Z-az)*dx); kind[(s < wd/2)&(t > 0)&(t < L+.25)] = 6
            sand = (np.abs(X+39) < 17)&(shore(X, Z)+.02 >= H)|(np.hypot(X-ISLET[0], Z-ISLET[1]) < 9)&(H < .62+.3*(n-.5))
            ch = (np.abs(H-G) > .04)|(kind > 0)
            if not ch.any(): continue
            top = pal(np.clip(fbm(X, Z, 11, 4, 3)*1.3-.15+(m1*.45+n*.3+f*.25-.5)*.5, 0, .999), [grass_c, grass_a, grass_b, grass_d]); top = np.where((m1*.6+n*.4) > .72, pal(f, DIRT), top); bump = (f > .8)*V+(n-.5)*.08
            top = np.where(sand, pal(m1*.45+n*.3+f*.25, SAND), top); bump = np.where(sand, (n-.5)*.1, bump)
            wet = sand&(H < .25); top = np.where(wet, pal(f, [sand_wet, sand_wet, sand_b]), top); top = np.where(sand&(H < .5)&~wet&(f < (.5-H)*3), sand_wet, top)
            def stones(f1, gap, idn, ids, joint, gw=.16, dome=.55): return np.where(gap < gw, joint, pal(np.clip(idn*.85+f*.15, 0, .999), ids)), np.where(gap < gw, -V, 0)+np.where(f1 > dome, -V*.6, 0)
            wx, wz = X+.12*(n-.5), Z+.12*(m1-.5); c, b = stones(*voro(wx, wz, .36, .36, 5), STONE+[stone_a, warm[1], rock_a], stone_gap); k = kind == 1; top = np.where(k, np.where((m1 > .62)&(c == stone_gap), rock_moss, c), top); bump = np.where(k, b, bump)
            rr = np.hypot(X-SQ[0], Z-SQ[1]); an = np.arctan2(Z-SQ[1], X-SQ[0]); row = np.floor(rr/.34); wd = 6.2832/np.maximum(np.round(6.2832*row*.34/.42), 6); q = (an+7)/wd+hash2(row, row*0, 4); idn = hash2(row, np.floor(q), 5); jt = (rr/.34-row < .17)|((q-np.floor(q)) < .14)
            band = (np.abs(rr-4.3) < .35)|(np.abs(rr-8.6) < .35)|((np.abs(np.sin(an*4)) < .35/np.maximum(rr, .5))&(rr < 8.6)); k = kind == 2; col = np.where(band, pal(idn, warm+[path_b]), pal(np.clip(idn*.85+f*.15, 0, .999), STONE+[rock_a, stone_b])); top = np.where(k, np.where(jt, np.where(m1 > .6, rock_moss, stone_gap), col), top); bump = np.where(k, np.where(jt, -V, np.where(idn > .93, -V, 0)), bump)
            f1, gap, idn = voro(X+.2*(m1-.5), Z, 1.05, .8, 8); k = kind == 3; top = np.where(k, np.where(gap < .07, stone_gap, pal(np.clip(idn*.7+n*.2+f*.1, 0, .999), STONE+[rock_c, warm[1]])), top); bump = np.where(k, np.where(gap < .07, -V, 0), bump)
            k = kind == 4; top = np.where(k, np.where(voro(X, Z, .5, .5, 3)[2] > .86, stone_b, pal(m1*.4+n*.3+f*.3, PATH)), top); bump = np.where(k, (n-.5)*.09, bump)
            k = kind == 6; top = np.where(k, pal(np.clip(hash2(np.floor(H/.05), np.floor((X*.6+Z*.8)/.9), 3)*.8+f*.2, 0, .999), STONE+[rock_c]), top); bump = np.where(k, (n > .8)*-V*.5, bump)
            lo = max(-7.5, min(float(np.min(G[ch])), float(np.min(H[ch])))-.5); hi = float(np.max(np.maximum(G, H)[ch]))+.7; B = Brush((x0, lo, z0), (x0+16, hi, z0+16)); h = (H+bump)[:, None, :]; c = ch[:, None, :]; y = B.Y
            B.paint(c&(y >= h)&(y < np.maximum(G, H)[:, None, :]+.55)&((kind > 0)|(H < G-.04))[:, None, :], AIR); body = c&(y < h)&(y > np.minimum(G, H)[:, None, :]-.45)
            B.paint(body, np.where((H < 1)[:, None, :], sand_b, dirt_a).astype(np.uint8)); B.paint(body&(y > h-.2), np.broadcast_to(top[:, None, :], B.a.shape))
            tf = hash2(np.floor(X/V), np.floor(Z/V), 77); gr = ch&(kind == 0)&~sand&(H > 1)&(tf < .1+.14*(m1 > .55)); th = .08+.26*hash2(np.floor(X/V), np.floor(Z/V), 79); B.paint(gr[:, None, :]&(y >= h)&(y < h+th[:, None, :]), np.where(tf > .05, grass_d, grass_b)[:, None, :])
            # water stands again where we painted air below the sea
            B.a[(B.a == AIR)&np.broadcast_to(y < 0, B.a.shape)] = water; B.to(w)

def wall_line(w, pts, h=1.0, th=.42, top=None, base=None, seed=0, ids=None, gaps=(), cope=True, ruin=0., size=(.44, .26)):
    """A wall of laid field stones along a line. top: a fixed height, or None for `h` above the ground. gaps: (x, z, radius) left open."""
    ids = ids or STONE; s0 = 0
    for k, ((ax, az), (bx, bz)) in enumerate(zip(pts, pts[1:])):
        L = math.hypot(bx-ax, bz-az)
        if L < .05: continue
        q = np.linspace(0, 1, 5); gy = vg(ax+(bx-ax)*q, az+(bz-az)*q); y0 = (float(gy.min())-.5) if base is None else base; y1 = (float(gy.max())+h+.4) if top is None else top+.35; r = th/2+.2
        B = Brush((min(ax, bx)-r, y0, min(az, bz)-r), (max(ax, bx)+r, y1, max(az, bz)+r)); X2, Z2 = B.X[:, 0, :], B.Z[:, 0, :]; dx, dz = (bx-ax)/L, (bz-az)/L; t = (X2-ax)*dx+(Z2-az)*dz; tc = np.clip(t, 0, L); d = np.hypot(X2-ax-dx*tc, Z2-az-dz*tc); side = (-(X2-ax)*dz+(Z2-az)*dx) > 0
        T = (np.full(t.shape, top) if top is not None else np.interp(tc, np.linspace(0, L, 5), gy)+h)+.10*(noise2(s0+tc, tc*0, 1.1, seed)-.5)-ruin*np.maximum(0, noise2(s0+tc, tc*0+5, 2.3, seed+1)-.45)*2*h; ok = np.ones(t.shape, bool)
        for gx, gz, gr in gaps: ok &= np.hypot(X2-gx, Z2-gz) > gr
        u = (s0+tc+side*41.7)[:, None, :]; f1, gap, idn = voro(np.broadcast_to(u, B.a.shape), np.broadcast_to(B.Y, B.a.shape), *size, seed); D = d[:, None, :]; T = T[:, None, :]; m = ok[:, None, :]&(B.Y < T)
        c = pal(np.clip(idn*.85+hash2(np.floor(B.X/V)+np.floor(B.Y/V)*7, np.floor(B.Z/V), 3)*.15, 0, .999), ids); c = np.where(gap < .13, stone_gap, c); c = np.where((B.Y < T-h*.4)&(noise2(u+0*D, B.Y, .9, seed+3)*.75+noise2(u+0*D, B.Y, .2, seed+4)*.25+hash2(np.floor(u/V)+0*D.astype(int), np.floor(B.Y/V), 6)*.15 > .73), rock_moss, c); c = np.where((B.Y < .7)&(noise2(u+0*D, B.Y, .7, seed+5) > .4), weed, c) if y0 < -1 else c
        B.paint(m&(D < th/2-V*(gap < .13)-V*.8*(idn > .8)), c)
        if cope: cu = np.floor(u/.62+.3*np.floor(u/3)); B.paint(ok[:, None, :]&(D < th/2+.07)&(B.Y >= T-.1)&(B.Y < T+.07)&((u/.62+.3*np.floor(u/3)-cu) > .1), pal(np.broadcast_to(hash2(cu, cu*0, seed+9), B.a.shape), [ids[2], ids[0], rock_moss if ruin else ids[2]]))
        B.to(w); s0 += L

# ---------------------------------------------------------------- placing: turn, lean, bend
def place(w, L, x, y, z, yaw=90, lean=(0, 0), bend=.0, seed=0, stiff=0.):
    """Put the little world L down at x, y, z with its front (+z) turned to `yaw`. lean: metres per metre of height; bend: metres of slow S-curve; both start above `stiff`."""
    K = np.array(list(L.c)); lo, hi = K.min(0), K.max(0)+1; A = np.zeros(tuple((hi-lo)*[CX, CY, CZ]), np.uint8)
    for (i, j, k), c in L.c.items(): i, j, k = i-lo[0], j-lo[1], k-lo[2]; A[i*CX:(i+1)*CX, j*CY:(j+1)*CY, k*CZ:(k+1)*CZ] = c
    nz = [np.flatnonzero(A.any(axis=a)) for a in ((1, 2), (0, 2), (0, 1))]; s = [(n[0], n[-1]+1) for n in nz]; A = A[tuple(slice(*q) for q in s)]; o = lo*[CX, CY, CZ]+[q[0] for q in s]; e = o+A.shape
    t = math.radians(yaw-90); c_, s_ = math.cos(t), math.sin(t); P = [(a*V*c_-b*V*s_, a*V*s_+b*V*c_) for a in (o[0], e[0]) for b in (o[2], e[2])]; m = .5
    x0, x1 = x+min(p[0] for p in P)-m, x+max(p[0] for p in P)+m; z0, z1 = z+min(p[1] for p in P)-m, z+max(p[1] for p in P)+m; iy = round(y/V); O = [math.floor(x0/V), o[1]+iy, math.floor(z0/V)]; n = [math.ceil(x1/V)-O[0], A.shape[1], math.ceil(z1/V)-O[2]]
    X = ((np.arange(n[0])+O[0]+.5)*V-x)[:, None]; Z = ((np.arange(n[2])+O[2]+.5)*V-z)[None, :]; lx, lz = X*c_+Z*s_, -X*s_+Z*c_; out = np.zeros(n, np.uint8)
    for j in range(n[1]):
        yy = (j+o[1]+.5)*V; q = max(0, yy-stiff); sx = lean[0]*q+bend*math.sin(q*.75+seed)*min(1, q/2); sz = lean[1]*q+bend*math.cos(q*.6+seed*2)*min(1, q/2)
        a = np.floor((lx-sx)/V).astype(int)-o[0]; b = np.floor((lz-sz)/V).astype(int)-o[2]; ok = (a >= 0)&(a < A.shape[0])&(b >= 0)&(b < A.shape[2]); l = np.zeros(ok.shape, np.uint8); l[ok] = A[a[ok], j, b[ok]]; out[:, j] = l
    w.put(O, out)
def at(x, z, yaw, lx, lz):
    """A spot in a placed house (lx, lz) in the world."""
    t = math.radians(yaw-90); return x+lx*math.cos(t)-lz*math.sin(t), z+lx*math.sin(t)+lz*math.cos(t)

# ---------------------------------------------------------------- walls, windows, doors
class Panel:
    """One wall seen from outside: u to the right, v up from y0, d into the wall (negative = sticking out)."""
    def __init__(p, side, hx, hz, y0, h, out=.8, inn=.45, cx=0, cz=0, more=0):
        p.half = half = hx if side in 'NS' else hz; e = half+.12+more; p.h = h; p.side = side
        lo, hi = {'S': ((cx-e, y0, cz+hz-inn), (cx+e, y0+h, cz+hz+out)), 'N': ((cx-e, y0, cz-hz-out), (cx+e, y0+h, cz-hz+inn)), 'E': ((cx+hx-inn, y0, cz-e), (cx+hx+out, y0+h, cz+e)), 'W': ((cx-hx-out, y0, cz-e), (cx-hx+inn, y0+h, cz+e))}[side]
        B = p.B = Brush(lo, hi); p.v = B.Y-y0; p.u, p.d = {'S': (B.X-cx, cz+hz-B.Z), 'N': (cx-B.X, B.Z-cz+hz), 'E': (cz-B.Z, cx+hx-B.X), 'W': (B.Z-cz, B.X-cx+hx)}[side]; p.body = np.abs(p.u) < half; p.open = np.zeros(B.a.shape, bool)
        p.f = hash2(np.floor(p.u/V), np.floor(p.v/V), int(hx*31+hz*17)+ord(side))
    def paint(p, m, c): p.B.paint(m, c)
    def rect(p, u0, u1, v0, v1, d0, d1, c): p.B.paint((p.u > u0)&(p.u < u1)&(p.v > v0)&(p.v < v1)&(p.d > d0)&(p.d < d1), c)
    def to(p, L): p.B.to(L)
def w_stone(p, t=.4, seed=0, ids=None, vmax=99, m=True):
    ids = ids or warm+[stone_a]; f1, gap, n = voro(p.u+seed*3.1, p.v, .5, .3, seed); joint = gap < .14; c = np.where(joint, stone_gap, pal(np.clip(n*.8+p.f*.2, 0, .999), ids)); c = np.where((noise2(p.u, p.v, .9, seed+3)*.8+noise2(p.u, p.v, .22, seed+4)*.2+p.f*.14 > .56+.45*np.clip(p.v/1.6, 0, 1))&(p.v < 1.6), rock_moss, c); s = np.where(joint, V, np.where(n > .72, -V, 0)); p.paint(m&p.body&(p.d > s)&(p.d < t)&(p.v < vmax), c)
def w_plaster(p, t=.4, seed=0, ids=PLASTER, foot=True, m=True):
    n = noise2(p.u, p.v, 1.3, seed)*.55+noise2(p.u, p.v, .3, seed+1)*.25+p.f*.2; c = pal(np.clip(n, 0, .999), [ids[1], ids[0], ids[0]]); 
    if foot: c = np.where(p.v < .25+.5*noise2(p.u, p.v*0, .8, seed+2), np.where(p.f > .4, grime, ids[1]), c)
    fall = noise2(p.u, p.v, 1.5, seed+7) > .87; _, gap, k = voro(p.u, p.v, .36, .2, seed); c = np.where(fall, np.where(gap < .14, stone_gap, pal(k, BRICK+[warm[0]])), c); p.paint(m&p.body&(p.d > np.where(fall, V, 0))&(p.d < t), c)
def w_board(p, t=.3, seed=0, ids=WOOD, m=True, lap=True):
    """Weatherboards (lap) or upright planks."""
    q = p.v/.26 if lap else p.u/.24+99; r = np.floor(q); k = hash2(r, np.floor(p.u/2.3+r*.37) if lap else r*0, seed); c = pal(np.clip(k*.7+hash2(np.floor((p.u if lap else p.v)/V/5), r, seed+1)*.3, 0, .999), ids); e = q-r; p.paint(m&p.body&(p.d > (-V*1.2*(1-e) if lap else np.where(e < .14, V, 0)))&(p.d < t), np.where(e < (.12 if lap else .14), wood_dark, c))
def beam(p, a, b, wd=.17, out=.09, seed=0, ids=DARKW, m=True):
    """A timber in the wall from a to b (u, v)."""
    du, dv = b[0]-a[0], b[1]-a[1]; L = math.hypot(du, dv)+1e-6; t = np.clip(((p.u-a[0])*du+(p.v-a[1])*dv)/L, 0, L); d = np.hypot(p.u-a[0]-du/L*t, p.v-a[1]-dv/L*t); g = hash2(np.floor(t/.4), np.floor(d/V), seed); s = m&(np.abs(p.u) < p.half+out)&(d < wd/2+.03*(noise2(t, t*0, .7, seed)-.5))&(p.d > -out)&(p.d < .25); p.paint(s, pal(np.clip(g, 0, .999), ids))
def window(p, u, v, wd=.95, h=1.15, lit=True, seed=0, shut=None, box=False, arch=False, deep=False, panes=(2, 3), frame=wood_b):
    r = random.Random(seed); U = p.u-u; W = p.v-v; au = np.abs(U); top = h if not arch else h-wd/2; ins = (au < wd/2)&(W > 0)&((W < top)|(arch&(U*U*1.0+(W-top)**2*.55 < wd*wd/4))); o2 = (au < wd/2+.11)&(W > -.05)&((W < top+.11)|(arch&(U*U+(W-top)**2*.6 < (wd/2+.12)**2)))
    p.paint(o2&(p.d > -.07)&(p.d < .3), frame); p.paint(ins&(p.d < .17), 0); p.open |= np.broadcast_to(o2, p.open.shape)
    if lit: q = np.hypot(U-r.uniform(-.2, .2)*wd, (W-h*.42)*.8)/wd+.22*noise2(U*3, W*3, .5, seed); g = np.where(q < .36, AMBER, np.where(q < .80, window_glow, dim)); g = np.where((np.abs(U) > wd*(.40-.10*W/h)), curtain, g) if seed % 3 else g
    else: g = np.where((U+W*.5) % .7 < .10, slate_b, glass)
    p.paint(ins&(p.d > .15)&(p.d < (.23 if deep else .4)), g)
    if deep: p.paint(ins&(p.d >= .23), AIR); p.paint(o2&~ins&(p.d > .33), frame)
    for k in range(1, panes[0]): p.paint(ins&(np.abs(U-(k/panes[0]-.5)*wd) < V*.6)&(p.d > .08)&(p.d < .2), frame)
    for k in range(1, panes[1]): p.paint(ins&(np.abs(W-k/panes[1]*h) < V*.6)&(p.d > .08)&(p.d < .2), frame)
    p.paint((au < wd/2+.18)&(W > -.17)&(W < -.04)&(p.d > -.19)&(p.d < .1), stone_c if frame != wood_b else wood_c)
    if shut:
        for s in (-1, 1):
            if r.random() < .08: continue
            q = s*U-wd/2-.10; f = wd*.5*(1 if r.random() < .8 else .6); m = (q > 0)&(q < f)&(W > -.03+r.uniform(-.04, .04))&(W < h+.02); p.paint(m&(p.d > -.14)&(p.d < -.0), shut); p.paint(m&(p.d < -.08)&(q > .08)&(q < f-.08)&((W/.125) % 1 < .5)&(W > .1)&(W < h-.1), 0); p.open |= np.broadcast_to(m, p.open.shape); p.paint(m&(p.d > -.2)&(p.d < -.13)&(np.abs(np.abs(W-h/2)-h*.32) < .04)&(q < .3), iron)
    if box:
        m = (au < wd/2+.12); p.paint(m&(W > -.42)&(W < -.16)&(p.d > -.42)&(p.d < 0), np.where(np.abs(W+.29) < .03, wood_b, wood_c)); n = hash2(np.floor(U/V/2), np.floor(p.d/V/2), seed); hh = -.12+.30*n+.12*noise2(U, p.d, .3, seed); k = hash2(np.floor(U/V)+np.floor(W/V)*13, np.floor(p.d/V), seed+1)
        p.paint((au < wd/2+.16)&(p.d > -.48)&(p.d < -.04)&(W > -.2)&(W < hh)&(k > .25), np.where((W > hh-.13)&(k > .55), pal(np.broadcast_to(hash2(np.floor(U/.2), np.floor(U*0), seed+2), p.B.a.shape), FLOW), np.where(k > .5, ivy_a, leaf_a))); p.paint((au < wd/2+.14)&(p.d > -.5)&(p.d < -.42)&(W < -.16)&(W > -.16-.3*n*(n > .55)), ivy_a)
def door(p, u, wd=1.3, h=2.45, opened=False, col=wood_b, seed=0, arch=False, step=True, lintel=True):
    U = p.u-u; au = np.abs(U); top = h if not arch else h-wd/2+.1; f = lambda g: (au < wd/2+g)&((p.v < top+g)|(arch&(U*U*.85+(p.v-top)**2 < (wd/2+g)**2))); p.open |= np.broadcast_to(f(.2), p.open.shape); fr = pal(hash2(np.floor(p.v/.4), np.floor(U*2), seed), STONE+[warm[2]]) if arch else wood_dark
    p.paint(f(.2)&(p.d > -.10)&(p.d < .45), fr)
    if opened: p.paint(f(0), AIR)
    else:
        n = np.floor((U+9)/.22); p.paint(f(0)&(p.d < .15), 0); p.paint(f(0)&(p.d > .13)&(p.d < .4), np.where(((U+9)/.22-n) < .16, wood_dark, np.where(hash2(n, n*0, seed) > .35, col, wood_b if col != wood_b else wood_a))); m = f(-.02)&(p.d > .07)&(p.d < .16)
        for q in (.45, h*.78-.1): p.paint(m&(np.abs(p.v-q) < .05)&(U < wd*.3), iron)
        p.paint((np.hypot(U-wd*.33, p.v-1.1) < .08)&(p.d > .02)&(p.d < .16), brass)
        if seed % 2: p.paint(f(-.3)&(p.v > 1.55)&(p.v < 2.0)&(p.d > .06)&(p.d < .16), window_glow)
    if lintel and not arch: p.paint((au < wd/2+.4)&(p.v > h+.05)&(p.v < h+.30)&(p.d > -.16)&(p.d < .3), pal(hash2(np.floor(U/.3), np.floor(p.v/V), seed), DARKW))
def hood(L, x, z, y, wd=1.3, dep=.95, kind='slate', seed=0):
    """A little roof over a door in the front wall (z = the wall's face)."""
    B = Brush((x-wd/2-.4, y-.9, z-.1), (x+wd/2+.4, y+1.1, z+dep+.2)); a = np.abs(B.X-x); h = y+.62*(1-a/(wd/2+.35)); k = np.floor((B.Z-z)/.24); c = pal(hash2(k, np.floor(a/.25+k*.5), seed), SLATE if kind == 'slate' else THATCH); m = (a < wd/2+.35)&(B.Z > z-.1)&(B.Z < z+dep); B.paint(m&(B.Y < h+.1)&(B.Y > h-.1), np.broadcast_to(c, B.a.shape)); B.paint(m&(B.Z > z+dep-.12)&(B.Y < h-.08)&(B.Y > h-.24), wood_dark)
    for s in (-1, 1): q = B.Z-z; t = (B.Y-(y-.85)); B.paint((np.abs(B.X-x-s*(wd/2+.12)) < .07)&(q > 0)&(q < dep-.1)&(np.abs(t-q*.9) < .09), wood_dark); B.paint((np.abs(B.X-x-s*(wd/2+.12)) < .07)&(q > 0)&(q < dep-.05)&(np.abs(B.Y-y+.05) < .07), wood_dark)
    B.to(L)
def ivy(p, u0, spread, h, seed=0):
    q = np.abs(p.u-u0-.4*(noise2(p.v, p.v*0, .8, seed)-.5)); e = h*(1-(q/spread)**1.5)*(.65+.7*noise2(p.u, p.u*0, .45, seed+1)); n = noise2(p.u, p.v, .28, seed+2)*.6+hash2(np.floor(p.u/V/2), np.floor(p.v/V/2), seed+3)*.4; den = .42+.35*np.clip(p.v/np.maximum(e, .1), 0, 1)
    m = (q < spread)&(p.v < e)&(n > den)&~p.open; k = hash2(np.floor(p.u/V), np.floor(p.v/V), seed+4); p.paint(m&(p.d < .02)&(p.d > -.06-.16*(n-den)/.5-.07*(k > .6)), pal(k, [ivy_b, leaf_a, ivy_a, ivy_a])); p.paint((q < .05+.05*noise2(p.v, p.v*0, .3, 1))&(p.v < h*.75)&(p.d < .02)&(p.d > -.07)&~m&~p.open, bark_b)
def chimney(L, x, z, y0, y1, s=.55, seed=0, ids=None, smoke=False):
    ids = ids or warm; B = Brush((x-s-.4, y0, z-s-.4), (x+s+.4, y1+.9, z+s+.4)); v = (B.Y-y0)/(y1-y0); r = s*(1.0+.35*np.clip(.35-v, 0, 1)/.35*.6); ax, az = np.abs(B.X-x), np.abs(B.Z-z); d = r-np.maximum(ax, az); u = np.where(ax > az, B.Z+7, B.X); _, gap, n = voro(np.broadcast_to(u, B.a.shape), np.broadcast_to(B.Y, B.a.shape), .4, .24, seed)
    B.paint((B.Y < y1)&(d > V*(gap < .15)-V*(n > .8)), np.where(gap < .15, stone_gap, pal(n, ids))); B.paint((B.Y > y1-.22)&(B.Y < y1)&(d > -.12), stone_b); B.paint((B.Y > y1-.32)&(B.Y < y1-.22)&(d > -.06), stone_gap)
    for k in ((-1, 1) if s > .5 else (0,)): B.cyl(x+k*s*.45, z, y1, y1+.5, .2, brick_a, .16); B.cyl(x+k*s*.45, z, y1+.2, y1+.55, .11, coal)
    B.to(L)
FONT = dict(N='10001 11001 11001 10101 10011 10011 10001', T='11111 00100 00100 00100 00100 00100 00100', H='10001 10001 10001 11111 10001 10001 10001', E='11111 10000 10000 11110 10000 10000 11111', S='01111 10000 10000 01110 00001 00001 11110', A='01110 10001 10001 11111 10001 10001 10001', L='10000 10000 10000 10000 10000 10000 11111', D='11110 10001 10001 10001 10001 10001 11110', W='10001 10001 10001 10101 10101 11011 10001', I='111 010 010 010 010 010 111', C='01111 10000 10000 10000 10000 10000 01111', K='10001 10010 10100 11000 10100 10010 10001', B='11110 10001 10001 11110 10001 10001 11110', R='11110 10001 10001 11110 10100 10010 10001', Y='10001 10001 01010 00100 00100 00100 00100', O='01110 10001 10001 10001 10001 10001 01110', M='10001 11011 10101 10101 10001 10001 10001')
def lettering(p, text, u, v, col, back=wood_dark, d=-.2, frame=wood_c):
    cols = []
    for ch in text:
        if ch == ' ': cols += [[0]*7]*3; continue
        g = FONT[ch].split(); cols += [[int(r[i]) for r in reversed(g)] for i in range(len(g[0]))]+[[0]*7]
    a = np.array(cols); n = len(a); u0 = u-n*V/2; i = np.floor((p.u-u0)/V).astype(int); j = np.floor((p.v-v)/V).astype(int); ok = (i >= 0)&(i < n)&(j >= 0)&(j < 7); hit = ok&(a[np.clip(i, 0, n-1), np.clip(j, 0, 6)] > 0); m = (i > -4)&(i < n+3)&(j > -4)&(j < 10); p.paint(m&(p.d > d)&(p.d < .05), frame); p.paint(m&(i > -3)&(i < n+2)&(j > -3)&(j < 9)&(p.d > d-.01)&(p.d < d+.07), back); p.paint(hit&(p.d > d-.08)&(p.d < d+.07), col); p.open |= np.broadcast_to(m, p.open.shape)

# ---------------------------------------------------------------- a house
OPP = dict(N='S', S='N', E='W', W='E')
def slots(half, n): return [(-1+(2*k+1)/n)*half*.92 for k in range(n)]
def house(L, hx, hz, h1, h2=0, jet=.3, low='stone', up='timber', rk='slate', rise=2.8, ridge='x', col='cream', shut=None, dr=0., lit=.7, seed=1, room=False, n1=None, n2=None, box=.5, vine=None, dcol=wood_b, chim=None, hd=True, over=.5, sag=.22, wh=1.15, gable='timber', arch=False, foot=1.7, skip=(), boxes='SEW'):
    """Front to +z, floor at 0. n1, n2: windows per side; dr: where the door is along the front (None: no door); vine: {side: (u, spread, height)}."""
    r = random.Random(seed); n1 = dict(dict(S=3, N=2, E=1, W=1), **(n1 or {})); n2 = dict(dict(S=3, N=2, E=1, W=1), **(n2 or {})); lc = lime[col]; vine = vine or {}
    B = Brush((-hx-.35, -foot, -hz-.35), (hx+.35, .12, hz+.35)); e = np.minimum(hx+.14-np.abs(B.X), hz+.14-np.abs(B.Z)); u = np.where(hx-np.abs(B.X) < hz-np.abs(B.Z), B.Z+5, B.X); _, gap, n = voro(np.broadcast_to(u, B.a.shape), np.broadcast_to(B.Y, B.a.shape), .62, .34, seed); B.paint((e > V*(gap < .14)-V*(n > .7))&(B.Y < 0), np.where(gap < .14, stone_gap, pal(n, STONE+[rock_a]))); B.to(L)
    if room:
        t = .4; planks(L, -hx+.3, -hz+.3, hx-.3, hz-.3, 0, 'x', .16, seed, gap=False); L.put(np.round(np.array([-hx+t, 0, -hz+t])/V).astype(int), np.full(tuple(np.round(np.array([2*hx-2*t, h1-.2, 2*hz-2*t])/V).astype(int)), AIR, np.uint8))
        B = Brush((-hx+.3, h1-.5, -hz+.3), (hx-.3, h1, hz-.3)); k = np.floor(B.X/.25); B.paint(B.Y > h1-.2, np.broadcast_to(pal(hash2(k, k*0, seed), WOOD), B.a.shape)); B.paint(((B.X+50) % 1.6 < .22), wood_dark); B.paint((np.abs(B.Z) < .15), wood_dark); B.to(L)
    for s in 'NEWS':
        p = Panel(s, hx, hz, 0, h1); H = h1; w1 = slots(p.half, n1[s]) if n1[s] else []; 
        if s == 'S' and dr is not None: w1 = [q for q in w1 if abs(q-dr) > 1.35]
        w1 = [q for q in w1 if (s, round(q, 1)) not in skip]
        if low == 'stone': w_stone(p, .4, seed+ord(s))
        elif low == 'board': w_board(p, .3, seed+ord(s))
        else: w_stone(p, .4, seed, vmax=.62); w_plaster(p, .4, seed+ord(s), lc, m=p.v > .6)
        if room: p.paint(p.body&(p.d > .33)&(p.d < .45), np.where(noise2(p.u, p.v, .8, seed) > .5, *PLASTER)); p.paint(p.body&(p.d > .3)&(p.d < .45)&((p.v < .8)|(np.abs(p.u-np.round(p.u/1.9)*1.9) < .09)), np.where((p.u+20) % .26 < .06, wood_dark, wood_b))
        if low in ('timber', 'plaster'):
            beam(p, (-p.half, H-.1), (p.half, H-.1), .22, seed=seed); beam(p, (-p.half, .66), (p.half, .66), .16, seed=seed+1)
            for q in (-p.half+.08, p.half-.08)+tuple(q+k*.66 for q in w1 for k in (-1, 1)): beam(p, (q, .6), (q, H), .17, seed=seed+int(q*9))
        if low == 'stone':   # dressed corner stones
            k = np.floor(p.v/.36); p.paint((np.abs(p.u) > p.half-.30-.22*(k % 2))&(np.abs(p.u) < p.half+.06)&(p.d > -.06)&(p.d < .3)&((p.v/.36-k) > .15), pal(hash2(k, np.sign(p.u), seed), [stone_c, warm[2], stone_a]))
        for i, q in enumerate(w1): window(p, q, .95, .95, wh, r.random() < lit, seed*7+i+ord(s), shut, r.random() < box, arch, deep=room)
        if s == 'S' and dr is not None: door(p, dr, 1.45 if room else 1.25, 2.5 if room else 2.3, room, dcol, seed, arch)
        if s in vine: ivy(p, *vine[s], seed=seed)
        p.to(L)
    if dr is not None:
        B = Brush((dr-1.2, -foot, hz), (dr+1.2, 0, hz+1.15))
        for k in range(3): B.paint((np.abs(B.X-dr) < .85+.15*k)&(B.Z < hz+.45+.35*k)&(B.Y < -.19*k)&(B.Y > -.19*(k+1)-(foot if k == 2 else 0)), pal(np.broadcast_to(hash2(np.floor(B.X/.7+k*.4), np.floor(B.Z*0+k), seed), B.a.shape), [stone_c, stone_a, stone_b]))
        B.to(L)
        if hd and h2: hood(L, dr, hz, (2.5 if room else 2.3)+.75, 1.5, .95, rk, seed)
    X2, Z2 = hx, hz; top = h1
    if h2:
        X2, Z2 = hx+jet, hz+jet; B = Brush((-X2-.1, h1-.28, -Z2-.1), (X2+.1, h1+.12, Z2+.1)); e = np.minimum(X2-np.abs(B.X), Z2-np.abs(B.Z)); inner = np.minimum(hx-np.abs(B.X), hz-np.abs(B.Z)); B.paint((e > 0)&(B.Y > h1-.08)&(inner < .3), tar); j = np.where(inner == hx-np.abs(B.X), B.Z, B.X); B.paint((e > -.07)&(inner < .1)&(B.Y < h1-.02)&((j+60) % .62 < .19), wood_dark); B.paint((e > -.08)&(e < .2)&(B.Y > h1-.04), wood_b); B.to(L)
        for s in 'NEWS':
            p = Panel(s, X2, Z2, h1, h2); w2 = slots(p.half, n2[s]) if n2[s] else []; w2 = [q for q in w2 if (s+'2', round(q, 1)) not in skip]
            if up == 'board': w_board(p, .3, seed+ord(s)+2)
            else: w_plaster(p, .35, seed+ord(s)+2, lc, foot=False)
            if up == 'timber':
                P = sorted([-p.half+.07, p.half-.07]+[q+k*.64 for q in w2 for k in (-1, 1)]); beam(p, (-p.half, .12), (p.half, .12), .2, seed=seed); beam(p, (-p.half, h2-.08), (p.half, h2-.08), .2, seed=seed)
                full = []
                for a, b in zip(P, P[1:]):
                    if b-a > 1.7: full += list(np.linspace(a, b, int((b-a)/1.1)+2)[1:-1])
                P = sorted(P+full)
                for a in P: beam(p, (a, 0), (a+r.uniform(-.03, .03), h2), .17, seed=seed+int(a*9))
                for a, b in zip(P, P[1:]):
                    mid = (a+b)/2
                    if any(abs(mid-q) < .3 for q in w2): beam(p, (a, h2*.33), (b, h2*.33), .12, seed=seed+3); beam(p, (a, .2), (mid, h2*.33), .11, seed=1) if (seed+int(mid*3)) % 2 else beam(p, (mid, .2), (mid, h2*.33), .11, seed=1)
                    elif b-a > .45: (beam(p, (a, .15), (b, h2-.15), .15, seed=seed+5) if mid < 0 else beam(p, (b, .15), (a, h2-.15), .15, seed=seed+6)); beam(p, (a, h2*.5), (b, h2*.5), .11, seed=seed+4)
            for i, q in enumerate(w2): window(p, q, h2*.38, .9, h2*.44, r.random() < lit, seed*13+i+ord(s), shut if up != 'timber' or len(w2) == 1 and 0 else None, s in boxes and r.random() < box)
            if s in vine and vine[s][2] > h1+.5: ivy(p, vine[s][0]+.2, vine[s][1]*.75, vine[s][2]-h1, seed=seed+1)
            p.to(L)
        top = h1+h2
    for s in ('EW' if ridge == 'x' else 'NS'):
        hb = (Z2 if ridge == 'x' else X2)+over; e = over*rise/hb; p = Panel(s, X2, Z2, top-.02, rise+.1); line = -e+(rise+e)*(1-np.abs(p.u)/hb)-.12; m = p.v < line
        if gable == 'board': w_board(p, .3, seed+ord(s)+5, m=m, lap=False)
        elif gable == 'stone': w_stone(p, .4, seed+ord(s)+5, m=m)
        else:
            w_plaster(p, .35, seed+ord(s)+5, lc, foot=False, m=m); g = p.half*(1-.42)
            for a, b in (((0, 0), (0, rise)), ((-p.half, .1), (p.half, .1)), ((-g, rise*.42), (g, rise*.42)), ((-p.half*.55, .1), (0, rise*.42)), ((p.half*.55, .1), (0, rise*.42))): beam(p, a, b, .16, seed=seed, m=m)
        p.paint(m&(p.v > line-.24)&(p.d > -.1)&(p.d < .2), wood_dark)
        if rise > 2.2 and gable != 'stone': window(p, 0, rise*.22, .62, .72, r.random() < lit, seed*3+ord(s), None, False)
        p.to(L)
    roof(L, 0, 0, top, X2, Z2, rise, ridge, rk, over, sag, seed)
    for c in ([chim] if isinstance(chim, tuple) else chim or []): chimney(L, c[0], c[1], c[2] if len(c) > 2 else 0, top+rise+.75, c[3] if len(c) > 3 else .5, seed)
    return top
def dormer(L, x, z, y, wd=1.5, h=1.25, deep=2.2, lit=True, seed=0, kind='slate', col='cream', back=False):
    """A roof window; its face stands at z and looks to +z (or -z when back)."""
    s = -1 if back else 1; p = Panel('N' if back else 'S', wd/2, deep/2, y, h+.05, inn=.3, cx=x, cz=z-s*deep/2); w_plaster(p, .3, seed, lime[col], foot=False)
    for q in (-wd/2+.06, wd/2-.06): beam(p, (q, 0), (q, h), .14)
    window(p, 0, .22, wd*.55, h*.68, lit, seed); p.to(L)
    for t in 'EW': q = Panel(t, wd/2, deep/2, y, h+.05, inn=.3, cx=x, cz=z-s*deep/2); w_board(q, .2, seed, SLATE); q.to(L)
    p = Panel('N' if back else 'S', wd/2, deep/2, y+h, .7, inn=.3, cx=x, cz=z-s*deep/2); w_plaster(p, .25, seed, lime[col], foot=False, m=p.v < .62*(1-np.abs(p.u)/(wd/2+.2))); p.to(L); roof(L, x, z-s*deep/2, y+h, wd/2, deep/2, .72, 'z', kind, .24, .02, seed, thick=.2)

# ---------------------------------------------------------------- small things
def crown(w, c, s, seed, ids, flat=.72):
    """A ragged cloud of leaves: lit on top, dark and thin below, with sky showing through."""
    B = Brush((c[0]-s, c[1]-s*flat, c[2]-s), (c[0]+s, c[1]+s*flat, c[2]+s)); q = np.sqrt((B.X-c[0])**2+((B.Y-c[1])/flat)**2+(B.Z-c[2])**2)/s; n = noise3(B.X, B.Y, B.Z, .42, seed); k = hash2(np.floor(B.X/V/2)+np.floor(B.Y/V/2)*57, np.floor(B.Z/V/2), seed); f = hash2(np.floor(B.X/V)+np.floor(B.Y/V)*57, np.floor(B.Z/V), seed+1); up = (B.Y-c[1])/(s*flat)
    B.paint((q+.75*(n-.5)+.55*(k-.5) < .80+.10*up)&(q < 1)&(f > .12), pal(np.clip(.42+.36*up+.45*(n-.5)+.4*(f-.5), 0, .999), ids)); w.put(B.o, B.a, only_empty=True)
def oak(w, x, y, z, h=6, seed=0, lean=(0, 0), ids=None, spread=1.):
    """A garden tree: a bent trunk, spreading limbs, many small clouds of leaves."""
    r = random.Random(seed); ids = ids or [leaf_c, leaf_a, leaf_b, ivy_a]; b = lambda: r.choice(BARK); f = (x+lean[0]*.35, y+h*.38, z+lean[1]*.35); m = (x+r.uniform(-.15, .15)*h*.3, y+h*.2, z+r.uniform(-.15, .15)*h*.3); capsule(w, (x, y-.4, z), m, h*.042, h*.034, bark_a); capsule(w, m, f, h*.034, h*.03, bark_b)
    for k in range(5): a = k*1.256+r.random(); capsule(w, (x, y+.3, z), (x+math.cos(a)*h*.09, y-.2, z+math.sin(a)*h*.09), h*.03, .05, b())
    n = 6
    for k in range(n):
        a = k*6.283/n+r.uniform(-.4, .4); u = h*r.uniform(.24, .34)*spread*(.45 if k == 0 else 1); e = (f[0]+math.cos(a)*u+lean[0]*.5, y+h*r.uniform(.58, .74)+(h*.14 if k == 0 else 0), f[2]+math.sin(a)*u+lean[1]*.5); g = tuple(f[i]*.45+e[i]*.55+(0, .12*h*.3, 0)[i] for i in range(3)); capsule(w, f, g, h*.022, h*.015, b()); capsule(w, g, e, h*.015, .045, b())
        for j in range(3): c = (e[0]+r.gauss(0, .07)*h, e[1]+r.uniform(-.02, .12)*h, e[2]+r.gauss(0, .07)*h); crown(w, c, h*r.uniform(.13, .19), seed*50+k*5+j, ids)
def lantern(w, x, y, z, s=1.):
    """A lit iron lantern hanging with its top at y."""
    s *= 1.45; B = Brush((x-.25*s, y-.72*s, z-.25*s), (x+.25*s, y+.1, z+.25*s)); a, b = np.abs(B.X-x), np.abs(B.Z-z); q = np.maximum(a, b); v = (B.Y-y+.7*s)/s; B.paint((q < .13*s)&(v > .06)&(v < .5), AMBER); B.paint((q < .16*s)&(np.minimum(a, b) > .105*s)&(v > .02)&(v < .52), iron); B.paint((q < .17*s)&(v < .07), iron); B.paint((q < .19*s*np.clip((.72-v)/.17, 0, 1))&(v > .5), iron); B.to(w)
def string(w, a, b, sag=.5, m=wood_b, n=60):
    """A thin line, one voxel, from a to b; gives points along it."""
    P = [tuple(a[i]+(b[i]-a[i])*t-(sag*4*t*(1-t) if i == 1 else 0) for i in range(3)) for t in np.linspace(0, 1, max(n, int(math.dist(a, b)/V*1.6)))]
    for p in P: w.put([math.floor(v/V) for v in p], np.full((1, 1, 1), m, np.uint8))
    return lambda t: tuple(a[i]+(b[i]-a[i])*t-(sag*4*t*(1-t) if i == 1 else 0) for i in range(3))
BULB = np.where(np.hypot(np.hypot(np.arange(4)[:, None, None]-1.5, np.arange(4)[None, None, :]-1.5), (np.arange(5)[None, :, None]-1.6)*.8) < 2.2, np.where(np.arange(5)[None, :, None] > 3, iron, AMBER), 0).astype(np.uint8)
def bracket(w, x, y, z, dx, dz, l=.7, lamp=True):
    capsule(w, (x, y, z), (x+dx*l, y+.06, z+dz*l), .045, .045, iron); capsule(w, (x, y-.4, z), (x+dx*l*.6, y, z+dz*l*.6), .04, .04, iron)
    if lamp: lantern(w, x+dx*l, y-.02, z+dz*l)
def lamppost(w, x, z, y, h=2.75, a=0, seed=0):
    capsule(w, (x, y-.4, z), (x+.05, y+h, z), .1, .075, wood_dark); c, s = math.cos(a), math.sin(a); capsule(w, (x, y+h-.12, z), (x+c*.6, y+h, z+s*.6), .05, .05, wood_dark); capsule(w, (x, y+h-.55, z), (x+c*.4, y+h-.1, z+s*.4), .045, .045, wood_dark); lantern(w, x+c*.55, y+h-.05, z+s*.55, 1.3); B = Brush((x-.3, y-.3, z-.3), (x+.3, y+.3, z+.3)); B.cyl(x, z, y-.3, y+.25, .24, stone_b, .18); B.to(w)
def table(w, x, y, z, lx=1.6, lz=.8, h=.78, seed=0, round_=False):
    B = Brush((x-lx/2-.1, y, z-lz/2-.1), (x+lx/2+.1, y+h, z+lz/2+.1))
    if round_: B.cyl(x, z, y+h-.1, y+h, lx/2, wood_c); B.cyl(x, z, y, y+h, .1, wood_b); B.cyl(x, z, y, y+.1, .3, wood_b)
    else:
        for a in (-1, 1):
            for b in (-1, 1): B.box((x+a*(lx/2-.12)-.07, y, z+b*(lz/2-.12)-.07), (x+a*(lx/2-.12)+.07, y+h, z+b*(lz/2-.12)+.07), wood_b)
        k = np.floor(B.Z/.2); B.paint((np.abs(B.X-x) < lx/2)&(np.abs(B.Z-z) < lz/2)&(B.Y > y+h-.12), np.broadcast_to(pal(hash2(k, k*0, seed), WOOD), B.a.shape))
    B.to(w)
def bench(w, x, y, z, lx=1.6, lz=.35, h=.45): table(w, x, y, z, lx, lz, h)
def stool(w, x, y, z, h=.5): table(w, x, y, z, .42, .42, h, round_=True)
def candle(w, x, y, z, h=.22): B = Brush((x-.15, y, z-.15), (x+.15, y+h+.2, z+.15)); B.cyl(x, z, y, y+h, .07, white); B.cyl(x, z, y, y+.05, .13, brass); B.cyl(x, z, y+h, y+h+.15, .06, AMBER, .02); B.to(w)
def mug(w, x, y, z): B = Brush((x-.1, y, z-.1), (x+.1, y+.2, z+.1)); B.cyl(x, z, y, y+.18, .08, brick_a); B.to(w)
def heap(w, x, y, z, s, seed, ids, r=.09, n=26, flat=.5):
    """A pile of round things: apples, loaves, cabbages, coal."""
    q = random.Random(seed); B = Brush((x-s-.2, y, z-s-.2), (x+s+.2, y+s*1.2+.3, z+s+.2))
    for k in range(n): a = q.uniform(0, 6.283); d = s*math.sqrt(q.random()); B.ball((x+d*math.cos(a), y+r*.7+(s-d)*flat*q.random(), z+d*math.sin(a)), r*q.uniform(.8, 1.2), q.choice(ids))
    B.to(w)
def basket(w, x, y, z, s=.36, seed=0, ids=(apple,), r=.09):
    B = Brush((x-s-.1, y, z-s-.1), (x+s+.1, y+.5, z+s+.1)); an = np.floor((np.arctan2(B.Z-z, B.X-x)+4)*7); d = np.hypot(B.X-x, B.Z-z); q = s*(.75+.5*(B.Y-y)); B.paint((d < q)&(B.Y < y+.36)&((d > q-.09)|(B.Y < y+.1)), np.where((an+np.floor(B.Y/V/2)) % 2 == 0, thatch_a, thatch_b)); B.to(w); heap(w, x, y+.2, z, s*.7, seed, list(ids), r, 16)
def sack(w, x, y, z, s=.35, seed=0): B = Brush((x-s*1.2, y, z-s*1.2), (x+s*1.2, y+s*2.4, z+s*1.2)); n = .9+.2*noise2(B.X, B.Z+B.Y, .2, seed); B.paint(((B.X-x)/n)**2+((B.Z-z)/n)**2 < (s*np.clip(1.35-(B.Y-y)/s*.55, 0, 1)*np.where(B.Y > y+s*1.75, .8+(B.Y-y-s*1.75), 1))**2, np.where(noise2(B.X, B.Y+B.Z, .15, seed) > .4, canvas_cream, rope)); B.to(w)
def pot(w, x, y, z, seed=0, yaw=0):
    """A lobster pot: a half-round cage of laths and net."""
    L = World(); B = Brush((-.45, 0, -.35), (.45, .6, .35)); d = np.hypot(B.Z, B.Y*.72); k = np.floor((B.X+3)/.0625); B.paint((d < .34)&(B.Y < .1), wood_b); B.paint((d < .34)&(d > .26)&(((B.X+.45) % .28 < .07)|(np.floor(np.arctan2(B.Y, B.Z)*4/3.14*2) % 2 == 0)&((k+np.floor(B.Y/V)) % 2 == 0)), wood_c); B.paint((np.abs(B.X) > .36)&(np.abs(B.X) < .43)&(d < .34)&((k+np.floor(B.Y/V)+np.floor(B.Z/V)) % 2 == 0), net); B.to(L); place(w, L, x, y, z, yaw)
def woodpile(w, x, y, z, n=9, rows=5, along='x', seed=0):
    r = random.Random(seed)
    for j in range(rows):
        for i in range(n-(j % 2)):
            q = (i-(n-1)/2+.5*(j % 2))*.24; a = r.uniform(.4, .5); c = r.choice(BARK+[wood_b]); p = (x+q, y+.12+j*.205, z) if along == 'x' else (x, y+.12+j*.205, z+q); e = (0, 0, a) if along == 'x' else (a, 0, 0); capsule(w, tuple(p[k]-e[k] for k in range(3)), tuple(p[k]+e[k] for k in range(3)), .115, .115, c); f = [tuple(p[k]+s*e[k]*1.24 for k in range(3)) for s in (1, -1)]
            for g in f: B = Brush([g[k]-.12 for k in range(3)], [g[k]+.12 for k in range(3)]); B.ball(g, .1, bread, (1, 1, .4) if along == 'x' else (.4, 1, 1)); B.to(w)
def cart(w, x, y, z, yaw=0, load=None, seed=0):
    L = World(); planks(L, -.6, -1.0, .6, 1.0, .75, 'z', .1, seed, gap=False)
    for s in (-1, 1):
        capsule(L, (s*.55, .72, -.9), (s*.45, .6, 2.4), .05, .05, wood_b); B = Brush((s*.62-.12, 0, -.75), (s*.62+.12, 1.25, .75)); d = np.hypot(B.Y-.6, B.Z); an = np.arctan2(B.Y-.6, B.Z); B.paint((np.abs(B.X-s*.70) < .07)&(((d < .6)&(d > .47))|(d < .12)|((np.abs(np.sin(an*4)) < .07/np.maximum(d, .1))&(d < .5))), wood_dark); B.paint((np.abs(B.X-s*.70) < .07)&(d < .6)&(d > .55), iron); B.to(L); B = Brush((s*.6-.05, .75, -1), (s*.6+.05, 1.15, 1)); B.paint((B.Y < 1.0)|(B.Z % .5 < .1), wood_c); B.to(L)
    if load == 'hay': leaf = Brush((-.7, .7, -1.1), (.7, 1.9, 1.1)); leaf.paint((leaf.X/.68)**2+((leaf.Y-.7)/1.0)**2+(leaf.Z/1.05)**2 < .75+.35*noise2(leaf.X+leaf.Y, leaf.Z, .3, 1), np.broadcast_to(pal(hash2(np.floor(leaf.X/V)+np.floor(leaf.Y/V)*7, np.floor(leaf.Z/V/3), 2), THATCH+[wood_c]), leaf.a.shape)); leaf.to(L)
    if load == 'barrels': barrel(L, 0, .75, -.45, .9, 1); barrel(L, .05, .75, .4, .9, 2)
    if load == 'pumpkins': heap(L, 0, .75, 0, .55, 4, [pumpkin, bread_b], .2, 12)
    place(w, L, x, y, z, yaw)
def stall(w, x, y, z, yaw, stripe='red', goods='fruit', seed=0):
    L = World(); A, C = STRIPE[stripe]; W = 1.6; r = random.Random(seed)
    for a in (-1, 1): capsule(L, (a*W, -.3, .75), (a*W, 2.35, .75), .06, .06, wood_b); capsule(L, (a*W, -.3, -.75), (a*W, 2.9, -.75), .06, .06, wood_b)
    planks(L, -W-.05, .05, W+.05, .95, .95, 'x', .1, seed, gap=False); B = Brush((-W, .2, .75), (W, .85, .9)); B.paint(True, np.broadcast_to(np.where(np.floor((B.X+9)/.3) % 2 == 0, wood_c, wood_a), B.a.shape)); B.to(L)
    B = Brush((-W-.35, 1.7, -1.1), (W+.35, 3.4, 1.35)); t = (B.Z+1.0)/2.2; s = np.abs(((B.X+W+.2)/(2*W+.4)) % 1-.5)*2; h = 3.0-.75*t+.06*np.sin(t*9)-.18*(1-s**2)*(.4+t*.6)*np.sin(np.clip(t, 0, 1)*3.14); k = np.floor((B.X+W+.2)/.42) % 2 == 0; m = (np.abs(B.X) < W+.2)&(t > 0)&(t < 1); B.paint(m&(np.abs(B.Y-h) < .07), np.where(k, A, C)); f = (np.abs(B.X) < W+.2)&(t >= .97)&(t < 1.03); sc = .22+.10*np.abs(np.sin((B.X+W+.2)/.42*3.1416)); B.paint(f&(B.Y < h+.03)&(B.Y > h-sc), np.where(k, A, C)); B.to(L)
    if goods == 'fish':
        for i in range(9): a = -1.35+i*.33; B = Brush((a-.2, .93, .1), (a+.2, 1.12, .9)); B.ball((a, 1.0, .48+r.uniform(-.05, .05)), .3, fish, (.28, .24, 1)); B.paint((np.abs(B.X-a) < .09-.3*np.abs(B.Z-.80))&(np.abs(B.Y-1.0) < .05)&(B.Z > .74), slate_b); B.to(L)
        basket(L, -1.2, 0, 1.4, .33, 3, (fish,)); barrel(L, 1.3, 0, 1.45, .8, 2)
    elif goods == 'fruit':
        for i, c in enumerate(((apple,), (pumpkin,), (leaf_b, ivy_a), (fl_y, apple))): heap(L, -1.15+i*.78, .95, .5, .27, i+seed, list(c), .13 if i == 1 else .085, 22, .8)
        basket(L, 1.1, 0, 1.45, .36, 4, (apple, fl_y)); sack(L, -1.3, 0, 1.4, .3, 5)
    else:
        for i in range(8): B = Brush((-1.5+i*.38, .93, .15), (-1.05+i*.38, 1.2, .9)); B.ball((-1.28+i*.38, 1.0, .5), .24, [bread, bread_b][i % 2], (.55, .5, 1)); B.to(L)
        for i in range(3): B = Brush((-1.2+i*.9, 2.0, -.4), (-.8+i*.9, 2.5, .2)); B.cyl(-1+i*.9, -.1, 2.0, 2.4, .1, [canvas_blue, canvas_red, sh_y][i]); B.to(L); capsule(L, (-1+i*.9, 2.4, -.1), (-1+i*.9, 2.75, -.1), .03, .03, rope)
    crate(L, -.9, 0, -.4, .7, seed); crate(L, .8, 0, -.5, .8, seed+1); lantern(L, W-.3, 2.5, -.5); place(w, L, x, y, z, yaw)
def washing(w, a, b, seed=0, sag=.45):
    """A line of washing from a to b, the cloths moved by the wind."""
    P = rope_line(w, a, b, sag, .035); r = random.Random(seed); L = math.hypot(b[0]-a[0], b[2]-a[2]); n = int(L/.95); dx, dz = (b[0]-a[0])/L, (b[2]-a[2])/L
    for k in range(n):
        if r.random() < .15: continue
        s = (k+.5)*L/n; t = s/L; y = a[1]+(b[1]-a[1])*t-sag*4*t*(1-t); wd = r.uniform(.5, .8); h = r.uniform(.55, 1.15); c = r.choice([cloth_w, cloth_w, canvas_blue, canvas_red, sh_y, lime['rose'][0]]); x, z = a[0]+dx*s, a[2]+dz*s; q = wd/2+.4; B = Brush((x-q, y-h-.1, z-q), (x+q, y+.06, z+q)); u = (B.X-x)*dx+(B.Z-z)*dz; o = -(B.X-x)*dz+(B.Z-z)*dx; v = y-B.Y; shirt = r.random() < .4
        m = (np.abs(u) < (wd/2 if not shirt else np.where(v < .28, wd/2+.12, wd*.36)))&(v > -.03)&(v < h+.05*np.sin(u*9))&(np.abs(o-.22*np.sin(v*2.2+k)*v-.05*np.sin(u*8+k)) < .055); B.paint(m, c); B.to(w)
def netrack(w, x, y, z, yaw=90, wd=3.2, seed=0):
    L = World()
    for s in (-1, 0, 1): capsule(L, (s*wd/2, -.3, 0), (s*wd/2+.05, 2.1, 0), .07, .06, wood_b); capsule(L, (s*wd/2, -.2, -.8), (s*wd/2, 1.6, 0), .05, .05, wood_b)
    for h in (1.2, 2.0): capsule(L, (-wd/2-.3, h, 0), (wd/2+.3, h+.05, 0), .06, .05, wood_c)
    B = Brush((-wd/2, .1, -.3), (wd/2, 2.15, .75)); v = 2.05-B.Y; o = .10+.34*np.sin(np.clip(v/2, 0, 1)*3.1)*(.6+.5*np.sin(B.X*2.3+seed)); b = .35+1.5*(.55+.45*np.sin(B.X*1.7+seed*2)); g = (np.floor((B.X+B.Y)/V+400) % 4 == 0)|(np.floor((B.X-B.Y)/V+400) % 4 == 0); B.paint((np.abs(B.Z-o) < .05)&(v > 0)&(v < b)&g, net); B.paint((np.abs(B.Z-o) < .09)&(np.abs(v-b) < .07)&(np.floor(B.X/V+99) % 7 < 2), wood_c); B.to(L)
    for k in range(3): B = Brush((-1.4+k*1.2, 1.0, 0), (-1.0+k*1.2, 1.5, .5)); B.ball((-1.2+k*1.2, 1.2, .25), .14, [canvas_red, sh_y, white][k]); B.to(L)
    place(w, L, x, y, z, yaw)
def garden(w, x0, z0, x1, z1, seed=0):
    """Rows of vegetables on banked earth."""
    r = random.Random(seed); rows = int((z1-z0)/.75)
    for k in range(rows):
        z = z0+(k+.5)*(z1-z0)/rows; c = r.choice(['cab', 'leek', 'pump', 'bean', 'bare']); g = lambda x: float(vg(x, z)); y = g((x0+x1)/2); B = Brush((x0, y-.5, z-.34), (x1, y+.6, z+.34)); G = vg(B.X[:, 0, :], B.Z[:, 0, :])[:, None, :]; B.paint((B.Y < G+.22*(1-((B.Z-z)/.33)**2)+.05*noise2(B.X, B.Z, .3, k))&(B.Y > G-.3), np.where(hash2(np.floor(B.X/V), np.floor(B.Z/V), k) > .5, dirt_a, dirt_b)); B.to(w); x = x0+.3
        while x < x1-.2:
            yy = g(x)+.2; s = r.uniform(.8, 1.2)
            if c == 'cab': leaf_cluster(w, (x, yy+.12, z), .24*s, r.randrange(999), [ivy_b, ivy_a, grass_d], .7, .2); x += .55
            elif c == 'pump': B = Brush((x-.3, yy-.1, z-.3), (x+.3, yy+.35, z+.3)); B.ball((x, yy+.1, z), .22*s, pumpkin, (1, .75, 1)); B.to(w); leaf_cluster(w, (x+.35, yy+.05, z+.1), .25, r.randrange(999), None, .5, .5); x += .95
            elif c == 'leek': capsule(w, (x, yy-.1, z), (x+r.uniform(-.06, .06), yy+.4*s, z), .05, .045, ivy_a); x += .28
            elif c == 'bean': capsule(w, (x, yy-.2, z), (x, yy+1.4, z), .035, .035, wood_c); leaf_cluster(w, (x, yy+.6, z), .26, r.randrange(999), [ivy_b, leaf_b, ivy_a], 2.4, .55); x += .7
            else: x += .6
def flowers(w, x, z, s=.8, seed=0, n=26, y=None):
    r = random.Random(seed); c = r.sample(FLOW, 2)
    for _ in range(n): a = r.uniform(0, 6.283); d = s*math.sqrt(r.random()); px, pz = x+d*math.cos(a), z+d*math.sin(a); py = float(vg(px, pz)) if y is None else y; h = r.uniform(.2, .5); i = [math.floor(px/V), math.floor(py/V)-1, math.floor(pz/V)]; q = np.zeros((2, int(h/V)+2, 2), np.uint8); q[0, :-1, 0] = ivy_a; q[1, 1:3, 0] = leaf_b; q[:, -2:, :] = r.choice(c); w.put(i, q, only_empty=True)

# ---------------------------------------------------------------- the big houses
INN = (-21.6, 93.2, 4); BAKE = (17.6, 90.4, 189); SMITH = (16.6, 110.6, 184); CHAP = (30.2, 72.6, 196); TOW = (-5.4, 4.1)
def fireplace(L, x, y, z, side=1, seed=0):
    """An open hearth against the wall at x; side = the way it faces along x."""
    B = Brush((min(x, x+side*1.0)-.05, y, z-1.15), (max(x, x+side*1.0)+.05, y+3.3, z+1.15)); q = (B.X-x)*side; a = np.abs(B.Z-z); v = B.Y-y; _, gap, n = voro(np.broadcast_to(np.where(q > .85, B.Z, B.X+9), B.a.shape), np.broadcast_to(v, B.a.shape), .42, .26, seed); c = np.where(gap < .13, stone_gap, pal(n, warm)); m = (q > 0)&(((a < 1.1)&(q < .9)&(v < 1.55))|((v >= 1.55)&(a < 1.1-.45*np.clip((v-1.55)/1.4, 0, 1))&(q < .9-.35*np.clip((v-1.55)/1.4, 0, 1)))); B.paint(m, c)
    B.paint((q > .25)&(q < 1)&(a < .68)&(v > .08)&(v < 1.1+.12*np.cos(a*2)), AIR); B.paint((q > .12)&(q < .3)&(a < .7)&(v < 1.2), coal); B.paint((v > 1.42)&(v < 1.58)&(a < 1.15)&(q > 0)&(q < 1.02), wood_dark)
    for k in range(3): B.ball((x+side*.5, y+.2+.08*k, z-.25+.25*k), .13, bark_a, (1, .8, 1.8))
    f = .55*(1-(a/.42)**2)*(.6+.6*noise2(B.Z*3, q, .3, seed)); B.paint((np.abs(q-.5) < .14)&(v > .22)&(v < .22+f), np.where(v < .22+f*.55, AMBER, ember)); B.to(L)
def inn(w):
    L = World(); hx, hz = 6.6, 4.9
    house(L, hx, hz, 3.75, 2.7, .4, 'stone', 'timber', 'slate', 3.6, 'x', 'cream', None, 0., .8, 3, True, dict(S=4, N=3, E=2, W=1), dict(S=5, N=4, E=2, W=2), .6, dict(S=(5.9, 1.3, 5.6), E=(-1, 2.0, 5.2), N=(2, 2.6, 4.6)), wood_b, [(-4.6, -1.6, 3.7, .62), (6.95, 0, -.6, .7)], False, .55, .3, 1.3, foot=2.2, boxes='EW')
    for k, x in enumerate((-3.4, 0, 3.4)): dormer(L, x, 3.7, 7.35, 1.6, 1.2, 2.6, k != 2, 5+k)
    dormer(L, -2, -3.7, 7.35, 1.6, 1.2, 2.6, True, 9, back=True); dormer(L, 2.6, -3.7, 7.35, 1.6, 1.2, 2.6, False, 8, back=True)
    # the porch on posts over the door, and the name across the front
    for s in (-1, 1): capsule(L, (s*1.6, -.6, 6.5), (s*1.6, 2.9, 6.5), .11, .1, wood_dark); capsule(L, (s*1.6, 2.2, 6.5), (s*.9, 2.95, 6.5), .07, .07, wood_dark); capsule(L, (s*1.6, 2.2, 6.5), (s*1.6, 2.95, 5.8), .07, .07, wood_dark)
    B = Brush((-2.2, 2.8, 4.8), (2.2, 3.75, 7.1)); h = 3.62-.32*(B.Z-4.9); k = np.floor((B.Z-4.8)/.28); n = hash2(k, np.floor(B.X/.32+k*.5), 6); B.paint((np.abs(B.X) < 2.1)&(B.Y < h+.06*(n > .6))&(B.Y > h-.17), np.broadcast_to(pal(n, SLATE), B.a.shape)); B.paint((np.abs(B.X) < 2.1)&(B.Z > 6.95)&(B.Y < h-.1)&(B.Y > h-.3), wood_dark); B.to(L)
    p = Panel('S', hx+.4, hz+.4, 3.75, .95, out=.5, inn=.1); lettering(p, 'THE SALTED WICK', 0, .30, brass, d=-.16); q = Brush(p.B.o*V, (p.B.o+p.B.n)*V); q.a = p.B.a; q.to(L)
    # inside: the bar, tables, the hearth, stairs that go up into the dark
    fireplace(L, 6.2, 0, .3, -1, 3); B = Brush((-6.2, 0, -4.5), (6.2, 3.5, 4.5))
    B.box((-4.2, 0, -2.1), (1.6, 1.02, -1.55), wood_b); k = np.floor((B.X+9)/.29); B.paint((B.X > -4.2)&(B.X < 1.6)&(B.Z > -1.62)&(B.Z < -1.5)&(B.Y < 1.0), np.broadcast_to(pal(hash2(k, k*0, 2), WOOD), B.a.shape)); B.box((-4.35, 1.0, -2.2), (1.75, 1.12, -1.38), wood_c); B.box((-4.35, 0, -4.5), (-4.2, 1.1, -1.5), wood_b)
    for v in (.95, 1.55, 2.15): B.box((-4.0, v, -4.5), (1.4, v+.08, -4.15), wood_c)
    r = random.Random(4)
    for v in (1.03, 1.63, 2.23):
        x = -3.85
        while x < 1.3: hh = r.uniform(.2, .36); B.cyl(x, -4.32, v, v+hh, r.uniform(.06, .1), r.choice([bottle, brick_a, canvas_blue, brass, sh_y, glass])); x += r.uniform(.2, .42)
    n = 11
    for k in range(n): B.box((2.2+k*.3, .28*k, -4.5), (2.52+k*.3, .28*k+.12, -3.2), wood_c); B.box((2.2+k*.3, .28*k+.12, -4.5), (2.26+k*.3, .28*k+.28, -3.2), wood_b); B.box((2.2+k*.3, 0, -3.26), (2.52+k*.3, .28*k+.1, -3.18), wood_b)
    B.box((2.1, 0, -3.3), (2.25, 1.3, -3.15), wood_dark); B.to(L)
    for k in range(3): barrel(L, -3.6+k*.85, 0, -3.9, .85, k)
    for x, z, s in ((-3.9, 2.4, 0), (3.6, 2.7, 1), (3.3, -.9, 2)):
        table(L, x, 0, z, 1.25, 1.25, .78, s, True); candle(L, x, .78, z); mug(L, x+.3, .78, z+.2); mug(L, x-.35, .78, z-.1)
        for a in (.6, 2.6, 4.5): stool(L, x+1.05*math.cos(a), 0, z+1.05*math.sin(a))
    candle(L, -3.9, 1.12, -1.8); candle(L, 1.3, 1.12, -1.8); [mug(L, -2.6+k*.3, 1.12, -1.75) for k in range(3)]; [stool(L, x, 0, -.95, .68) for x in (-3.2, -2.1, -1.0, .1)]
    for x in (-3, 1.2): capsule(L, (x, 3.4, .8), (x, 2.75, .8), .03, .03, rope); B = Brush((x-.5, 2.4, .3), (x+.5, 2.9, 1.3)); d = np.hypot(B.X-x, B.Z-.8); an = np.arctan2(B.Z-.8, B.X-x); B.paint((np.abs(d-.38) < .06)&(np.abs(B.Y-2.62) < .06), wood_dark); B.paint((d < .4)&(np.abs(np.sin(an)*np.cos(an))*d < .03)&(np.abs(B.Y-2.62) < .04), wood_dark); B.paint((np.abs(d-.38) < .08)&(np.abs(np.sin(an*2.5)) < .22)&(B.Y > 2.66)&(B.Y < 2.84), AMBER); B.to(L)
    place(w, L, INN[0], TER_Y+.12, INN[1], INN[2], (.012, 0), .07, 1, 3.7)
    f = lambda lx, lz: at(*INN, lx, lz)
    for s in (-2.1, 2.1): x, z = f(s, 4.95); bracket(w, x, TER_Y+2.6, z, *at(0, 0, INN[2], 0, 1), .45)
    # the hanging sign: a candle with its flame
    x, z = f(-5.6, 5.4); S = World(); capsule(S, (0, 3.1, 0), (0, 3.15, 1.7), .055, .055, iron); capsule(S, (0, 2.5, 0), (0, 3.1, 1.0), .045, .045, iron); B = Brush((-.1, 1.75, .45), (.1, 3.1, 1.65)); B.paint((np.abs(B.X) < .065)&(np.abs(B.Z-1.05) < .5)&(B.Y > 1.85+.25*np.abs(B.Z-1.05))&(B.Y < 2.9-.2*np.abs(B.Z-1.05)), wood_c); B.paint((np.abs(B.X) < .05)&(np.abs(B.Z-1.05) < .43)&(B.Y > 1.95+.25*np.abs(B.Z-1.05))&(B.Y < 2.8-.2*np.abs(B.Z-1.05)), sh_b)
    B.paint((np.abs(B.Z-1.05) < .11)&(B.Y > 2.05)&(B.Y < 2.4), white); B.paint(((B.Z-1.05)/.10)**2+((B.Y-2.56)/.17)**2 < 1, AMBER); [B.paint((np.abs(B.X) < .04)&(np.abs(B.Z-1.05-k) < .04)&(B.Y > 2.8), iron) for k in (-.35, .35)]; B.to(S); place(w, S, x, TER_Y+.6, z, INN[2])
def bakery(w):
    L = World(); hx, hz = 4.7, 4.1
    house(L, hx, hz, 3.6, 2.2, .3, 'plaster', 'timber', 'thatch', 3.3, 'x', 'ochre', sh_g, 1.9, .85, 8, True, dict(S=0, N=1, E=1, W=1), dict(S=3, N=2, E=1, W=1), .9, dict(E=(-1.5, 1.6, 4.4)), sh_g, [(-3.4, -3.4, -.6, .85)], True, .55, .25)
    p = Panel('S', hx, hz, 0, 3.6, out=1.0); window(p, -1.6, .98, 3.1, 1.45, False, 3, panes=(1, 1), frame=wood_dark); U = p.u+1.6; p.paint((np.abs(U) < 1.55)&(p.v > .98)&(p.v < 2.43)&(p.d > -.05), AIR); p.paint((np.abs(U) < 1.75)&(p.v > .86)&(p.v < .98)&(p.d > -.62)&(p.d < .42), wood_c)
    for s in (-1, 1): p.paint((np.abs(U-s*1.35) < .07)&(p.v > .3)&(p.v < .9)&(p.d > -.45+.6*(.86-p.v))&(p.d < 0), wood_dark)
    h = 3.05+.62*p.d+.03*np.sin(U*5); m = (np.abs(U) < 1.85)&(p.d < 0)&(p.d > -.95); p.paint(m&(np.abs(p.v-h) < .07), np.where(np.floor((U+4)/.41) % 2 == 0, canvas_red, canvas_cream)); p.paint((np.abs(U) < 1.85)&(p.d <= -.87)&(p.d > -.97)&(p.v < h)&(p.v > h-.18-.08*np.abs(np.sin((U+4)/.41*3.14))), np.where(np.floor((U+4)/.41) % 2 == 0, canvas_red, canvas_cream)); lettering(p, 'BAKERY', -1.6, 3.1, fl_y, d=-.14); p.to(L)
    r = random.Random(3)
    for i in range(8): B = Brush((-3.3+i*.42, .95, 3.9), (-2.7+i*.42, 1.35, 4.8)); B.ball((-3.0+i*.42, 1.05, 4.32), .24, [bread, bread_b][i % 2], (.62, .6, 1.1)); B.to(L)
    # inside: the domed oven, the table, shelves of loaves
    B = Brush((-4.35, 0, -3.75), (-1.0, 2.9, -.6)); _, gap, n = voro(np.broadcast_to(B.X+B.Z*.7, B.a.shape), np.broadcast_to(B.Y, B.a.shape), .28, .14, 5); q = np.sqrt(((B.X+2.9)/1.45)**2+(np.maximum(B.Y-1.0, 0)/1.35)**2+((B.Z+2.6)/1.35)**2); B.paint((q < 1), np.where(gap < .16, stone_gap, pal(n, BRICK+[warm[0]]))); B.box((-4.35, 0, -3.75), (-1.35, .95, -1.35), warm[1]); a = np.abs(B.X+2.9); B.paint((a < .5)&(B.Y > 1.0)&(B.Y < 1.62-.4*a*a)&(B.Z > -2.6), AIR); B.paint((a < .5)&(B.Y > 1.0)&(B.Y < 1.12)&(B.Z > -2.6)&(B.Z < -1.5), ember); B.paint((a < .5)&(B.Y > 1.0)&(B.Y < 1.5)&(B.Z > -2.75)&(B.Z < -2.55), AMBER); B.box((-3.6, .92, -1.4), (-2.2, 1.02, -1.0), stone_c); B.to(L)
    table(L, .6, 0, -.9, 2.2, 1.0, .88, 3); heap(L, .2, .88, -.9, .3, 5, [bread, bread_b], .12, 9); sack(L, 1.4, .88, -.8, .16, 2)
    for v in (.5, 1.1, 1.7): planks(L, 1.2, -3.7, 4.2, -3.25, v+.08, 'x', .1, 1, gap=False); [heap(L, 1.5+k*.6, v+.08, -3.48, .16, k+int(v*10), [bread, bread_b], .11, 5) for k in range(5)]
    [sack(L, -.6+k*.55, 0, -3.4+.2*(k % 2), .3, k) for k in range(3)]; basket(L, 3.8, 0, -1.6, .4, 2, (bread, bread_b), .12); capsule(L, (0, 3.5, .5), (0, 2.95, .5), .03, .03, rope); lantern(L, 0, 3.0, .5, .8); capsule(L, (-.9, 0, -1.4), (-1.15, 2.3, -3.4), .045, .045, wood_c)
    # the woodshed behind: the cat's way up
    B = Brush((-5.0, -1.5, -6.6), (.6, 3.2, -4.0)); h = 2.75-.42*(-4.1-B.Z); k = np.floor((B.X+9)/.27); m = (B.X > -4.4)&(B.X < .5)&(B.Z > -6.5)&(B.Z < -4.05); B.paint(m&(B.Y < h)&(B.Y > h-.16), np.broadcast_to(pal(hash2(k, k*0, 4), [wood_wet, wood_b, wood_a, wood_b]), B.a.shape))
    for x in (-4.2, -1.9, .3): B.box((x-.09, -1.5, -6.35), (x+.09, 1.8, -6.17), wood_dark)
    m = (B.X > -4.4)&(B.X < -4.2)&(B.Z < -4.05)&(B.Z > -6.35)&(B.Y < h-.1); B.paint(m, np.broadcast_to(np.where(np.floor((B.Z+20)/.24) % 2 == 0, wood_b, wood_a), B.a.shape)); B.to(L); woodpile(L, -2.3, -.15, -4.75, 13, 7, 'x', 6)
    place(w, L, BAKE[0], SQ_Y+.12, BAKE[1], BAKE[2], (-.01, .006), .06, 2, 3.5)
def smithy(w):
    L = World(); hx, hz, h = 4.8, 4.2, 3.7   # open to the front and half of one side
    B = Brush((-hx-.4, -1.8, -hz-.4), (hx+.4, .05, hz+.6)); _, gap, n = voro(B.X[:, 0, :]+0*B.Z[:, 0, :], B.Z[:, 0, :]+0*B.X[:, 0, :], .8, .7, 4); m = (np.abs(B.X) < hx+.15)&(B.Z > -hz-.15)&(B.Z < hz+.3); B.paint(m&(B.Y < 0), rock_b); B.paint(m&(B.Y < 0)&(B.Y > -.2), np.where(gap < .1, stone_gap, pal(n, [stone_b, rock_b, stone_a, coal, rock_d]))[:, None, :]); B.to(L)
    L.put(np.round(np.array([-hx, 0, -hz])/V).astype(int), np.full(tuple(np.round(np.array([2*hx, h, 2*hz+.4])/V).astype(int)), AIR, np.uint8))
    for s in 'NEW':
        p = Panel(s, hx, hz, 0, h); cut = (p.u < (.4 if s == 'E' else 99))|(p.v < .95) if s != 'W' else (p.u < 3.2)
        w_stone(p, .42, 20+ord(s), STONE+[warm[1], rock_b], m=cut)
        for q in {'N': (-2.2, 1.8), 'E': (2.4-4.2,), 'W': (-.5,)}[s]: window(p, q, 1.25, .9, .95, True, 5, panes=(2, 2), deep=True)
        if s == 'W': ivy(p, 1.5, 1.8, 3.4, 5)
        p.to(L)
    for x, z in ((-hx+.15, hz-.1), (-1.3, hz-.1), (2.2, hz-.1), (hx-.15, hz-.1), (hx-.15, .3)):
        capsule(L, (x, -.1, z), (x+.04, h, z), .15, .13, wood_dark); B = Brush((x-.3, -.2, z-.3), (x+.3, .3, z+.3)); B.box((x-.25, -.1, z-.25), (x+.25, .2, z+.25), stone_b); B.to(L)
        if z > 1:
            for s in (-1, 1):
                if abs(x+s*.9) < hx: capsule(L, (x, h-.95, z), (x+s*.85, h-.1, z), .08, .08, wood_dark)
    B = Brush((-hx-.2, h-.3, -hz), (hx+.2, h, hz+.2)); B.paint((np.abs(B.Z-hz+.1) < .16)|(np.abs(np.abs(B.X)-hx+.15) < .16)|((B.X+50) % 2.4 < .2), wood_dark); B.to(L)
    for s in 'EW': p = Panel(s, hx, hz, h-.02, 2.6); line = -.39+(2.6+.39)*(1-np.abs(p.u)/(hz+.6))-.12; w_board(p, .25, 3, m=p.v < line, lap=False); p.to(L)
    roof(L, 0, 0, h, hx, hz, 2.6, 'x', 'slate', .6, .3, 12); chimney(L, -2.6, -2.7, 2.2, h+3.6, .75, 3, STONE)
    # forge with its hood, bellows, anvil, trough, tools
    B = Brush((-4.4, 0, -3.8), (-1.0, 3.7, -1.2)); a, b = np.abs(B.X+2.6), B.Z+2.6; _, gap, n = voro(np.broadcast_to(B.X+B.Z, B.a.shape), np.broadcast_to(B.Y, B.a.shape), .4, .24, 9); c = np.where(gap < .13, stone_gap, pal(n, BRICK+[rock_b])); B.paint((a < 1.3)&(np.abs(b) < 1.1)&(B.Y < .92), c); B.paint((a < 1.0)&(np.abs(b) < .8)&(B.Y > .78)&(B.Y < 1.0+.22*noise2(B.X, B.Z, .22, 3)), np.where(noise2(B.X, B.Z, .2, 8) > .38, ember, coal)); B.paint((a < .8)&(np.abs(b) < .62)&(B.Y > .9)&(B.Y < 1.04+(.75-.6*a)*noise2(B.X*2, B.Z*2, .2, 5)), np.where(B.Y < 1.28, AMBER, ember)); q = np.clip((B.Y-1.95)/1.5, 0, 1); e = np.maximum(a-(1.3-.6*q), np.abs(b)-(1.1-.45*q)); B.paint((B.Y > 1.95)&(e < 0)&(e > -.13), np.where(B.Y < 2.1, iron, rust)); [B.box((-2.6+s*1.2-.07, .9, -1.65), (-2.6+s*1.2+.07, 2.0, -1.51), iron) for s in (-1, 1)]; B.to(L)
    B = Brush((-.95, 0, -3.6), (.7, 1.5, -2.0)); t = (B.X+.9)/1.5; B.paint((np.abs(B.Z+2.8) < .15+.35*t)&(np.abs(B.Y-.95) < .06+.24*t)&(t > 0)&(t < 1), np.where(np.floor(t*11) % 2 == 0, wood_b, canvas_red)); B.box((-.3, 0, -2.95), (-.1, .8, -2.65), wood_dark); B.box((.3, 0, -2.95), (.5, .8, -2.65), wood_dark); B.to(L)
    B = Brush((-1.2, 0, -.6), (.9, 1.2, .8)); B.cyl(-.1, .1, 0, .58, .32, bark_a, .28); B.cyl(-.1, .1, .1, .18, .34, iron); B.box((-.35, .56, -.05), (.15, .7, .25), iron); B.box((-.45, .8, -.08), (.35, .98, .28), iron); B.box((-.22, .66, .02), (.05, .84, .18), iron); B.paint((B.X > .3)&(B.X < .82)&(np.hypot(B.Y-.92, B.Z-.1) < .13*(1-(B.X-.3)/.55)+.03), iron); B.box((-.3, .97, .05), (.2, 1.02, .12), ember); B.to(L)
    B = Brush((1.4, 0, -3.8), (4.4, 2.9, -.4)); B.box((3.5, 0, -2.6), (4.3, .75, -.7), wood_b); B.box((3.62, .3, -2.48), (4.18, .8, -.82), AIR); B.box((3.62, .3, -2.48), (4.18, .6, -.82), slate_b); B.box((1.6, 1.9, -3.8), (4.2, 2.05, -3.68), wood_dark); r = random.Random(2)
    for k in range(8): x = 1.75+k*.33; l = r.uniform(.4, .95); B.box((x-.035, 1.95-l, -3.72), (x+.035, 1.98, -3.64), wood_c); B.box((x-.11, 1.85-l, -3.74), (x+.11, 2.0-l, -3.6), iron if k % 3 else rust)
    B.to(L); table(L, 2.8, 0, -3.3, 2.4, .8, .85, 2); barrel(L, 1.0, 0, -3.5, .9, 3); barrel(L, 4.1, 0, 3.2, .95, 4); crate(L, 4.1, 0, 2.1, .7, 3); heap(L, -3.9, 0, -.3, .5, 5, [coal, coal, rock_d], .13, 40); [capsule(L, (-4.0+k*.12, 0, .9+k*.1), (-4.25, 2.1, .8+k*.18), .035, .035, iron) for k in range(4)]
    p = Panel('S', hx, hz+.05, h-.55, .6, out=.4, inn=.1)   # horseshoes on the lintel
    for q in (-3, -2.6, -2.2, .2, .6, 3.2): d = np.hypot(p.u-q, p.v-.27); p.paint((d < .15)&(d > .08)&~((p.v > .27)&(np.abs(p.u-q) < .08))&(p.d > -.25)&(p.d < .1), iron)
    p.to(L); lantern(L, .5, 3.4, 2.4, 1); lantern(L, -3.4, 3.5, 4.3, 1.1); lantern(L, 3.9, 3.5, 4.3, 1.1); place(w, L, SMITH[0], 2.95, SMITH[1], SMITH[2], (.0, .012), .04, 4, 0)
def chapel(w):
    L = World(); hx, hz, h = 3.7, 6.4, 4.4; house(L, hx, hz, h, 0, 0, 'stone', 'timber', 'slate', 4.3, 'z', 'cream', None, None, 1, 14, True, dict(S=0, N=0, E=4, W=4), None, 0, dict(E=(3.5, 2.4, 4.6)), over=.4, sag=.12, wh=2.1, gable='stone', arch=True, foot=1.5, hd=False)
    B = Brush((-hx+.35, h-.55, -hz+.35), (hx-.35, h+4.2, hz-.35)); B.paint((B.Y < h+4.3*(1-np.abs(B.X)/(hx+.4))-.8)|(B.Y < h+.1), AIR)   # open to the rafters
    q = (B.Z+50) % 2.1 < .2; line = h+4.3*(1-np.abs(B.X)/(hx+.4))-.8; B.paint(q&(B.Y > line-.24)&(B.Y < line+.1), wood_dark); B.paint(q&(np.abs(B.Y-h-.1) < .12), wood_dark); B.paint(q&(np.abs(np.abs(B.X)-(B.Y-h)*.0) < .09)&(B.Y > h)&(B.Y < line), wood_dark); B.to(L)
    for s in (-1, 1):
        for z in (-6.2, -3.1, 0, 3.1, 6.2): B = Brush((s*hx-.9, -1.5, z-.5), (s*hx+.9, h, z+.5)); o = s*B.X-hx; B.paint((o > -.02)&(o < .75-.42*np.clip((B.Y-1.6)/2.4, 0, 1)-.12*(B.Y > 2.0))&(np.abs(B.Z-z) < .3)&(B.Y < 3.9-o*.8), pal(np.broadcast_to(hash2(np.floor(B.Y/.36), np.floor(o*2), int(z*3)), B.a.shape), STONE)); B.to(L)
    # west front: a tall door, a rose window like a lamp's lens
    p = Panel('S', hx, hz, 0, h+.6); door(p, 0, 1.7, 2.9, True, sh_b, 2, True, lintel=False); p.to(L)
    def rose(s, c, y, r0, lit=True):
        p = Panel(s, hx, hz, y-r0-.3, 2*r0+.6); d = np.hypot(p.u, p.v-r0-.3); an = np.arctan2(p.v-r0-.3, p.u); p.paint((d < r0+.2)&(p.d > -.12)&(p.d < .42), stone_c); p.paint((d < r0)&(p.d < .16), AIR); p.paint((d < r0)&(p.d > .15)&(p.d < .26), np.where(d < r0*.3, AMBER, np.where((np.floor((an+3.1416)/.7854) % 2 == 0), window_glow, crystal_blue if lit else dim))); p.paint((d < r0)&(p.d > .26), AIR); p.paint((d < r0)&((np.abs(np.sin(an*4)) < .06/np.maximum(d, .1))|(np.abs(d-r0*.34) < .05)|(np.abs(d-r0*.72) < .04))&(p.d > .08)&(p.d < .3), iron); p.to(L)
    rose('S', 0, 5.0, .85); rose('N', 0, 3.7, 1.15)
    B = Brush((-1.2, 0, 6.3), (1.2, .02, 7.6)); B.to(L)
    for k in range(3): B = Brush((-1.6, -1.5, 6.4), (1.6, 0, 8)); B.box((-1.1-.2*k, -1.5, 6.4), (1.1+.2*k, -.19*k, 7.0+.35*k), STONE[k]); B.to(L, only_empty=True)
    for z in (-1.6, -.2, 1.2, 2.6, 4.0):   # pews
        for s in (-1, 1): B = Brush((s*2.05-1.1, 0, z-.4), (s*2.05+1.1, 1.1, z+.4)); B.box((s*2.05-1.05, .4, z-.28), (s*2.05+1.05, .5, z+.2), wood_c); B.box((s*2.05-1.05, .4, z+.16), (s*2.05+1.05, 1.0, z+.25), wood_b); [B.box((s*2.05+k-.05, 0, z-.28), (s*2.05+k+.05, 1.05, z+.26), wood_dark) for k in (-1, 1)]; B.to(L)
    B = Brush((-3.3, 0, -6), (3.3, 2.6, -2)); B.paint((B.Z < -3.4), 0); B.box((-3.3, 0, -6), (3.3, .22, -3.6), stone_a); B.box((-1.1, .2, -5.2), (1.1, 1.2, -4.5), stone_c); B.box((-1.2, 1.2, -5.3), (1.2, 1.3, -4.4), white); B.paint((np.abs(B.X) < .35)&(B.Y > .3)&(B.Y < 1.28)&(B.Z > -4.5)&(B.Z < -4.40), canvas_blue); B.paint((np.abs(B.X) < .5)&(np.abs(B.Z+0) < 0), 0); B.cyl(0, -5.0, 1.3, 2.0, .16, brass, .1); B.cyl(0, -5.0, 2.0, 2.2, .12, glass); B.cyl(0, -5.0, 2.2, 2.4, .15, brass, .02); B.to(L); [candle(L, x, 1.3, -4.7, a) for x, a in ((-.9, .3), (-.65, .2), (.65, .25), (.9, .35))]
    for s in (-1, 1): B = Brush((s*2.6-.3, .2, -5), (s*2.6+.3, 1.8, -4.4)); B.cyl(s*2.6, -4.7, .2, 1.4, .05, iron); B.cyl(s*2.6, -4.7, 1.4, 1.46, .24, iron); B.cyl(s*2.6, -4.7, .2, .28, .22, iron); B.to(L); [candle(L, s*2.6+a, 1.46, -4.7, .15) for a in (-.14, .14)]
    B = Brush((-.55, .0, -3.6), (.55, .05, 6.2)); B.paint(True, np.where(np.abs(B.X) > .45, sh_y, canvas_blue)); B.to(L, only_empty=False)
    # the bell tower on the front corner
    tx, tz, t, H = TOW[0], TOW[1], 1.75, 9.0; B = Brush((tx-3, -1.6, tz-3), (tx+3, H+8, tz+3)); X, Y, Z = B.X-tx, B.Y, B.Z-tz; q = np.maximum(np.abs(X), np.abs(Z)); e = t+.22*np.clip((1.2-Y)/2, 0, 1); u = np.where(np.abs(X) > np.abs(Z), Z+4*np.sign(X), X); _, gap, n = voro(np.broadcast_to(u, B.a.shape), np.broadcast_to(Y, B.a.shape), .5, .3, 31); st = np.where(gap < .14, stone_gap, pal(n, STONE+[warm[0], rock_c])); st = np.where((noise2(u, Y, .9, 3) > .5+.4*np.clip(Y/2.5, 0, 1)), rock_moss, st)
    B.paint((q < e-V*(gap < .14)+V*(n > .8))&(Y < H+2.7), st); a = np.minimum(np.abs(X), np.abs(Z)); B.paint((q > t-.25)&(np.abs(a-t+.15) < .25)&(np.floor(Y/.36) % 2 == 0)&(q < t+.07)&(Y < H+2.7)&(Y > 0), stone_c)
    B.paint((q < t+1.0)&(np.abs(Y-H+3.0) < .11), stone_c); B.paint((q < t+.95-(H-3.1-Y)*1.6)&(Y < H-3.1)&(Y > H-3.8)&((u+20) % .9 < .35), stone_b); B.paint((q > t)&(q < t+1.02)&(q > t+.86)&(Y > H-2.95)&(Y < H-2.7), stone_a)   # the ledge
    B.paint((q < t+.2)&(np.abs(Y-H) < .13), stone_c); B.paint((q < t-.35)&(Y > H+.15)&(Y < H+2.4), 0); bay = (a < .72)&(Y > H+.15)&((Y < H+1.5)|(a*a+(Y-H-1.5)**2 < .52)); B.paint(bay, 0); B.paint((q < t+.25)&(np.abs(Y-H-2.7) < .12), stone_c); rr = (t+.42)*np.clip(1-(Y-H-2.75)/3.9, 0, 1)**1.12; k = np.floor(Y/.28); B.paint((q < rr+.05*(Y/.28-k < .3))&(Y > H+2.75), pal(np.broadcast_to(hash2(k, np.floor(u/.34+k*.5), 5), B.a.shape), SLATE)); B.cyl(tx, tz, H+6.4, H+7.6, .05, iron); B.ball((tx, H+7.0, tz), .16, brass); B.box((tx-.45, H+7.25, tz-.04), (tx+.5, H+7.33, tz+.04), iron)
    v = (Y-H-.55)/1.05; r_ = .30+.30*(1-np.clip(v, 0, 1))**2.2; B.paint((np.hypot(X, Z) < r_)&(v > 0)&(v < 1), brass); B.paint((np.hypot(X, Z) < r_-.08)&(v > 0)&(v < .8), 0); B.box((tx-t, H+1.75, tz-.1), (tx+t, H+1.93, tz+.1), wood_dark); B.cyl(tx, tz, H+1.6, H+1.8, .07, iron); B.ball((tx, H+.55, tz), .1, iron)
    for s, c in ((1, 0), (-1, 0)): m = (np.abs(X) < .22)&(Z*s > t-.2)&(np.abs(Y-4.0) < .7); B.paint(m&(np.abs(Z) > t-.02), 0); B.paint((np.abs(X) < .2)&(Z*s > t-.3)&(Z*s < t-.1)&(np.abs(Y-4.0) < .65), window_glow)
    d = (np.abs(X) < .6)&(Z > t-.12)&(Y > 0)&(Y < 2.1); B.paint((np.abs(X) < .75)&(Z > t-.3)&(Z < t+.1)&(Y > 0)&(Y < 2.25), stone_c); B.paint(d, 0); B.paint((np.abs(X) < .6)&(Z > t-.22)&(Z < t-.02)&(Y > 0)&(Y < 2.1), np.where(np.floor((X+3)/.2) % 2 == 0, sh_b, wood_b)); B.to(L)
    place(w, L, CHAP[0], KN_Y+.1, CHAP[1], CHAP[2])
    for s in (-1.25, 1.25): x, z = at(*CHAP, s, 6.45); bracket(w, x, KN_Y+2.5, z, *at(0, 0, CHAP[2], 0, 1), .35)
# ---------------------------------------------------------------- the mill
def mill(w):
    L = World(); y0 = 3.1
    for s in ((1, 1), (1, -1), (-1, 1), (-1, -1)): stone_block(L, s[0]*2-.42, s[1]*2-.42, s[0]*2+.42, s[1]*2+.42, -.8, 1.25, .06, 5, warm); capsule(L, (s[0]*2, .45, s[1]*2), (s[0]*.2, 2.7, s[1]*.2), .16, .15, wood_dark)
    capsule(L, (-2.4, .55, -2.4), (2.4, .55, 2.4), .17, .17, wood_b); capsule(L, (-2.4, .62, 2.4), (2.4, .62, -2.4), .17, .17, wood_b); capsule(L, (0, .4, 0), (0, y0+.4, 0), .33, .3, bark_a)
    hx, hz, h = 1.75, 2.3, 3.7; B = Brush((-hx-.3, y0-.3, -hz-.3), (hx+.3, y0+.1, hz+.3)); B.paint((np.abs(B.X) < hx+.08)&(np.abs(B.Z) < hz+.08), wood_dark); B.to(L)
    for s in 'NEWS':
        p = Panel(s, hx, hz, y0, h+(1.95 if s in 'NS' else 0)); m = p.v < h+1.9*np.sqrt(np.clip(1-(p.u/(hx+.1))**2, 0, 1)) if s in 'NS' else True; w_board(p, .3, ord(s), [plaster_b, grime, plaster_a, warm[0]] if s == 'S' else [wood_c, wood_a, grime, wood_b], m=m)
        for q in (-p.half+.06, p.half-.06): beam(p, (q, 0), (q, h), .15)
        if s in 'EW': window(p, .5, 1.5, .6, .7, s == 'E', 3); window(p, -1.0, .6, .5, .55, False, 4)
        if s == 'N': door(p, 0, 1.0, 1.95, False, sh_r, 3); window(p, 0, 3.0, .55, .65, True, 6)
        if s == 'S': window(p, -.9, 1.0, .5, .6, True, 7)
        p.to(L)
    B = Brush((-hx-.5, y0+h-.4, -hz-.6), (hx+.5, y0+h+2.5, hz+.6)); a = np.abs(B.X)/(hx+.32); H = y0+h-.25+2.3*np.sqrt(np.clip(1-a**2.1, 0, 1)); k = np.floor(np.arctan2(B.Y-y0-h, B.X)/.17); B.paint((a < 1)&(B.Y < H)&(B.Y > H-.24-.5*a**6)&(np.abs(B.Z) < hz+.35), pal(np.broadcast_to(hash2(k, np.floor(B.Z/.4+k*.5), 7), B.a.shape), [wood_wet, wood_b, wood_a, slate_c])); B.to(L)
    # tail pole, ladder down to the ground
    capsule(L, (0, y0-.1, -1), (0, .7, -7.2), .13, .1, wood_b)
    for s in (-1, 1): capsule(L, (s*.5, y0, -hz-.1), (s*.55, -.2, -5.6), .07, .07, wood_c)
    for k in range(9): t = (k+.5)/9; capsule(L, (-.52, y0-(y0+.1)*t, -hz-.1-3.3*t), (.52, y0-(y0+.1)*t, -hz-.1-3.3*t), .055, .055, wood_a)
    # the four sails: ladders of lath with torn cloth
    hub = (0, y0+h+.35, hz+.75); capsule(L, (0, hub[1]-.05, 0), (0, hub[1], hz+1.0), .24, .24, wood_dark); capsule(L, (0, hub[1], hz+.55), (0, hub[1], hz+1.05), .34, .34, iron); r = random.Random(3); S = 6.3; zc = hub[2]; B = Brush((-S, hub[1]-S, zc-.2), (S, hub[1]+S, zc+.35))
    for k in range(4):
        a = .42+k*math.pi/2; c, s = math.cos(a), math.sin(a); t = B.X*c+(B.Y-hub[1])*s; o = -B.X*s+(B.Y-hub[1])*c; z = B.Z-zc; tw = .10*(o/1.3); in_ = (t > 1.15)&(t < 5.95)
        cloth = in_&(o > .05)&(o < 1.45)&(np.abs(z-tw-.12+.10*np.sin(t*2.1+k)) < .055); torn = noise2(t+k*9, o*1.6, .7, 40+k)+.45*np.clip(o-.8, 0, 1)*noise2(t, o*0, .4, k)+.12*(t > 4.6) > [.60, .52, .80, .66][k]; hole = noise2(t*1.3, o*.7+k*5, .5, 60+k) > .74; B.paint(cloth&~torn&~hole, np.where(noise2(t, o, .8, 70+k) > .62, plaster_b, canvas_cream) if k != 2 else np.where(noise2(t, o, .8, 71) > .5, canvas_red, plaster_b))
        lat = ((t/.42-np.floor(t/.42)) < .17)&(o > -.32)&(o < 1.5)|(np.abs(o-1.45) < .055)|(np.abs(o-.75) < .04)|(np.abs(o+.32) < .045); miss = hash2(np.floor(t/.42), np.floor(o/.75+.3), 80+k) < .12; B.paint(in_&lat&~miss&(np.abs(z-tw) < .055), wood_c); B.paint((t > 0)&(t < 6.05)&(np.abs(o) < .12-.008*t)&(np.abs(z) < .11), wood_b)
    B.to(L); place(w, L, MILL[0], MILL_Y, MILL[1], 58, (0, .015), .05, 2)
    for i, (x, z) in enumerate(((-40.7, 90.6), (-41.4, 91.5))): sack(w, x, float(vg(x, z)), z, .38, i)
# ---------------------------------------------------------------- boats
def hull(L, ln, bm, dp, cols, trim=wood_c, thw=(), gap=None, floor=True, seed=0, fore=0.):
    """An open wooden boat, bow to +z, keel at y 0. gap(X, Y, Z): where planks are gone."""
    B = Brush((-bm/2-.25, -.2, -ln/2-.25), (bm/2+.25, dp*1.7+.3, ln/2+.35)); s = B.Z/(ln/2); W = bm/2*(1-np.clip(s, 0, 1)**2.3)*(1-.30*np.clip(-s, 0, 1)**2.5); top = dp*(1+.42*np.clip(s, 0, 1)**2+.12*np.clip(-s, 0, 1)**2); kl = dp*.55*np.clip(s, 0, 1)**4; q = (B.Y-kl)/(top-kl); wd = W*np.clip(q, 0, 1)**.42; ax = np.abs(B.X); ins = (np.abs(s) < 1)&(q > 0)&(q < 1); out = ins&(ax < wd); r = np.floor(q*6.5); col = pal(np.broadcast_to(np.clip(hash2(r, np.floor(B.Z/1.9+r*.4), seed)*.8+hash2(np.floor(B.Z/V/4), r, 3)*.2, 0, .999), B.a.shape), cols[:-1] if len(cols) > 1 else cols); col = np.where(q > .82, cols[-1], col); col = np.where((B.Y-kl < dp*.30), pal(np.broadcast_to(hash2(np.floor(B.Z/V), np.floor(B.Y/V), 4), B.a.shape), [wood_wet, tar, wood_wet]), col); col = np.where(((q*6.5-r) < .14)&(q < .82), wood_dark, col)
    B.paint(out, col); hollow = ins&(ax < wd-.13)&(B.Z > -ln/2+.14)&(q > .12); B.paint(hollow, AIR)
    if floor: B.paint((ax < wd-.1)&ins&(B.Y > kl+dp*.18)&(B.Y < kl+dp*.18+.13), np.broadcast_to(np.where(np.floor((B.X+9)/.2) % 2 == 0, wood_a, wood_b), B.a.shape)); B.paint(hollow&((B.Z+30) % .8 < .10)&(ax > wd-.24), wood_b)
    B.paint((np.abs(s) < 1.0)&(np.abs(B.Y-top) < .06)&(ax < W+.07)&(ax > W-.15), trim); B.paint((ax < .08)&(B.Z > ln/2*.72)&(np.abs(s) < 1.03)&(B.Y > kl-.12)&(B.Y < top+.22)&(B.Z > ln/2-.55-.0*B.Y), wood_dark); B.paint((ax < .06)&(B.Y < kl+.02)&(B.Y > kl-.12)&(np.abs(s) < 1), wood_dark)
    if fore: B.paint((s > fore)&ins&(ax < wd)&(np.abs(q-.9) < .06), np.broadcast_to(np.where(np.floor((B.X+9)/.2) % 2 == 0, wood_c, wood_a), B.a.shape))
    for z in thw: B.paint((np.abs(B.Z-z) < .14)&(ax < W-.05)&(np.abs(B.Y-dp*.68) < .05), wood_c)
    if gap: B.a[np.broadcast_to(gap(B.X, B.Y, B.Z), B.a.shape)] = 0
    B.to(L); return top
def rig(L, z, h, r=.1, stays=(), y=.3): capsule(L, (0, y, z), (0, h, z-.02*h), r, r*.6, wood_c); capsule(L, (0, h-.3, z-.02*h), (0, h+.25, z-.02*h), .09, .05, brass); [rope_line(L, (0, h-.35, z-.02*h), p, .1, .035) for p in stays]
def furled(L, a, b, r=.17, c=canvas_cream, seed=0):
    P = [tuple(a[i]+(b[i]-a[i])*t for i in range(3)) for t in np.linspace(0, 1, 8)]; q = random.Random(seed)
    for p, n in zip(P, P[1:]): capsule(L, p, n, r*q.uniform(.7, 1.15), r*q.uniform(.7, 1.15), c)
    for p in P[1:-1]: B = Brush([v-.3 for v in p], [v+.3 for v in p]); d = np.sqrt((B.X-p[0])**2+(B.Y-p[1])**2); B.paint((np.abs(B.Z-p[2]) < .04)&(d < r*1.25), rope); B.to(L)
def oar(L, a, b): capsule(L, a, b, .04, .04, wood_c); m = [b[i]+(b[i]-a[i])/math.dist(a, b)*.5 for i in range(3)]; capsule(L, b, m, .1, .08, wood_a)
def smack(w, x, z, yaw):   # the big fishing smack
    L = World(); hull(L, 9.6, 3.2, 1.75, [sh_b, mat('paint_blue_b', '#35566f', .8), sh_b, white], wood_c, (), fore=.42, seed=2); planks(L, -1.2, -3.2, 1.2, 1.9, .98, 'z', .12, 4, gap=False)
    B = Brush((-1.1, .9, -3.9), (1.1, 3.1, -1.7)); q = np.maximum(np.abs(B.X)-.85, np.abs(B.Z+2.8)-.95); B.paint((q < 0)&(B.Y < 2.65), np.where(np.floor((B.X+B.Z+9)/.22) % 2 == 0, white, plaster_b)); B.paint((q < .16)&(np.abs(B.Y-2.72+.05*B.X**2) < .09), sh_r); B.paint((np.abs(q+.03) < .06)&(B.Y > 1.75)&(B.Y < 2.35)&((np.abs(B.X) < .5)|(np.abs(B.Z+2.8) < .55)), window_glow); B.paint((np.abs(q+.0) < .06)&(B.Y > 1.7)&(B.Y < 2.4)&((np.abs(np.abs(B.X)-.5) < .05)|(np.abs(np.abs(B.Z+2.8)-.55) < .05)|((np.abs(B.X) < .04)&(np.abs(B.Z+2.8) > .8))), wood_b); B.cyl(.55, -3.3, 2.7, 3.1, .1, iron); B.to(L)
    rig(L, .9, 8.6, .13, [(0, 2.7, 4.75), (1.35, 1.9, .3), (-1.35, 1.9, .3), (0, 2.0, -4.6)]); furled(L, (0, 3.35, .7), (0, 3.55, -4.0), .2, canvas_red, 3); capsule(L, (0, 3.1, .8), (0, 3.3, -4.3), .07, .06, wood_b); capsule(L, (0, 2.3, 4.4), (0, 2.8, 6.0), .08, .05, wood_c); rope_line(L, (0, 8.0, .75), (0, 2.75, 5.8), .1, .03); lantern(L, 0, 3.0, -4.35, 1.1); barrel(L, .7, .98, .2, .8, 2); crate(L, -.7, .98, -.9, .6, 3); heap(L, -.5, .98, .6, .4, 5, [net, rope], .12, 14, .5); place(w, L, x, -.72, z, yaw, (.02, 0))
def lugger(w, x, z, yaw):
    L = World(); hull(L, 6.8, 2.3, 1.25, [wood_a, wood_c, wood_b, canvas_red], wood_c, (-1.9, -.5, 1.9), seed=5); rig(L, .8, 6.2, .1, [(1.0, 1.35, .2), (-1.0, 1.35, .2), (0, 1.75, 3.35)])
    B = Brush((-.9, 1.7, -2.9), (.9, 6.2, 2.2)); t = (B.Y-1.9)/3.9; e0 = 1.6-.55*t; e1 = -2.6+1.5*t; bl = .42*np.sin(np.clip((B.Z-e1)/(e0-e1), 0, 1)*3.14)*np.sin(np.clip(t, 0, 1)*2.6+.3); m = (t > .06*np.sin(B.Z*3))&(t < 1+.10*(B.Z+.5))&(B.Z < e0)&(B.Z > e1); patch = (np.abs(B.Z+.9) < .4)&(np.abs(B.Y-3.1) < .35)|(np.abs(B.Z-.4) < .3)&(np.abs(B.Y-4.4) < .3); c = np.where(patch, canvas_cream, np.where((np.floor((B.Z+9)/.62) % 2 == 0), canvas_red, mat('canvas_red_b', '#7d3029'))); B.paint(m&(np.abs(B.X-bl-.12) < .06)&(noise2(B.Z, B.Y, .5, 8) < .87), c); B.to(L)
    capsule(L, (.1, 5.75, 1.25), (.1, 5.45, -1.4), .06, .05, wood_b); oar(L, (.5, .95, -2.2), (.55, 1.0, 1.4)); pot(L, 0, .4, -1.2, 1); pot(L, .1, .4, 1.2, 2); place(w, L, x, -.42, z, yaw, (.0, 0), 0)
def dinghy(w, x, z, yaw, cols, y=-.28, seed=0, canvas=False, lean=(0, 0), oars=True):
    L = World(); hull(L, 4.0, 1.55, .82, cols, wood_c, (-1.1, .1, 1.1), seed=seed)
    if canvas: B = Brush((-.9, .7, -2), (.9, 1.6, 2)); s = B.Z/2; W = .78*(1-np.clip(s, 0, 1)**2.3)*(1-.3*np.clip(-s, 0, 1)**2.5); h = .98+.22*np.clip(1-(B.X/np.maximum(W, .05))**2, 0, 1)+.25*np.clip(s, 0, 1)**2+.05*np.sin(B.Z*7); B.paint((np.abs(B.X) < W+.03)&(np.abs(s) < .97)&(np.abs(B.Y-h) < .06), canvas_cream); B.to(L)
    elif oars: oar(L, (-.25, .72, -1.5), (-.3, .75, 1.1)); oar(L, (.25, .72, -1.4), (.32, .75, 1.2)); basket(L, 0, .25, -.5, .25, seed, (fish,), .06)
    place(w, L, x, y, z, yaw, lean)
def upturned(w, x, z, yaw, y):   # on trestles, half tarred again
    L = World(); hull(L, 4.8, 1.8, .95, [wood_c, wood_a, wood_c, sh_g], wood_c, (), floor=False, seed=9); q = list(L.c.items()); F = World()
    K = np.array([k for k, _ in q]); lo = K.min(0); hi = K.max(0)+1; A = np.zeros(tuple((hi-lo)*[CX, CY, CZ]), np.uint8)
    for (i, j, k), c in q: i, j, k = i-lo[0], j-lo[1], k-lo[2]; A[i*CX:(i+1)*CX, j*CY:(j+1)*CY, k*CZ:(k+1)*CZ] = c
    A[A == AIR] = 0; A = A[:, ::-1, :]; top = np.flatnonzero(A.any((0, 2))); A = A[:, top[0]:top[-1]+1, :]; F.put((lo[0]*CX, round(.55/V), lo[2]*CZ), A)
    for z_ in (-1.3, 1.3): capsule(F, (-.95, .62, z_), (.95, .62, z_), .08, .08, wood_b); [capsule(F, (s*.7, .6, z_), (s*.95, -.1, z_+t), .06, .06, wood_b) for s in (-1, 1) for t in (-.25, .25)]
    place(w, F, x, y, z, yaw)
def wreck(w, x, z, yaw, y):
    """Wick's boat, broken on the beach: bow whole, one side stove in, ribs bare, the mast snapped with its sail."""
    L = World(); ln, bm, dp = 6.2, 2.3, 1.35; g = lambda X, Y, Z: ((X > .1)&(Y > .28+.35*noise2(Z, Z*0, .35, 3))&(Z < 1.25+.5*noise2(Y, Y*0, .25, 5)))|(Z < -1.9+.8*noise2(X*2+Y*1.5, Y*0, .35, 7))
    hull(L, ln, bm, dp, [wood_a, wood_wet, wood_c, sh_b], wood_c, (1.3,), g, seed=4)
    for k, a in enumerate((-2.7, -2.1, -1.5, -.9, -.3, .3, .9)):   # ribs
        W = bm/2*(1-.30*min(1, max(0, -a/3.1))**2.5)*(1-max(0, a/3.1)**2.3); top = (.95, .6, 1.25, .85, 1.3, .7, 1.2)[k]; P = [(math.copysign(1, s_)*W*min(1, max(.02, q))**.42, dp*q) for s_ in (1,) for q in np.linspace(.03, top, 7)]
        for s_ in (1, -1): [capsule(L, (s_*p[0]*.95, p[1], a), (s_*q[0]*.95, q[1], a), .065, .06, wood_b) for p, q in zip(P, P[1:]) if s_ > 0 or a < -1.4 or q[1] < dp]
    capsule(L, (0, .02, -3.3), (0, .05, 2.4), .1, .1, wood_dark); capsule(L, (0, .25, .7), (.12, 1.9, .55), .11, .1, wood_c); capsule(L, (.12, 1.9, .55), (.2, 2.05, .5), .1, .045, wood_c); capsule(L, (.3, 1.75, .5), (2.6, .15, -.9), .1, .07, wood_c)
    B = Brush((.4, -.1, -2.6), (3.4, 1.8, 1.4)); t = (B.X-.5)/2.3; o = (B.Z-.35)+t*1.3; h = 1.55-1.5*np.clip(t, 0, 1.2)**.8*1.0-.55*np.abs(o)-.10*np.sin(o*6+t*5); m = (t > 0)&(t < 1.15)&(np.abs(o-.15) < .95+.2*np.sin(t*9))&(B.Y < np.maximum(h, .07+.05*np.sin(o*7)))&(B.Y > np.maximum(h, .07+.05*np.sin(o*7))-.12); B.paint(m&(noise2(B.X, B.Z, .5, 4) < .8), np.broadcast_to(np.where(np.floor((o+9)/.5) % 2 == 0, canvas_cream, plaster_b), B.a.shape)); B.to(L); place(w, L, x, y, z, yaw, (-.20, .05))
# ---------------------------------------------------------------- harbour
def pier(w, x0, z0, z1, y0, y1, wd, seed=0, miss=.05, head=None):
    r = random.Random(seed); f = lambda z: y0+(y1-y0)*smooth(z0, z1, z)
    def deck(xa, xb, za, zb, sd, mz):
        B = Brush((xa-.2, min(y0, y1)-.3, za), (xb+.2, max(y0, y1)+.2, zb)); k = np.floor(B.Z/.26); n = hash2(k, k*0, sd); h = f(B.Z)+.07*(hash2(k, k*0+1, sd)-.5)+.05*(n-.5)*(B.X-xa)/(xb-xa); m = (B.X > xa-.18*n)&(B.X < xb+.18*hash2(k, k*0+4, sd))&((B.Z/.26-k) > .13)&(n > mz); B.paint(m&(B.Y < h)&(B.Y > h-.13), pal(np.broadcast_to(np.clip(hash2(k, k*0+2, sd)*.75+hash2(np.floor(B.X/V/4), k, sd)*.25, 0, .999), B.a.shape), WOOD+[wood_wet, grime])); B.to(w)
        for x in (xa+.25, (xa+xb)/2, xb-.25): capsule(w, (x, float(f(za))-.27, za), (x, float(f(zb))-.27, zb), .12, .12, wood_b)
    def pile(x, z, up): 
        b = float(ground(x, z)); a = (x+r.uniform(-.08, .08), max(b, -7)-.5, z+r.uniform(-.08, .08)); t = float(f(z))+up; capsule(w, a, (x, .75, z), .19, .17, wood_wet); capsule(w, (x, .7, z), (x, t, z), .16, .15, wood_dark if up > .3 else wood_b); B = Brush((x-.35, -1, z-.35), (x+.35, 1.1, z+.35)); d = np.hypot(B.X-x, B.Z-z); B.paint((d < .16+.10*noise2(B.X*3+B.Z*3, B.Y, .2, seed))&(B.Y < .35+.4*noise2(B.X*2, B.Z*2, .3, 2)), pal(np.broadcast_to(hash2(np.floor(B.X/V)+np.floor(B.Y/V)*5, np.floor(B.Z/V), 3), B.a.shape), [weed, wood_wet, weed, rock_b])); B.to(w)
        if up > .3: B = Brush((x-.3, t-.5, z-.3), (x+.3, t+.1, z+.3)); B.cyl(x, z, t-.04, t+.05, .19, stone_c); d = np.hypot(B.X-x, B.Z-z); B.paint((d < .21)&(np.abs(B.Y-t+.3) < .09)&(np.floor(B.Y/V) % 2 == 0), rope); B.to(w)
        return (x, t, z)
    deck(x0-wd/2, x0+wd/2, z0, z1, seed, miss); n = round((z1-z0)/2.7); last = {}
    for k in range(n+1):
        z = z0+.25+(z1-z0-.5)*k/n; capsule(w, (x0-wd/2-.25, float(f(z))-.42, z), (x0+wd/2+.25, float(f(z))-.42, z), .13, .13, wood_dark)
        for s in (-1, 1):
            up = .95 if (k+(s > 0)) % 2 == 0 else .0; p = pile(x0+s*(wd/2+.12), z, up)
            if up:
                if s in last and r.random() < .75: rope_line(w, (last[s][0], last[s][1]-.25, last[s][2]), (p[0], p[1]-.25, p[2]), .35, .04)
                last[s] = p
        if k < n: capsule(w, (x0-wd/2, -.3, z), (x0+wd/2, float(f(z))-.5, z), .08, .08, wood_wet)
    if head:
        xa, xb, za, zb = head; deck(xa, xb, za, zb, seed+1, .02)
        for x in (xa+.1, xb-.1): [pile(x, z, .95 if q else 0.) for q, z in enumerate((za+.15, zb-.15))]
        capsule(w, (xa, y1-.42, zb-.2), (xb, y1-.42, zb-.2), .13, .13, wood_dark); capsule(w, (xa, y1-.42, za+.2), (xb, y1-.42, za+.2), .13, .13, wood_dark)
def crane(w, x, z, y, yaw):
    L = World(); planks(L, -1.3, -1.3, 1.3, 1.3, .3, 'x', .3, 2, gap=False); capsule(L, (0, 0, 0), (0, 5.2, 0), .22, .18, wood_dark); capsule(L, (0, 3.0, 0), (0, 5.3, 3.1), .13, .12, wood_b); capsule(L, (0, 5.1, -.6), (0, 5.45, 3.5), .15, .12, wood_dark); capsule(L, (0, 5.1, -.5), (0, .5, -1.7), .11, .1, wood_b); [capsule(L, (s*1.1, .3, 1.0), (0, 2.6, 0), .1, .1, wood_b) for s in (-1, 1)]
    B = Brush((-.5, .2, -1.4), (.5, 1.9, .2)); d = np.hypot(B.Y-1.15, B.Z+.75); an = np.arctan2(B.Y-1.15, B.Z+.75); B.paint((d < .22)&(np.abs(B.X) < .45), rope); [B.paint((np.abs(B.X-s*.42) < .05)&(((d < .62)&(d > .5))|((d < .5)&(np.abs(np.sin(an*3)) < .07/np.maximum(d, .1)))), wood_c) for s in (-1, 1)]; B.to(L)
    capsule(L, (0, 1.3, -.6), (0, 5.3, .1), .035, .035, rope); capsule(L, (0, 5.4, 3.35), (0, 2.5, 3.35), .04, .04, rope); capsule(L, (0, 2.5, 3.35), (0, 2.25, 3.35), .08, .08, iron); crate(L, 0, 1.15, 3.35, .85, 3); [capsule(L, (a*.42, 2.0, 3.35+b*.42), (0, 2.45, 3.35), .03, .03, rope) for a in (-1, 1) for b in (-1, 1)]; B = Brush((-.2, 5.1, 3.1), (.2, 5.6, 3.6)); B.ball((0, 5.4, 3.35), .17, iron); B.to(L); place(w, L, x, y, z, yaw)
def fountain(w):
    x, z, y = SQ[0], SQ[1], SQ_Y; B = Brush((x-3.1, y-.2, z-3.1), (x+3.1, y+5.4, z+3.1)); X, Z, v = B.X-x, B.Z-z, B.Y-y; an = np.arctan2(Z, X); k = np.floor((an+3.1416+.3927)/.7854); q = np.hypot(X, Z)*np.cos((an+3.1416+.3927) % .7854-.3927); d = np.hypot(X, Z); n = hash2(k*7+np.floor(an*4), np.floor(v/.36), 3); c = pal(np.broadcast_to(n, B.a.shape), STONE+[warm[2]])
    B.paint((q < 2.95)&(v < .16), stone_b); B.paint((q < 2.6)&(q > 2.2)&(v < .85), c); B.paint((q < 2.6)&(q > 2.2)&(v < .85)&(np.abs((v/.36) % 1-.5) > .43)&(q > 2.54), stone_gap); B.paint((q < 2.72)&(q > 2.1)&(v > .78)&(v < .94), np.where(n > .5, stone_c, warm[2])); B.paint((q < 2.2)&(v < .2), np.where(noise2(B.X, B.Z, .5, 2) > .55, rock_moss, stone_b)); r = hash2(np.floor(B.X/V), np.floor(B.Z/V), 9); B.paint((q < 2.2)&(v > .2)&(v < .2+V)&(r > .985), brass); B.paint((q < 2.2)&(v > .2)&(v < .2+V)&(r < .03), thatch_b)
    B.paint((q < 1.15)&(v < .62), c); B.paint((q < 1.25)&(v > .55)&(v < .68), stone_c); R = .82-.34*np.clip((v-.6)/2.5, 0, 1)**.8; band = np.floor((v-.68)/.52) % 2 == 0; B.paint((d < R)&(v > .6)&(v < 3.15), np.where(band, white, np.where(noise2(an*2, v, .3, 4) > .7, plaster_b, sh_r))); B.paint((d < R+.05)&(d > R-.1)&(v > .7)&(v < 3.1)&(noise2(an*1.6, v, .5, 6) > .80), stone_b); B.paint((np.abs(X) < .26)&(Z > 0)&(v > .68)&(v < 1.35)&(d < R+.05), wood_b)
    [B.paint((np.abs(X-.0) < .09)&(Z > 0)&(np.abs(v-h) < .13)&(d < R+.04), glass) for h in (1.9, 2.55)]; B.paint((d < .74)&(v > 3.1)&(v < 3.24), stone_c); B.paint((d < .72)&(d > .62)&(v > 3.24)&(v < 3.62)&((np.floor((an+4)/.35) % 2 == 0)&(((an+4)/.35) % 1 < .3)|(v > 3.54)), iron); B.paint((d < .34)&(v > 3.2)&(v < 3.95), glass); B.paint((d < .37)&(v > 3.2)&(v < 3.95)&(((an+3.2)/.7854) % 1 < .18), iron); B.paint((d < .5*np.clip((4.55-v)/.6, 0, 1))&(v > 3.92), slate_a); B.ball((x, y+4.6, z), .1, brass)
    for a in (0, 1.571, 3.1416, -1.571):   # four dry spouts like fish
        c_, s_ = math.cos(a+.785), math.sin(a+.785); u = X*c_+Z*s_; o = -X*s_+Z*c_; B.paint((u > .6)&(u < 1.35)&(np.hypot(o, v-1.0-.16*np.sin((u-.6)*4)) < .15-.05*(u-.6)), brass); B.paint((u > 1.25)&(u < 1.38)&(np.hypot(o, v-1.0-.1) < .06), coal)
    B.to(w)
# ---------------------------------------------------------------- the cottages: x, z, yaw, floor, how to build
def cottages(w):
    P = [
     (-27.4, 107.2, 52, None, dict(hx=3.7, hz=2.9, h1=2.6, h2=0, low='plaster', rk='thatch', rise=3.3, col='rose', shut=sh_b, dr=-.6, seed=21, n1=dict(S=3, E=1, W=1, N=2), chim=(3.0, -.5, -.5, .5), vine=dict(W=(0, 1.6, 2.6)), dcol=sh_b, over=.65), (.03, .0)),
     (-12.4, 117.8, 233, None, dict(hx=3.3, hz=3.0, h1=2.7, h2=2.2, low='stone', rk='slate', rise=2.7, col='blue', dr=.8, seed=22, chim=(-3.45, 0, -.6, .55), vine=dict(E=(.5, 1.4, 4.2)), dcol=sh_y), (-.02, .02)),
     (-11.8, 74.4, 6, None, dict(hx=3.5, hz=3.1, h1=2.8, h2=2.3, low='stone', rk='slate', rise=3.3, ridge='z', col='cream', dr=-.7, seed=23, n1=dict(S=2, N=2, E=2, W=2), n2=dict(S=2, N=2, E=2, W=2), chim=(2.2, -1.8, 4, .5), vine=dict(S=(2.9, 1.3, 4.4), W=(0, 1.8, 3.2)), dcol=sh_r, foot=1.4), (.02, -.015)),
     (11.4, 66.2, 183, None, dict(hx=4.4, hz=3.0, h1=2.7, h2=0, low='stone', rk='thatch', rise=3.4, col='sage', shut=sh_g, dr=.6, seed=24, n1=dict(S=4, N=2, E=1, W=1), chim=[(-4.55, 0, -.6, .6)], vine=dict(S=(3.6, 1.2, 2.6)), dcol=sh_g, over=.7), (-.02, .0)),
     (-12.6, 64.6, 24, None, dict(hx=3.0, hz=3.6, h1=2.6, h2=2.1, low='stone', rk='slate', rise=3.0, ridge='z', col='ochre', dr=.5, seed=25, n1=dict(S=2, N=1, E=2, W=2), n2=dict(S=2, N=1, E=2, W=2), chim=(-2.0, -1.5, 4, .48), vine=dict(E=(1, 1.4, 4)), dcol=wood_b), (.035, .01)),
     (-29.2, 76.6, 86, None, dict(hx=4.2, hz=3.0, h1=2.7, h2=0, low='plaster', rk='thatch', rise=3.5, col='cream', shut=sh_r, dr=.7, seed=26, n1=dict(S=4, N=2, E=1, W=1), chim=(-3.0, .3, 2, .5), vine=dict(E=(-.6, 1.7, 2.7)), dcol=sh_r, over=.7), (.0, .02)),
     (-31.4, 97.6, 268, None, dict(hx=3.3, hz=3.3, h1=2.7, h2=2.2, low='stone', rk='thatch', rise=3.0, col='blue', dr=-.6, seed=27, chim=(3.5, -.6, -.6, .55), vine=dict(W=(1, 1.7, 4.6)), dcol=sh_b), (.02, .03)),
     (33.4, 94.2, 98, None, dict(hx=3.9, hz=3.1, h1=2.8, h2=2.2, low='stone', rk='slate', rise=2.9, col='rose', dr=-.9, seed=28, n2=dict(S=4, N=3, E=1, W=1), chim=(2.4, -1.2, 4, .55), vine=dict(S=(3.4, 1.0, 4.6)), dcol=sh_g), (-.025, .0)),
     (27.6, 105.2, 274, None, dict(hx=3.4, hz=2.8, h1=2.6, h2=0, low='plaster', rk='slate', rise=3.2, col='ochre', shut=sh_y, dr=.4, seed=29, chim=(-2.4, -1.0, 2, .5), vine=dict(N=(0, 2.2, 2.6)), dcol=sh_r, over=.6), (.02, .0)),
     (23.4, 116.6, 92, QY, dict(hx=3.6, hz=2.6, h1=3.0, h2=2.2, jet=.0, low='board', up='board', rk='slate', rise=2.6, ridge='z', col='cream', dr=-.9, seed=30, n1=dict(S=2, N=2, E=1, W=1), n2=dict(S=2, N=2, E=2, W=2), gable='board', dcol=sh_b, hd=False, lit=.5), (.015, .02))]
    for x, z, yaw, fy, k, lean in P:
        L = World(); a = 1 if k['h2'] else 0; top = house(L, room=False, **k); s = k['seed']; hx, hz = k['hx'], k['hz']
        if s in (21, 24, 26): dormer(L, -1.1 if s != 24 else 1.4, hz-.15, top+.35, 1.5, 1.15, 2.4, True, s, 'thatch', k['col'])
        if s == 28: [dormer(L, q, hz-.5, top+.45, 1.35, 1.0, 2.2, q > 0, s+int(q), 'slate', 'rose') for q in (-1.7, 1.6)]
        if s in (24, 27, 25):   # a lean-to at the side
            e = Brush((hx-.1, -1.5, -hz+.4), (hx+2.4, 2.7, hz-.6)); h = 2.5-.55*(e.X-hx); m = (e.X < hx+2.0)&(e.Z > -hz+.6)&(e.Z < hz-.8); sh = m&((e.X > hx+1.85)|(e.Z < -hz+.75)|(e.Z > hz-.95)); q = np.floor((e.X+e.Z+20)/.24); e.paint(sh&(e.Y < h), np.broadcast_to(pal(hash2(q, q*0, s), WOOD+[wood_wet]), e.a.shape)); q = np.floor((e.Z+20)/.3); n = hash2(q, np.floor((e.X)/.3+q*.5), s); e.paint((e.X < hx+2.3)&(e.Y < h+.14+.05*(n > .6))&(e.Y > h-.04), np.broadcast_to(pal(n, SLATE), e.a.shape)); e.paint((e.X > hx+1.8)&(np.abs(e.Z) < .55)&(e.Y < 1.9)&(e.Y > 0)&(e.X < hx+2.05), wood_dark); e.to(L)
        if s == 30:   # the net loft: a hoist beam and a hanging net
            capsule(L, (0, 7.0, 2.3), (0, 7.05, 4.2), .1, .09, wood_dark); capsule(L, (0, 7.0, 4.05), (0, 3.9, 4.05), .035, .035, rope); heap(L, 0, 3.3, 4.05, .38, 3, [net, net, rope], .16, 26, 1.); p = Panel('S', hx, hz, 0, 3.0); lettering(p, 'NETS', 1.6, 2.35, white, sh_b, -.12); p.to(L); p = Panel('S', hx, hz, 3.0, 2.2); p.paint((np.abs(p.u) < .75)&(p.v > .1)&(p.v < 1.95)&(p.d > -.08)&(p.d < .2), np.where(np.abs(p.u) < .04, wood_dark, np.where(np.abs(np.abs(p.u)-np.abs(p.v-1)*.7) < .06, wood_dark, wood_c))); p.to(L)
        g = vg(np.array([at(x, z, yaw, a, b)[0] for a in (-hx, 0, hx) for b in (-hz, 0, hz+.3)]), np.array([at(x, z, yaw, a, b)[1] for a in (-hx, 0, hx) for b in (-hz, 0, hz+.3)])); y = (float(g.max())+.12) if fy is None else fy+.06
        place(w, L, x, y, z, yaw, lean, .06, s, .5)
        if s not in (30,): fx, fz = at(x, z, yaw, k['dr']-1.25, hz+.05); d = at(0, 0, yaw, 0, 1); (bracket(w, fx, y+2.15, fz, d[0], d[1], .4) if s in (21, 23, 28, 26) else None)
        for q in ((-hx+.9, hz+.55), (hx-.9, hz+.5)): flowers(w, *at(x, z, yaw, *q), .55, s+int(q[0]*3), 24) if s != 30 else None

# ---------------------------------------------------------------- everything
def build(w):
    paint_ground(w); g = lambda x, z: float(vg(x, z))
    # terrace walls
    o = outline(SQ, 12.6, 10.6, 4, 44); south = [p for p in o if p[1] > 95]; wall_line(w, south, th=.55, top=SQ_Y+.62, base=1.6, seed=1, gaps=[(0, 104.6, 3.5), (12.8, 98.0, 1.7)])
    t0, t1, t2, t3 = -28.8, -12.0, 84.2, 101.8; wall_line(w, [(t1, t2), (t1, t3), (t0, t3), (t0, t2), (t1, t2)], th=.5, top=TER_Y+.55, base=1.5, seed=2, ids=warm+[stone_a], gaps=[(-12, 93.4, 1.85), (t0, 88, 1.2)])
    wall_line(w, outline(KN, 11, 10, 4, 48), th=.6, top=KN_Y+.6, base=2.4, seed=3, gaps=[(18.4, 76.1, 1.75), (27, 83, 0)], size=(.62, .36))
    wall_line(w, [(-6.2, 117), (-6.2, 126.2), (29, 126.2), (29, 117)], th=.6, top=QY+.05, base=-6.2, seed=4, ids=[stone_b, rock_b, stone_a, rock_d], size=(.95, .5))
    for (a, b, wd, ya, yb) in STAIRS:   # cheek walls beside the steps
        L = math.hypot(b[0]-a[0], b[1]-a[1]); d = ((b[0]-a[0])/L, (b[1]-a[1])/L)
        for s in (-1, 1): q = s*(wd/2+.2); wall_line(w, [(a[0]-d[1]*q+d[0]*L*t, a[1]+d[0]*q+d[1]*L*t) for t in (0, .25, .5, .75, 1)], h=.55 if yb-ya > 1.1 else .35, th=.42, seed=5, base=ya-.7)
    # the cellar under the chapel hill, closed by cracked rock
    cx, cz, cy = 27.0, 82.75, 4.0; B = Brush((cx-3.3, cy-.5, cz-7.6), (cx+3.3, KN_Y-.25, cz+.75)); n = noise2(B.X, B.Z+B.Y*.7, .7, 4); X, Z, v = B.X-cx, B.Z-cz, B.Y-cy; room = (np.abs(X) < 2.6)&(Z > -7)&(Z < -1.6)&(v > 0)&(v < 3.05-.10*X*X+.0*v); nk = (np.abs(X) < 1.0)&(Z >= -1.7)&(Z < .75)&(v > 0)&(v < 2.5); u = np.where(np.abs(X) > 2.4, Z, X); _, gap, k = voro(np.broadcast_to(u, B.a.shape), np.broadcast_to(np.where(v < .02, Z, v), B.a.shape), .55, .34, 7); B.paint((np.abs(X) < 3.2)&(Z < -.3), np.where(gap < .13, stone_gap, pal(k, STONE+[rock_b, rock_moss]))); B.paint((np.abs(X) < 1.45)&(Z >= -.6)&(Z < .62)&(v < 3.0-.25*X*X)&(v > -.5), np.where(gap < .13, stone_gap, pal(k, warm))); B.paint(room|nk, AIR); ck = nk&(Z > -.5); B.paint(ck&(Z < .38+.28*n)&(v < 2.3+.4*n), np.where(voro(np.broadcast_to(X, B.a.shape), np.broadcast_to(v+Z*.5, B.a.shape), .6, .5, 3)[1] < .10, AIR, cracked_rock)); B.to(w)
    for i, (x, z) in enumerate(((25.1, 76.6), (25.0, 77.7), (25.9, 76.4))): barrel(w, x, cy, z, .95, i)
    crate(w, 29.0, cy, 76.6, .8, 2); candle(w, 28.95, cy+.8, 76.55); [heap(w, 29.1, cy, 78.6, .4, 3, [apple, fl_y], .1, 24)]
    fountain(w); inn(w); bakery(w); smithy(w); chapel(w); mill(w); cottages(w)
    # ---- the square
    stall(w, -7.6, SQ_Y, 87.2, 62, 'red', 'fruit', 1); stall(w, 6.4, SQ_Y, 101.6, 262, 'blue', 'fish', 2); stall(w, -5.4, SQ_Y, 101.9, 280, 'must', 'bread', 3)
    lamppost(w, -2.4, 85.4, SQ_Y-.05, a=.4); lamppost(w, 10.9, 97.0, SQ_Y, a=2.6); lamppost(w, -4.2, 105.9, g(-4.2, 105.9), a=1); lamppost(w, 3.6, 116.6, g(3.6, 116.6), a=3.4); cart(w, 8.6, SQ_Y, 85.4, 200, 'pumpkins', 1)
    for x, z, a in ((-3.9, 95.6, 160), (3.9, 91.7, -20)): S = World(); bench(S, 0, 0, 0, 1.7, .42, .48); capsule(S, (-.7, .4, -.2), (-.7, 1.0, -.3), .05, .05, wood_b); capsule(S, (.7, .4, -.2), (.7, 1.0, -.3), .05, .05, wood_b); planks(S, -.85, -.32, .85, -.22, .95, 'x', .28, 2, gap=False); place(w, S, x, SQ_Y, z, a)
    B = Brush((-11.4, 3.7, 97.6), (-8.6, 4.6, 100.4)); d = np.hypot(B.X+10, B.Z-99.0); B.paint((d < 1.25)&(d > .95)&(B.Y < 4.45), pal(np.broadcast_to(hash2(np.floor(np.arctan2(B.Z-99.0, B.X+10)*3), np.floor(B.Y*4), 2), B.a.shape), STONE)); B.paint((d <= .95)&(B.Y < 4.3), grass_b); B.to(w, only_empty=False); oak(w, -10.0, SQ_Y+.1, 99.0, 5.6, 5, (.5, .5)); flowers(w, -10, 99.0, .85, 4, 30, 4.3)
    [crate(w, *p) for p in ((11.4, SQ_Y, 101.2, .8, 1), (10.6, SQ_Y, 101.7, .7, 2), (11.2, SQ_Y+.8, 101.3, .6, 3), (-3.0, SQ_Y, 84.6, .6, 5))]; barrel(w, 9.8, SQ_Y, 102.4, 1, 3); barrel(w, -9.4, SQ_Y, 88.9, .95, 2); basket(w, -10.2, SQ_Y, 89.4, .36, 6, (apple,))
    # bunting across the square, little flags from the old feast
    for a, b, s in (((-15.6, 10.6, 90.2), (0, 8.45, 94), 1.0), ((13.0, 9.0, 91.5), (0, 8.45, 94), .9)):
        f = string(w, a, b, s); P = [f(t) for t in np.linspace(0, 1, 24)]; [w.put((np.array(p)/V-[1, 5, 1]).astype(int), np.where(np.abs(np.arange(4)[:, None, None]-1.5) < (np.arange(6)[None, :, None]+1)*.4, np.full((4, 6, 1), [canvas_red, sh_y, canvas_blue, canvas_cream][i % 4]), 0).astype(np.uint8)) for i, p in enumerate(P[1:-1])]
    # small lamps on a string over the inn's tables
    for z in (86.6, 100.4): capsule(w, (-12.5, TER_Y-.2, z), (-12.45, TER_Y+3.3, z), .08, .06, wood_dark)
    for a, b in (((-12.45, TER_Y+3.25, 86.6), (-12.45, TER_Y+3.25, 100.4)), ((-12.45, TER_Y+3.25, 86.6), (-16.4, TER_Y+3.5, 91.0)), ((-12.45, TER_Y+3.25, 100.4), (-16.3, TER_Y+3.5, 95.8))):
        n = round(math.dist(a, b)/1.25); f = string(w, a, b, .55); [(lambda p: w.put([math.floor(p[0]/V)-2, math.floor(p[1]/V)-5, math.floor(p[2]/V)-2], BULB))(f((k+.5)/n)) for k in range(n)]
    for a, b, d in (((12.9, 7.35, 93.8), (10.95, 6.85, 97.0), .35), ((12.9, 7.35, 87.6), (7.6, 7.0, 84.0), .5)):
        n = round(math.dist(a, b)/1.2); f = string(w, a, b, d); [(lambda p: w.put([math.floor(p[0]/V)-2, math.floor(p[1]/V)-5, math.floor(p[2]/V)-2], BULB))(f((k+.5)/n)) for k in range(n)]
    capsule(w, (7.6, SQ_Y-.2, 84.0), (7.6, 7.1, 84.0), .08, .06, wood_dark)
    # inn terrace: tables outside, barrels, flower tubs
    for x, z in ((-14.4, 89.0), (-14.3, 97.7)): table(w, x, TER_Y, z, 1.2, 1.2, .78, 1, True); candle(w, x, TER_Y+.78, z); mug(w, x+.3, TER_Y+.78, z-.2); [stool(w, x+1.05*math.cos(a), TER_Y, z+1.05*math.sin(a)) for a in (.8, 2.9, 5)]
    for x, z in ((-15.2, 86.2), (-14.4, 85.4)): barrel(w, x, TER_Y, z, 1, int(x*3))
    for z in (91.2, 95.7): barrel(w, -12.9, TER_Y, z, .62, 3); leaf_cluster(w, (-12.9, TER_Y+.8, z), .42, int(z), [ivy_b, ivy_a, leaf_b], .9, .4); flowers(w, -12.9, z, .3, int(z), 16, TER_Y+.9)
    # the inn's back garden, the lanes
    garden(w, -24.5, 69.4, -18.6, 74.4, 4); garden(w, 16.6, 101.6, 22.6, 104.4, 5); garden(w, -39.6, 100.2, -35.6, 105.2, 6)
    wall_line(w, [(-17.6, 68.4), (-25.2, 68.2), (-25.8, 71.2)], 1.0, seed=11, ruin=.5); wall_line(w, [(-17.6, 68.4), (-17.2, 75.2), (-20, 76.0)], 1.0, seed=12); wall_line(w, [(-40.6, 98.8), (-40.8, 106.2), (-34.8, 106.4), (-33.6, 103.5)], .95, seed=13, ruin=.6)
    wall_line(w, [(-2.9, 80.2), (-3.2, 70.2)], .85, seed=14, gaps=[(-3.1, 74, 1.2)]); wall_line(w, [(4.4, 77.6), (4.7, 70)], .9, seed=15, ruin=.4); wall_line(w, [(5.6, 62.2), (5.2, 60.2), (12, 59.6)], .9, seed=16, ruin=.7); wall_line(w, [(23.4, 101.9), (15.8, 101.0)], .8, seed=17); wall_line(w, [(37.6, 90.2), (39.2, 97.6), (36.8, 100.2)], .9, seed=18, ruin=.4); wall_line(w, [(-17.4, 113.0), (-20.2, 119.8), (-15.6, 122.4)], .8, seed=19, ruin=.8)
    fence(w, [(-34.6, 82.2), (-35.4, 74.2), (-28, 71.6)], 1.0, 3, vg); fence(w, [(31, 114.2), (37.6, 113.6), (39.6, 104.6)], 1.0, 4, vg); fence(w, [(-21.6, 104.4), (-31.8, 101.8)], .9, 5, vg)
    washing(w, (-24.6, 7.2, 79.2), (-16.2, 7.1, 75.4), 1); [capsule(w, (x, g(x, z)-.3, z), (x, 7.25, z), .08, .06, wood_b) for x, z in ((-24.6, 79.2), (-16.2, 75.4))]
    washing(w, (30.4, 6.9, 100.0-1.2), (30.0, 6.2, 103.2), 2); washing(w, (31.8, 5.1, 110.2), (38.2, 5.0, 108.4), 3); [capsule(w, (x, g(x, z)-.3, z), (x, 5.2, z), .08, .06, wood_b) for x, z in ((31.8, 110.2), (38.2, 108.4))]
    # the cat's way: crates, a barrel and the yard wall up to the woodshed roof behind the bakery
    wall_line(w, [(24.7, 86.6), (25.2, 90.2), (25.0, 92.2)], 1.75, .5, seed=21); crate(w, 26.0, g(26.0, 90.9), 90.9, .9, 7); crate(w, 26.9, g(26.9, 91.2), 91.2, .5, 8); barrel(w, 25.9, g(25.9, 89.8), 89.8, 1, 4)
    woodpile(w, -14.9, g(-14.9, 78.6), 78.6, 8, 5, 'x', 3); woodpile(w, 17.4, g(17.4, 68), 67.6, 7, 6, 'z', 4); cart(w, 6.6, g(6.6, 72.6), 72.6, 30, 'hay', 3); cart(w, 7.4, g(7.4, 113.2), 113.2, 250, 'barrels', 5); woodpile(w, 13.6, g(13.6, 116.2), 116.2, 7, 4, 'x', 8)
    for i, (x, z, h) in enumerate(((-20.8, 65.2, 5.5), (20.6, 97.0-9.2+19, 0), (38.2, 102, 5), (-37.4, 78.6, 5.2), (17.6, 61.8, 6), (-5.8, 68, 4.6), (41, 86.4, 5.5), (-25.6, 101.0+3, 0), (-19.6, 122.6, 4.4), (37.4, 79.6, 4.6))):
        if h: q = KN_Y if 18 < x < 40 and 63 < z < 83 else g(x, z); oak(w, x, q, z, h, 40+i, (1.0, -.5), [None, [leaf_c, leaf_a, ivy_a, grass_d]][i % 2], 1.1); 
        if h and i % 2 == 0: heap(w, x+.7, q, z+.6, .7, i, [apple], .08, 9, 0)
    for i, (x, z, s) in enumerate(((-6.2, 78.2, .7), (6.4, 78.6, .8), (-17.4, 81.0, .6), (-25.6, 85.6, .7), (13.0, 105.5, .5), (-15.8, 105.0, .8), (-9.6, 106.0, .6), (29.5, 98.0-1, .6), (37.6, 98.8, .8), (-35.2, 95.4, .8), (4.2, 61.9, .8), (-20.2, 112.2, .7), (38.4, 65.6, .8), (20.6, 80.2, .7))): bush(w, x, KN_Y if 19 < x < 40 and 63 < z < 82.5 else g(x, z), z, s, 60+i, [ivy_b, leaf_a, leaf_b])
    for i, (x, z) in enumerate(((-4.6, 71.8), (5.8, 81.6), (-16.2, 103.2), (15.2, 81.8-1), (24, 97.2), (-33, 80.4), (-8.2, 82.9), (4.2, 109.7), (-4.2, 109.2), (30.6, 97.9))): flowers(w, x, z, .9, 80+i, 34)
    # the chapel's yard: old stones
    for i, (x, z) in enumerate(((36.6, 68.0), (37.2, 70.6), (36.9, 73.4), (35.2, 66.4), (37.0, 76.4))): S = World(); B = Brush((-.4, -.3, -.12), (.4, 1.1, .12)); B.paint(((B.Y < .7)&(np.abs(B.X) < .32))|((B.X**2+(B.Y-.7)**2) < .1), np.where(noise2(B.X, B.Y, .3, i) > .6, rock_moss, STONE[i % 3])); B.to(S); place(w, S, x, KN_Y-.05, z, 180+i*9, (.1*(-1)**i, .08))
    lamppost(w, 20.6, 78.4, KN_Y, 2.5, 1.9)
    # ---- harbour
    pier(w, -2.0, 126, 143.6, QY, 2.75, 2.6, 1, .04, (-5.2, 1.2, 143.6, 148.6)); pier(w, 15.0, 126, 146.6, QY, QY, 2.4, 7, .10)
    # under the head of the first pier: a landing at the water, down a stair
    planks(w, -4.9, 144.2, .9, 148.3, .36, 'x', .16, 5, [wood_wet, wood_b, wood_wet]); [capsule(w, (x, .2, 144.3), (x, .2, 148.2), .1, .1, wood_wet) for x in (-4.6, -2, .6)]
    for k in range(9): y = 2.75-.265*(k+1); planks(w, 1.35, 143.8+k*.42, 2.55, 144.26+k*.42, y, 'x', .12, k, [wood_a, wood_wet], gap=False)
    for x in (1.35, 2.5): capsule(w, (x, 2.55, 143.7), (x, .2, 147.7), .09, .09, wood_dark); [capsule(w, (x, -6, z), (x, y, z), .14, .13, wood_wet) for z, y in ((143.9, 2.6), (147.7, .5))]
    planks(w, .6, 147.0, 2.6, 148.6, .36, 'x', .16, 6, [wood_wet, wood_b]); capsule(w, (.7, .22, 148.4), (2.6, .22, 148.4), .1, .1, wood_wet)
    smack(w, 8.2, 137.4, 88+180); lugger(w, 2.4, 133.6, 95); dinghy(w, 17.9, 131.2, 84, [canvas_red, sh_r, white], seed=3); dinghy(w, -5.0, 134.2, 268, [sh_g, sh_g, sh_y], seed=4, canvas=True); dinghy(w, 12.4, 128.6, 20, [wood_c, wood_a, white], y=-.62, seed=6, lean=(.18, 0), oars=False); upturned(w, 9.0, 121.0, 12, QY)
    for a, b in (((-.6, 2.9, 129.7), (1.9, 1.0, 130.6)), ((13.6, 2.9, 134.2), (9.4, 1.6, 134.6)), ((16.4, 2.9, 131.0), (17.4, .8, 130.0)), ((-3.4, 2.9, 132), (-4.8, .8, 132.6))): rope_line(w, a, b, .3, .035)
    crane(w, 19.4, 123.2, QY, 62); netrack(w, -2.4, QY, 119.2, 12, 3.4, 2); netrack(w, 28.0, QY, 122.6, 0, 3.0, 5); netrack(w, -26.8, g(-26.8, 119.6), 119.6, 120, 3.0, 7)
    for i, (x, z, a) in enumerate(((5.0, 124.6, 0), (5.9, 124.7, 10), (5.4, 124.5, 5), (13.0, 118.6, 90), (12.2, 118.4, 70), (17.6, 119.6, 0))): pot(w, x, QY+(.5 if i == 2 else 0), z, i, a)
    [barrel(w, x, y, z, 1, i) for i, (x, y, z) in enumerate(((-5.2, QY, 121.4), (-5.3, QY, 122.4), (16.0, QY, 118.4), (26.6, QY, 125), (-4.4, 2.75, 144.4), (15.9, QY, 145.8)))]; [crate(w, x, y, z, s, i) for i, (x, y, z, s) in enumerate(((21.6, QY, 124.9, .9), (22.6, QY, 125.1, .7), (21.8, QY+.9, 124.9, .6), (-3.6, 2.75, 147.9, .8), (2.2, QY, 123.9, .7), (14.3, QY, 139.0, .6)))]
    for x in (2.6, 11.4, 25): B = Brush((x-.3, QY-.1, 125.2), (x+.3, QY+.8, 125.9)); B.cyl(x, 125.55, QY-.1, QY+.55, .17, iron, .14); B.cyl(x, 125.55, QY+.5, QY+.66, .24, iron); B.to(w)
    for q in (p for p in PLACES if p['name'] in ('sign_inn', 'sign_north', 'sign_harbour')):   # boards to read
        S = World(); [capsule(S, (a, -.4, 0), (a*1.03, 1.45, 0), .07, .06, wood_b) for a in (-.5, .5)]; planks(S, -.72, -.05, .72, .06, 1.42, 'x', .66, 3, gap=False); B = Brush((-.7, .7, .0), (.7, 1.5, .15)); B.paint((np.abs(B.X) < .56)&(np.abs(B.Y-1.09) < .24)&(B.Z > .05)&(B.Z < .115), plaster_a); B.paint((np.abs(B.X) < .46)&(np.abs(B.Y-1.09) < .2)&(B.Z > .06)&(B.Z < .12)&(np.floor(B.Y/V) % 2 == 0)&(hash2(np.floor(B.X/V/2), np.floor(B.Y/V), 5) > .25), tar); B.to(S); place(w, S, q['pos'][0], q['pos'][1], q['pos'][2], q['yaw'], (.03, 0))
    lamppost(w, 26.2, 119.4+4.4, QY, a=3.6); lantern(w, 13.68, 3.1, 146.2, .8)
    # ---- the beach and the wreck
    by = lambda x, z: g(x, z); wreck(w, -41.6, 122.9, 292, by(-41.6, 122.9)-.12); r = random.Random(8)
    for i in range(17):
        x, z = -40+r.gauss(0, 5.5), 121.6+r.uniform(-1.6, 3.4); a = r.uniform(0, 3.14); l = r.uniform(.5, 1.3)
        if math.hypot(x+37, z-122.4) > 1.4: S = World(); planks(S, -l, -.1, l, .1, .1, 'x', .1, i, [wood_wet, wood_a, wood_c], gap=False); place(w, S, x, by(x, z)+.02, z, math.degrees(a), (0, 0))
    barrel(w, -44.2, by(-44.2, 121.2)-.1, 121.2, .95, 5); crate(w, -35.0, by(-35, 119.6)-.12, 119.6, .75, 4); crate(w, -45.6, by(-45.6, 123.4)-.2, 123.4, .7, 6); S = World(); furled(S, (-.9, .15, 0), (.9, .1, .3), .2, canvas_cream, 2); place(w, S, -39.4, by(-39.4, 124.3), 124.3, 30); pot(w, -32.8, by(-32.8, 122.4), 122.4, 2, 40)
    for i, (x, z, s) in enumerate(((-49.6, 119.4, 1.3), (-51.2, 121.6, 1.0), (-47.8, 126.4, .8), (-28.6, 124.6, 1.1), (-26.8, 123.2, .8), (-31.0, 127.4, .7), (-46.8, 117.0, .7))): boulder(w, x, max(by(x, z), -.7), z, s, i+5)
    capsule(w, (-31.6, 1.0, 119.0), (-31.55, 3.0, 119.0), .08, .07, wood_b)   # the way-post
    for s, y in ((1, 2.65), (.92, 2.25)): S = World(); planks(S, -.1, -.05, 1.25*s, .05, .15, 'x', .3, 3, [wood_c], gap=False); place(w, S, -31.6, y, 119.0, 90-38+(0 if s == 1 else 100))
    for i, (x, z, s) in enumerate(((ISLET[0]-1.7, ISLET[1]+1.3, .9), (ISLET[0]+1.9, ISLET[1]+.9, 1.1), (ISLET[0]+.2, ISLET[1]+2.2, 1.0), (ISLET[0]+1.9, ISLET[1]-1.5, .6))): boulder(w, x, .1, z, s, i+30)
    tree(w, ISLET[0]+1.0, .8, ISLET[1]+.6, 3.6, 9, (.9, .6), bare=True)

# ---------------------------------------------------------------- places
def pl(kind, name, x, y, z, yaw=0, **k): return dict(kind=kind, name=name, pos=(round(x, 2), round(y, 2), round(z, 2)), yaw=yaw, **k)
def ph(kind, name, h, lx, y, lz, turn=0, **k): x, z = at(*h, lx, lz); return pl(kind, name, x, y, z, (h[2]+turn) % 360, **k)   # in a placed house
IN, BK, SM, CH = TER_Y+.12, SQ_Y+.12, 2.95, KN_Y+.1
PLACES = [
    pl('start', 'beach_start', -37.2, .5, 122.4, 300),
    pl('lamp', 'lamp_beach', -33.4, .75, 120.2, 120), pl('lamp', 'lamp_square', 4.4, 4, 98.6, 200), pl('lamp', 'lamp_harbour', -3.1, 2.75, 146.2, 270), pl('lamp', 'lamp_chapel', 22.6, 7.6, 77.6, 200), pl('lamp', 'lamp_mill', -36.6, 4.9, 85.0, 60), pl('lamp', 'lamp_north', 3.6, 4.3, 73.6, 180),
    pl('npc', 'bram', -.4, 2.2, 124.6, 270, who='bram'), ph('npc', 'etta', BAKE, .3, 4, 5.5, who='etta'), ph('npc', 'hob', SMITH, -.1, SM, -.75, who='hob'), ph('npc', 'oda', CHAP, 0, CH, -2.7, who='oda'), pl('npc', 'pip', 3.7, 4, 95.2, 60, who='pip'), ph('npc', 'soot', BAKE, -.4, 6.4, -4.9, 160, who='soot'),
    pl('chest', 'chest_wreck', -45.2, .6, 121.9, 20, item='glimmers'), pl('chest', 'chest_mill', -49.6, 5.85, 87.0, 200, item='oil'), pl('chest', 'chest_pier', -4.0, .36, 146.6, 0, item='page'), ph('chest', 'chest_belfry', CHAP, TOW[0], CH+6.1, TOW[1]-2.25, item='heart', needs='gale'), pl('chest', 'chest_islet', 33.2, 1.1, 147.0, 220, item='heart', needs='tide'), pl('chest', 'chest_cellar', 27, 4, 76.6, 90, item='page', needs='blast'),
    pl('crack', 'cellar_crack', 27, 5.25, 82.875, 90, size=(2, 2.5, 1.25)),
    ph('updraft', 'chapel_updraft', CHAP, TOW[0]-.1, KN_Y, TOW[1]+4.6, radius=1.3, top=18, needs='gale'),
    pl('sign', 'sign_beach', -31.6, 1.3, 119.6, 130, text='WICKHAVEN, up the path. Harbour, right. Keep to the lamps.'), ph('sign', 'sign_inn', INN, 2.7, TER_Y, 7.3, text='THE SALTED WICK. Beds, broth and a dry floor. Closed until the light is back.'), pl('sign', 'sign_north', -2.6, 4.0, 81.6, 90, text='North: the crossroads, the drowned village (west), Rootdeep mine (east), the keepers\' gate.'), pl('sign', 'sign_harbour', 4.6, 2.2, 118.2, 270, text='No boat leaves tonight. The water is black. By order, B. Bram, harbour master.'),
    pl('sound', 'sea_beach', -38, 0, 129, what='water', radius=26), pl('sound', 'sea_harbour', 6, 0, 134, what='water', radius=28), ph('sound', 'forge_fire', SMITH, -2.6, SM+1, -2.6, what='fire', radius=9), ph('sound', 'inn_fire', INN, 5.7, IN+.3, .3, what='fire', radius=8), ph('sound', 'oven_fire', BAKE, -2.9, BK+1, -2, what='fire', radius=6), pl('sound', 'mill_creak', -44, 10, 88, what='creak', radius=16), pl('sound', 'mill_wind', -44, 9, 86, what='wind', radius=22), pl('sound', 'pier_creak', -2, 1, 138, what='creak', radius=10), pl('sound', 'cellar_drips', 27, 5, 79, what='drips', radius=7),
    pl('glimmers', 'trail_beach', -29.5, 1.6, 120.4, points=[(-32, 1.6, 121.6), (-28.4, 1.9, 119.6), (-24.8, 2.6, 117.8), (-21, 3.2, 115.4), (-17, 3.4, 112.6)]), pl('glimmers', 'trail_mill', -30, 4.6, 84.6, points=[(-26.4, 4.7, 83.2), (-30, 4.7, 84.6), (-33.6, 4.9, 85.9), (-37, 5.6, 86.8)]), pl('glimmers', 'trail_pier', -2, 3.4, 136, points=[(-2, 3.2, 130), (-2, 3.3, 134), (-2, 3.4, 138), (-2, 3.6, 142)]), pl('glimmers', 'trail_cat', 24, 5, 90, points=[(26, 5.3, 90.9), (25.1, 6.2, 89.6), (23.4, 6.9, 89.8)]), pl('glimmers', 'trail_chapel', 15, 6.6, 78.2, points=[(12.2, 5.6, 79.3), (14.6, 6.7, 78.1), (17, 7.9, 76.9), (19.6, 8.6, 75.6)]), pl('glimmers', 'trail_ice', 24, 1, 146.6, points=[(19.4, 1, 146), (23, 1, 146.4), (26.6, 1, 146.8), (30, 1.4, 147)]),
    pl('enemy', 'gloom_lane_1', -19.4, 2.2, 114.2, 140, what='gloomling'), pl('enemy', 'gloom_lane_2', -17.0, 2.5, 112.2, 140, what='gloomling'), pl('enemy', 'gloom_mill_1', -46.6, 6.2, 91.0, 45, what='gloomling'), pl('enemy', 'gloom_mill_2', -47.4, 6.38, 86.0, 0, what='gloomling'),
    pl('view', 'view_harbour', 2, 6.5, 152, look=(4, 6, 112)), pl('view', 'view_square', 1.5, 6.4, 103.8, look=(-10, 6.4, 91)), pl('view', 'view_beach', -52, 4, 128, look=(-34, 5, 104)),
]

HOUSES = [(-21.6, 93.2, 8.5), (17.6, 90.4, 7.5), (16.6, 110.6, 7), (30.2, 72.6, 11), (-27.4, 107.2, 5.5), (-12.4, 117.8, 5.5), (-11.8, 74.4, 5.5), (11.4, 66.2, 7), (-12.6, 64.6, 6.5), (-29.2, 76.6, 6), (-31.4, 97.6, 6.5), (33.4, 94.2, 6), (27.6, 105.2, 5.5), (23.4, 116.6, 5.5), (-44, 88, 9)]
def busy(x, z, room=1.):
    """For whoever plants the island: true where the village stands, paves or digs (numbers or arrays); plant nothing there."""
    x = np.asarray(x, np.float32); z = np.asarray(z, np.float32); b = np.abs(vg(x, z)-ground(x, z)) > .04
    for hx, hz, r in HOUSES: b = b|(np.hypot(x-hx, z-hz) < r+room)
    for pts, hw, _ in LANES: b = b|(seg_dist(x, z, pts)[0] < hw+room)
    for q in PLACES:
        if q['kind'] not in ('sound', 'view'): b = b|(np.hypot(x-q['pos'][0], z-q['pos'][2]) < 1.2+room)
    return b

if __name__ == '__main__':
    import time; T = time.time(); a = sys.argv[1:]; w = World(tuple(map(float, a[:4])) if len(a) == 4 else None); build(w); w.save(os.path.dirname(os.path.abspath(__file__))+'/../out/village.pkl'); print(f'{time.time()-T:.0f} s')
