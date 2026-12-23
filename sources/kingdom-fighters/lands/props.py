"""Pieces of the lands: each function paints one thing round (0, 0, 0), front to the south. `piece` turns it into an array to lay down many times."""
import math, random
from canvas import *
from mats import *
def piece(fn, *a, **k):
    w = World(); fn(w, *a, **k); ks = list(w.c); lo = np.min(ks, 0); hi = np.max(ks, 0)+1; A = np.zeros((hi-lo)*[CX, CY, CZ], np.uint8)
    for q, v in w.c.items(): i, j, l = (np.array(q)-lo)*[CX, CY, CZ]; A[i:i+CX, j:j+CY, l:l+CZ] = v
    o = lo*[CX, CY, CZ]; nz = [np.flatnonzero(A.any(axis=tuple(b for b in range(3) if b != x))) for x in range(3)]; s = tuple(slice(n[0], n[-1]+1) for n in nz)
    A = A[s].copy()
    return A, o+[n[0] for n in nz]
def turn(p, q):
    """A piece turned q quarters round its own origin."""
    a, o = p
    for _ in range(q % 4): a = np.rot90(a, 1, (0, 2)); o = np.array([o[2], o[1], -(o[0]+a.shape[2])])
    return a, o
def pick(r, ids): return ids[r.randrange(len(ids))]
def bar(w, a, b, r0, m, r1=None): capsule(w, a, b, r0, r0 if r1 is None else r1, m)
def blob(w, c, s, ids, seed=0, flat=.7):
    B = Brush((c[0]-s, c[1]-s*flat, c[2]-s), (c[0]+s, c[1]+s*flat, c[2]+s)); q = np.sqrt((B.X-c[0])**2+((B.Y-c[1])/flat)**2+(B.Z-c[2])**2)/s
    n = noise2(B.X+B.Y*.7, B.Z-B.Y*.6, .45, seed); B.paint(q < .72+.28*n, pal(np.clip(np.broadcast_to((B.Y-c[1])/(s*flat)*.3+.35+n*.4, B.a.shape), 0, .99), ids)); w.put(B.o, B.a, only_empty=True)
def tree(w, h, lf, seed=0, bark=wood, spread=1, bare=False):
    r = random.Random(seed); T = (r.uniform(-.5, .5), h*.55, r.uniform(-.3, .3)); bar(w, (0, -.4, 0), T, h*.045+.05, pick(r, bark), h*.03)
    for k in range(5): a = k*1.256+r.random(); bar(w, (0, .3, 0), (math.cos(a)*h*.13, -.2, math.sin(a)*h*.13), h*.03, pick(r, bark), .05)
    for k in range(6):
        a = k*1.05+r.random(); L = h*r.uniform(.22, .36)*spread; y0 = h*r.uniform(.3, .55); m = (T[0]*y0/T[1], y0, T[2]*y0/T[1]); e = (m[0]+math.cos(a)*L, y0+h*r.uniform(.12, .36), m[2]+math.sin(a)*L); bar(w, m, e, h*.022+.03, pick(r, bark), .04)
        if bare:
            for q in range(2): b = a+r.uniform(-1, 1); bar(w, e, (e[0]+math.cos(b)*L*.6, e[1]+h*r.uniform(.05, .2), e[2]+math.sin(b)*L*.6), .05, pick(r, bark), .04)
        else: blob(w, e, h*r.uniform(.15, .22), lf, seed*7+k)
    if not bare: blob(w, (T[0], h*.8, T[2]), h*.24, lf, seed*7+9)
def pine(w, h, lf, seed=0):
    r = random.Random(seed); bar(w, (0, -.4, 0), (0, h*.95, 0), h*.03+.05, wood[2], .05); n = max(4, int(h*1.1))
    for k in range(n):
        q = k/(n-1); cy = h*(.18+.78*q); Rr = (1-q)**.8*h*.25+.22; B = Brush((-Rr, cy-Rr*.7, -Rr), (Rr, cy+.4, Rr)); d = np.hypot(B.X, B.Z); an = np.arctan2(B.Z, B.X); rag = .78+.22*np.sin(an*(5+k % 3)+k*1.7+seed)
        B.paint((d < Rr*rag) & (B.Y < cy+.25-d*.42) & (B.Y > cy-.05-d*.6), pal(noise2(B.X*3, B.Z*3, .5, seed+k), lf)); w.put(B.o, B.a, only_empty=True)
def boulder(w, s, ids, seed=0, top=None, squash=.75):
    r = random.Random(seed); B = Brush((-s*1.3, -s*.5, -s*1.3), (s*1.3, s*1.1, s*1.3)); Y = B.Y/squash; d = np.full(B.a.shape, -9., np.float32)
    for k in range(11): u = r.gauss(0, 1), r.gauss(.15, .8), r.gauss(0, 1); n = math.sqrt(sum(a*a for a in u)); d = np.maximum(d, B.X*u[0]/n+Y*u[1]/n+B.Z*u[2]/n-s*r.uniform(.72, 1.02))
    n = noise2(B.X+B.Y*.6, B.Z-B.Y*.5, .4, seed); m = d+(n-.5)*.1*s < 0; B.paint(m, pal(np.broadcast_to(n, B.a.shape), ids))
    if top is not None: B.paint(m & (Y > s*.42) & (noise2(B.X, B.Z, .6, seed+4) > .42), top)
    w.put(B.o, B.a)
def spire(w, h, ids, seed=0, n=5, tip=None, spread=.55):
    """Leaning points of rock, ice or crystal in a clump."""
    r = random.Random(seed)
    for k in range(n):
        a = k*2.4+r.random(); L = h*(1 if k == 0 else r.uniform(.35, .75)); q = 0 if k == 0 else h*.16+r.random()*.2; b = (math.cos(a)*q, -.3, math.sin(a)*q); e = (b[0]*(1+spread*2)+r.gauss(0, .08)*h, L, b[2]*(1+spread*2)+r.gauss(0, .08)*h)
        bar(w, b, e, max(.1, L*.13), pick(r, ids), .05)
        if tip is not None: t = .8; bar(w, tuple(b[i]+(e[i]-b[i])*t for i in range(3)), e, L*.045+.02, tip, .05)
def columns(w, s, ids, seed=0, glow=None, low=.6, high=2.4):
    """Six-sided basalt columns of uneven height."""
    B = Brush((-s, -.4, -s), (s, high, s)); d, i, j = cells(B.X, B.Z, .62, seed, .25); q = np.hypot(B.X, B.Z)/s; top = low+(high-low)*(hash2(i, j, seed)*.6+.4)*np.clip(1.15-q, 0, 1); on = (q < .85+.15*hash2(i, j, seed+1)) & (B.Y < top)
    B.paint(on, pal(np.broadcast_to(hash2(i, j, seed+2), B.a.shape), ids)); B.paint(on & (d < .05), glow if glow is not None else ids[1]); w.put(B.o, B.a)
def cells(x, z, size, seed=0, jit=.4):
    """Uneven cells on a grid: distance to the seam, and which cell."""
    x = np.asarray(x, np.float32); z = np.asarray(z, np.float32); x, z = np.broadcast_arrays(x, z); u, v = x/size, z/size; iu, iv = np.floor(u), np.floor(v); f1 = np.full(u.shape, 9., np.float32); f2 = f1.copy(); ci = iu.copy(); cj = iv.copy()
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            i, j = iu+a, iv+b; d = np.hypot(i+.5+jit*2*(hash2(i, j, seed)-.5)-u, j+.5+jit*2*(hash2(i, j, seed+9)-.5)-v); n = d < f1; f2 = np.where(n, f1, np.minimum(f2, d)); ci = np.where(n, i, ci); cj = np.where(n, j, cj); f1 = np.where(n, d, f1)
    return (f2-f1)*size*.5, ci, cj
def blocks(w, lo, hi, ids, seed=0, course=.4):
    """Laid stones with dark seams."""
    B = Brush(lo, hi); face = np.minimum(np.minimum(B.X-lo[0], hi[0]-B.X), np.minimum(B.Z-lo[2], hi[2]-B.Z)); ex = np.minimum(B.X-lo[0], hi[0]-B.X) < np.minimum(B.Z-lo[2], hi[2]-B.Z); u = np.where(ex, B.Z, B.X+7.3); row = np.floor(B.Y/course); c = u/(course*1.7)+hash2(row, row*0, seed); col = np.floor(c)
    seam = ((B.Y/course-row) < .13) | ((c-col) < .08); B.paint(True, pal(np.broadcast_to(hash2(row, col, seed+1), B.a.shape), ids)); B.paint(seam & (face < .07), 0); w.put(B.o, B.a)
def boards(w, lo, hi, ids=wood, along=0, seed=0):
    B = Brush(lo, hi); c = [B.X, B.Y, B.Z][along]; k = np.floor(c/.22); B.paint(((c/.22-k) > .12), pal(np.broadcast_to(hash2(k, k*0, seed), B.a.shape), ids)); w.put(B.o, B.a)
def flames(w, y=0, s=1, a=fire, b=ember, seed=0):
    r = random.Random(seed)
    for k in range(5): an = k*1.3; q = .14*s*(k > 0); bar(w, (math.cos(an)*q, y, math.sin(an)*q), (math.cos(an)*q*1.3+r.gauss(0, .04), y+s*r.uniform(.35, .75), math.sin(an)*q*1.3), .11*s, b if k % 2 else a, .04)
def campfire(w, seed=0, a=fire, b=ember, s=1):
    for k in range(9): an = k*.7; boul(w, (math.cos(an)*.62*s, .06, math.sin(an)*.62*s), .15*s, stone[k % 3])
    for k in range(4): an = k*.8+.3; bar(w, (math.cos(an)*.45*s, .06, math.sin(an)*.45*s), (-math.cos(an)*.45*s, .16, -math.sin(an)*.45*s), .08*s, char[k % 2])
    flames(w, .1, .95*s, a, b, seed)
def boul(w, c, r, m, q=(1, 1, 1)): B = Brush([c[i]-r*q[i]-.1 for i in range(3)], [c[i]+r*q[i]+.1 for i in range(3)]); B.ball(c, r, m, q); w.put(B.o, B.a)
def disc(w, c, r, y0, y1, m, r1=None, hollow=0, c_in=None):
    q = max(r, r1 or 0)+.1; B = Brush((c[0]-q, y0, c[1]-q), (c[0]+q, y1, c[1]+q)); B.cyl(c[0], c[1], y0, y1, r, m, r1)
    if hollow: B.cyl(c[0], c[1], y0+hollow, y1+1, r-hollow, 0, (r1-hollow) if r1 else None)
    if c_in is not None: B.cyl(c[0], c[1], y0+hollow, y1-.12, r-hollow+.02, c_in, (r1-hollow+.02) if r1 else None)
    w.put(B.o, B.a)
def tent(w, a=hide, b=hide_b, seed=0, s=1):
    hx, hz, h = 1.35*s, 1.5*s, 1.9*s; B = Brush((-hx-.2, 0, -hz-.2), (hx+.2, h+.3, hz+.2)); t = h*(1-np.abs(B.X)/hx)-.12*np.cos(B.Z*2); m = (B.Y < t) & (B.Y > t-.22) & (np.abs(B.Z) < hz); n = noise2(B.Z+B.Y*.3, B.X+3, .7, seed)
    B.paint(m, np.where(n > .62, b, a)); B.paint(m & (np.abs((B.Z*1.1+4) % 1.1-.55) < .07), b); B.paint((np.abs(B.Z+hz-.1) < .1) & (B.Y < t), b); B.paint((np.abs(B.Z-hz+.1) < .08) & (B.Y < t) & (np.abs(B.X) > .32*(1-B.Y/h)+.1), a); w.put(B.o, B.a); bar(w, (0, h-.05, -hz-.15), (0, h-.05, hz+.15), .06, wood[1])
def cloth(w, x, z, top, wd, ln, m, m2=None, seed=0, sign=0):
    """A ragged banner hanging in the x-y plane."""
    B = Brush((x-wd/2, top-ln-.2, z-.12), (x+wd/2, top, z+.12)); rag = .22*hash2(np.floor((B.X+9)/.19), B.X*0, seed); wav = .05*np.sin(B.Y*3+B.X*2+seed); on = (np.abs(B.Z-z-wav) < .045) & (B.Y > top-ln+rag); B.paint(on, m); v = (top-B.Y)/ln
    if m2 is not None:
        if sign == 0: B.paint(on & (np.abs(B.X-x) < wd*.1), m2)
        elif sign == 1: B.paint(on & (np.abs(np.hypot(B.X-x, (v-.45)*ln)-wd*.24) < .07), m2)
        elif sign == 2: B.paint(on & (np.abs(np.abs(B.X-x)-(v-.2)*wd*.7) < .08) & (v < .75) & (v > .2), m2)
        else: B.paint(on & (np.floor(v*6) % 2 == 0), m2)
    w.put(B.o, B.a)
def banner(w, m=red, m2=ochre, h=3, seed=0, sign=1): bar(w, (0, -.3, 0), (.08, h, 0), .07, wood[1]); bar(w, (-.55, h-.15, .08), (.55, h-.1, .08), .05, wood[2]); cloth(w, 0, .1, h-.2, .95, 1.6, m, m2, seed, sign); boul(w, (.08, h+.08, 0), .14, bone)
def cauldron(w, m=green, s=1):
    for k in range(3): a = k*2.09+.5; bar(w, (math.cos(a)*.85*s, 0, math.sin(a)*.85*s), (0, 1.9*s, 0), .05, wood[2])
    disc(w, (0, 0), .4*s, .3*s, 1.05*s, iron_b, .62*s, .1, m); disc(w, (0, 0), .68*s, .98*s, 1.06*s, iron); disc(w, (0, 0), .56*s, .9*s, 1.1*s, m); flames(w, 0, .5*s)
def rack(w, m=rust, seed=0):
    for x in (-.9, .9): bar(w, (x, -.2, 0), (x, 1.6, 0), .07, wood[1])
    bar(w, (-1.05, 1.5, 0), (1.05, 1.5, 0), .06, wood[2])
    for k in range(5): x = -.7+k*.35; bar(w, (x, 1.45, .05), (x, .75+.2*(k % 2), .08), .055, [m, bone, hide_b][k % 3], .04)
def barrel(w, m=wood, s=1, seed=0):
    B = Brush((-.4*s, 0, -.4*s), (.4*s, .95*s, .4*s)); v = B.Y/(.92*s); Rr = s*(.27+.09*np.sin(np.clip(v, 0, 1)*3.14)); d = np.hypot(B.X, B.Z); an = np.floor((np.arctan2(B.Z, B.X)+4)*3); B.paint((d < Rr) & (v < 1), pal(np.broadcast_to(hash2(an, an*0, seed), B.a.shape), m)); B.paint((d < Rr+.03) & ((np.abs(v-.22) < .05) | (np.abs(v-.78) < .05)), iron_b); w.put(B.o, B.a)
def crate(w, s=.8, seed=0, m=None):
    B = Brush((-s/2, 0, -s/2), (s/2, s, s/2)); q = np.sort(np.stack(np.broadcast_arrays(np.abs(B.X), np.abs(B.Y-s/2), np.abs(B.Z))), 0); B.paint(True, pal(np.broadcast_to(hash2(np.floor(B.Y/.2), np.floor((B.X+B.Z)/.9), seed), B.a.shape), wood[:2])); B.paint(q[1] > s/2-.1, wood[2]); w.put(B.o, B.a)
    if m is not None: cloth(w, 0, s/2+.02, s*.8, s*.5, s*.45, m)
def crates(w, seed=0):
    for k, (x, z, y) in enumerate(((-.5, 0, 0), (.45, .1, 0), (0, .02, .8))):
        t = World(); crate(t, .8, seed+k)
        for q, v in t.c.items(): w.put(np.array(q)*[CX, CY, CZ]+[int(x*16), int(y*16), int(z*16)], v)
def bombs(w, seed=0):
    crate(w, 1, seed, red)
    for k in range(5): a = k*1.25; c = (math.cos(a)*.85, .25, math.sin(a)*.8); boul(w, c, .27, iron_b); bar(w, (c[0], .5, c[2]), (c[0]+.08, .68, c[2]), .04, rope); boul(w, (c[0]+.1, .72, c[2]), .06, fire)
    for x, z in ((-.2, -.1), (.22, .12)): boul(w, (x, 1.2, z), .26, iron_b)
def anvil(w, glow=ember): disc(w, (0, 0), .42, 0, .5, wood[2]); B = Brush((-.8, .5, -.3), (.8, 1.1, .3)); B.box((-.2, .5, -.16), (.2, .75, .16), iron_b); B.box((-.45, .75, -.22), (.5, 1.02, .22), iron); B.box((.5, .82, -.12), (.75, 1.0, .12), iron); B.box((-.3, 1.0, -.06), (.25, 1.07, .06), glow); w.put(B.o, B.a)
def forge(w, ids=stone, glow=ember):
    blocks(w, (-1, -.2, -.7), (1, 1, .7), ids); B = Brush((-.7, .75, -.4), (.7, 1.15, .75)); B.box((-.7, .8, -.4), (.7, 1.02, .4), glow); w.put(B.o, B.a); blocks(w, (-.55, 1, -.95), (.55, 2.6, -.35), ids, 3)
def pen(w, m=wood, inside=None, s=2):
    for a, b in (((-s, -s*.7), (s, -s*.7)), ((-s, -s*.7), (-s, s*.7)), ((s, -s*.7), (s, s*.7)), ((-s, s*.7), (-.6, s*.7))):
        n = 4
        for k in range(n+1): x, z = a[0]+(b[0]-a[0])*k/n, a[1]+(b[1]-a[1])*k/n; bar(w, (x, -.2, z), (x, .95+.1*(k % 2), z), .07, m[k % len(m)])
        for y in (.4, .75): bar(w, (a[0], y, a[1]), (b[0], y+.05, b[1]), .05, m[1 % len(m)])
    B = Brush((-s, -.05, -s*.7), (s, .07, s*.7)); B.paint((noise2(B.X, B.Z, .5, 3) > .4), inside or ochre); w.put(B.o, B.a)
def cart(w, seed=0, load=None):
    boards(w, (-1.1, .55, -.6), (1.1, .7, .6), wood, 0, seed); boards(w, (-1.1, .7, -.65), (1.1, 1.15, -.55), wood, 0, seed+1); boards(w, (-1.1, .7, .55), (1.1, 1.1, .65), wood, 0, seed+2)
    for z in (-.72, .72): B = Brush((-.6, 0, z-.08), (.6, 1.15, z+.08)); d = np.hypot(B.X, B.Y-.55); an = np.arctan2(B.Y-.55, B.X); B.paint(((d < .55) & (d > .43)) | (d < .13) | ((d < .5) & (np.abs(np.sin(an*3)) < .16)), wood[2]); w.put(B.o, B.a)
    bar(w, (1.1, .6, 0), (2, .15, .1), .06, wood[1]); r = random.Random(seed)
    for k in range(7): boul(w, (r.uniform(-.8, .8), .85, r.uniform(-.35, .35)), r.uniform(.2, .34), pick(r, load or [rust, iron, hide, ochre, bone]))
def junk(w, s=1.2, seed=0, ids=None):
    r = random.Random(seed); ids = ids or [rust, rust_b, iron, wood[0], wood[1], hide, bone_b]; blob(w, (0, 0, 0), s, [rust_b, wood[2], hide_b], seed, .6)
    for k in range(int(9*s)):
        a = r.uniform(0, 6.28); q = r.uniform(0, s*.8); y = max(.05, (1-q/s)*s*.55); L = r.uniform(.3, .8); b = r.uniform(0, 6.28); bar(w, (math.cos(a)*q, y-.1, math.sin(a)*q), (math.cos(a)*q+math.cos(b)*L*.7, y+r.uniform(.05, .6)*L, math.sin(a)*q+math.sin(b)*L*.7), r.uniform(.05, .1), pick(r, ids))
def bones(w, s=.9, seed=0):
    r = random.Random(seed); blob(w, (0, 0, 0), s*.8, [bone_b, bone, bone_b], seed, .5)
    for k in range(8): a = r.uniform(0, 6.28); q = r.uniform(.2, s*.8); L = r.uniform(.3, .6); y = (1-q/s)*.4*s+.06; b = r.uniform(0, 6.28); bar(w, (math.cos(a)*q, y, math.sin(a)*q), (math.cos(a)*q+math.cos(b)*L, y+.1, math.sin(a)*q+math.sin(b)*L), .05, bone)
    for k in range(3): a = k*2.1+r.random(); skull(w, math.cos(a)*s*.4, s*.36, math.sin(a)*s*.4, .2)
def skull(w, x, y, z, r, eyes=black): boul(w, (x, y, z), r, bone, (1, .95, 1)); B = Brush((x-r, y-r*1.2, z), (x+r, y+r, z+r*1.3)); B.box((x-r*.5, y-r*1.05, z), (x+r*.5, y-r*.4, z+r*.95), bone_b); B.box((x-r*.62, y-r*.25, z+r*.55), (x-r*.15, y+r*.3, z+r*1.25), eyes); B.box((x+r*.15, y-r*.25, z+r*.55), (x+r*.62, y+r*.3, z+r*1.25), eyes); w.put(B.o, B.a)
def ribs(w, s=1, n=5, m=bone):
    for k in range(n):
        x = (k-(n-1)/2)*.75*s; h = s*(1.9-.22*abs(k-(n-1)/2)); 
        for sd in (-1, 1): bar(w, (x, -.2, sd*.95*s), (x+.1, h*.65, sd*1.05*s), .11*s, m, .09*s); bar(w, (x+.1, h*.65, sd*1.05*s), (x+.15, h, sd*.35*s), .09*s, m, .05)
    bar(w, (-(n/2)*.75*s, .05, 0), ((n/2)*.75*s, .1, 0), .14*s, bone_b)
def grave(w, seed=0, ids=stone, moss=None):
    r = random.Random(seed); k = seed % 4; h = r.uniform(.75, 1.15); B = Brush((-.5, -.3, -.15), (.5, 1.5, .15)); lean = (B.Y*r.uniform(-.12, .12)); X = B.X-lean; b = (np.abs(X) < .33) & (B.Y < h-(X*X*2.4 if k < 2 else np.abs(X)*.5 if k == 2 else 0)) & (np.abs(B.Z) < .09)
    if k == 3: b = ((np.abs(X) < .1) & (B.Y < h+.15) | (np.abs(X) < .36) & (np.abs(B.Y-h*.72) < .1)) & (np.abs(B.Z) < .08)
    B.paint(b, pal(np.broadcast_to(noise2(X*3+B.Y, B.Y*3, .6, seed), B.a.shape), ids)); w.put(B.o, B.a); boards(w, (-.35, -.05, .2), (.35, .1, 1.5), [ids[2], ids[1]], 2, seed)
def candles(w, seed=0, n=7, f=blue):
    r = random.Random(seed)
    for k in range(n): a = k*2.4; q = .12*k**.7+.05; h = r.uniform(.12, .5); x, z = math.cos(a)*q*1.3, math.sin(a)*q*1.3; bar(w, (x, 0, z), (x, h, z), .065, bone); bar(w, (x, h+.07, z), (x, h+.2, z), .045, f, .03)
def coffin(w, open_=True): boards(w, (-.42, 0, -1), (.42, .5, 1), wood[1:], 1); B = Brush((-.42, .1, -1), (.42, .5, 1)); (B.box((-.32, .12, -.9), (.32, .6, .9), AIR if open_ else wood[0])); w.put(B.o, B.a); open_ and (boards(w, (.5, 0, -.9), (.62, .85, .95), wood, 2), skull(w, 0, .3, -.6, .15))
def gibbet(w): bar(w, (-.8, -.3, 0), (-.8, 3.2, 0), .12, wood[2]); bar(w, (-.9, 3.1, 0), (.7, 3.1, 0), .1, wood[1]); bar(w, (-.8, 2.4, 0), (-.1, 3.1, 0), .07, wood[1]); bar(w, (.5, 3, 0), (.5, 2.4, 0), .045, rope); [bar(w, (.5+math.cos(a)*.3, 1.2, math.sin(a)*.3), (.5+math.cos(a)*.26, 2.3, math.sin(a)*.26), .045, iron_b) for a in (0, 1.05, 2.1, 3.14, 4.2, 5.25)]; disc(w, (.5, 0), .36, 1.1, 1.2, iron); disc(w, (.5, 0), .33, 2.3, 2.4, iron); skull(w, .5, 1.9, 0, .15); bar(w, (.5, 1.2, 0), (.5, 1.8, 0), .09, bone_b)
def crypt(w, ids=stone, glow=blue, s=1):
    """A stone doorway into the ground: the reliquary, the dungeon's mouth."""
    blocks(w, (-1.7*s, -.3, -1.6*s), (1.7*s, 2.4*s, .2*s), ids, 5); B = Brush((-2*s, 0, -2*s), (2*s, 3.6*s, .5*s)); B.paint((B.Y > 2.3*s) & (B.Y < 3.4*s-np.abs(B.X)*.62) & (B.Z < .4*s), ids[2]); B.paint((B.Y > 2.3*s) & (B.Y < 3.15*s-np.abs(B.X)*.62) & (B.Z > .28*s), ids[0]); door = (np.abs(B.X) < .72*s) & (B.Y < 1.5*s+np.sqrt(np.clip((.72*s)**2-B.X**2, 0, 9)))
    B.paint(door & (B.Z > -.5*s) & (B.Z < .5*s), AIR); B.paint(door & (np.abs(B.Z+.55*s) < .1), glow if glow is not None else black); w.put(B.o, B.a)
    for x in (-1.05, 1.05): disc(w, (x*s, .35*s), .2*s, 0, 2.2*s, ids[1]); disc(w, (x*s, .35*s), .28*s, 2.1*s, 2.35*s, ids[0])
    skull(w, 0, 2.75*s, .35*s, .28*s)
def urn(w, m=stone, f=None): disc(w, (0, 0), .22, 0, .15, m[1]); boul(w, (0, .5, 0), .38, m[0]); disc(w, (0, 0), .17, .8, .98, m[2], .24); f is None or flames(w, .95, .45, f, f)
def vent(w, ids, f=ember): B = Brush((-1.1, -.2, -1.1), (1.1, 1.2, 1.1)); d = np.hypot(B.X, B.Z)+.18*noise2(B.X*2, B.Z*2, .6, 3); B.paint((B.Y < 1.05-d*.95+.2) & (d > .3), pal(np.broadcast_to(noise2(B.X*2+B.Y, B.Z*2, .5), B.a.shape), ids)); B.paint((d <= .32) & (B.Y < .8), f); w.put(B.o, B.a)
def pillar(w, ids, glow=gold, h=2.6, s=.45): blocks(w, (-s*1.3, -.2, -s*1.3), (s*1.3, .3, s*1.3), ids, 2); blocks(w, (-s, .3, -s), (s, h, s), ids, 4); blocks(w, (-s*1.25, h, -s*1.25), (s*1.25, h+.25, s*1.25), ids, 6); B = Brush((-s, .5, s-.02), (s, h, s+.08)); B.paint((np.floor(B.Y/.16) % 2 == 0) & (np.abs(B.X) < s*.7*(.5+.5*hash2(np.floor(B.Y/.16), B.Y*0))) , glow); w.put(B.o, B.a)
def eggs(w, m=scale, m2=scale_b, n=6, seed=0):
    for k in range(14): a = k*.45; bar(w, (math.cos(a)*1.1, .05, math.sin(a)*1.1), (math.cos(a+.7)*1.15, .3, math.sin(a+.7)*1.15), .1, [hide_b, char[1], wood[2]][k % 3])
    for k in range(n): a = k*1.05; q = .62 if k else 0; boul(w, (math.cos(a)*q, .42, math.sin(a)*q), .3, [m, m2, bone][k % 3], (1, 1.4, 1))
def hoard(w, s=1.2, seed=0):
    r = random.Random(seed); blob(w, (0, 0, 0), s, [ochre, gold, gold], seed, .55); [boul(w, (r.gauss(0, s*.4), .35*s, r.gauss(0, s*.4)), .1, pick(r, [red, teal, white, blue])) for k in range(6)]; [bar(w, (r.gauss(0, .3), .3*s, r.gauss(0, .3)), (r.gauss(0, .6), .9*s, r.gauss(0, .4)), .06, pick(r, [iron, gold])) for k in range(3)]
def rune(w, ids, glow=fire, h=2.4, seed=0):
    B = Brush((-.7, -.3, -.4), (.7, h, .4)); n = noise2(B.Y+B.X, B.Z+B.Y*.3, .7, seed); b = (np.abs(B.X-.08*np.sin(B.Y*1.5+seed)) < .55-B.Y*.09-.1*n) & (np.abs(B.Z) < .26-.03*B.Y) & (B.Y < h-np.abs(B.X)*.6); B.paint(b, pal(np.broadcast_to(n, B.a.shape), ids))
    if glow is not None: a = np.floor(B.Y/.45); u = (B.Y/.45-a); B.paint(b & (B.Z > .1) & (B.Y > .5) & (B.Y < h-.5) & ((np.abs(B.X-(u-.5)*.5*np.where(a % 2, 1, -1)) < .05) | (np.abs(B.X) < .04)), glow)
    w.put(B.o, B.a)
def shrine(w, race):
    """Each race's mark of its god."""
    if race == 'goblin': junk(w, .8, 5, [gold, rust, bone, iron]); bar(w, (0, 0, 0), (0, 2, 0), .1, wood[1]); boul(w, (0, 1.9, .1), .4, gold, (1.1, .9, .6)); [boul(w, (x, 2.0, .3), .1, red) for x in (-.16, .16)]; cloth(w, 0, .12, 1.4, .7, .8, ochre, red)
    elif race == 'skeleton': blocks(w, (-.7, -.2, -.5), (.7, .5, .5), stone); skull(w, 0, 1, 0, .42, blue); [bar(w, (x, 1.35, 0), (x*1.3, 1.75, 0), .05, blue) for x in (-.3, 0, .3)]
    elif race == 'orc': bar(w, (0, -.2, 0), (0, 2.2, 0), .13, wood[2]); skull(w, 0, 1.9, .1, .34, ember); [bar(w, (s*.3, 2.05, .1), (s*.9, 2.6, .1), .1, bone, .04) for s in (-1, 1)]; cloth(w, 0, .15, 1.5, .8, 1, red, black, 1, 2)
    elif race == 'troll': [boulder_at(w, 0, y, 0, r, stone, k) for k, (y, r) in enumerate(((.3, .62), (.95, .46), (1.45, .32)))]; disc(w, (0, 0), .75, 1.75, 2.0, shroom, .35); [boul(w, (x, 1.45, .3), .07, blue) for x in (-.13, .13)]
    elif race == 'demon': spire(w, 2, char, 3, 5, ember); boul(w, (0, 1.3, .25), .2, ember)
    else: spire(w, 1.6, stone, 3, 4); disc(w, (0, 0), .62, 1.7, 1.85, gold); [bar(w, (0, 1.8, 0), (math.cos(k*.785)*1.05, 1.8, math.sin(k*.785)*1.05), .06, gold, .04) for k in range(8)]; boul(w, (0, 2, 0), .28, fire)
def boulder_at(w, x, y, z, s, ids, seed=0, top=None):
    t = World(); boulder(t, s, ids, seed, top)
    for q, v in t.c.items(): w.put(np.array(q)*[CX, CY, CZ]+[round(x*16), round(y*16), round(z*16)], v)
def shroomtree(w, h, seed=0, cap=(shroom, shroom_b), dots=blue):
    r = random.Random(seed); lx, lz = r.gauss(0, .12)*h, r.gauss(0, .06)*h; bar(w, (0, -.3, 0), (lx*.4, h*.5, lz*.4), h*.075+.05, shroom_c, h*.055+.04); bar(w, (lx*.4, h*.5, lz*.4), (lx, h*.85, lz), h*.055+.04, shroom_c); R0 = h*.4; B = Brush((lx-R0, h*.6, lz-R0), (lx+R0, h*1.05, lz+R0)); d = np.hypot(B.X-lx, B.Z-lz)/R0; t = h*.7+h*.3*np.sqrt(np.clip(1-d*d, 0, 1)); u = h*.72+h*.08*(1-d)
    on = (d < 1) & (B.Y < t) & (B.Y > u-.12); n = noise2(B.X, B.Z, R0*.35, seed); B.paint(on, np.where(n > .55, cap[1], cap[0])); B.paint(on & (B.Y < u+.03), shroom_c); B.paint(on & (d > .9) & (B.Y < u+.16), dots); B.paint(on & (B.Y > t-.1) & (noise2(B.X*2, B.Z*2, .5, seed+3) > .8), dots); w.put(B.o, B.a)
def shrooms(w, seed=0, s=1):
    r = random.Random(seed)
    for k in range(6): a = k*1.1; q = r.uniform(.1, .7)*s; x, z, h = math.cos(a)*q, math.sin(a)*q, r.uniform(.2, .6)*s; bar(w, (x, 0, z), (x, h, z), .05, shroom_c); boul(w, (x, h, z), .18*s, pick(r, [shroom, shroom_b, blue]), (1, .6, 1))
def stakes(w, L=3, seed=0, h=2.1, m=wood, tip=None):
    r = random.Random(seed); n = int(L/.3)
    for k in range(n): x = -L/2+(k+.5)*L/n; t = h*r.uniform(.82, 1.08); bar(w, (x, -.4, r.gauss(0, .05)), (x+r.gauss(0, .05), t-.25, r.gauss(0, .04)), .15, m[r.randrange(len(m))]); bar(w, (x, t-.25, 0), (x, t+.1, 0), .13, tip if tip is not None else m[0], .04)
    for y in (h*.35, h*.7): bar(w, (-L/2, y, .17), (L/2, y, .17), .05, rope)
def reeds(w, s=.8, seed=0, ids=None, h=1.3):
    r = random.Random(seed); ids = ids or L['scrapmoor'].lf
    for k in range(int(26*s)): x, z = r.gauss(0, s*.45), r.gauss(0, s*.45); t = h*r.uniform(.6, 1.1); bar(w, (x, -.3, z), (x+r.gauss(0, .12), t, z+r.gauss(0, .08)), .035, pick(r, ids)); k % 4 or bar(w, (x, t*.9, z), (x, t*1.05, z), .07, wood[1])
def log(w, L=2.4, m=wood, seed=0): bar(w, (-L/2, .22, .1), (L/2, .26, -.1), .26, m[1], .22); boul(w, (-L/2, .22, .1), .2, m[0]); bar(w, (0, .3, 0), (.3, .8, .2), .07, m[2])
def boat(w): B = Brush((-1.7, 0, -.7), (1.7, 1, .7)); e = np.abs(B.Z)/(.62*np.sqrt(np.clip(1-(B.X/1.65)**2, 0, 1))+1e-3); on = (e < 1) & (B.Y > .12+.25*e*e) & (B.Y < .62+.18*(B.X/1.6)**2); B.paint(on & ((e > .8) | (B.Y < .35+.25*e*e)), pal(np.broadcast_to(np.floor(B.Y/.17) % 3/3, B.a.shape), wood)); B.paint((B.X > .3) & (B.X < .8) & (np.abs(B.Z) < .3) & (B.Y > .15) & (B.Y < .45), 0); w.put(B.o, B.a); bar(w, (-.7, .55, -.55), (-.7, .55, .55), .07, wood[0])
def drum(w, s=1, m=red): disc(w, (0, 0), .62*s, 0, .95*s, m, .72*s); disc(w, (0, 0), .76*s, .12*s, .22*s, bone_b); disc(w, (0, 0), .78*s, .88*s, 1.02*s, bone); disc(w, (0, 0), .66*s, .98*s, 1.06*s, hide)
def totem(w, seed=0, a=red, b=ochre, glow=None): bar(w, (0, -.3, 0), (0, 2.6, 0), .2, wood[1], .17); [skull(w, 0, y, .1, .3, glow or black) for y in (.8, 1.6, 2.4)]; [bar(w, (s*.2, y, 0), (s*.75, y+.25, 0), .07, [a, b][i % 2]) for i, y in enumerate((1.2, 2)) for s in (-1, 1)]
def throne(w, m=(rust, iron, wood[1])): blocks(w, (-1, -.2, -.7), (1, .5, .8), [m[0], m[2], m[1]], 2); B = Brush((-1, .5, -.8), (1, 3, .8)); B.box((-.8, .5, -.7), (.8, .95, .55), m[2]); B.paint((np.abs(B.X) < .85-.1*(B.Y-2)) & (B.Y < 2.7-np.abs(B.X)*.6) & (B.Z < -.4), m[0]); B.box((-.85, .9, -.6), (-.6, 1.4, .5), m[1]); B.box((.6, .9, -.6), (.85, 1.4, .5), m[1]); w.put(B.o, B.a); [bar(w, (x, 2.1, -.6), (x*1.5, 3.1, -.6), .08, bone, .04) for x in (-.6, -.2, .2, .6)]
def fence(w, L=3, seed=0, m=iron_b):
    n = int(L/.45)
    for k in range(n+1): x = -L/2+k*L/n; bar(w, (x, -.3, 0), (x, 1.05+.15*(k % 2), 0), .04, m); bar(w, (x, 1.1+.15*(k % 2), 0), (x, 1.25+.15*(k % 2), 0), .06, m, .03)
    for y in (.3, .9): bar(w, (-L/2, y, 0), (L/2, y, 0), .04, m)
def mound(w, s=3, gr=None, ids=stone, seed=0):
    """A barrow: a grassed hump with a stone door to the south."""
    gr = gr or L['barrowfields'].gr; B = Brush((-s, -.3, -s*.8), (s, s*.62, s*.8)); d = np.sqrt((B.X/s)**2+(B.Z/(s*.8))**2); n = noise2(B.X, B.Z, .8, seed); B.paint(B.Y < s*.6*np.sqrt(np.clip(1-d*d, 0, 1))+.1*n, pal(np.broadcast_to(n, B.a.shape), gr)); w.put(B.o, B.a); t = World(); crypt(t, ids, blue if seed % 2 else black, .55)
    for q, v in t.c.items(): w.put(np.array(q)*[CX, CY, CZ]+[0, 0, round(s*.62*16)], v)
# --- the outpost, the clearing and the landmarks ---
def castle_gate(w):
    for x in (-2.6, 2.6): blocks(w, (x-.9, -.4, -.9), (x+.9, 4.4, .9), stone, int(x+5), .5); [blocks(w, (x+a-.22, 4.4, b-.22), (x+a+.22, 4.9, b+.22), stone, 3) for a in (-.65, .65) for b in (-.65, .65)]; flames_at(w, x, 2.2, -1.05)
    blocks(w, (-1.7, 3.2, -.6), (1.7, 4.4, .6), stone, 9, .5); B = Brush((-1.7, 0, -.3), (1.7, 3.3, .3)); B.paint((np.abs(B.Z) < .07) & (((B.X+9) % .4 < .1) | ((B.Y+.2) % .6 < .1)), iron_b); B.paint((B.Y < 2.4) & (np.abs(B.X) < 1), 0); w.put(B.o, B.a); [cloth(w, x, -.98, 3.9, .9, 1.9, violet, gold, 3, 1) for x in (-2.6, 2.6)]
def flames_at(w, x, y, z): boul(w, (x, y-.1, z), .16, iron_b); t = World(); flames(t, 0, .55); [w.put(np.array(q)*[CX, CY, CZ]+[round(x*16), round(y*16), round(z*16)], v) for q, v in t.c.items()]
def board(w): [bar(w, (x, -.3, 0), (x, 2, 0), .09, wood[2]) for x in (-.95, .95)]; boards(w, (-1.05, .7, -.06), (1.05, 1.75, .06), wood, 1); [blocks(w, (x, y, .06), (x+.36, y+.42, .13), [bone, white, bone], k) for k, (x, y) in enumerate(((-.8, 1.2), (-.2, 1.05), (.4, 1.2), (-.6, .78)))]; B = Brush((-1.25, 1.9, -.5), (1.25, 2.4, .5)); B.paint((B.Y > 2.2-np.abs(B.Z)*.5) & (B.Y < 2.36-np.abs(B.Z)*.5), wood[1]); w.put(B.o, B.a)
def stall(w):
    boards(w, (-1.3, 0, .3), (1.3, .95, .75), wood, 0); boards(w, (-1.4, .95, .15), (1.4, 1.05, .85), wood[:2], 0); [bar(w, (x, -.2, z), (x, 2.3 if z < 0 else 2, z), .07, wood[2]) for x in (-1.35, 1.35) for z in (-.7, .75)]; B = Brush((-1.6, 1.9, -1), (1.6, 2.6, 1.1)); t = 2.42-(B.Z+.7)*.2; B.paint((B.Y < t) & (B.Y > t-.1), np.where(np.floor((B.X+9)/.4) % 2 == 0, violet, ochre)); w.put(B.o, B.a)
    [boul(w, (-1+k*.4, 1.2, .5), .13, [red, blue, green, red, ochre, teal][k]) for k in range(6)]
def sign(w): bar(w, (0, -.3, 0), (0, 1.8, 0), .08, wood[2]); boards(w, (-.7, 1.2, .06), (.7, 1.65, .16), wood, 1); boul(w, (0, 1.95, 0), .13, fire)
def brazier(w, ids=stone): blocks(w, (-.4, -.2, -.4), (.4, .7, .4), ids, 3); disc(w, (0, 0), .3, .7, 1.05, iron_b, .5, .1, char[0]); [bar(w, (math.cos(a)*.42, 1, math.sin(a)*.42), (math.cos(a)*.5, 1.22, math.sin(a)*.5), .05, iron) for a in (.8, 2.4, 3.9, 5.5)]
def mast(w, m=wood, f=fire):
    [bar(w, (x, -.3, z), (x*.3, 4.6, z*.3), .13, m[k % len(m)]) for k, (x, z) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1)))]; [bar(w, (-s, y, z*s), (s, y, z*s), .06, m[1 % len(m)]) for y, s in ((1.2, .8), (2.6, .57)) for z in (-1, 1)]; [bar(w, (z*s, y, -s), (z*s, y, s), .06, m[1 % len(m)]) for y, s in ((1.2, .8), (2.6, .57)) for z in (-1, 1)]; boards(w, (-.75, 4.5, -.75), (.75, 4.65, .75), m, 0); bar(w, (-.35, 0, 1.15), (-.2, 4.5, .45), .05, m[0]); bar(w, (.35, 0, 1.15), (.2, 4.5, .45), .05, m[0]); [bar(w, (-.35+k*.012, k*.4+.3, 1.1-k*.06), (.35-k*.012, k*.4+.3, 1.1-k*.06), .04, m[0]) for k in range(11)]
    t = World(); disc(t, (0, 0), .3, 0, .3, iron_b, .5); flames(t, .3, 1.5, f, ember if f == fire else f); [w.put(np.array(q)*[CX, CY, CZ]+[0, 74, 0], v) for q, v in t.c.items()]
def well(w, ids, m):
    """The spring: a warm pool you can stand in, ringed with stones."""
    B = Brush((-3.2, -.5, -3.2), (3.2, .5, 3.2)); d = np.hypot(B.X, B.Z)+.3*noise2(B.X, B.Z, 1, 5); c, i, j = cells(B.X, B.Z, .6, 4); B.paint((d < 3) & (B.Y < .02), pal(np.broadcast_to(hash2(i, j, 2), B.a.shape), ids)); B.paint((d > 2.45) & (d < 3) & (c > .06) & (B.Y < .15+.3*hash2(i, j)), pal(np.broadcast_to(hash2(i, j, 2), B.a.shape), ids)); B.paint((d < 2.45) & (B.Y > -.28), m); B.paint((d < 2.45) & (B.Y > -.06), AIR); w.put(B.o, B.a)
def godgate(w, race, ids, glow):
    """The gate of the braziers: an arch 5 m high, each race its own."""
    if race in ('goblin', 'orc'):
        m = wood if race == 'goblin' else [red, wood[2], rust_b]; [bar(w, (s*2.6+q, -.4, q*.5), (s*1.9+q*.6, 4.8, 0), .34, m[k % 3], .28) for s in (-1, 1) for k, q in enumerate((-.4, 0, .4))]; bar(w, (-2.9, 4.6, 0), (2.9, 4.9, 0), .36, m[1]); skull(w, 0, 5.1, .2, .75, ember); [bar(w, (s*.6, 5.4, .2), (s*1.7, 6.3, .2), .16, bone, .05) for s in (-1, 1)]
        [boul(w, (x, 4.3, .3), .2, [gold, rust, iron, gold][k]) for k, x in enumerate((-1.6, -.6, .7, 1.6))] if race == 'goblin' else [bar(w, (x, 4.5, .1), (x*.96, 3.6, .1), .17, bone, .04) for x in (-1.5, -.9, -.3, .3, .9, 1.5)]
    else:
        for s in (-1, 1): blocks(w, (s*2.3-.55, -.4, -.55), (s*2.3+.55, 4, .55), ids, s+4, .5); blocks(w, (s*2.3-.75, 3.9, -.7), (s*2.3+.75, 4.3, .7), ids, s+7)
        B = Brush((-3, 3.6, -.5), (3, 6.4, .5)); d = np.hypot(B.X, (B.Y-4)*1.1); B.paint((d > 1.75) & (d < 2.6) & (B.Y > 4), pal(np.broadcast_to(hash2(np.floor(np.arctan2(B.Y-4, B.X)*4), B.X*0), B.a.shape), ids)); w.put(B.o, B.a)
        if race == 'skeleton': skull(w, 0, 6.2, .2, .6, blue); [bar(w, (s*2.3, 4.3, 0), (s*2.5, 5.6, 0), .13, bone, .05) for s in (-1, 1)]
        elif race == 'troll': [shroom_at(w, s*2.3, 4.3, 1.4) for s in (-1, 1)]; boul(w, (0, 6.2, 0), .5, blue)
        elif race == 'demon': [bar(w, (s*2.3, 4.3, 0), (s*3.1, 6.6, 0), .28, char[0], .06) for s in (-1, 1)]; [bar(w, (s*.5, 6, 0), (s*.9, 7, 0), .14, ember, .05) for s in (-1, 0, 1)]
        else: [bar(w, (s*2.3, 4.3, 0), (s*3.4, 5.6, 0), .2, gold, .07) for s in (-1, 1)]; [bar(w, (s*2.3, 4.5, 0), (s*2.9, 6.6, 0), .2, gold, .07) for s in (-1, 1)]; boul(w, (0, 6.3, 0), .5, fire)
    blocks(w, (-3.4, -.4, -1.2), (3.4, .12, 1.2), ids, 8)
def shroom_at(w, x, y, h): t = World(); shroomtree(t, h, 2); [w.put(np.array(q)*[CX, CY, CZ]+[round(x*16), round(y*16), 0], v) for q, v in t.c.items()]
