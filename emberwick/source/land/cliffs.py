"""Windspire: the windy cliffs. The rockfall in the pass, the clearing, the stair stone, the rope
bridges, the ruined windmill, the Vane's seat (arena) and the far needles for the gliding part.
Angles are in degrees, 0 = east, 90 = south (as everywhere on the map)."""
from terrain import *
from mats import *
from pieces import *
import time
# ---------------------------------------------------------------- own colours
wind_a = mat('wind_rock_a', '#848a8b', .92); wind_b = mat('wind_rock_b', '#777a78', .92); wind_c = mat('wind_rock_c', '#9aa09c', .92); wind_w = mat('wind_rock_warm', '#7f766b', .92)
pale_grass = mat('wind_grass', '#b9d6b4', .9, glow=.22, var=.12); feather = mat('feather_white', '#e6ece6', .9, glow=.12); twig = mat('nest_twig', '#8d7450', .95); egg = mat('nest_egg', '#a9d3cf', .5)
flag_y = mat('flag_yellow', '#c79a3f', .9); flag_g = mat('flag_green', '#5f8a5c', .9)
FLAGS = [canvas_red, flag_y, canvas_cream, flag_g, canvas_blue]; SPIRE = [rock_b, rock_a, wind_b, rock_a, wind_a, rock_c, wind_a]
D2R = math.pi/180
def dirv(a): return math.cos(a*D2R), math.sin(a*D2R)
def rockpal(X, Y, Z, seed=0):
    """Rock in tilted layers, the same grain as the ground's cliffs but paler from the wind."""
    n1 = noise2(X+Y*.3, Z-Y*.2, 2.6, seed+1); s = np.floor((Y+(n1-.5)*1.2+(X+Z)*.06)/.55); cr = hash2(s, np.floor((X-Z)/1.3+s*.37), 12); g = hash2(np.floor(X/V)+np.floor(Y/V)*57, np.floor(Z/V), 5)
    return pal(np.clip(cr*.78+g*.22, 0, .999), SPIRE)
def cn(B, scale, seed, k=None):
    """noise3 over a brush, worked out on a coarse grid and stretched: quick for big brushes."""
    k = k or max(1, min(8, int(scale/V/5))); ax = []; 
    for q in (B.X.ravel(), B.Y.ravel(), B.Z.ravel()): n = (len(q)-1)//k+2; ax.append(q[0]+np.arange(n)*k*V)
    a = noise3(ax[0][:, None, None], ax[1][None, :, None], ax[2][None, None, :], scale, seed).astype(np.float32)
    for d in range(3):
        n = B.a.shape[d]; t = np.arange(n)/k; i = t.astype(int); f = (t-i).astype(np.float32).reshape([-1 if e == d else 1 for e in range(3)]); a = np.take(a, i, d)*(1-f)+np.take(a, i+1, d)*f
    return a
def paint_rock(B, m, seed=0, moss=.0):
    """Rock on the mask: the full pattern on the outer half metre, plain inside (nobody sees it)."""
    m = np.broadcast_to(m, B.a.shape); inn = m.copy(); k = 5
    for d in range(3): q = np.swapaxes(m, 0, d); o = np.swapaxes(inn, 0, d); o[k:] &= q[:-k]; o[:-k] &= q[k:]
    B.a[m] = rock_b; i, j, l = np.nonzero(m&~inn); X, Y, Z = B.X[i, 0, 0], B.Y[0, j, 0], B.Z[0, 0, l]; c = rockpal(X, Y, Z, seed)
    if moss: c = np.where(noise2(X+Y*.5, Z-Y*.5, .9, seed+7) > 1-moss, rock_moss, c)
    B.a[i, j, l] = c

# ---------------------------------------------------------------- spires
class Spire:
    """A leaning rock tower. prof = [(y, radius), ...] from foot to top; lean = metres it moves (x, z) from foot to top."""
    N = 1440
    def __init__(s, x, z, prof, lean=(0, 0), seed=0, rough=1.0, top='grass', bend=1.5):
        s.x, s.z, s.lean, s.seed, s.top, s.bend = x, z, lean, seed, top, bend; s.py = [p[0] for p in prof]; s.pr = [p[1] for p in prof]; s.y0, s.y1 = s.py[0], s.py[-1]; s.rough = rough
        a = (np.arange(s.N)+.5)/s.N*2*np.pi; s.ny = int(round((s.y1-s.y0)/V)); y = s.y0+(np.arange(s.ny)+.5)*V; A, Y = a[:, None], y[None, :]; c, n = np.cos(A), np.sin(A); r = np.interp(y, s.py, s.pr)[None, :]; rm = float(np.mean(s.pr)); o = seed*7.3
        lob = noise3(c*1.25+o, Y/13, n*1.25-o, 1, seed)-.5; mid = noise3(c*rm/2.4+o, Y/3.4, n*rm/2.4, 1, seed+1)-.5; fin = noise3(c*rm/.7, Y/.6, n*rm/.7+o, 1, seed+2)-.5
        w = Y+c*.5+n*.8+mid*1.2; big = np.floor(w/2.3); sm = np.floor(w/.62); L = (hash2(big, big*0+seed, 3)-.5)*.95+(hash2(sm, sm*0+seed, 4)-.5)*.42
        crack = np.abs(noise2(c*rm/2.2+o, n*rm/2.2+Y*.03, 1, seed+5)-.5); cr = np.clip(1-crack/.05, 0, 1)*.75
        k = min(1, rm/5)*rough; s.R = (r*(1+.42*lob*rough)+(mid*1.5+L)*k+fin*.42-cr*k).astype(np.float32)
        s.R = np.maximum(s.R, np.minimum(r*.55, r))
        n2 = noise3(c*rm/1.6, Y/2.6, n*rm/1.6, 1, seed+9); s.C = pal(np.clip(hash2(sm, np.floor(A*rm/3.6+sm*.37), seed+6)*.55+n2*.45, 0, .999), SPIRE); s.C[(fin < -.24)] = rock_d; s.C[(mid > .22)&(fin > .05)] = wind_c; s.C[(n2 > .76)&(L < 0)] = rock_moss; s.C[(n2 < .22)&(L > .1)] = wind_w
    def c(s, y):
        t = np.clip((y-s.y0)/(s.y1-s.y0), 0, 1.1)**s.bend; return s.x+s.lean[0]*t, s.z+s.lean[1]*t
    def r(s, y): return float(np.interp(y, s.py, s.pr))
    def at(s, a, y, rho): cx, cz = s.c(y); u, v = dirv(a); return cx+u*rho, cz+v*rho
    def polar(s, y, Rm):
        """Voxel grid round the axis at height y: distance and angle index (kept while the axis stays in the same voxel)."""
        cx, cz = s.c(y); key = (round(cx/V), round(cz/V), Rm)
        if getattr(s, '_k', None) != key:
            cx, cz = key[0]*V, key[1]*V; B = Brush((cx-Rm, 0, cz-Rm), (cx+Rm, V, cz+Rm)); dx, dz = np.broadcast_arrays((B.X-cx)[:, 0, :], (B.Z-cz)[:, 0, :]); q = np.hypot(dx, dz); i = ((np.arctan2(dz, dx)/(2*np.pi)) % 1*s.N).astype(int) % s.N; s._k = key; s._v = (B.o, dx, dz, q, i)
        return s._v
    def build(s, w):
        Rm = float(np.ceil(s.R.max()+.6)); g = np.array([grass_c, grass_a, rock_moss, grass_a, grass_b], np.uint8)
        for l in range(s.ny):
            y = s.y0+(l+.5)*V; o, dx, dz, q, i = s.polar(y, Rm); up = min(l+4, s.ny-1); R0, R1 = s.R[:, l], s.R[:, up]; last = l >= s.ny-7
            m = q < R0[i]; a = np.where(m, rock_b, 0).astype(np.uint8); lim = -1 if last else min(float(R0.min()), float(s.R[:, min(l+16, s.ny-1)].min()))-.5
            e = np.nonzero(m&(q > lim)); ii = i[e]; qq = q[e]; col = s.C[ii, l]; h = hash2(np.floor(dx[e]/V+9000), np.floor(dz[e]/V+9000)+l*31, s.seed); col = np.where(h > .93, wind_b, col)
            if s.top == 'grass':
                t = np.nonzero(((qq > R1[ii]-.02)&(s.R[ii, min(l+10, s.ny-1)] < R0[ii]-.42)&(s.R[ii, min(l+16, s.ny-1)] < qq-.02))|last)[0]
                if len(t): col[t] = g[(noise2(dx[e][t], dz[e][t], 1.1, s.seed)*3.2+h[t]*1.7).astype(int) % 5]
            a[e] = col; w.put((o[0], int(round((y-V/2)/V)), o[2]), a[:, None, :])
    def ledge(s, w, a0, a1, ya, yb, wid=2.6, cut=1.4, gaps=(), head=3.6, step=.25, flat=.06):
        """A path cut into the rock and built out from it, from angle a0 to a1, height ya to yb; gaps = [(t0, t1)] broken away. Answers a function t -> (x, y, z) along its middle."""
        sg = 1 if a1 > a0 else -1; span = abs(a1-a0); N = s.N; an = (np.arange(N)+.5)/N*360; t = ((an-a0)*sg) % 360/span; on = t <= 1
        def fl(t): t = np.clip((np.asarray(t, float)-flat)/(1-2*flat), 0, 1); return ya+np.round((yb-ya)*t/step)*step if yb != ya else ya+t*0
        def rin(t): return np.interp(fl(t), s.py, s.pr)-cut
        F = fl(t); c, n = np.cos(an*D2R), np.sin(an*D2R); wob = noise2(c*s.r((ya+yb)/2)/1.6+3, n*s.r((ya+yb)/2)/1.6, 1, s.seed+20)-.5; wob2 = noise2(c*s.r((ya+yb)/2)/.6+3, n*s.r((ya+yb)/2)/.6, 1, s.seed+21)-.5
        Ri = rin(t)+wob*.5; Ro = rin(t)+wid+wob*.7+wob2*.35; gp = np.zeros(N, bool)
        for g0, g1 in gaps: gp |= (t > g0+wob2*.02)&(t < g1+wob*.03)
        lip = np.zeros(N, bool); st = np.round((F-ya)/step); lip |= (np.roll(st, sg*-6) != st)|(np.roll(st, sg*-3) != st)
        E = 14/span*8/max(Ro.max(), 1); ends = np.clip(np.minimum(t, 1-t)/max(E, 1e-3), 0, 1); Ro2 = np.where(on, rin(t)+(Ro-rin(t))*(.72+.28*ends), 0)
        Rm = float(np.ceil(Ro.max()+1.2)); ly = np.arange(int(np.floor((min(ya, yb)-6)/V)), int(np.ceil((max(ya, yb)+head+.3)/V)))
        for l in ly:
            y = (l+.5)*V; org, dx, dz, q, i = s.polar(y, Rm)
            f, ro, ri, o, G = F[i], Ro2[i], Ri[i], on[i], gp[i]; a = np.zeros(q.shape, np.uint8); d = f-y; lr = min(max(int((y-s.y0)/V), 0), s.ny-1)
            sol = o&~G&(q < ro)&(d > 0)&(d < .55+(ro-q)*1.35+wob2[i]*.5); col = s.C[i, (lr+int(s.seed)*5) % s.ny]; a[sol] = col[sol]
            tp = sol&(d < .13); h = hash2(np.floor(dx/V/2+9000), np.floor(dz/V/2+9000), s.seed); a[tp] = pal(h, [path_c, stone_b, path_a, stone_a, rock_c])[tp]; e = tp&(lip[i]|(q > ro-.14)); a[e] = stone_c
            mo = sol&(d < .1)&(noise2(dx, dz, .7, s.seed+30) > .72); a[mo] = np.where(h > .5, grass_b, rock_moss)[mo]
            hd = np.clip(head-np.clip(ri+.9-q, 0, .9)**2*1.6+wob2[i]*.5, 2.2, 9); air = o&(q > ri)&(q < ro+1.1)&(d <= 0)&(-d < hd); a[air] = AIR
            air = o&G&(q > ri-.2)&(d <= .0+4.2)&(-d < hd); a[air] = AIR
            if a.any(): w.put((org[0], l, org[2]), a[:, None, :])
        def pt(t, side=.5):
            t = float(t); y = float(fl(t)); x, z = s.at(a0+(a1-a0)*t, y, float(rin(t))+wid*side); return (round(x, 2), round(y, 2), round(z, 2))
        pt.wid = wid; pt.gaps = gaps; pt.len = span*D2R*s.r((ya+yb)/2); return pt
def rail(w, pt, seed=0, t0=.04, t1=.96, flags=False, miss=.25):
    """Leaning posts and a slack rope on the open side of a ledge."""
    r = random.Random(seed); n = max(2, int(pt.len*(t1-t0)/2.3)); last = None
    for k in range(n+1):
        t = t0+(t1-t0)*k/n
        if any(a-.03 < t < b+.03 for a, b in pt.gaps) or r.random() < miss: last = None if r.random() < .6 else last; continue
        x, y, z = pt(t, .93); top = (x+r.gauss(.08, .08), y+r.uniform(.95, 1.25), z+r.gauss(0, .08)); capsule(w, (x, y-.4, z), top, .085, .07, r.choice(WOOD))
        if last: flagline(w, last, top, r.uniform(.12, .35), seed+k) if flags and k % 2 else rope_line(w, last, top, r.uniform(.12, .35), n=6)
        last = top
def flagline(w, a, b, sag=.6, seed=0, size=.36, every=.62):
    """A rope of torn prayer flags, all blown to the east."""
    P = rope_line(w, a, b, sag, .04); L = math.dist(a, b); n = int(L/every); r = random.Random(seed)
    for k in range(n):
        t = (k+.5)/n; x, z = a[0]+(b[0]-a[0])*t, a[2]+(b[2]-a[2])*t; y = a[1]+(b[1]-a[1])*t-sag*4*t*(1-t)
        if r.random() < .13: continue
        flag(w, (x, y, z), size*r.uniform(.8, 1.15), size*1.35*r.uniform(.6, 1.15), FLAGS[(k+seed) % 5], (b[0]-a[0], b[2]-a[2]), r.randrange(999))
def flag(w, p, wd, ht, m, along, seed=0):
    """One small cloth hanging from p, lifted by the west wind."""
    x, y, z = p; n = math.hypot(*along) or 1; ux, uz = along[0]/n, along[1]/n; B = Brush((x-wd-.1, y-ht-.1, z-wd-.1), (x+wd+ht+.2, y+.05, z+wd+.1)); v = (y-B.Y)/ht; sh = B.X-x-v*ht*.75-.05*np.sin(v*7+seed); q = sh*ux+(B.Z-z)*uz; d = np.abs(-sh*uz+(B.Z-z)*ux)
    if abs(ux) > .8: d = np.abs(B.Z-z-v*ht*.2-.04*np.sin(v*6+seed))
    rag = 1-.35*hash2(np.floor(B.X/V+B.Z/V), np.floor(B.Z/V)*0, seed); B.paint((np.abs(q) < wd/2)&(d < .05)&(v > -.05)&(v < rag), m); w.put(B.o, B.a, only_empty=True)
def bridge(w, a, b, sag=1.2, wide=2.0, seed=0, holes=(), miss=.06, roll=.06, flags=True, posts=True):
    """A rope bridge from a to b (walking height). holes = [(t0, t1)] where no board is left. Answers t -> (x, y, z)."""
    a = np.array(a, float); b = np.array(b, float); dx, dz = b[0]-a[0], b[2]-a[2]; L = math.hypot(dx, dz); ux, uz = dx/L, dz/L; r = random.Random(seed); pad = wide
    yl = lambda t: a[1]+(b[1]-a[1])*t-sag*4*t*(1-t)
    B = Brush((min(a[0], b[0])-pad, min(a[1], b[1])-sag-.5, min(a[2], b[2])-pad), (max(a[0], b[0])+pad, max(a[1], b[1])+.4, max(a[2], b[2])+pad)); u = (B.X-a[0])*ux+(B.Z-a[2])*uz; v = -(B.X-a[0])*uz+(B.Z-a[2])*ux
    t = np.clip(u/L, 0, 1); k = np.floor(u/.31); f = u/.31-k; h1 = hash2(k, k*0, seed); h2 = hash2(k, k*0+1, seed); y = yl(t)+roll*np.sin(t*9+seed)*v+(h1-.5)*.05; ok = (u > -.35)&(u < L+.35)&(f > .16)&(v > -wide/2-(h1-.5)*.25)&(v < wide/2+(h2-.5)*.25)
    n = h2 > miss; n = n&(np.roll(n, 1, 0) | True)
    for g0, g1 in holes: n = n&~((t > g0)&(t < g1))
    half = (h1 < .09)&(v > .1); B.paint(ok&n&~half&(B.Y < y)&(B.Y > y-.13), np.broadcast_to(pal(np.clip(h1*.8+.2*hash2(np.floor(v/V/3), k, seed), 0, .999), [wood_a, wood_c, wood_b, wood_a, wood_wet]), B.a.shape))
    for sd in (-.36, .36): B.paint((u > -.3)&(u < L+.3)&((v-sd*wide)**2+(B.Y-y+.19)**2 < .07**2), rope)
    w.put(B.o, B.a)
    pt = lambda t, o=0: (a[0]+dx*t-uz*o, yl(t)+roll*math.sin(t*9+seed)*o, a[2]+dz*t+ux*o)
    for sd in (-1, 1):
        o = sd*(wide/2+.12); P = []
        for q in np.linspace(0, 1, 15): x, y, z = pt(q, o); P.append((x+sd*0, y+1.02+.16*(2*q-1)**2, z))
        for i, (p, q) in enumerate(zip(P, P[1:])):
            capsule(w, p, q, .05, .05, rope); x, y, z = pt(i/14, o)
            if i and r.random() < .85: capsule(w, (x, y-.15, z), P[i], .045, .045, rope)
            if flags and 0 < i and r.random() < .55: flag(w, P[i], .34, .42, FLAGS[(i+seed) % 5], (dx, dz), i)
        if posts:
            for e, t in ((a, 0), (b, 1)): x, y, z = pt(t, o); s = -1 if t == 0 else 1; capsule(w, (x+ux*s*.25, y-.9, z+uz*s*.25), (x+ux*s*.5, y+1.75, z+uz*s*.5), .15, .11, r.choice(WOOD)); capsule(w, (x+ux*s*.36, y+1.0, z+uz*s*.36), (x+ux*s*.4, y+1.2, z+uz*s*.4), .19, .19, rope)
    return pt
def arch(w, a, b, hw=1.6, bulge=0, mid=1.0, end=4.5, seed=0, path=False, flare=1.0):
    """A natural stone bridge from a to b (height of its top); hollow underneath like an arch."""
    a = np.array(a, float); b = np.array(b, float); dx, dz = b[0]-a[0], b[2]-a[2]; L = math.hypot(dx, dz); ux, uz = dx/L, dz/L; p = hw+flare+(1 if path else 2.2)
    B = Brush((min(a[0], b[0])-p, min(a[1], b[1])-end-1, min(a[2], b[2])-p), (max(a[0], b[0])+p, max(a[1], b[1])+bulge+.6, max(a[2], b[2])+p)); u = ((B.X-a[0])*ux+(B.Z-a[2])*uz)/L; v = -(B.X-a[0])*uz+(B.Z-a[2])*ux; t = np.clip(u, 0, 1); e = np.abs(2*t-1)
    n = cn(B, 1.5, seed)-.5; f = cn(B, .45, seed+1)-.5; top = a[1]+(b[1]-a[1])*t+bulge*(1-e**2)+(0 if path else n*.7); th = mid+(end-mid)*e**2.6; d = (top-B.Y)/th; W = hw+flare*e**2+n*.9+f*.35-np.clip(d, 0, 1)*hw*.35-(np.floor((B.Y+n)/.6) % 2)*.12
    ov = np.maximum(np.abs(2*u-1)-1, 0)*L/2; W = W*np.sqrt(np.clip(1-(ov/(.9 if path else 2.2))**2, 0, 1)); top = top-(0 if path else .35)*ov**2; m = (ov < (.9 if path else 2.2)+f)&(np.abs(v) < W)&(B.Y < top)&(B.Y > top-th*(1+f*.3)); paint_rock(B, m, seed, .25); S = np.broadcast_to(m, B.a.shape); B.paint(S&(B.Y > top-.13), pal(np.broadcast_to(np.clip(noise2(B.X, B.Z, .6, seed)*.7+.3*hash2(np.floor(B.X/V), np.floor(B.Z/V), 3), 0, .999), B.a.shape), [path_c, stone_b, rock_moss, grass_b, rock_c] if path else [rock_moss, grass_a, wind_a, grass_b])); w.put(B.o, B.a)
    return lambda t: (a[0]+dx*t, a[1]+(b[1]-a[1])*t+bulge*(1-(2*t-1)**2), a[2]+dz*t)
def stair(w, a, b, wide=3.0, seed=0):
    """A stair of worn blocks from a (low) to b (high), cut into the bank."""
    dx, dz = b[0]-a[0], b[2]-a[2]; L = math.hypot(dx, dz); ux, uz = dx/L, dz/L; H = b[1]-a[1]; n = max(1, round(H/.25)); p = wide
    B = Brush((min(a[0], b[0])-p, a[1]-1.5, min(a[2], b[2])-p), (max(a[0], b[0])+p, b[1]+3.4, max(a[2], b[2])+p)); u = (B.X-a[0])*ux+(B.Z-a[2])*uz; v = -(B.X-a[0])*uz+(B.Z-a[2])*ux; wob = (noise2(u*1.0, v*0+np.sign(v)*5, 1.2, seed)-.5)*.6; k = np.clip(np.floor(u/L*n)+1, 0, n); F = a[1]+k*H/n; inn = (u > -.6)&(u < L+.8)&(np.abs(v) < wide/2+wob)
    B.paint(inn&(B.Y > F), AIR); q = v/.7+k*.37; h = hash2(np.floor(q), k, seed); B.paint(inn&(B.Y < F), rock_b); B.paint(inn&(B.Y < F)&(B.Y > F-.3), np.broadcast_to(pal(h*.999, [stone_b, path_c, stone_a, rock_c, stone_c]), B.a.shape)); B.paint(inn&(B.Y < F)&(B.Y > F-.08)&(q-np.floor(q) < .09), stone_gap); B.paint(inn&(B.Y < F)&(B.Y > F-.1)&(h < .3)&(noise2(B.X, B.Z, .5, seed) > .5), rock_moss); w.put(B.o, B.a)
    for i in range(int(L/1.3)):
        for s in (-1, 1): t = (i+.5)*1.3; o = s*(wide/2+.45); boulder(w, a[0]+ux*t-uz*o, a[1]+H*t/L-.1, a[2]+uz*t+ux*o, .5+.3*hash2(i, s+3, seed), seed*9+i*2+s, SPIRE)

# ---------------------------------------------------------------- small things
def windpine(w, x, y, z, h=5, seed=0, bend=.55):
    """An old pine, combed east by the wind."""
    r = random.Random(seed); P = [(x+h*bend*(t*.25+t*t*.9), y-.4+h*(t-.22*t*t)+.4*t, z+h*.08*math.sin(t*4+seed)) for t in np.linspace(0, 1, 9)]
    for i, (p, q) in enumerate(zip(P, P[1:])): capsule(w, p, q, h*.045*(1-i/10)+.03, h*.045*(1-(i+1)/10)+.03, BARK[seed % 2])
    for k in range(4): a = k*1.57+r.random(); capsule(w, (x, y+.3, z), (x+math.cos(a)*h*.17, y-.25, z+math.sin(a)*h*.17), h*.035, .05, bark_a)
    for i in range(3, 9):
        p = P[i]
        for s in ((-1, 1) if i < 8 else (0,)):
            L = h*r.uniform(.16, .30)*(1.15-i*.06); e = (p[0]+L*r.uniform(.9, 1.4), p[1]+h*r.uniform(.0, .06), p[2]+s*L*r.uniform(.5, 1)); capsule(w, p, e, h*.016+.03, .04, bark_a)
            for c, g in ((e, 1), ((p[0]*.45+e[0]*.55, p[1]*.45+e[1]*.55+.05, p[2]*.45+e[2]*.55), .8)): leaf_cluster(w, c, h*r.uniform(.12, .17)*g+.12, seed*31+i*7+s, [leaf_a, leaf_b, leaf_c], flat=.38, dens=.4)
def nest(w, x, y, z, s=.7, seed=0, eggs=3):
    B = Brush((x-s*1.4, y, z-s*1.4), (x+s*1.4, y+s*.8, z+s*1.4)); d = np.hypot(B.X-x, B.Z-z)/s; v = (B.Y-y)/s; n = hash2(np.floor((B.X+B.Z*.5)/V/3), np.floor(B.Y/V)+np.floor((B.Z-B.X)/V/2)*7, seed); B.paint((np.abs(d-.85-v*.15) < .3*np.sqrt(np.clip(1-(v/.55-.2)**2, 0, 1)))&(n > .16)|(d < .8)&(v < .12), np.broadcast_to(pal(n, [twig, wood_b, twig, wood_c]), B.a.shape)); w.put(B.o, B.a)
    r = random.Random(seed)
    for k in range(18): a = r.random()*6.28; q = s*.9; capsule(w, (x+math.cos(a)*q, y+s*r.uniform(.05, .45), z+math.sin(a)*q), (x+math.cos(a+.9)*q*1.35, y+s*r.uniform(.1, .7), z+math.sin(a+.9)*q*1.35), .035, .03, twig)
    for k in range(eggs): a = k*2.1+seed; B = Brush((x-s, y, z-s), (x+s, y+s, z+s)); B.ball((x+math.cos(a)*s*.27, y+.26, z+math.sin(a)*s*.27), .17, egg, (1, 1.3, 1)); w.put(B.o, B.a)
def chime(w, x, y, z, h=2.6, seed=0, a=0):
    """A post with an arm and hanging brass pipes."""
    r = random.Random(seed); u, v = dirv(a); capsule(w, (x, y-.4, z), (x+.12, y+h, z), .1, .08, wood_b); capsule(w, (x+.1-u*.3, y+h-.12, z-v*.3), (x+u*1.35, y+h+.12, z+v*1.35), .07, .06, wood_c); capsule(w, (x+.05, y+h-.8, z), (x+u*.7, y+h, z+v*.7), .05, .05, wood_b)
    for k in range(5): q = .35+k*.22; L = .45+.13*((k*3+seed) % 5); X, Z = x+u*q, z+v*q; capsule(w, (X, y+h+.02, Z), (X+.05, y+h-.3, Z), .035, .035, rope); capsule(w, (X+.05, y+h-.3, Z), (X+.05+L*.18, y+h-.3-L, Z), .055, .055, brass if k % 2 else rust)
def cairn(w, x, y, z, s=.5, seed=0):
    h = 0
    for k in range(5): q = s*(1-k*.16); boulder(w, x+.06*math.sin(k*3+seed), y+h, z+.06*math.cos(k*2+seed), q, seed*7+k, SPIRE, .5); h += q*.72
def flagpole(w, x, y, z, h=4.5, seed=0, col=None):
    """A tall pole with one long torn banner standing out to the east."""
    top = (x+.35, y+h, z); capsule(w, (x, y-.5, z), top, .1, .06, wood_b); L = h*.55; B = Brush((x, y+h*.35, z-.6), (x+L+.6, y+h, z+.6)); q = (B.X-x-.3)/L; v = (y+h-.15-B.Y)/(h*.34); wav = .28*np.sin(q*7+seed)*q; rag = 1-.4*hash2(np.floor(v*9), v*0, seed)*1-.15*np.sin(v*9)
    m = (q > 0)&(q < rag)&(v+q*.18 > .02+q*.15)&(v < 1-q*.35+.1*np.sin(q*11))&(np.abs(B.Z-z-wav) < .055); B.paint(m, np.where(np.abs(v-.45) < .1, canvas_cream, col or canvas_red)); w.put(B.o, B.a)
def updraft_mark(w, x, y, z, seed=0, r=2.5):
    """Where the wind rises: a swirl of pale grass, pebbles and feathers round a dark cleft."""
    B = Brush((x-r-.5, y-1.2, z-r-.5), (x+r+.5, y+.7, z+r+.5)); d = np.hypot(B.X-x, B.Z-z); a = np.arctan2(B.Z-z, B.X-x); h = hash2(np.floor(B.X/V), np.floor(B.Z/V), seed); sw = np.sin(a*3+d*2.4+seed)
    B.paint((d < .5+.2*np.sin(a*4+seed))&(B.Y < y+.02)&(np.abs(np.sin(a+seed)*d) < .24), AIR); lean = (B.Y-y)*.5*0
    m = (d > .55)&(d < r)&(sw > .15)&(h > .55); B.paint(m&(B.Y > y-.02)&(B.Y < y+.12+.42*hash2(np.floor(B.X/V), np.floor(B.Z/V), seed+1)*np.clip(sw, 0, 1)), pale_grass); B.paint((d < r)&(d > .5)&(sw > .0)&(B.Y < y+.01)&(B.Y > y-.08), np.where(h > .5, grass_d, pale_grass)); w.put(B.o, B.a)
    q = random.Random(seed)
    for k in range(11): b = k*6.283/11+q.random()*.3; boulder(w, x+math.cos(b)*(r+.05), y, z+math.sin(b)*(r+.05), q.uniform(.14, .3), seed*5+k, [wind_a, wind_c, rock_c])
    for k in range(5): b = q.random()*6.28; e = q.uniform(.8, r-.3); X, Z = x+math.cos(b)*e, z+math.sin(b)*e; capsule(w, (X, y+.03, Z), (X+.3, y+.28, Z+.1), .05, .03, feather)
def tufts(w, S, y, r, seed=0, dens=.14, keep=()):
    """Wind-bent grass and a few flowers on a flat top."""
    cx, cz = S.c(y); B = Brush((cx-r, y-.2, cz-r), (cx+r, y+.45, cz+r)); d = np.hypot(B.X-cx, B.Z-cz); lx = np.floor((B.X-(B.Y-y)*.7)/V); h = hash2(lx, np.floor(B.Z/V), seed); p = noise2(B.X, B.Z, 1.4, seed+1); m = (d < r)&(h < dens*(p > .42)*1.6)&(B.Y-y < .1+.33*p*hash2(lx, np.floor(B.Z/V), seed+2))
    for a, b, q in keep: m = m&(np.hypot(B.X-a, B.Z-b) > q)
    B.paint(m, np.broadcast_to(pal(h/dens/1.6*.999, [grass_d, grass_b, pale_grass if seed % 2 else grass_d, grass_a]), B.a.shape)); w.put(B.o, B.a, only_empty=True)
def scatter(w, S, a0, a1, y, r0, r1, n, seed=0, s=(.6, 1.8)):
    """Fallen blocks at a spire's foot, standing on the ground."""
    q = random.Random(seed)
    for k in range(n): a = q.uniform(a0, a1); u, v = dirv(a); d = q.uniform(r0, r1); x, z = S.x+u*d, S.z+v*d; g = float(ground(x, z)); boulder(w, x, g-.2, z, q.uniform(*s), seed*11+k, SPIRE)

# ---------------------------------------------------------------- the pass
CLINE = [(36, -42), (37.5, -43.5), (41.5, -48.5), (45.9, -52), (46.1, -57.5), (49.5, -62.5), (51.2, -66.5)]
ROCKFALL = (46, -54.75, 6.875)       # middle x, z and floor of the straight piece that holds the fallen rock
CRACK = [(-1.5, 2.625, .0625), (0, 2.4375, -.0625), (1.5, 2.6875, .125)]   # three slabs: z off the middle, half width, x off the middle
def pass_floor(z): return np.interp(-np.asarray(z), [42, 47, 52, 58, 62.5, 66.5], [8.5, 8.0, 6.875, 6.875, 4.9, 4.75])
def rockfall(w):
    lo, hi = (30, 2, -70), (58, 27, -44); X0 = np.arange(lo[0], hi[0], 14)
    for bx in X0:
        B = Brush((bx, 2, -70), (min(bx+14, hi[0]), 27, -44)); d, al = seg_dist(B.X, B.Z, CLINE); r, _ = seg_dist(B.X, B.Z, RIDGE); g = ground(B.X, B.Z); fl = pass_floor(B.Z)+(noise2(B.X, B.Z, .8, 5)-.5)*.12
        hh0 = hash2(np.floor(B.X/V), np.floor(B.Z/V), 3); n = cn(B, 2.4, 301)-.5; f = cn(B, .6, 302)-.5; st = np.floor((B.Y+n)/1.3); h = B.Y-fl; straight = (B.Z > -57.2)&(B.Z < -52.3)
        half = 2.75+np.clip(h-3.4, 0, 12)*.13+n*1.0+f*.4+(hash2(st, st*0, 8)-.5)*.5; half = np.maximum(half, 2.7); inz = smooth(8.8, 7.6, r)    # the canyon only through the ridge
        top = np.maximum(g, 17.5+2.6*(noise2(B.X, B.Z, 3.2, 303)-.3)+1.6*(noise2(B.X, B.Z, 1.1, 304)-.5)); band = (d < 6.6+n*1.2)&(r < 6.1+n*1.6)
        mass = band&(B.Y < top)&(h > -1.5); paint_rock(B, mass, 30, .16); cap = np.broadcast_to(mass, B.a.shape)&(B.Y > top-.2); B.paint(cap, np.broadcast_to(pal(noise2(B.X, B.Z, 1.2, 9), GRASS+[rock_moss]), B.a.shape))
        sh_ = np.clip(d-2.9-(n+.5)*.5, 0, 9)*.75+np.clip(d-4.5, 0, 9)*1.2; B.paint((d < 7)&(r > 4.5)&(B.Z > -63.5)&(B.Z < -45)&(h > sh_)&~np.broadcast_to(mass, B.a.shape), AIR); B.paint((d < 7)&(r > 4.5)&(B.Z > -63.5)&(B.Z < -45)&(h <= sh_)&(h > sh_-.2)&(B.Y < g)&~np.broadcast_to(mass, B.a.shape), np.broadcast_to(pal(noise2(B.X, B.Z, .8, 9)*.7+.3*hash2(np.floor(B.X/V), np.floor(B.Z/V), 3), [grass_c, dirt_a, rock_moss, grass_a, rock_a]), B.a.shape)); B.paint((road(B.X, B.Z) < ROAD_W+.2)&(r > 6)&(B.Z > -47)&(B.Z < -42)&(B.Y < g+.3)&(B.a != AIR)&(B.a > 0)&(h > -.4), np.broadcast_to(pal(hh0, PATH+[dirt_b]), B.a.shape)); cut = (d < half)&(h > 0)&((r < 9)|(h < 7)); B.paint(cut, AIR); bed = (d < half+.3)&(h <= 0)&(h > -.25); sh = hash2(np.floor(B.X/.42), np.floor(B.Z/.42), 9); hh = hash2(np.floor(B.X/V), np.floor(B.Z/V), 3); B.paint(bed&(r < 9.5), np.broadcast_to(np.where(sh > .78, np.where(hh > .5, stone_b, path_b), pal(hh, PATH+[path_c, dirt_b])), B.a.shape)); w.put(B.o, B.a)
    # the rockfall: the boxes a bomb empties hold only cracked rock and air; plain rock closes in around them
    cx, cz, y = ROCKFALL; H = 7.5
    B = Brush((cx-5, y-.5, cz-3), (cx+5, y+H+1.5, cz+3)); inb = np.zeros(B.a.shape, bool); side = np.zeros(B.a.shape, bool); f = cn(B, .5, 311)-.5
    for z, hw, ox in CRACK: zz = np.abs(B.Z-cz-z) < .75; inb |= np.broadcast_to(zz&(np.abs(B.X-cx-ox) < hw)&(B.Y > y), inb.shape); side |= np.broadcast_to(zz&(np.abs(B.X-cx-ox) >= hw)&(np.abs(B.X-cx-ox) < hw+1.8), side.shape)
    Q = Brush((cx-6, y-.5, cz-4.4), (cx+6, y+H+2.5, cz+4.4)); n = cn(Q, 1.7, 313)-.5; f2 = cn(Q, .5, 314)-.5; dz = np.maximum(np.abs(Q.Z-cz)-2.2, 0); e = np.abs(Q.X-cx)-2.75-dz**1.3*.75-dz*(n+.4)*1.5-f2*.4*np.minimum(dz*3, 1)
    paint_rock(Q, (e > 0)&(dz > 0)&(e < 1.7)&(Q.Y < y+H+.8+n*3-dz*1.2), 31, .1); Q.to(w)
    paint_rock(B, side&(B.Y < y+H+.8+(cn(B, 1.7, 313)-.5)*3), 31, .1); B.paint(np.broadcast_to(np.abs(B.Z-cz) < 2.25, B.a.shape)&(B.Y <= y), rock_b); B.paint(np.broadcast_to((np.abs(B.Z-cz) < 2.25)&(np.abs(B.X-cx) < 2.9), B.a.shape)&(B.Y <= y)&(B.Y > y-.2), np.broadcast_to(pal(hash2(np.floor(B.X/V/2), np.floor(B.Z/V/2), 4), PATH), B.a.shape)); B.paint(inb, AIR)
    r = random.Random(4); best = np.full(B.a.shape, 9.0, np.float32); who = np.zeros(B.a.shape, np.uint8)   # packed blocks: nearest of many centres
    C = [(cx+r.uniform(-2.9, 2.9), y+r.uniform(-.3, H-.2), cz+r.uniform(-2.2, 2.2)) for _ in range(70)]; s2 = np.full(B.a.shape, 9.0, np.float32)
    for k, c in enumerate(C): q = np.maximum(np.maximum(np.abs((B.X-c[0])*.95+(B.Y-c[1])*.3), np.abs((B.Y-c[1])*1.1-(B.Z-c[2])*.3)), np.abs((B.Z-c[2])+(B.X-c[0])*.25)); lt = q < best; s2 = np.where(lt, best, np.minimum(s2, q)); who[lt] = k; best = np.minimum(best, q)
    joint = s2-best; face = 2.25-np.abs(B.Z-cz); v = B.Y-y; hh = hash2(who, who*0, 9); low = np.interp(v, [0, 1.6, 2.4, 3.8, 4.6, 8], [0, .1, .42, .42, 0, 0]); prof = low+(.10+.30*hh)*np.where(v < 2, 1, .6)+.55*np.clip(best, 0, .8)**2+(cn(B, .5, 312)-.5)*.16; topy = y+H-1.2+1.1*hash2(who, who*0, 11)-.6*(np.abs(B.X-cx) < 1.2)-.5*best
    B.paint(inb&(B.Y < y+7.5)&(face > prof)&(B.Y < topy)&((joint > .1)|(face > prof+.42)), cracked_rock); w.put(B.o, B.a)
    q = random.Random(8)
    for k in range(9): s = 1 if k % 2 else -1; z = cz+s*q.uniform(3.6, 7.5); x = float(np.interp(-z, [-c[1] for c in CLINE], [c[0] for c in CLINE]))+q.choice((-1, 1))*q.uniform(1.5, 2.3); boulder(w, x, float(pass_floor(z))-.1, z, q.uniform(.25, .5), 400+k, [cracked_rock, rock_a, rock_c, dirt_b], .7)
def spur(w):
    """Closes the low shore under the lighthouse headland, or one could walk round the ridge by the gate."""
    P = [(30, -56), (32, -64), (30.5, -72), (31.5, -80), (28.5, -90)]
    for z0 in np.arange(-93, -55, 10):
        B = Brush((23.5, 0, z0), (38.5, 17, min(z0+10, -55))); d, al = seg_dist(B.X, B.Z, P); n = cn(B, 2.6, 320)-.5; f = cn(B, .7, 321)-.5; st = np.floor((B.Y+n*1.5)/1.6); top = 11.5+3.5*(noise2(B.X, B.Z, 3.5, 322)-.5)+1.4*(noise2(B.X, B.Z, 1, 323)-.5)
        m = (d < 2.3+n*1.6+f*.4+(hash2(st, st*0, 5)-.5)*.6+np.clip(4-B.Y+3, 0, 3)*.12)&(B.Y < top); paint_rock(B, m, 32, .2); B.paint(np.broadcast_to(m, B.a.shape)&(B.Y > top-.2), np.broadcast_to(pal(noise2(B.X, B.Z, 1.2, 9), GRASS+[rock_moss]), B.a.shape)); w.put(B.o, B.a)

# ---------------------------------------------------------------- the spires (positions, see the route at the end)
A = Spire(101.5, -114, [(5, 17.5), (11, 15.5), (18, 12.5), (27, 10.8), (36, 10.2), (42, 10.8), (45.5, 12.3), (48, 12.9)], (3.5, 0), 11, bend=1)       # the Vane's seat
C = Spire(99, -77, [(12, 7.2), (18, 6), (24, 5.2), (29, 5.0), (33, 5.4), (34.4, 4.2), (36, 2.9), (41, 1.9), (44, 2.3), (46.5, .8)], (4.6, -.3), 3, bend=1.8)             # the stair stone, with a pinnacle
P_ = Spire(91, -101, [(8, 4.6), (13, 3.4), (20, 2.7), (24, 3.2), (26.4, 3.7)], (.9, .2), 5)                                                  # the pillar between the bridges
M = Spire(70.5, -120, [(8, 14), (14, 12.5), (20, 10.6), (25, 10.2), (28, 10.4)], (1.0, 0), 8, rough=.8)                                     # mill rock
E_ = Spire(129.5, -121, [(6, 8.5), (14, 7), (26, 5.0), (36, 4.7), (43, 5.4), (48.2, 5.6)], (1.8, 0), 21)                                     # the last stone before the arena
D = Spire(118.5, -92, [(6, 6.6), (16, 5.2), (26, 3.9), (38, 3.2), (48, 2.3), (56, 1.8), (59, 2.4), (60.5, 3.2), (62, 3.0)], (7.6, -.6), 31, bend=1.9)       # the highest needle
I_ = Spire(144, -142, [(-9, 9.5), (0, 7.4), (6, 5.2), (12, 4.8), (16, 5.6), (18, 5.9)], (1.4, 0), 41)                                       # the island stone
G_ = Spire(146, -104, [(2, 7.5), (11, 5.4), (20, 3.9), (28, 4.3), (33, 5.3)], (2.6, 0), 51)
H_ = Spire(134, -79, [(8, 7), (15, 5.5), (26, 3.6), (36, 3.6), (42, 4.9)], (4.4, -.4), 61)
S_ = Spire(51, -111, [(-2, 7), (10, 5), (18, 3.2), (26, 2.4), (33, 1.7), (37, .7)], (5.5, 0), 71)                                             # a lone needle in the west
T_ = Spire(104, -139, [(4, 6.5), (12, 5), (24, 3.1), (34, 2.5), (40, 1.9), (43, .8)], (5.5, .5), 81)                                         # and one in the north
SPIRES_ = [A, C, P_, M, E_, D, I_, G_, H_, S_, T_]
PLACES = []; ROUTE = []
def place(kind, name, pos, yaw=0, **k): PLACES.append(dict(kind=kind, name=name, pos=tuple(round(float(q), 2) for q in pos), yaw=yaw, **k))
def go(*p): ROUTE.append(tuple(round(float(q), 2) for q in p))

# ---------------------------------------------------------------- the windmill
MILL = (69.6, 28.0, -121.0)
def windmill(w):
    x0, y0, z0 = MILL; H = 14.2
    lean = lambda y: x0+.035*(y-y0)
    B = Brush((x0-6, y0-.6, z0-6), (x0+6.4, y0+H+.2, z0+6)); v = B.Y-y0; d = np.hypot(B.X-lean(B.Y), B.Z-z0); a = np.arctan2(B.Z-z0, B.X-lean(B.Y)); R = 4.95-.095*np.clip(v, 0, 20)+.5*np.clip(1-v/1.2, 0, 1)**2
    row = np.floor(v/.4+.35*(noise2(a*4, v*0, 1, 5)-.5)); q = a*R/(.62+.35*hash2(row, row*0, 6))+hash2(row, row*0, 7)*7; n = hash2(row, np.floor(q), 8); j = np.minimum(np.minimum((v/.4) % 1, 1-(v/.4) % 1)*.4, np.minimum(q-np.floor(q), 1-q+np.floor(q))*.7)
    # the west wall is torn open from the first floor up, the crown is ragged
    da = np.abs((a-math.radians(248)+np.pi) % (2*np.pi)-np.pi); edge = 1.02*np.clip((v-3.2)/6, 0, 1)**.6+(noise2(a*3+9, v, .9, 12)-.5)*.34; hole = (v > 3.2)&(da < edge); crown = H-.9+1.3*noise2(np.cos(a)*3+4, np.sin(a)*3, 1, 15)-1.6*np.clip(1-da/1.7, 0, 1)
    wall = (d < R)&(d > R-.62)&~hole&(v < crown); B.paint(wall, np.broadcast_to(pal(np.clip(n*.85+.15*hash2(np.floor(a*60), np.floor(v/V), 3), 0, .999), [stone_b, stone_a, wind_b, stone_c, stone_a]), B.a.shape)); B.paint(wall&(j < .05), stone_gap); B.paint(wall&(j < .05)&(d > R-.07), 0); B.paint(wall&(n > .8)&(d > R-.07), 0); B.paint(wall&(noise2(a*5, v, 1.1, 17) > .55+.03*v), rock_moss)
    pl = noise2(a*4, v, 1.4, 18); B.paint(wall&(d > R-.13)&(j >= .05)&(pl > .66)&(v > 2.5), np.where(pl > .8, plaster_a, plaster_b)); B.paint((d < R-.55)&(v < 0)&(v > -.4), np.broadcast_to(pal(hash2(np.floor(B.X/.6), np.floor(B.Z/.7), 6), [stone_b, stone_a, path_c]), B.a.shape)); B.paint((d < R-.62)&(v > 0), AIR)
    def opening(ang, y, wd, hh, frame=True):
        da = (a-math.radians(ang)+np.pi) % (2*np.pi)-np.pi; s = np.abs(da)*R; ok = (np.abs(da) < .7)&(d > R-1)&(d < R+.3); t = v-y; hi = hh-(s/(wd/2))**2*wd*.22
        if frame: B.paint(ok&(d > R-.7)&(d < R+.08)&(s < wd/2+.2)&(t > (-.0 if y in (0, 10) else -.18))&(t < hi+.22), np.broadcast_to(np.where(np.floor((t+s)/.33) % 2 > 0, stone_c, wood_b), B.a.shape))
        B.paint(ok&(s < wd/2)&(t > 0)&(t < hi), AIR)
    opening(48, 0, 1.7, 2.7); opening(4, 10, 1.7, 2.6)
    for g, y in ((150, 1.6), (330, 1.9), (110, 6.3), (40, 6.4), (330, 6.2)): opening(g, y, .8, 1.3)
    w.put(B.o, B.a)
    # floors with a stairwell, stairs along the wall: 0 -> 5 -> 10
    for fy, w0, w1, seed in ((5, 104, 204, 1), (10, 246, 346, 2)):
        B = Brush((x0-5, y0+fy-.32, z0-5), (x0+5.4, y0+fy, z0+5)); cx = lean(y0+fy); d = np.hypot(B.X-cx, B.Z-z0); a = np.degrees(np.arctan2(B.Z-z0, B.X-cx)) % 360; R = 4.95-.095*fy-.55; rel = (a-w0) % 360; well = (rel < w1-w0)&(d > R-2.05); torn = (np.abs((a-275+180) % 360-180) < 24)&(d > R-.7-1.2*noise2(B.X, B.Z, .8, 3))&(fy == 5)
        k = np.floor(B.Z/.26); n = hash2(k, np.floor(B.X/2+hash2(k, k*0, 5)*3), seed+3); B.paint((d < R+.1)&~well&~torn&(B.Y > y0+fy-.14)&((B.Z/.26-k) > .1), np.broadcast_to(pal(n*.999, WOOD+[wood_wet]), B.a.shape)); B.paint((d < R+.1)&~well&(B.Y < y0+fy-.1)&(np.abs((B.X/1.5) % 1-.5) < .08), wood_dark); w.put(B.o, B.a)
        B = Brush((x0-5, y0+fy-5, z0-5), (x0+5.4, y0+fy+.1, z0+5)); d = np.hypot(B.X-lean(B.Y), B.Z-z0); a = np.degrees(np.arctan2(B.Z-z0, B.X-lean(B.Y))) % 360; s0 = w1-130; rel = (a-s0) % 360; T = (w1-s0); n = 20; k = np.floor(rel/T*n); F = y0+fy-5+(k+1)*.25; Rr = 4.95-.095*(B.Y-y0)-.55
        B.paint((rel < T)&(d < Rr+.05)&(d > Rr-1.85)&(B.Y < F)&(B.Y > F-.14), np.broadcast_to(pal(hash2(k, k*0, seed), WOOD), B.a.shape)); B.paint((rel < T)&(np.abs(d-Rr+1.76) < .07)&(B.Y < F-.1)&(B.Y > F-.42), wood_dark); B.paint((rel < T)&(np.abs(d-Rr+1.8) < .055)&(((rel/T*n) % 5) < .3)&(rel < T*.8)&(B.Y >= F)&(B.Y < F+.9), wood_b); w.put(B.o, B.a)
        STAIR.append((s0, w1, fy, Rr if np.ndim(Rr) == 0 else 4.95-.095*fy-.55-.75))
    # the works: post, great wheel, stones
    capsule(w, (x0, y0, z0), (x0+.4, y0+12.4, z0), .2, .17, wood_dark); B = Brush((x0-3, y0+7.4, z0-3), (x0+3.4, y0+8.6, z0+3)); cx = x0+.28; d = np.hypot(B.X-cx, B.Z-z0); a = np.arctan2(B.Z-z0, B.X-cx); tilt = y0+8+.05*(B.X-cx); m = np.abs(B.Y-tilt) < .13
    B.paint(m&(d < 1.75)&(d > 1.45)|m&(d < 1.9)&(d > 1.4)&(np.floor(a*14/np.pi*1.0) % 2 == 0)|m&(d < 1.5)&(np.minimum(np.abs(B.X-cx), np.abs(B.Z-z0)) < .11), wood_b); w.put(B.o, B.a)
    B = Brush((x0-2, y0+4.8, z0-1), (x0+2, y0+6, z0+1.6)); B.cyl(x0+.2, z0+.1, y0+5, y0+5.28, .95, stone_b); B.cyl(x0+.24, z0+.1, y0+5.34, y0+5.62, .9, stone_c); B.cyl(x0+.24, z0+.1, y0+5.3, y0+5.7, .22, wood_dark); w.put(B.o, B.a)
    for k, (a, r, y) in enumerate(((200, 3.4, 0), (222, 3.3, 0), (5, 3.4, 5), (75, 3.2, 5))): u, q = dirv(a); (barrel if k % 2 else crate)(w, lean(y0+y)+u*r, y0+y, z0+q*r, .85, seed=k)
    for k in range(4): a = 268+k*17; u, q = dirv(a); leaf_cluster(w, (x0+u*3.4, y0+.25, z0+q*3.4), .42, 900+k, [canvas_cream, plaster_b, canvas_cream], flat=.7, dens=.15)   # old flour sacks
    # the cap: bare rafters, half its boards gone
    Y = y0+H-.9; cx = lean(Y)
    for k in range(12):
        a = k*30+8; u, q = dirv(a)
        if k in (8, 9): continue
        e = .55 if k in (7, 10, 3) else 1; p = (cx+u*4.0, Y, z0+q*4.0); t = (cx+.5, Y+4.3, z0); capsule(w, p, tuple(p[i]+(t[i]-p[i])*e for i in range(3)), .12, .09, wood_dark)
    B = Brush((cx-4.8, Y-.3, z0-4.8), (cx+4.8, Y+4.8, z0+4.8)); f = np.clip((B.Y-Y)/4.4, 0, 1); d = np.hypot(B.X-cx-.5*f, B.Z-z0); a = np.arctan2(B.Z-z0, B.X-cx); ro = 4.55*(1-f)**.86+.12; row = np.floor((B.Y-Y)/.3); keep = noise2(a*2.4+3, B.Y, 1.7, 33)+.25*np.cos(a-.6)-.28*f; B.paint((d < ro+.06*((Y-B.Y)/.3 % 1))&(d > ro-.16)&(keep > .47)&(B.Y > Y-.2), np.broadcast_to(pal(hash2(row, np.floor(a*9+row*.5), 4), SLATE+[wood_wet]), B.a.shape)); w.put(B.o, B.a)
    # the sails, facing the village
    f = np.array(dirv(133)); s = np.array([f[1], -f[0]])*-1; hy = y0+12.4; hx, hz = lean(hy)+f[0]*5.0, z0+f[1]*5.0; capsule(w, (lean(hy)-f[0]*2.5, hy+.25, z0-f[1]*2.5), (hx+f[0]*.5, hy, hz+f[1]*.5), .3, .26, wood_dark); capsule(w, (hx-f[0]*.15, hy, hz-f[1]*.15), (hx+f[0]*.7, hy, hz+f[1]*.7), .5, .34, iron)
    o = (np.array((hx-11, hy-12, hz-11))/V).astype(int); box = np.zeros((352, 384, 352), np.uint8)
    for k, (ang, L, torn) in enumerate(((28, 11.3, .45), (118, 10.6, .62), (208, 6.2, .9), (298, 9.8, .55))):
        c, g = dirv(ang); al, ac = np.meshgrid(np.arange(-.3, L+.4, V*.45), np.arange(-.3, 2.45, V*.45), indexing='ij'); r = al/L; brk = L+.35*np.sin(ac*9+k)
        def lay(m, nn, mt):
            x = al[m]*c-ac[m]*g; v = al[m]*g+ac[m]*c; n = (.35+al*.02+ac*.10+nn)[m]; i = np.floor((hx+x*s[0]+n*f[0])/V).astype(int)-o[0]; j = np.floor((hy+v)/V).astype(int)-o[1]; l = np.floor((hz+x*s[1]+n*f[1])/V).astype(int)-o[2]; box[i, j, l] = np.broadcast_to(mt, al.shape)[m]
        fr = (al > 1.7)&(al < brk-.1)&(ac > 0)&(ac < 2.35); lost = hash2(np.floor(al/.85), np.floor(ac/.8), 40+k) < .16+torn*.12; bars = fr&~lost&((np.abs((al/.85) % 1-.5) < .12)|(np.abs((ac/.78) % 1-.02) < .13))
        cl = noise2(al+k*9, ac, 1.5, 50+k)*.75+.15*hash2(np.floor(al/V), np.floor(ac/V), 5); cloth = (al > 1.8)&(al < brk-.4)&(ac > .1)&(ac < 2.25)&(cl > torn)
        for e in (0, .04): lay(cloth, .09+.12*np.sin(al*1.1)+e, np.where(np.abs((al-3) % 3.2) < .5, canvas_red, canvas_cream))
        for e in (-.09, -.045, 0, .045, .09): lay(bars, e, wood_c)
        for e in np.arange(-.2, .21, .045): lay((al < brk)&(np.abs(ac) < .21-.08*np.clip(r, 0, 1)), e, wood_b)
    w.put(o, box)
    # the broken end of the third sail, dropped at the mill's foot
    e = (hx-1.5, y0+.3, hz+3.0); capsule(w, e, (e[0]-4.0, y0+.15, e[2]-3.2), .13, .1, wood_b)
    for k in range(5): t = .15+k*.19; X, Z = e[0]-4.0*t, e[2]-3.2*t; capsule(w, (X, y0+.25, Z), (X-.9, y0+.7-.1*k, Z+1.2), .06, .05, wood_c)
    # the balcony at the upper door
    B = Brush((x0+3, y0+8.6, z0-2.2), (x0+7.4, y0+10, z0+2.6)); u, q = B.X-x0-.35, B.Z-z0-.3; B.paint((np.hypot(u, q) > 3.7)&(u < 6.4)&(np.abs(q) < 1.7+.2*hash2(np.floor(B.X/.27), B.Z*0, 3))&(B.Y > y0+9.84)&((B.X/.27) % 1 > .12), np.broadcast_to(pal(hash2(np.floor(B.X/.27), B.Z*0, 8), WOOD), B.a.shape)); B.paint((np.hypot(u, q) > 3.7)&(u < 6.4)&(np.abs(np.abs(q)-1.2) < .1)&(B.Y < y0+9.85)&(B.Y > y0+9.6), wood_dark); w.put(B.o, B.a)
    for s_ in (-1.2, 1.2): capsule(w, (x0+6.3, y0+9.7, z0+.3+s_), (x0+4.6, y0+7.0, z0+.3+s_), .1, .1, wood_dark)
STAIR = []

# ---------------------------------------------------------------- the weather station: the arena
AX, AY, AZ = A.c(48)[0], 48.0, A.c(48)[1]; AR = 11.4; GATE_A = 22
def station(w):
    B = Brush((AX-14, AY-.6, AZ-14), (AX+14, AY, AZ+14)); d = np.hypot(B.X-AX, B.Z-AZ); a = np.arctan2(B.Z-AZ, B.X-AX); rg = np.floor(d/1.12); n = np.maximum(np.round(rg*5.2), 1); q = a/(2*np.pi)*n+hash2(rg, rg*0, 3); h = hash2(rg, np.floor(q) % n, 5); j = np.minimum(np.minimum(d/1.12-rg, 1-d/1.12+rg)*1.12, np.minimum(q-np.floor(q), 1-q+np.floor(q))*np.maximum(d, .5)*2*np.pi/n)
    m = d < AR+.5*noise2(np.cos(a)*5, np.sin(a)*5, 1, 4); c = pal(np.clip(h*.85+.15*hash2(np.floor(B.X/V), np.floor(B.Z/V), 2), 0, .999), [stone_b, stone_a, wind_b, stone_a, stone_c]); B.paint(m, np.broadcast_to(c, B.a.shape)); B.paint(m&(j < .05)&(B.Y > AY-.07), 0); B.paint(m&(j < .05)&(B.Y < AY-.06), rock_b)
    # a compass rose laid in slate, pale stone and brass
    for k, (R1, wd, ca, cb) in enumerate(((5.0, .30, slate_c, slate_b), (7.8, .34, stone_c, slate_c))):
        for i in range(4): t = a-(i*90+(45 if k == 0 else 0))*D2R; al = d*np.cos(t); ac = d*np.sin(t); w_ = wd*3.2*np.clip(1-al/R1, 0, 1)*np.clip(al/.9, 0, 1); s = (al > 0)&(np.abs(ac) < w_); B.paint(m&s&(B.Y > AY-.2), np.broadcast_to(np.where(ac > 0, ca, cb), B.a.shape))
    for r_ in (5.35, 8.6): B.paint(m&(np.abs(d-r_) < .07)&(B.Y > AY-.2)&(hash2(np.floor(a*12), a*0, 6) > .12), brass)
    B.paint(m&(d < .75)&(B.Y > AY-.2), brass); B.paint(m&(d < .55)&(B.Y > AY-.2), rust); mo = noise2(B.X, B.Z, 1.7, 21); B.paint(m&(B.Y > AY-.07)&(mo+.03*d > .86), np.broadcast_to(np.where(h > .5, grass_a, rock_moss), B.a.shape)); w.put(B.o, B.a)
    # the wall: low and broken, one side still tall with windows
    B = Brush((AX-13, AY-.3, AZ-13), (AX+13, AY+7.5, AZ+13)); v = B.Y-AY; dx, dz = B.X-AX, B.Z-AZ; d = np.hypot(dx, dz); a = np.degrees(np.arctan2(dz, dx)) % 360; ra = (a*D2R); tall = smooth(172, 196, a)*smooth(292, 262, a); n1 = noise2(np.cos(ra)*6+3, np.sin(ra)*6, 1, 31); n2 = noise2(np.cos(ra)*18, np.sin(ra)*18, 1, 32)
    top = .35+1.35*n1+.5*n2+tall*(3.4+2.2*np.sin((a-190)/26)); top = np.round(top/.4)*.4
    for g, wd in ((GATE_A, 13), (-32, 15), (128, 15), (75, 7), (165, 6)): top = np.where(np.abs((a-g+180) % 360-180) < wd, np.minimum(top, .0), top)
    rw = np.floor(v/.4); q = ra*AR/(.62+.3*hash2(rw, rw*0, 33))+hash2(rw, rw*0, 34)*9; h = hash2(rw, np.floor(q), 35); j = np.minimum(np.minimum((v/.4) % 1, 1-(v/.4) % 1)*.4, np.minimum(q-np.floor(q), 1-q+np.floor(q))*.7); s = np.abs(d-10.95) < .42; t = v < top-(h > .72)*.4*(v > top-.42)
    da = np.abs(((a-196) % 22)-11)*D2R*AR; win = (tall > .75)&(da < .62)&(v > 1.5)&(v < 3.3-da**2*1.0); m = s&t&(v > -.3)&~win; B.paint(m, np.broadcast_to(pal(np.clip(h*.85+.15*hash2(np.floor(q*9), np.floor(v/V), 2), 0, .999), [stone_b, stone_a, wind_b, stone_c, wind_c]), B.a.shape)); B.paint(m&(j < .05), stone_gap); B.paint(m&(j < .05)&(np.abs(d-10.95) > .36), 0); B.paint(m&(noise2(ra*AR, v, 1.0, 36) > .7+.02*v), rock_moss)
    B.paint((np.abs(d-10.95) < .52)&(tall > .7)&(np.abs(v-3.75) < .13)&(top > 3.9), stone_c); w.put(B.o, B.a)
    # what is left of its iron dome
    for ang, reach in ((187, .42), (209, .95), (231, 1.0), (253, .7), (275, .36)):
        u, q = dirv(ang); P = []
        for t in np.linspace(0, reach, 12): e = t*1.35; P.append((AX+u*10.8*math.cos(e)+.2*t, AY+3.6+8.0*math.sin(e), AZ+q*10.8*math.cos(e)))
        for i, (p, k) in enumerate(zip(P, P[1:])): capsule(w, p, k, .17, .16, iron if (i+int(ang)) % 4 else rust)
    for t in (.3, .62):
        P = [];
        for ang in np.linspace(205, 256 if t < .5 else 236, 11): e = t*1.35; u, q = dirv(ang); P.append((AX+u*10.8*math.cos(e), AY+3.6+8*math.sin(e), AZ+q*10.8*math.cos(e)))
        for p, k in zip(P, P[1:]): capsule(w, p, k, .09, .09, rust)
    # instruments: a fallen wind cup mast, a cracked brass sphere of rings, the stump the Vane broke off from
    u, q = dirv(100); X, Z = AX+u*9.4, AZ+q*9.4; capsule(w, (X-1.8, AY+.15, Z+.1), (X+1.9, AY+.75, Z+.25), .09, .07, iron)
    for k in range(3): c, g = dirv(k*120+20); capsule(w, (X+1.9, AY+.75, Z+.25), (X+1.9+.1, AY+.75+c*.62, Z+.25+g*.62), .04, .04, iron); B = Brush((X+1.5, AY-.2, Z-1), (X+2.5, AY+1.8, Z+1.4)); B.ball((X+2.0, AY+.75+c*.68, Z+.25+g*.68), .2, brass); w.put(B.o, B.a)
    u, q = dirv(315); X, Z = AX+u*9.3, AZ+q*9.3; stone_block(w, X-.45, Z-.45, X+.45, Z+.45, AY, .9, .1, 7); 
    for tx, tz in ((.0, .0), (.9, .3), (.3, 1.2)):
        P = [(X+.62*math.cos(t), AY+1.55+.62*math.sin(t)*math.cos(tx), Z+.62*math.sin(t)*math.sin(tx)+.2*tz*math.cos(t)) for t in np.linspace(0, 6.283*(.8 if tx else 1), 15)]
        for p, k in zip(P, P[1:]): capsule(w, p, k, .045, .045, brass)
    # the pedestal of the Gale flame, sheltered under the tall wall
    X, Z = PED; B = Brush((X-1.6, AY-.1, Z-1.6), (X+1.6, AY+1.6, Z+1.6)); d = np.hypot(B.X-X, B.Z-Z); a = np.arctan2(B.Z-Z, B.X-X); v = B.Y-AY; h = np.broadcast_to(hash2(np.floor(a*3), np.floor(v/.22), 9), B.a.shape); R = np.where(v < .2, 1.35, np.where(v < .4, 1.05, np.where(v < .95, .42+.1*np.cos(a*6), .72))); m = (d < R)&(v < 1.15); B.paint(m, pal(h, [stone_a, stone_c, wind_c])); B.paint(m&(v > .95)&(v < 1.02), brass); B.paint((d < .5)&(v > 1.05), 0); B.paint((d < .45)&(v > 1.0)&(v < 1.08), brass); w.put(B.o, B.a)
PED = (round(AX+dirv(229)[0]*7.6, 2), round(AZ+dirv(229)[1]*7.6, 2))

# ---------------------------------------------------------------- the lot
def build(w):
    PLACES.clear(); ROUTE.clear(); STAIR.clear(); T = time.time(); tick = lambda n: print(f'  cliffs {time.time()-T:5.1f}s {n}', flush=True)
    rockfall(w); spur(w); tick('pass')
    for s in SPIRES_: s.build(w)
    tick('spires')
    # stone arches in the skyline
    arch(w, C.at(-25, 37.5, 1.5)+(0,) and (C.at(-25, 38, 1.2)[0], 38.5, C.at(-25, 38, 1.2)[1]), (D.at(155, 42, 1.0)[0], 43.5, D.at(155, 42, 1.0)[1]), 1.0, 2.6, 1.5, 6.5, 91, flare=1.1)
    arch(w, (62.5, 17.5, -88.5), (73.5, 17.2, -80.5), 1.5, 2.4, 1.7, 9.5, 92, flare=1.5)      # the door to Windspire, over the road
    tick('arches')
    # ---- part 1: ledges, bridges, stairs
    s0 = ((50.4, 4.25, -64.8), (61, 15.6, -75.2)); stair(w, *s0, 3.4, 6)      # the road climbs too steeply here
    s1 = ((88.3, 14.5, -92.6), (90.8, 18, -85.6)); stair(w, *s1, 3.2, 1); s2 = ((78.5, 11, -100.8), (82.3, 14.5, -94.6)); stair(w, *s2, 2.8, 2); s3 = ((112.6, 11, -99.8), (107.2, 14.5, -94.8)); stair(w, *s3, 2.8, 3)
    LC = C.ledge(w, 205, -118, 18, 26.5, 2.7, 1.3, gaps=[(.42, .465)]); rail(w, LC, 1, flags=True)
    # landing for the first bridge
    a = LC(.985, .86); b = P_.at(68, 26.4, 3.0); b1 = bridge(w, a, (b[0], 26.4, b[1]), 1.3, 2.0, 1)
    c = P_.at(218, 26.4, 3.0); e = M.at(34, 28, 9.7); b2 = bridge(w, (c[0], 26.4, c[1]), (e[0], 28, e[1]), 1.4, 2.0, 2, holes=[(.46, .53)])
    windmill(w); tick('mill')
    LA = A.ledge(w, 176, 352, 38, 43.5, 3.0, 1.2, gaps=[(.52, .565)], flat=.09); rail(w, LA, 3, t0=.12, t1=.93, flags=True)
    d = LA(.03, .8); m1 = (MILL[0]+6.6, 38, MILL[2]+.3); b3 = bridge(w, m1, (d[0], 38, d[2]), 1.1, 2.6, 3, miss=.03)
    LE = E_.ledge(w, 186, -120, 43.5, 48.0, 2.7, 1.2, gaps=[(.55, .60)]); rail(w, LE, 5, t0=.1, t1=.9)
    f1, f2 = LA(.965, .75), LE(.03, .75); ar = arch(w, f1, f2, 1.5, .0, 1.0, 5, 93, path=True, flare=.8)
    # last bridge, to the arena's gate
    g = E_.at(142, 48.2, 4.9); u, q = dirv(GATE_A); b4 = bridge(w, (g[0], 48.2, g[1]), (AX+u*12.3, 48, AZ+q*12.3), .9, 2.4, 4)
    # a balcony ledge on the Vane's seat for the spitters, above the first bridges
    LS = A.ledge(w, 120, 168, 31, 31, 2.8, 1.3); rail(w, LS, 8, miss=.5)
    tick('paths'); station(w); tick('station')
    # E_: the top is a small camp of the station's keepers; its spiral comes out on the north side
    dress(w, LC, LA, LE, b1, b2, b3, b4); tick('dressing')
    places(LC, LA, LE, LS, b1, b2, b3, b4, ar, s1, s2, s3, m1); tick('places')
def dress(w, LC, LA, LE, b1, b2, b3, b4):
    r = random.Random(77); gy = lambda x, z: float(ground(x, z))
    for S, n, r0, r1 in ((A, 26, 14.5, 19), (C, 9, 6.5, 9), (P_, 7, 4, 6), (M, 16, 12.5, 16), (E_, 12, 7.5, 10), (D, 10, 5.5, 8.5), (G_, 8, 6, 9), (H_, 9, 6, 9), (T_, 8, 5, 8)):
        q = random.Random(int(S.x))
        for k in range(n):
            u, v = dirv(q.uniform(0, 360)); e = q.uniform(r0, r1); x, z = S.x+u*e, S.z+v*e
            if any(math.hypot(x-a, z-b) < 3.4 for a, b in KEEP): continue
            boulder(w, x, gy(x, z)-.25, z, q.uniform(.5, 1.9), int(S.x)*13+k, SPIRE)
    # pines
    for x, z, h in ((79, -83, 6), (72, -92.5, 5), (95.5, -96, 5.5), (87, -80, 7), (108, -84, 6), (84.5, -75, 7), (66, -73.5, 5.5), (77, -72, 6.5), (68, -99, 6), (116, -99, 5), (112, -73, 7), (128, -103, 5.5), (92, -68, 7.5), (58, -84, 5), (100, -65, 6)): windpine(w, x, gy(x, z), z, h, int(x*3+z), r.uniform(.45, .7))
    for S, y, L in ((M, 28, ((250, 9.3, 5), (120, 9.2, 3.6), (300, 9.2, 4.2), (75, 9.4, 3))), (A, 48, ((150, 12.3, 2.6), (300, 12.4, 3.0))), (E_, 48.2, ((60, 4.6, 3.2),)), (P_, 26.4, ((330, 2.9, 2.8),)), (I_, 18, ((215, 5.1, 3.6), (330, 5.2, 2.6))), (G_, 33, ((100, 4.4, 3.4),)), (H_, 42, ((190, 4.2, 2.8),)), (S_, 35, ((20, .6, 2.4),)), (T_, 41, ((20, .8, 2.4),)), (C, 36, ((120, 2.6, 2.6),))):
        for a, d, h in L: x, z = S.at(a, y, d); windpine(w, x, y-.15, z, h, int(a+y), .75)
    # prayer flags strung between the stones
    def top(S, a, y, d): x, z = S.at(a, y, d); return x, z
    def pole(x, y, z, h): capsule(w, (x, y-.4, z), (x+.15, y+h, z), .1, .07, wood_b); return (x+.15, y+h-.1, z)
    p = pole(*(lambda q: (q[0], 26.4, q[1]))(P_.at(300, 26.4, 2.9)), 3.4); q = C.at(230, 33, 4.9); flagline(w, p, (q[0], 34, q[1]), 3.0, 1, .42, .8)
    q = pole(80, 14.5, -88.6, 3.2); s = pole(86.5, 14.5, -96.4, 3.4); flagline(w, q, s, .9, 2); q2 = pole(78.8, 14.5, -94, 3); flagline(w, q, q2, .5, 3)
    a = A.at(140, 48, 12.4); flagline(w, (a[0], 48.4, a[1]), (p[0], p[1], p[2]), 6.0, 4, .48, 1.0)
    e = E_.at(20, 48.2, 4.8); p2 = pole(e[0], 48.2, e[1], 3.6); e = E_.at(255, 48.2, 4.6); p3 = pole(e[0], 48.2, e[1], 3.2); flagline(w, p2, p3, .8, 5)
    for x, y, z, h, s in ((*E_.at(100, 48.2, 4.9)[:1], 48.2, E_.at(100, 48.2, 4.9)[1], 5, 1), (MILL[0]+7.6, 28, MILL[2]-5.6, 5.0, 2), (*A.at(35, 48, 12.6)[:1], 48, A.at(35, 48, 12.6)[1], 4.6, 3), (*A.at(9, 48, 12.6)[:1], 48, A.at(9, 48, 12.6)[1], 4.6, 4), (70.5, gy(70.5, -86.8), -86.8, 4.2, 5)): flagpole(w, x, y, z, h, s, [canvas_red, canvas_blue, flag_y][s % 3])
    # chimes, cairns, nests
    for S, a, y, d, k in ((P_, 140, 26.4, 3.0, 1), (M, 60, 28, 9.4, 2), (E_, 180, 48.2, 4.6, 3), (G_, 200, 33, 4.3, 4), (D, 200, 62, 2.2, 5)): x, z = S.at(a, y, d); chime(w, x, y, z, 2.5, k, a)
    chime(w, 80.5, 14.5, -96, 2.7, 6, 20); 
    for x, z, s in ((86.6, -88.9, .55), (76.5, -83.2, .5), (58.5, -70.8, .45), (92.8, -84.5, .5), (105, -91, .4)): cairn(w, x, gy(x, z), z, s, int(x))
    for S, a, y, d, s in ((C, 40, 36.6, 1.6, .7), (H_, 300, 42, 3.4, .75), (E_, 300, 48.2, 4.2, .6), (S_, 0, 35.2, .1, .6), (G_, 330, 33, 4.0, .7), (I_, 20, 18, 4.9, .8)): x, z = S.at(a, y, d); nest(w, x, y-.05, z, s, int(a))
    x, z = D.at(20, 62, .9); nest(w, x, 61.95, z, 1.25, 7, 0)     # the heart lies in the great nest
    # the climbers' old camp in the clearing: a torn tent, a ring of stones, crates
    tx, ty, tz = 82.2, 14.5, -97.0-.0
    for k, (x, z) in enumerate(((96.5, -91.2), (97.5, -90.4))): crate(w, x, 14.5, z, .75, k)
    barrel(w, 95.6, 14.5, -90.2, .9, 3)
    B = Brush((97.6, 14.3, -95.6), (102.2, 17, -91.4)); u = B.X-99.9; v = np.abs(B.Z+93.5); hh = 2.1-.25*np.sin((u+2)*1.2)*.5; rag = hash2(np.floor(B.X/.3), np.floor(B.Y/.3), 5) > .12; m = (np.abs(u) < 1.9)&(np.abs(B.Y-14.5-hh+v*1.25) < .09)&(v < 1.75); B.paint(m&rag, np.where(np.floor(u/.6) % 3 == 0, canvas_blue, canvas_cream)); w.put(B.o, B.a)
    for u in (-1.9, 1.9): capsule(w, (99.9+u, 14.2, -93.5), (99.9+u, 16.8, -93.5), .07, .06, wood_b)
    for k in range(9): a = k*.7; boulder(w, 94.6+math.cos(a)*.62, 14.45, -93.8+math.sin(a)*.62, .2, k, STONE)
    B = Brush((93.6, 14.3, -94.8), (95.6, 14.8, -92.8)); B.ball((94.6, 14.45, -93.8), .5, wood_dark, (1, .35, 1)); w.put(B.o, B.a)
    # the keepers' last camp on the stone before the arena: a broken shelter, a spyglass that still points at the light
    x, z = E_.c(48.2); y = 48.15
    for k in range(13): a = 235+k*9.5; u, q = dirv(a); hh = .9-.55*abs(k-5)/6+.25*hash2(k, 3); boulder(w, x+u*3.9, y-.05, z+q*3.9, .42, 700+k, STONE, .8); boulder(w, x+u*3.95, y+.38, z+q*3.95, .36*hh+.1, 730+k, STONE, .8)
    crate(w, x+1.9, y, z-2.9, .7, 5); barrel(w, x+2.8, y, z-3.1+.9, .8, 6); a = E_.at(150, 48.2, 3.9); c = (a[0]-.7, y+1.75, a[1]+.62)
    for k in range(3): u, q = dirv(k*120+30); capsule(w, (a[0]+u*.55, y-.1, a[1]+q*.55), (a[0], y+1.4, a[1]), .05, .05, wood_b)
    capsule(w, (a[0]+.45, y+1.38, a[1]-.4), c, .09, .13, brass); capsule(w, (a[0]-.4, y+1.62, a[1]+.36), (a[0]-.5, y+1.66, a[1]+.45), .16, .16, iron)
    ups = [(q[0], q[2], 2.9) for q in UP.values()]
    for S, y, r_, sd in ((M, 28, 10, 14), (E_, 48.2, 5.4, 2), (P_, 26.4, 3.5, 4), (I_, 18, 5.6, 6), (G_, 33, 5, 8), (H_, 42, 4.7, 10), (C, 34.6, 4.6, 12)): tufts(w, S, y, r_, sd, keep=ups+[(MILL[0], MILL[2], 5.4)])
    # updrafts, the feathers' places
    for n, (x, y, z, t) in UP.items(): updraft_mark(w, x, y, z, int(x))
UP = {'clearing': (108.5, 14.5, -90.5, 54), 'island': (I_.c(18)[0]-.6, 18, I_.c(18)[1]+1.4, 52), 'hermit': (G_.c(33)[0]-.3, 33, G_.c(33)[1]+.6, 58), 'needle': (H_.c(42)[0]+.3, 42, H_.c(42)[1]-.2, 72)}
KEEP = [(88.3, -92.6), (89.5, -89), (90.8, -85.6), (93, -80), (92.5, -76), (78.5, -100.8), (80.4, -97.5), (82.3, -94.6), (112.6, -99.8), (110, -97), (107.2, -94.8), (108.5, -90.5), (84, -92), (94.5, -84)]
def places(LC, LA, LE, LS, b1, b2, b3, b4, ar, s1, s2, s3, m1):
    P = place; gy = lambda x, z: float(ground(x, z)); on = lambda x, z: (x, gy(x, z), z)
    # the pass
    P('lamp', 'pass_lamp', on(34.5, -43.6), 0); P('sign', 'pass_sign', on(38.6, -42.0), 200, text='WINDSPIRE. The mountain fell on the road. Come back with thunder.')
    cx, cz, y = ROCKFALL
    for i, (z, hw, ox) in enumerate(CRACK): PLACES.append(dict(kind='crack', name=f'pass_{i+1}', pos=(cx+ox, y+3.75, cz+z), size=(hw*2, 7.5, 1.5)))
    P('glimmers', 'road_trail', on(56, -71.4), points=[tuple(round(q, 2) for q in (x, gy(x, z)+1, z)) for x, z in ((56, -71.4), (60, -74.5), (64, -77.8), (68, -80.8), (72, -84))])
    P('enemy', 'road_gloomlings', on(66, -79.3), 140, what='gloomling', count=2); P('chest', 'shore_chest', on(38.5, -72.5), 0, item='glimmers', amount=25)
    # the clearing
    P('lamp', 'clearing_lamp', (85.6, 14.5, -94.0), 0); P('sign', 'clearing_sign', (86.9, 14.5, -91.0), 180, text='To the weather station: up. Hold the rope. Mind the third board.'); P('enemy', 'clearing_gloomlings', (94, 14.5, -91.5), 180, what='gloomling', count=3)
    P('chest', 'south_shelf_chest', on(83, -64.5), 90, item='glimmers', amount=30)
    P('glimmers', 'stair_trail', LC(.1), points=[tuple(round(q, 2) for q in (lambda p: (p[0], p[1]+1, p[2]))(LC(t))) for t in (.12, .24, .36, .443, .55, .68, .82)])
    P('lamp', 'stair_stone_lamp', LC(.9, .3), 0); P('enemy', 'far_ledge_spitter', LS(.5), 110, what='spitter', count=1)
    P('enemy', 'mill_gloomlings', (77, 28, -124.5), 45, what='gloomling', count=3); P('lamp', 'mill_lamp', (75.6, 28, -113.8), 0); a = STAIR[0]
    P('chest', 'mill_chest', (MILL[0]+dirv(345)[0]*2.9, 28, MILL[2]+dirv(345)[1]*2.9), 165, item='oil'); P('enemy', 'mill_spitter', (MILL[0]+2.2, 33, MILL[2]+1.6), 200, what='spitter', count=1)
    P('sign', 'mill_sign', (74.8, 28, -116.0), 45, text='Closed for wind.')
    P('enemy', 'bridge_husk', b3(.5), 180, what='husk', count=1)
    P('lamp', 'ledge_lamp', LA(.1, .3), 0); P('enemy', 'ledge_gloomlings', LA(.38), 200, what='gloomling', count=2); P('enemy', 'ledge_spitter', LE(.12, .5), 180, what='spitter', count=1); P('glimmers', 'ledge_trail', LA(.45), points=[tuple(round(q, 2) for q in (lambda p: (p[0], p[1]+(1.6 if .5 < t < .6 else 1), p[2]))(LA(t))) for t in (.2, .35, .48, .543, .62, .75, .88)])
    ex, ez = E_.c(48.2); P('enemy', 'last_stone_gloomlings', LE(.75), 90, what='gloomling', count=2); P('lamp', 'arena_lamp', (ex+.6, 48.2, ez+1.0), 0); P('chest', 'last_stone_chest', (ex+2.6, 48.2, ez-1.6), 160, item='oil')
    # the arena
    P('boss_arena', 'vane_arena', (AX, 48, AZ), GATE_A, radius=10.2, what='vane', gate=tuple(round(q, 2) for q in b4(.97)), top=62); P('flame', 'gale_flame', (PED[0], 49.1, PED[1]), 45, what='gale')
    # ---- part 2: with the Gale flame
    for n, (x, y, z, t) in UP.items(): P('updraft', f'updraft_{n}', (x, y, z), radius=2.5, top=t)
    a = np.array((AX+dirv(-32)[0]*13.5, 49.5, AZ+dirv(-32)[1]*13.5)); b = np.array((UP['island'][0], 20.5, UP['island'][2])); h = b-a; yw = math.atan2(h[2], h[0])
    for k, t in enumerate((.14, .36, .58, .8)): c = a+h*t; P('glimmers', f'glide_ring_{k+1}', c, math.degrees(yw), ring=1.6, points=[(round(c[0]-math.sin(yw)*1.6*math.cos(q), 2), round(c[1]+1.6*math.sin(q), 2), round(c[2]+math.cos(yw)*1.6*math.cos(q), 2)) for q in np.arange(6)*math.pi/3])
    ix, iz = I_.c(18); P('chest', 'island_chest', (ix+2.6, 18, iz-2.6), 160, item='glimmers', amount=60); P('sign', 'updraft_sign', (ix-3.2, 18, iz+3.4), 0, text='Where the pale grass bends upward, open your coat.')
    gx, gz = G_.c(33); P('chest', 'hermit_chest', (gx+2.8, 33, gz-2.4), 180, item='page', text='The Vane was never wicked. It only ever pointed at what was coming.'); P('enemy', 'needle_spitter', (H_.at(60, 42, 3.4)[0], 42, H_.at(60, 42, 3.4)[1]), 180, what='spitter', count=1)
    hx, hz = H_.c(42); P('chest', 'needle_chest', (hx+3.0, 42, hz+.8), 180, item='oil'); dx, dz = D.at(20, 62, .9); P('chest', 'nest_heart', (dx, 62.1, dz), 160, item='heart', look='nest')
    for n, (p, q) in dict(a=(UP['island'], UP['hermit']), b=(UP['hermit'], UP['needle'])).items(): P('glimmers', f'updraft_trail_{n}', (p[0], p[1]+6, p[2]), points=[(round(p[0], 2), p[1]+8, round(p[2], 2)), (round(p[0], 2), p[1]+18, round(p[2], 2))]+[tuple(round(p[i]+(q[i]-p[i])*t if i != 1 else p[3]-3+(q[1]+4-p[3]+3)*t, 2) for i in range(3)) for t in (.25, .5, .75)])
    P('glimmers', 'glide_home', (100, 55, -70), points=[tuple(round(125+(6-125)*t, 2) if i == 0 else round(60+(16-60)*t, 2) if i == 1 else round(-92+(14+92)*t, 2) for i in range(3)) for t in (.12, .26, .4, .54, .68, .82)])
    # falls: high ones are caught and put back on the last safe ledge
    def back(n, lo, hi, to): PLACES.append(dict(kind='fall_back', name=n, pos=tuple((lo[i]+hi[i])/2 for i in range(3)), size=tuple(hi[i]-lo[i] for i in range(3)), to=tuple(round(float(q), 2) for q in to)))
    back('fall_stair_gap', (100.4, 17.3, -74.9), (102.8, 19.1, -71.5), LC(.36))      # the slot under the gap in the stair: nobody climbs out of it
    # (thin layers in the air, 4 m over the shelves: only someone who falls from high up passes them, never a walker below)
    stone = (ex+.6, 48.2, ez+2.0)
    back('fall_mill_bridge', (81.5, 22, -131), (93, 25, -113.5), m1); back('fall_mill_west', (52, 22, -140), (81.5, 25, -131.5), (75.6, 28, -115.2)); back('fall_ledge', (93, 22, -150), (118, 25, -128.5), LA(.1)); back('fall_ledge_east', (118, 22, -150), (136.5, 25, -112), LA(.9))
    back('fall_ledge_foot', (93, 22, -128.5), (118, 25, -121), LA(.1))      # the shelf under the ledge road: no way off it
    back('fall_arena_foot', (97.5, 22, -121), (118, 25, -110), stone)
    back('fall_arena_south', (97.5, 22, -110), (125, 25, -95), stone); back('fall_arena_west', (92, 22, -113.5), (97.5, 25, -103), stone)
    # sounds and pictures
    for n, p, r_ in (('wind_arena', (AX, 50, AZ), 40), ('wind_mill', (70, 32, -112), 30), ('wind_clearing', (88, 17, -92), 30), ('wind_needle', (125, 60, -92), 40), ('wind_pass', (46, 10, -54), 18)): P('sound', n, p, what='wind', radius=r_)
    for n, p in (('creak_mill', (MILL[0], 38, MILL[2])), ('creak_bridge_1', b1(.5)), ('creak_bridge_2', b2(.5)), ('creak_bridge_3', b3(.5)), ('creak_bridge_4', b4(.5))): P('sound', n, p, what='creak', radius=14)
    P('sound', 'sea_island', (ix, 2, iz), what='sea', radius=40)
    P('view', 'windspire', (62, 24, -66), look=(100, 34, -112)); P('view', 'from_the_crossroads', (0, 12, 18), look=(100, 40, -100)); P('view', 'arena', (AX+17, 58, AZ+17), look=(AX-2, 49, AZ-2)); P('view', 'pass', (39, 11, -43), look=(46, 9, -54))
    for q in (on(36, -42), (45.9, 6.9, -51), (46.1, 6.9, -58.5), (50.2, 4.3, -64.3), (55.7, 10, -70), on(62, -76), on(72, -84), (85, 14.5, -92.5), (88.3, 14.5, -92.6), (90.8, 18, -85.0), LC(.03), LC(.25), LC(.4), LC(.49), LC(.7), LC(.97), b1(.5), b1(1), (P_.c(26.4)[0], 26.4, P_.c(26.4)[1]), b2(0), b2(.44), b2(.56), b2(1), (75.5, 28, -115), (MILL[0]+3.9, 28, MILL[2]+4.3), (MILL[0]+1, 28, MILL[2]+1.4)): go(*q)
    for a0, a1, fy, rr in STAIR:
        if fy == 5: go(*(lambda u: (MILL[0]+.035*(fy-5)+u[0]*2.2, 28+fy-5, MILL[2]+u[1]*2.2))(dirv(a0-12)))
        go(*(lambda u: (MILL[0]+.035*fy+u[0]*(2.6 if fy == 5 else 2.1), 28+fy, MILL[2]+u[1]*(2.6 if fy == 5 else 2.1)))(dirv(a1+10)))
    for q in (m1, b3(.5), b3(1), LA(.1), LA(.3), LA(.5), LA(.59), LA(.8), LA(.95), ar(.5), LE(.05), LE(.3), LE(.53), LE(.625), LE(.85), LE(.98), (ex, 48.2, ez), b4(0), b4(.5), b4(1), (AX, 48, AZ)): go(*q)

def check(w):
    """The crack boxes may hold only cracked rock and air."""
    for q in PLACES:
        if q['kind'] != 'crack': continue
        lo = [round((q['pos'][i]-q['size'][i]/2)/V) for i in range(3)]; n = [round(v/V) for v in q['size']]; B = np.zeros(n, np.uint8)
        for (i, j, k), c in w.c.items():
            b = np.array((i*CX, j*CY, k*CZ)); a = np.maximum(lo, b); e = np.minimum(np.array(lo)+n, b+[CX, CY, CZ])
            if (a < e).all(): B[tuple(slice(p-l, r-l) for p, r, l in zip(a, e, lo))] = c[tuple(slice(p-l, r-l) for p, r, l in zip(a, e, b))]
        ids = set(np.unique(B).tolist()); assert ids <= {AIR, cracked_rock}, (q['name'], ids)

if __name__ == '__main__':
    w = World(); build(w); check(w); w.save(os.path.dirname(os.path.abspath(__file__))+'/../out/cliffs.pkl')
    json.dump(dict(places=PLACES, route=ROUTE), open('/tmp/ember-cliffs-places.json', 'w'), indent=1, default=float)
