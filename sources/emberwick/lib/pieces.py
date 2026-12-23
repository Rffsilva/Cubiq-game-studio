"""Things many parts of the island need: trees, rocks, stone work, roofs, planks, ropes, barrels.
Every one paints into a World `w`. Vary `seed` so that no two are alike. Add your own in your part's file."""
import math, random
from mats import *
from canvas import *

def leaf_cluster(w, c, s, seed, ids=None, flat=.7, dens=.5):
    """A loose clump of leaves, never a ball."""
    ids = ids or LEAF; B = Brush((c[0]-s, c[1]-s*flat, c[2]-s), (c[0]+s, c[1]+s*flat, c[2]+s)); q = np.sqrt((B.X-c[0])**2+((B.Y-c[1])/flat)**2+(B.Z-c[2])**2)/s
    r = np.random.default_rng(seed); n = r.random(tuple((np.array(B.a.shape)+3)//3+1)); n = n.repeat(3, 0).repeat(3, 1).repeat(3, 2)[:B.a.shape[0], :B.a.shape[1], :B.a.shape[2]]; f = r.random(B.a.shape)
    top = np.clip((B.Y-c[1])/(s*flat)*.35+.5+(f-.5)*.7, 0, .999); B.paint((n*.75+f*.25 > q*dens+.28)&(q < 1), pal(np.broadcast_to(top, B.a.shape), [ids[-1], ids[0], ids[1 % len(ids)]])); w.put(B.o, B.a, only_empty=True)

def tree(w, x, y, z, h=6, seed=0, lean=(0, 0), ids=None, bare=False, spread=.45):
    """A branching broadleaf tree; `lean` in metres at the top (wind), `bare` without leaves (dead)."""
    r = random.Random(seed); bark = lambda: r.choice(BARK); tips = []
    def limb(p, d, L, rad, depth):
        q = p
        for k in range(3):
            d = [d[0]+r.gauss(0, .16)+lean[0]/h*.12, d[1]+r.gauss(.03, .08), d[2]+r.gauss(0, .16)+lean[1]/h*.12]; n = math.sqrt(sum(a*a for a in d)); d = [a/n for a in d]
            e = [q[i]+d[i]*L/3 for i in range(3)]; capsule(w, q, e, rad*(1-k*.18), rad*(1-(k+1)*.18), bark()); q = e
            if depth < 3 and k > 0:
                for _ in range(2 if depth else 2):
                    a = r.uniform(0, 6.283); u = .55+r.random()*.5; limb(q, [d[0]*.5+math.cos(a)*u, d[1]*.6+.25, d[2]*.5+math.sin(a)*u], L*r.uniform(.5, .68), rad*.5, depth+1)
        if depth >= 2: tips.append(q)
    limb([x, y-.4, z], [lean[0]/h, 1, lean[1]/h], h*.62, max(.09, h*.04), 0)
    for k in range(5): a = k*1.256+r.random(); capsule(w, (x, y+.35, z), (x+math.cos(a)*h*.12, y-.2, z+math.sin(a)*h*.12), h*.035, .06, bark())
    if not bare:
        for i, t in enumerate(tips): leaf_cluster(w, t, h*r.uniform(.11, .19)*spread/.45, seed*131+i, ids)

def pine(w, x, y, z, h=8, seed=0, lean=(0, 0), ids=None):
    r = random.Random(seed); top = (x+lean[0], y+h*.95, z+lean[1]); capsule(w, (x, y-.4, z), top, h*.028+.06, .05, BARK[seed % 2]); ids = ids or [leaf_a, leaf_c, leaf_b]; n = max(5, int(h*.95))
    for k in range(n):
        q = k/(n-1); cy = y+h*(.2+.78*q); cx, cz = x+lean[0]*q, z+lean[1]*q; R = (1-q)**.75*h*.24+.28; B = Brush((cx-R, cy-R*.75, cz-R), (cx+R, cy+.5, cz+R)); d = np.hypot(B.X-cx, B.Z-cz); an = np.arctan2(B.Z-cz, B.X-cx)
        rag = .72+.28*np.sin(an*(5+k % 3)+k*1.7+seed)+.12*np.sin(an*13+k); m = (d < R*rag)&(B.Y < cy+.3-d*.42)&(B.Y > cy-.02-d*.62-.12)&(hash2(np.floor(B.X/V)+np.floor(B.Y/V)*7, np.floor(B.Z/V), seed+k) > .16)
        B.paint(m, pal(hash2(np.floor(B.X/V/2), np.floor(B.Z/V/2)+np.floor(B.Y/V)*3, seed), ids)); w.put(B.o, B.a, only_empty=True)

def bush(w, x, y, z, s=.7, seed=0, ids=None):
    r = random.Random(seed)
    for k in range(4): leaf_cluster(w, (x+r.gauss(0, s*.4), y+s*r.uniform(.25, .6), z+r.gauss(0, s*.4)), s*r.uniform(.5, .8), seed*17+k, ids, dens=.42)

def boulder(w, x, y, z, s=1, seed=0, ids=None, squash=.75):
    """A broken rock with flat faces, moss on top."""
    r = random.Random(seed); B = Brush((x-s*1.4, y-s*.6, z-s*1.4), (x+s*1.4, y+s*1.3, z+s*1.4)); X, Y, Z = B.X-x, (B.Y-y)/squash, B.Z-z; d = np.full(B.a.shape, -9.0, np.float32)
    for k in range(11):
        u = r.gauss(0, 1), r.gauss(.15, .8), r.gauss(0, 1); n = math.sqrt(sum(a*a for a in u)); d = np.maximum(d, X*u[0]/n+Y*u[1]/n+Z*u[2]/n-s*r.uniform(.72, 1.05))
    n = noise2(B.X+B.Y*.6, B.Z-B.Y*.5, .35, seed); m = d+(n-.5)*.12*s < 0; ids = ids or ROCK; B.paint(m, pal(np.broadcast_to(np.clip(n*.7+hash2(np.floor(B.X/V), np.floor(B.Z/V)+np.floor(B.Y/V)*5, seed)*.3, 0, .999), B.a.shape), ids))
    B.paint(m&(Y > s*.45)&(noise2(B.X, B.Z, .5, seed+4) > .5), rock_moss); w.put(B.o, B.a)

def stone_block(w, x0, z0, x1, z1, y0, H, batter=.0, seed=1, ids=None, course=.42, moss=True, hollow=0):
    """Laid stone: rows of uneven blocks with dark joints; `batter` metres wider at the foot; `hollow` = wall thickness, open inside."""
    ids = ids or STONE; B = Brush((x0-batter-.1, y0, z0-batter-.1), (x1+batter+.1, y0+H, z1+batter+.1)); cx, cz = (x0+x1)/2, (z0+z1)/2; v = (B.Y-y0)/H; e = batter*(1-v)**1.6
    dx = (x1-x0)/2+e-np.abs(B.X-cx); dz = (z1-z0)/2+e-np.abs(B.Z-cz); d = np.minimum(dx, dz); u = np.where(dx < dz, B.Z, B.X+37.3)
    r = (B.Y-y0)/course+.3*(noise2(u, B.Y*0+3, 1.3, seed)-.5); row = np.floor(r); wd = course*(1.1+.9*hash2(row, row*0+1, seed)); q = u/wd+hash2(row, row*0+7, seed)*9; col = np.floor(q)
    j = np.broadcast_to(np.minimum(np.minimum(r-row, row+1-r)*course, np.minimum(q-col, col+1-q)*wd), B.a.shape); n = np.broadcast_to(hash2(row*31+(dx < dz)*7, col, seed), B.a.shape); g = hash2(np.floor(u/V), np.floor(B.Y/V), seed+3)
    inside = (d > 0)&((d < hollow) if hollow else True); B.paint(inside, pal(np.clip(n*.8+g*.2, 0, .999), ids)); B.paint(inside&(d < .12)&(j < .045), AIR if False else stone_gap); B.paint((d > 0)&(d < .062)&(j < .045), 0); B.paint((d > 0)&(d < .062)&(n > .72), 0)
    if moss: B.paint(inside&(d < .2)&(noise2(u, B.Y, .8, seed+5) > .55+.5*v), rock_moss)
    w.put(B.o, B.a)

def planks(w, x0, z0, x1, z1, y, along='x', thick=.14, seed=0, ids=None, gap=True, worn=.0):
    """A floor or deck of boards whose top is at y; `worn` 0..1 how many boards are broken short."""
    ids = ids or WOOD; B = Brush((x0, y-thick, z0), (x1, y, z1)); u, c = (B.X, B.Z) if along == 'x' else (B.Z, B.X); a0, a1 = (x0, x1) if along == 'x' else (z0, z1); b = np.floor(c/.24); n = hash2(b, b*0+2, seed); seg = np.floor(u/2.4+n*3); t = hash2(b, seg, seed+1)
    ok = (u > a0+.35*n)&(u < a1-.35*hash2(b, b*0+5, seed))&(t >= worn); 
    if gap: ok = ok&((c/.24-b) > .22)|ok&((np.floor(c/V)+0) % 4 != 0)
    B.paint(ok, pal(np.broadcast_to(np.clip(t*.75+hash2(np.floor(u/V/3), b, seed+2)*.25, 0, .999), B.a.shape), ids)); w.put(B.o, B.a)

def roof(w, cx, cz, y, hx, hz, rise, ridge='x', kind='slate', over=.45, sag=.18, seed=0, thick=.3):
    """A pitched roof over a house hx, hz from the middle; walls end at y; ridge runs along x or z; it sags with age."""
    ids = SLATE if kind == 'slate' else THATCH; hx, hz = hx+over, hz+over; B = Brush((cx-hx, y-over*rise/max(hz, .1)-.6, cz-hz), (cx+hx, y+rise+.6, cz+hz)); a, b, ha, hb = (B.X-cx, B.Z-cz, hx, hz) if ridge == 'x' else (B.Z-cz, B.X-cx, hz, hx)
    t = 1-np.abs(b)/hb; h = y-over*rise/hb+(rise+over*rise/hb)*t-sag*np.cos(np.clip(a/ha, -1, 1)*1.57)*(.4+.6*t)+.12*(noise2(a, b, 1.6, seed)-.5)
    if kind == 'slate':
        row = np.floor(np.abs(b)/.28); off = hash2(row, row*0, seed); c = np.floor(a/.32+off); n = hash2(row+np.sign(b)*50, c, seed+1); h = h+(.09*(np.abs(b)/.28-row))*-1+.05*(n > .7); e = pal(n, ids); e = np.where(n < .04, 0, e); e = np.where((np.abs(a/.32+off-c) < .12), ids[2], e)
    else: n = noise2(a*6, b*1.2, .5, seed)*.6+hash2(np.floor(a/V), np.floor(b/V/3), seed)*.4; h = h+.10*(noise2(a, b, .5, seed+2)-.4); e = pal(np.clip(n, 0, .999), ids+[wood_c])
    th = thick*(1.7 if kind == 'thatch' else 1); m = (B.Y < h)&(B.Y > h-th); B.paint(m, np.broadcast_to(e, B.a.shape)); B.paint((B.Y < h-th+.02)&(B.Y > h-th-.12)&((np.floor(a/V+4000) % 12) < 2), wood_dark)
    B.paint((np.abs(b) < .16)&(B.Y < h+.14)&(B.Y > h-.2), wood_b if kind == 'thatch' else slate_b); B.paint(m&(ha-np.abs(a) < .13), wood_dark if kind == 'slate' else thatch_b); w.put(B.o, B.a)

def barrel(w, x, y, z, s=1, seed=0):
    B = Brush((x-.4*s, y, z-.4*s), (x+.4*s, y+.95*s, z+.4*s)); v = (B.Y-y)/(.92*s); R = s*(.27+.09*np.sin(np.clip(v, 0, 1)*3.14)); d = np.hypot(B.X-x, B.Z-z); an = np.floor((np.arctan2(B.Z-z, B.X-x)+4)*3)
    B.paint((d < R)&(v < 1), pal(np.broadcast_to(hash2(an, an*0, seed), B.a.shape), WOOD)); B.paint((d < R+.03)&(d > R-.08)&((np.abs(v-.22) < .05)|(np.abs(v-.78) < .05)), iron); B.paint((d < R-.06)&(v > .93), 0); w.put(B.o, B.a)
def crate(w, x, y, z, s=.8, seed=0):
    B = Brush((x-s/2, y, z-s/2), (x+s/2, y+s, z+s/2)); q = np.stack(np.broadcast_arrays(np.abs(B.X-x), np.abs(B.Y-y-s/2), np.abs(B.Z-z))); e = np.sort(q, 0); B.paint(True, pal(np.broadcast_to(hash2(np.floor(B.Y/.2), np.floor((B.X+B.Z)/.9), seed), B.a.shape), [wood_c, wood_a])); B.paint((e[1] > s/2-.1), wood_b); B.paint((e[2] > s/2-.06)&(e[1] < s/2-.1), pal(np.broadcast_to(hash2(np.floor(B.Y/.2), np.floor((B.X-B.Z)/.9), seed+1), B.a.shape), [0, wood_a, wood_c])); w.put(B.o, B.a)
def rope_line(w, a, b, sag=.5, r=.045, m=None, n=10):
    """A hanging rope from a to b."""
    P = [tuple(a[i]+(b[i]-a[i])*t-(sag*4*t*(1-t) if i == 1 else 0) for i in range(3)) for t in np.linspace(0, 1, n+1)]
    for p, q in zip(P, P[1:]): capsule(w, p, q, r, r, m or rope)
    return P
def fence(w, pts, h=1.0, seed=0, ground=None):
    r = random.Random(seed); L = []
    for (ax, az), (bx, bz) in zip(pts, pts[1:]):
        n = max(1, round(math.hypot(bx-ax, bz-az)/1.8))
        for k in range(n): L.append((ax+(bx-ax)*k/n, az+(bz-az)*k/n))
    L.append(pts[-1]); P = [(x, float(ground(x, z)) if ground else 0, z) for x, z in L]
    for p in P: capsule(w, (p[0], p[1]-.2, p[2]), (p[0]+r.gauss(0, .06), p[1]+h*r.uniform(.95, 1.15), p[2]+r.gauss(0, .06)), .08, .07, r.choice(WOOD))
    for p, q in zip(P, P[1:]):
        for f in (.42, .85): capsule(w, (p[0], p[1]+h*f+r.gauss(0, .04), p[2]), (q[0], q[1]+h*f+r.gauss(0, .05), q[2]), .05, .045, r.choice(WOOD))
