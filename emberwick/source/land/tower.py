"""The keepers' gate, the great stair, the keepers' yard and the great lighthouse: the last level.
Angles are yaw degrees round the tower's middle: 0 east, 90 south (the door), 180 west, 270 north.
Floors: F0 22 (flooded), F1 28, F2 34, F3 40 (the broken shaft), G1 45.5, G2 51, F4 57 (braziers), F5 63 (watch room), arena 70."""
from terrain import *; from mats import *; from pieces import *
import time
TX, TZ = TOWER; GX, GZ = GATE
Ri = 7.0; F0, F1, F2, F3, G1, G2, F4, F5, TOP = 22.0, 28.0, 34.0, 40.0, 45.5, 51.0, 57.0, 63.0, 70.0; WATER = 21.25; CELLAR = 14.0
RA = 12.6                                   # the arena's edge
white_a = mat('tower_white_a', '#cfcdc2', .85); white_b = mat('tower_white_b', '#bfbeb5', .88); white_c = mat('tower_white_c', '#dad7ca', .85); white_d = mat('tower_white_d', '#a7a9a4', .9)
red_a = mat('tower_red_a', '#a03c2e', .82); red_b = mat('tower_red_b', '#8c3429', .85); red_c = mat('tower_red_c', '#b14c39', .82)
verd_a = mat('verdigris_a', '#5e9786', .6); verd_b = mat('verdigris_b', '#4b7f73', .65); verd_c = mat('verdigris_c', '#74ab97', .6); rust_l = mat('rust_light', '#a5673f', .8); board = mat('board_pale', '#8d7050', .9); copper = mat('copper_old', '#8d5a3e', .45, metal=True)
silk_a = mat('moth_silk_a', '#b9c4bf', .95); silk_b = mat('moth_silk_b', '#96a5a3', .95); glass_d = mat('glass_dark', '#1d2c36', .15); glass_p = mat('glass_pale', '#8fb0b4', .12); moon_g = mat('moon_pane', '#8fb8e0', .3, glow=.8, var=.1)
bone_a = mat('whale_bone_a', '#cbc4ae', .85); bone_b = mat('whale_bone_b', '#b3ab94', .9); soot = mat('soot_stone', '#2b2f33', .95); hint_tide = mat('hint_tide', '#2f6f92', .5); hint_blast = mat('hint_blast', '#94462a', .5); hint_gale = mat('hint_gale', '#6fa58c', .5)
WHITE = [white_d, white_b, white_a, white_c]; RED = [red_b, red_a, red_c]; VERD = [verd_b, verd_a, verd_c]; SILK = [silk_b, silk_a]; BONE = [bone_b, bone_a]
FLAG = [stone_b, stone_a, stone_c, stone_a]; PLACES = []; TIMES = {}; LAST = []   # LAST: painted at the very end (rubble boxes must stay pure)
def hash2(i, j, s=0):
    """canvas.hash2 with 32-bit arithmetic: the same numbers, three times as fast."""
    h = np.atleast_1d(np.asarray(i)).astype(np.int32).astype(np.uint32)*np.uint32(374761393)+np.atleast_1d(np.asarray(j)).astype(np.int32).astype(np.uint32)*np.uint32(668265263)+np.uint32(int(s)*982451653 & 0xffffffff)
    h ^= h >> np.uint32(13); h *= np.uint32(1274126177); h ^= h >> np.uint32(16); return (h & np.uint32(0xffff)).astype(np.float32)/65535
def noise2(x, z, scale, seed=0):
    x = np.asarray(x, np.float32)/scale; z = np.asarray(z, np.float32)/scale; i = np.floor(x); j = np.floor(z); f = x-i; g = z-j; f = f*f*(3-2*f); g = g*g*(3-2*g)
    a = hash2(i, j, seed); b = hash2(i+1, j, seed); c = hash2(i, j+1, seed); d = hash2(i+1, j+1, seed); a = a+(b-a)*f; c = c+(d-c)*f; return a+(c-a)*g
def rad(d): return math.radians(d)
def P(a, r, y): return (TX+math.cos(rad(a))*r, y, TZ+math.sin(rad(a))*r)
def place(kind, name, pos, **k): PLACES.append(dict(kind=kind, name=name, pos=tuple(round(float(q), 3) for q in pos), **k))
def Rout(y): return 7.95+2.6*np.clip((64-y)/42, 0, 1.0)**2.1
def sec(a, a0, a1): return ((a-a0) % 360) < (a1-a0)
def adiff(a, b): return (a-b+180) % 360-180
def grain(x, y, z, s=0): return hash2(np.floor(x/V)+np.floor(y/V)*7, np.floor(z/V)-np.floor(y/V)*3, s)
def shell(w, y0, y1, r0, r1, fn, a0=None, a1=None, step=4.0, c=TOWER, only=None):
    """Paint round the tower's axis: fn(r, a, x, z, y) -> material ids (0 leaves alone); arrays are columns x heights;
    only(r, a, y) -> where there may be anything at all (then fn gets flat lists of just those cells)."""
    y = y0
    while y < y1-1e-6:
        e = min(y+step, y1); B = Brush((c[0]-r1, y, c[1]-r1), (c[0]+r1, e, c[1]+r1)); X, Z = np.broadcast_arrays(B.X[:, 0, :], B.Z[:, 0, :]); r = np.hypot(X-c[0], Z-c[1]); a = np.degrees(np.arctan2(Z-c[1], X-c[0])) % 360
        m = (r < r1)&(r >= r0)
        if a0 is not None: m &= sec(a, a0, a1)
        i, k = np.nonzero(m)
        if len(i):
            q = [t[i, k][:, None].astype(np.float32) for t in (r, a, X, Z)]+[B.Y[0, :, 0][None, :]]
            if only is None: o = fn(*q)
            else:
                o = np.zeros((len(i), B.a.shape[1]), np.uint8); u, v = np.nonzero(np.broadcast_to(only(q[0], q[1], q[4]), o.shape))
                if len(u): o[u, v] = fn(q[0][u, 0], q[1][u, 0], q[2][u, 0], q[3][u, 0], q[4][0, v])
            B.a[i, :, k] = np.broadcast_to(o, (len(i), B.a.shape[1])); B.to(w)
        y = e
def courses(u, y, course, seed):
    """Laid stones: distance to the nearest joint, and a random number for each stone."""
    r = y/course+.22*(noise2(u, y*0+3, 1.7, seed)-.5); row = np.floor(r); wd = course*(1.2+.8*hash2(row, row*0+1, seed)); q = u/wd+hash2(row, row*0+7, seed)*9; col = np.floor(q)
    return np.minimum(np.minimum(r-row, row+1-r)*course, np.minimum(q-col, col+1-q)*wd), hash2(row*31, col, seed)
def flags(x, z, s=.8, seed=0):
    """Uneven paving: joint distance and stone number."""
    row = np.floor(z/s+.15*(noise2(x, z, 2, seed)-.5)); f = z/s+.15*(noise2(x, z, 2, seed)-.5)-row; wd = s*(1+.9*hash2(row, row*0+2, seed)); q = x/wd+hash2(row, row*0+4, seed)*7; col = np.floor(q)
    return np.minimum(np.minimum(f, 1-f)*s, np.minimum(q-col, col+1-q)*wd), hash2(row, col, seed+1)
def mixn(n, g, k=.25): return np.clip(n*(1-k)+g*k, 0, .999)

# ================================================================ the lighthouse: outside
RINGS = [(23.4, .34, .5), (31.6, .2, .32), (40.0, .22, .36), (49.0, .2, .3), (57.2, .22, .34)]
def body(w):
    def f(r, a, x, z, y):
        u = np.radians(a)*9.0; ro = Rout(y)+np.where(y < 23.4, .42, 0); ledge = np.zeros_like(y)
        for ry, out, h in RINGS: ledge = np.maximum(ledge, np.where(np.abs(y-ry) < h/2, out, 0))
        d = ro+ledge-r; j, n = courses(u, y, .56, 3); g = grain(x, y, z, 1); wear = .55*noise2(u, y, 2.4, 5)+.3*noise2(u, y, .7, 6)+.15*g
        low = np.clip((31-y)/9, 0, 1); streak = noise2(u*2.2, y*.12, 1, 8)
        t = ((y-22)/17.0-a/360+.25) % 1; e = .025*(noise2(u, y, 1.2, 9)-.5); red = (t+e < .40)&(y > 27)&(y < 61.5)
        o = np.where(red, pal(mixn(wear, n, .4), RED), pal(mixn(wear*.8+.15, n, .5), WHITE))
        bare = wear+low*.16+(streak > .8)*.06 > .64; o = np.where(bare, pal(mixn(n, g), [stone_b, stone_a, white_d]), o)
        o = np.where((streak*.6+g*.4 > .76)&(y < 62), np.where(red&~bare, red_b, white_d), o); o = np.where(ledge > 0, pal(mixn(n, g, .4), [white_d, white_b, stone_a]), o)
        o = np.where((noise2(u, y, .9, 11)*.6+g*.4 < low*.55)&(d < .25), pal(g, [rock_moss, leaf_c, rock_moss]), o)
        show = bare|(wear < .30)|(n > .55); o = np.where((j < .045)&(d < .17)&show, stone_gap, o); o = np.where((j < .045)&(d < .063)&show, 0, o); o = np.where(bare&(d < .063)&(n > .4), 0, o)
        # the inner face
        di = r-Ri; ji, ni = courses(np.radians(a)*7, y, .5, 23); wi = noise2(np.radians(a)*7, y, 1.9, 25)
        q = pal(mixn(ni, g, .3), [stone_a, stone_c, white_d, white_b]); q = np.where(wi > .66, pal(g, [white_d, white_b]), q); q = np.where((wi*.7+g*.3 < .30)|(y < 25)&(wi*.6+g*.4 > .5), rock_moss, q); q = np.where(y < WATER+.5+wi*.5, pal(g, [soot, rock_d, rock_moss]), q)
        q = np.where((ji < .045), stone_gap, q); q = np.where((ji < .045)&(di < .063)|(ni > .86)&(di < .063), 0, q)
        o = np.where(di < .3, q, np.where(d < .5, o, stone_b)); return np.where((d > 0)&(di > 0), o, 0)
    core = lambda r, a, x, z, y: np.where(r < Rout(y)-.4, stone_b, 0); shell(w, 21.0, 64.2, Ri+.2, 11.4, core)
    shell(w, 21.0, 64.2, Ri, 11.4, f, only=lambda r, a, y: (r < Ri+.32)|(r > Rout(y)-.1-.4)&(r < Rout(y)+.45+.1))
    # the drowned cellar and the empty inside
    def g(r, a, x, z, y):
        ji, ni = courses(np.radians(a)*7, y, .5, 23); g = grain(x, y, z, 1); o = np.where(r > Ri, np.where(ji < .05, stone_gap, pal(mixn(ni, g), [soot, rock_d, rock_moss, stone_b])), np.where(y < WATER, water, AIR))
        fl = CELLAR+.5*noise2(x, z, 2, 31); return np.where(y < fl, pal(mixn(noise2(x, z, .8, 32), g), [soot, rock_d, dirt_a]), o)
    shell(w, CELLAR-.5, 23, 0, Ri+.5, lambda r, a, x, z, y: np.where((r > Ri)&(y > 21), 0, g(r, a, x, z, y)))
def buttress(w, a, gate=False):
    ca, sa = math.cos(rad(a)), math.sin(rad(a)); c = P(a, 11, 0); B = Brush((c[0]-3.6, 21.2, c[2]-3.6), (c[0]+3.6, 34.6, c[2]+3.6)); q = (B.X-TX)*ca+(B.Z-TZ)*sa; s = -(B.X-TX)*sa+(B.Z-TZ)*ca; Y = B.Y
    prof = np.where(Y < 22.7, 13.9, np.where(Y < 27.2, 13.5-np.clip(Y-26.2, 0, 1)*.9, np.where(Y < 31, 12.4-np.clip(Y-30, 0, 1)*1.0, 11.1-np.clip(Y-31.6, 0, 3)*.75))); hw = np.where(Y < 22.7, .95, np.where(Y < 27.2, .78, np.where(Y < 31, .66, .54)))
    d = np.minimum(prof-q, hw-np.abs(s)); face = prof-q < hw-np.abs(s); u = np.where(face, s, q+20); j, n = courses(u, Y, .5, int(a)); g = grain(B.X, Y, B.Z, 4); m = (d > 0)&(q > 6+3.3)
    cap = ((Y > 26.0)&(Y < 27.4)|(Y > 29.8)&(Y < 31.2)|(Y > 31.6))&(prof-q < .3); o = pal(mixn(n, g, .35), [stone_b, stone_a, white_d, stone_c]); o = np.where(cap, pal(g, [white_d, white_b]), o); o = np.where(noise2(u+Y*.3, Y, .8, 6)*.6+g*.4 < np.clip((30-Y)/9, 0, 1)*.5, rock_moss, o); o = np.where((j < .045)&(d < .16), stone_gap, o)
    B.paint(m, o); B.paint(m&(d < .063)&((j < .045)|(n > .8)), 0); w.put(B.o, B.a)
def window(w, a, y, ww=.95, hh=2.0, glass=.6, seed=0, glow=None, surround=True):
    """An arched window through the wall with a stone frame, a sill and iron bars."""
    ro = float(Rout(y+1)); c = P(a, (Ri+ro)/2, y); s = (ro-Ri)/2+1.2; B = Brush((c[0]-s-.6, y-.6, c[2]-s-.6), (c[0]+s+.6, y+hh+.9, c[2]+s+.6)); ca, sa = math.cos(rad(a)), math.sin(rad(a)); X, Z = B.X-TX, B.Z-TZ
    q = X*ca+Z*sa; t = -X*sa+Z*ca; r = np.hypot(X, Z); v = B.Y-y; R = Rout(B.Y); h = ww/2; spl = 1+.35*np.clip((q-Ri-.5)/3, 0, 1); hs = hh-h
    def arch(e): return (np.abs(t) < h*spl+e)&(v > -e*.0)&(v < hs)|(t*t+(v-hs)**2 < (h*spl+e)**2)&(v >= hs)
    g = grain(B.X, B.Y, B.Z, 7); inn = (r > Ri-.25)&(q > 0)
    if surround:
        B.paint(arch(.26)&inn&(r < R+.14)&(r > R-.4), pal(g, [stone_a, white_d, stone_c])); k = np.floor(v/.38); B.paint(arch(.26)&inn&(r < R+.14)&(r > R-.4)&(np.abs(v/.38-k-.05) < .1)&(v < hs), stone_gap)
        B.paint((np.abs(t) < h*1.35+.4)&(v > -.3)&(v < 0)&(r > R-.4)&(r < R+.3)&(q > 0), pal(g, [white_d, stone_c])); B.paint(arch(.16)&(r > Ri-.12)&(r < Ri+.2)&(q > 0), pal(g, [stone_c, stone_a]))
    B.paint(arch(0)&inn&(r < R+.4)&(v > 0), AIR); zq = Ri+.45
    if glass > 0:
        pane = np.floor(t/.3+.5); pr = np.floor(v/.42); on = hash2(pane+seed, pr, 5) < glass; gl = arch(0)&(v > 0)&(np.abs(q-zq) < .045); B.paint(gl&on, glow if glow else np.where(hash2(pane, pr+seed, 8) > .42, moon_g, glass_d)); B.paint(arch(0)&(v > 0)&(np.abs(q-zq) < .07)&((np.abs(t/.3+.5-pane) < .16)|(np.abs(v/.42-pr) < .13)), iron)
    w.put(B.o, B.a)
def doorway(w, a, y, ww, hh, r1=None):
    """An arched way through the wall, floor at y."""
    c = P(a, 9, y); B = Brush((c[0]-4, y-.4, c[2]-4), (c[0]+4, y+hh+.8, c[2]+4)); ca, sa = math.cos(rad(a)), math.sin(rad(a)); X, Z = B.X-TX, B.Z-TZ; q = X*ca+Z*sa; t = -X*sa+Z*ca; r = np.hypot(X, Z); v = B.Y-y; R = Rout(B.Y); h = ww/2; hs = hh-h; g = grain(B.X, B.Y, B.Z, 7)
    def arch(e): return ((np.abs(t) < h+e)&(v < hs)|(t*t+(v-hs)**2 < (h+e)**2)&(v >= hs))&(v > -.35)&(q > 0)
    n = np.floor(np.where(v < hs, v/.42, np.arctan2(v-hs, t)*2.6)); m = arch(.34)&(((r > R-.4)&(r < R+.18))|(r > Ri-.12)&(r < Ri+.25)); B.paint(m, pal(mixn(hash2(n, np.sign(t), 3), g), [stone_a, white_d, stone_c])); B.paint(arch(.02)&(r > Ri-.2)&(r < (r1 or 12)), AIR); B.paint(arch(.02)&(r > Ri-.05)&(r < R+.2)&(v < 0), pal(g, STONE)); w.put(B.o, B.a)
def porch(w):
    """The great south door: a gabled hood, a wheel of brass rays, two leaves torn off their hinges."""
    z0 = TZ+9.6; B = Brush((-3.4, 21.4, z0), (3.4, 30.2, TZ+13.2)); x = np.abs(B.X); v = B.Y-22; zf = TZ+12.6; g = grain(B.X, B.Y, B.Z, 5); j, n = courses(B.X+np.where(x > 2.3, B.Z, 0), B.Y, .5, 41)
    gable = 5.2+(3.05-x)*.85; m = (x < 2.75)&(v < gable-.25)&(B.Z < zf); o = pal(mixn(n, g), [stone_a, white_d, stone_b, stone_c]); o = np.where(j < .045, stone_gap, o); B.paint(m, o); B.paint((x < 3.15)&(v > gable-.32)&(v < gable+.1)&(B.Z < zf+.35), pal(g, SLATE))
    B.paint((x < 3.0)&(v < .55)&(B.Z < zf+.2), pal(mixn(n, g), [stone_b, stone_a]))
    for e, zz, col in ((.55, zf+.1, white_d), (.3, zf-.12, stone_c)):
        a = ((x < 1.5+e)&(v < 2.7)|(B.X**2+(v-2.7)**2 < (1.5+e)**2)&(v >= 2.7)); B.paint(a&(B.Z < zz)&(B.Z > zf-.5), pal(g, [col, white_b, stone_a]))
    a = ((x < 1.5)&(v < 2.7)|(B.X**2+(v-2.7)**2 < 1.5**2)&(v >= 2.7)); B.paint(a&(v > 0), AIR); B.paint(a&(v <= 0), pal(n, FLAG))
    # a brass sun over the arch
    q = np.hypot(B.X, v-5.55); an = np.arctan2(v-5.55, B.X); B.paint((q < .95)&(v > 4.7)&(B.Z > zf-.1)&(B.Z < zf+.12)&((q < .34)|(np.abs(np.sin(an*6)) < .32)), brass); w.put(B.o, B.a)
    doorway(w, 90, 22, 3.0, 4.2)
    for s, tilt in ((-1, .25), (1, -.5)):   # the leaves: one hangs, one lies in the passage's side
        B = Brush((s*1.5-1.2, 22, TZ+7.3), (s*1.5+1.2, 26, TZ+10.4)); d = B.X-s*(1.36+(B.Y-22)*.03*tilt); b = np.floor(B.Z/.26); B.paint((np.abs(d) < .075)&(B.Z > TZ+7.7)&(B.Z < TZ+9.1)&(B.Y < 24.9+.4*np.sin(b*2.1+s)), pal(hash2(b, np.floor(B.Y/.9), 3+s), [wood_dark, wood_wet, wood_b])); B.paint((np.abs(d) < .11)&(B.Z > TZ+7.7)&(B.Z < TZ+9.1)&((np.abs(B.Y-22.7) < .08)|(np.abs(B.Y-24.2) < .08)), rust); w.put(B.o, B.a)
def ring_rail(w, y, r, a0, a1, gaps=(), h=1.0, post=9, mt=None, broken=.0, seed=0):
    """An iron railing round the tower: posts, two rails, some torn."""
    mt = mt or iron; step = 360/round(360/post)
    def f(rr, a, x, z, v):
        v = v-y; k = np.floor(a/step+.5); d = np.abs(a-k*step)*math.pi/180*r; b = np.abs(rr-r); bad = hash2(np.floor(a/step), v*0, seed+3) < broken; ok = np.ones_like(a, bool)
        for g0, g1 in gaps: ok = ok&~sec(a, g0, g1)
        m = (np.hypot(d, b) < .075)&(v < h+.06)|(b < .055)&((np.abs(v-h) < .05)|(np.abs(v-h*.52) < .04))&~bad|(np.hypot(d, b) < .12)&(np.abs(v-h-.1) < .1); fine = np.abs((a/step*6) % 1-.5) < .13; m = m|fine&(b < .04)&(v < h)&~bad&(v > h*.5)
        return np.where(m&ok, np.where(grain(x, v, z, 2) > .72, rust, mt), 0)
    shell(w, y, y+h+.25, r-.15, r+.15, f, a0, a1)
STAIR6 = (340.0, 258.0)                     # the open stair outside: from the balcony (340) backwards to the arena (258)
def s6(a): return ((STAIR6[0]-a) % 360)/(STAIR6[0]-STAIR6[1])
def s6r(t): return 9.35+2.0*smooth(.05, .85, t)
def crown(w):
    """The balcony on iron scrolls, and over it the great overhang: stone fins, arches, the arena's paving."""
    N = 24; hatch = lambda t, r: (t > .455)&(t < 1.0)&(np.abs(r-s6r(t)) < 1.06)
    def bal(r, a, x, z, y):
        g = grain(x, y, z, 3); j, n = flags(np.radians(a)*9, r*1.0, .7, 5); ro = np.where(y > 62.72, 10.45, np.where(y > 62.5, 10.25, 10.05)); o = pal(mixn(n, g), FLAG); o = np.where((j < .04)&(y > 62.85), stone_gap, o); o = np.where(r > 9.9, pal(g, [white_d, white_b, stone_c]), o)
        out = np.where((r < ro)&(y < F5)&(y > 62.3), o, 0)
        k = np.floor(a/15); da = (a/15-k-.5)*15*math.pi/180*r; s = (r-7.9)/2.3; sc = 62.3-2.6*np.sqrt(np.clip(1-s, 0, 1)); out = np.where((np.abs(da) < .17)&(y < 62.32)&(y > sc)&(y < sc+.5+1.0*(1-s)**3), np.where(g > .7, rust, iron), out)
        out = np.where((np.abs(da) < .13)&(np.hypot(r-9.05, y-61.45) < .34)&(np.hypot(r-9.05, y-61.45) > .17), iron, out); return out
    shell(w, 59.4, F5, 7.7, 10.5, bal, only=lambda r, a, y: (y > 62.25)|(np.abs((a/15) % 1-.5)*15*math.pi/180*r < .2))
    def fins(r, a, x, z, y):
        g = grain(x, y, z, 3); k = np.floor(a/15); da = (a/15-k-.5)*15*math.pi/180*r; s = np.clip((r-7.8)/4.6, 0, 1); low = 64.3+4.6*np.sqrt(1-(1-s)**2); u = np.where(np.abs(da) < .28, r, a*.2); j, n = courses(u, y+k*.17, .48, 51)
        o = np.where((r > 10.5)|(y > 68.5), pal(mixn(n, g, .35), [white_d, white_b, white_a, white_a]), pal(mixn(n, g, .35), [stone_b, stone_a, stone_b, stone_c])); o = np.where((j < .04), np.where(r > 10.5, stone_a, stone_gap), o); hw = np.where(s > .8, .42, .3); m = (np.abs(da) < hw)&(y > low)|(np.abs(da) < hw+.12)&(y > low)&(y < low+.32)
        c = np.abs(((a+7.5)/15 % 1-.5)*15*math.pi/180*r); hwz = 1.12; ar = (r > 10.7)&(r < 12.35)&(y > 66.9)&((c > hwz)|(y-67.35 > np.sqrt(np.clip(hwz**2-c*c, 0, 9)))); m = m|ar
        m = m|(y > 68.55)&(r < 12.5)|(y > 68.8)&(r < 12.75)|(y > 64.1)&(r < 8.05)
        o = np.where((y > 68.8)&(r > 12.3), pal(mixn(hash2(np.floor(a/3), k*0, 3), g), [white_b, white_c, white_a]), o); t = s6(a); st = F5+t*7
        away = (t < 1.0)&(np.abs(r-s6r(t)) < 1.12)&(y > st-.4)&(y < st+3.0); return np.where(m&~away, o, 0)
    shell(w, 64.2, 69.4, 7.0, 12.8, fins, only=lambda r, a, y: (y > 68.5)|(r > 10.6)&(y > 66.8)|(r < 8.1)|(np.abs((a/15) % 1-.5)*15*math.pi/180*r < .6))
    def deck(r, a, x, z, y):
        g = grain(x, y, z, 6); n1 = noise2(x, z, 1.3, 61); ring = np.floor((r+.25)/.95); wd = 360/np.maximum(np.round(ring*2*math.pi*.95/1.35), 1); q = a/wd+(ring % 2)*.5; col = np.floor(q); j = np.minimum(np.minimum((r+.25)/.95-ring, ring+1-(r+.25)/.95)*.95, np.minimum(q-col, col+1-q)*wd*math.pi/180*r); n = hash2(ring, col, 62)
        o = pal(mixn(n*.7+n1*.3, g, .2), [stone_b, stone_a, white_d, stone_c]); ray = np.abs(((a+11.25)/22.5 % 1)-.5)*22.5; star = ray < 6.5*(1-np.clip((r-3.4)/6.2, 0, 1)); big = np.abs(((a+22.5)/45 % 1)-.5)*45 < 9*(1-np.clip((r-3.4)/7.2, 0, 1))
        o = np.where((star)&(r > 3.4), pal(mixn(n, g, .4), [slate_a, slate_b, slate_c]), o); o = np.where(big&(r > 3.4), pal(mixn(n, g, .4), [white_a, white_b, white_c]), o); o = np.where((np.abs(r-3.45) < .07)|(np.abs(r-10.75) < .07)|(np.abs(r-11.05) < .05), brass, o); band = (r > 10.8)&(r < 11.0); o = np.where(band, slate_c, o)
        o = np.where((j < .035)&~band, stone_gap, o); crack = np.abs(noise2(x, z, 2.7, 66)-.5) < .012; o = np.where(crack&(r > 3.6), stone_gap, o); o = np.where(noise2(x, z, 1.9, 67)*.7+g*.3 > .80, soot, o)
        edge = r < 12.7-.35*(noise2(x, z, .9, 63) > .72); m = edge&(y > 69.2); m = m&~((y > 69.93)&(j < .035)&(g > .3)); t = s6(a); return np.where(m, np.where(hatch(t, r), 0, np.where(r > 12.3, pal(g, [white_b, white_a]), o)), 0)
    shell(w, 69.2, TOP, 0, 12.8, deck)
    # the lamp's stepped base: three rings with a brass lip, left empty on top for the great lamp
    def base(r, a, x, z, y):
        n = np.floor((r > 2.5)*3+(a/18)); g = grain(x, y, z, 6); h = np.where(r < 2.05, 1.15, np.where(r < 2.6, .78, np.where(r < 3.2, .4, 0))); lip = (np.abs(r-2.0) < .06)|(np.abs(r-2.55) < .06)|(np.abs(r-3.14) < .06); o = pal(mixn(hash2(np.floor(a/20+(r > 2.05)*.5), np.floor(y/.38), 9), g), [white_d, white_b, white_a]); o = np.where((np.abs(a/20-np.round(a/20)) < .03), stone_gap, o); o = np.where(lip&(y-TOP > h-.13), brass, o); return np.where(y-TOP < h, o, 0)
    shell(w, TOP, TOP+1.25, 0, 3.3, base)
    ring_rail(w, F5, 10.2, 0, 359.99, gaps=[(258, 338)], h=1.05, post=7.5, broken=.08, seed=1)
def stair_out(w):
    """The open stair round the outside, from the balcony up through the overhang."""
    n = 28
    def f(r, a, x, z, y):
        t = s6(a); k = np.floor(t*n); top = F5+(k+1)*7/n; c = r-s6r(t); g = grain(x, y, z, 8); ln = F5+t*7; o = pal(mixn(hash2(k, np.floor(r/.8), 5), g), [stone_a, stone_c, white_d]); nose = (t*n-k)*82/n*math.pi/180*r < .08; o = np.where(nose&(y > top-.13), white_a, o)
        m = (np.abs(c) < 1.05)&(y < top)&(y > ln-.55); kk = np.floor(a/7.5); fin = np.abs((a/7.5-kk-.5)*7.5*math.pi/180*r) < .22; sup = fin&(r < s6r(t)+1.0)&(y < ln-.4)&(y > np.maximum(ln-.4-(s6r(t)+1.15-r)*1.05-.4, F5))&(y > F5+2.9-9*(r < 8.4)); m = m|sup
        hole = (np.abs(c) < 1.02)&(y >= top)&(y < top+2.9)&(t < 1); post = np.abs(((t*n/2) % 1)-.5)*2*82/n*math.pi/180*r < .07
        rl = (np.abs(c-.97) < .06)&(y >= top-.1)&((np.abs(y-ln-1.2) < .055)|(np.abs(y-ln-.72) < .04)|post&(y < ln+1.25)); inn = (np.abs(c+.97) < .06)&(y >= top-.1)&(t > .05)&((np.abs(y-ln-1.2) < .055)|post&(y < ln+1.25)); rl = (rl|inn&(t < .52))&(t < .965)&(y < 71.05)
        return np.where(t < 1, np.where(rl, iron, np.where(m, o, np.where(hole, AIR, 0))), 0)
    shell(w, F5, 71.3, 7.9, 12.75, f, STAIR6[1]-1, STAIR6[0]+1)
def broken_dome(w):
    """What is left of the lamp room: iron-and-copper ribs torn open to the south, a shard of the dome in the north, the crown ring and its rod."""
    H = 79.0; full = {22.5: .34, 67.5: .22, 112.5: .30, 157.5: .74, 202.5: 1, 247.5: 1, 292.5: 1, 337.5: .62}
    def curve(s):   # s 0..1: foot to crown ring
        if s < .42: return 12.25, TOP+s/.42*(H-TOP-1.5)
        q = (s-.42)/.58*math.pi/2; return 2.0+10.25*math.cos(q)*1.0, H-1.5+8.2*math.sin(q)
    for a, e in full.items():
        pts = [curve(e*i/22) for i in range(23)]; R0 = random.Random(int(a)); off = 0
        for i, ((r0, y0), (r1, y1)) in enumerate(zip(pts, pts[1:])):
            if e < 1 and i > 18: off += R0.uniform(-.16, .22)   # the torn end bends
            capsule(w, P(a+off*4, r0, y0), P(a+off*4+(R0.uniform(-1, 1) if e < 1 and i > 18 else 0), r1, y1), .24 if i < 9 else .2, .24 if i < 9 else .2, [iron, iron, rust][i % 3 if i > 2 else 0])
            if i % 2 == 0: b = P(a, r0, y0); B = Brush([q-.4 for q in b], [q+.4 for q in b]); B.ball(b, .3, copper); w.put(B.o, B.a)
        b = P(a, 12.2, TOP); B = Brush((b[0]-.6, TOP-.1, b[2]-.6), (b[0]+.6, TOP+1.2, b[2]+.6)); B.cyl(b[0], b[2], TOP-.1, TOP+.95, .5, stone_c, .36); B.cyl(b[0], b[2], TOP+.8, TOP+1.0, .46, copper); w.put(B.o, B.a)
    def shard(r, a, x, z, y):   # copper plates over the ribs; the edge is torn
        yc = np.clip((y-(H-1.5))/8.2, 0, 1); rs = 2.0+10.25*np.sqrt(1-yc**2)+.12; d = np.abs(r-rs); g = grain(x, y, z, 9); q = np.radians(a)*9; tear = noise2(q, y, 2.2, 71)*1.0+noise2(q, y, .6, 72)*.35; left = np.minimum((adiff(a, 247.5)+47), 47-adiff(a, 247.5))/14; m = (d < .15)&(tear < .52+left*.55)&(y > H-1.9+.8*tear)&(left > 0)
        seam = (np.abs(((a+22.5)/11.25 % 1)-.5) > .44); row = np.floor(y/1.1+np.floor((a+22.5)/11.25)*.5); o = pal(mixn(hash2(row, np.floor((a+22.5)/11.25), 4)*.6+noise2(q, y, 1.1, 73)*.4, g), VERD+[copper]); o = np.where(seam|(np.abs(y/1.1+np.floor((a+22.5)/11.25)*.5-row) < .06), verd_b, o); return np.where(m|(seam&(d < .2)&(tear < .5+left*.55)&(left > 0)&(y > H-1.2)), o, 0)
    shell(w, H-2, H+7.2, 1.2, 12.7, shard, 195, 300, only=lambda r, a, y: np.abs(r-(2.0+10.25*np.sqrt(1-np.clip((y-(H-1.5))/8.2, 0, 1)**2)+.12)) < .25)
    def rings(r, a, x, z, y):   # the crown ring, and a hoop between the standing ribs
        g = grain(x, y, z, 9); m = (r < 2.35)&(r > 1.2)&(np.abs(y-(H+6.7)) < .28); hoop = (np.abs(r-12.25) < .2)&(np.abs(y-(H-1.6)) < .17)&(sec(a, 157.5, 337.5)); h2 = (np.abs(r-12.25) < .1)&(np.abs(y-TOP-3.6) < .09)&sec(a, 202.5, 292.5); return np.where(m, np.where(g > .6, verd_a, copper), np.where(hoop|h2, np.where(g > .7, rust, iron), 0))
    shell(w, 73, H+7.2, 1.1, 12.6, rings, only=lambda r, a, y: (r < 2.4)&(y > H+6)|(r > 12))
    # a cap on the ring, and the bent rod with its star
    B = Brush((-3, H+6.6, TZ-3), (3, H+9.2, TZ+3)); q = np.hypot(B.X-TX, B.Z-TZ); v = B.Y-(H+6.7); a = np.degrees(np.arctan2(B.Z-TZ, B.X-TX)) % 360; B.paint((q < 2.5*np.sqrt(np.clip(1-(v/2.0)**2, 0, 1)))&(q > 2.5*np.sqrt(np.clip(1-(v/2.0)**2, 0, 1))-.35)&(v > 0)&sec(a, 150, 355), pal(mixn(noise2(B.X, B.Z, .6, 3), grain(B.X, B.Y, B.Z, 2)), VERD)); w.put(B.o, B.a)
    capsule(w, (0, H+8.3, TZ-.6), (.25, H+11.4, TZ-.7), .16, .12, iron); capsule(w, (.25, H+11.4, TZ-.7), (.75, H+13.6, TZ-.8), .12, .06, iron); B = Brush((-.7, H+10.2, TZ-1.6), (1.1, H+11.9, TZ+.2)); B.ball((.22, H+11, TZ-.7), .42, brass); w.put(B.o, B.a)
    for k in range(4): b = (.42, H+12.3, TZ-.75); capsule(w, b, (b[0]+math.cos(k*1.571)*.95, b[1], b[2]+math.sin(k*1.571)*.95), .06, .05, brass)
    # leaded panes still standing between the northern ribs, and glass on the floor
    def panes(r, a, x, z, y):
        t = a/5.625; c = np.floor(t); v = y-TOP-.95; row = np.floor(v/1.15); d = np.abs(r-12.25); arc = 12.25*math.pi/180*5.625; lead = (np.abs(t-c-.5) > .5-.08/arc)|(np.abs(v/1.15-row-.5) > .5-.07); side = np.minimum((a-202.5) % 45, 45-(a-202.5) % 45)/22.5; top = 6.2-5.4*smooth(.1, .75, side)+1.6*(noise2(a/360*77, a*0, 1.7, 77)-.5); gone = hash2(c, row, 79) < .15; return np.where((d < .09)&(v > 0)&(v < top)&(v < 7), np.where(lead, iron, np.where(gone|(d > .04), 0, np.where(hash2(c, row, 78) > .4, glass_p, glass_d))), 0)
    shell(w, TOP, H-1.7, 12.1, 12.4, panes, 158, 252); shell(w, TOP, H-1.7, 12.1, 12.4, panes, 298, 337)
    # what the moths hung there: big cocoons under the gallery and in the shard, silk between them
    for i, (a, r, y, q) in enumerate(((78, 11.4, 66.6, 1.15), (104, 11.6, 65.6, 1.5), (52, 11.3, 66.9, .95), (138, 11.4, 66.2, 1.25), (196, 11.4, 66.8, 1.0), (16, 11.4, 65.9, 1.3))): cocoon(w, P(a, r, y-.4), q, 90+i, 68.7)
    for i, (a, r, y, q) in enumerate(((240, 7.6, 80.2, 1.3), (262, 6.2, 81.2, 1.6), (222, 8.6, 78.6, 1.0), (281, 8.2, 79.2, 1.1))): cocoon(w, P(a, r, y), q, 100+i, y+3.2)
def arena_edge(w):
    gaps = [(83, 97), (174, 186), (354, 6+360), (128, 135), (40, 47), (252, 300)]; ok = lambda a: ~np.logical_or.reduce([np.broadcast_to(sec(a, p, q), np.shape(a)) for p, q in gaps])
    def f(r, a, x, z, y):
        v = y-TOP; g = grain(x, y, z, 5); k = np.floor(a/7.5); d = np.abs(a/7.5-k-.5)*7.5*math.pi/180*r; b = np.abs(r-12.2); post = (d < .19)&(b < .19)&(v < .85)|(d < .25)&(b < .25)&((v < .16)|(np.abs(v-.85) < .09)); rail = (b < .17)&(np.abs(v-.74) < .1)&(hash2(k, k*0, 3) > .12)|(b < .06)&(np.abs(v-.38) < .05)
        return np.where((post|rail)&ok(a), np.where(rail&~post&(v < .5), iron, pal(mixn(hash2(k, np.floor(v/.3), 2), g), [white_d, white_b, white_a])), 0)
    shell(w, TOP, TOP+1.05, 11.9, 12.5, f)
    for i, a in enumerate((45, 135, 225, 315)):   # a foot of stone for each mirror
        p = P(a, 10.4, TOP); B = Brush((p[0]-.9, TOP-.1, p[2]-.9), (p[0]+.9, TOP+.4, p[2]+.9)); B.cyl(p[0], p[2], TOP-.1, TOP+.16, .82, stone_c); B.cyl(p[0], p[2], TOP+.1, TOP+.28, .62, white_b); w.put(B.o, B.a); place('mirror', f'mirror_{i+1}', (p[0], TOP+.28, p[2]), yaw=(a+180) % 360)

# ================================================================ the lighthouse: inside
def floor(w, y, r0=0, slots=(), kind='flag', beams=True, thick=.45, sector=None, seed=0, ragged=0.0, r1=Ri+.12):
    """A storey: paving or boards on beams. slots = [(a0, a1, r0)]: open over a stair (from r0 to the wall)."""
    def f(r, a, x, z, yy):
        g = grain(x, yy, z, seed); v = yy-y; rr = r0+ragged*(noise2(np.radians(a)*5, a*0, .7, seed+3)-.3)
        if kind == 'flag': j, n = flags(x, z, .85, seed+11); o = pal(mixn(n, g), FLAG); o = np.where((j < .04), stone_gap, o); o = np.where(noise2(x, z, 1.4, seed+5)*.7+g*.3 > .74, rock_moss, o); top = (v < 0)&~((j < .04)&(v > -.063))
        else: b = np.floor(x/.27); s = np.floor(z/2.1+hash2(b, b*0, seed)*3); n = hash2(b, s, seed+1); o = pal(mixn(n, g, .2), [wood_a, wood_c, board, wood_c]); gp = (x/.27-b > .8); o = np.where(gp, wood_dark, o); top = (v < 0)&~(gp&(v > -.063))
        m = top&(v > -thick)&(r > rr); rim = (r < rr+.42)&(r0 > 0); o = np.where(rim, pal(mixn(hash2(np.floor(a/9), r*0, 3), g), [stone_c, white_d, stone_a]), o); m = m|rim&(v > -thick-.15)&(v < .0)&(r > rr)
        if beams: c = np.abs((a/20 % 1)-.5)*20*math.pi/180*r; bm = (c < .16)&(v <= -thick)&(v > -thick-.38)&(r > rr+.1)|(np.abs(r-Ri+.25) < .2)&(v <= -thick)&(v > -thick-.3); o = np.where(bm, pal(g, [wood_dark, wood_b]), o); m = m|bm
        for a0, a1, s0 in slots: m = m&~(sec(a, a0, a1)&(r > s0))
        if sector: ed = 2.2*(noise2(r, r*0, .5, seed+9)-.5) if ragged else 0; m = m&sec(a, sector[0]+ed, sector[1]) if not ragged else m&(((a-sector[0]) % 360) < (sector[1]-sector[0]))&(np.minimum((a-sector[0]) % 360, (sector[1]-a) % 360) > 1.4+ed)
        return np.where(m, o, 0)
    shell(w, y-thick-.45, y, 0, r1, f, sector[0] if sector else None, sector[1] if sector else None)
def spiral(w, a0, a1, y0, y1, r0=5.0, stop=1.0, seed=0, rail=True, wall_until=None):
    """A stair round the inside of the wall, rising with the angle; `stop` < 1: broken off there; wall_until: closed in by a wall up to that angle."""
    span = a1-a0; n = round((y1-y0)/.25)
    def f(r, a, x, z, y):
        t = ((a-a0) % 360)/span; k = np.floor(t*n); top = y0+(k+1)*(y1-y0)/n; ln = y0+t*(y1-y0); g = grain(x, y, z, seed); al = (t*n-k)*span/n*math.pi/180*r; o = pal(mixn(hash2(k, np.floor(r/.9+k*.5), 5+seed), g), [stone_b, stone_a, stone_c]); o = np.where((al < .09)&(y > top-.13), white_d, o); o = np.where((r > 6.6)&(g > .5)&(y > top-.07), rock_moss, o); o = np.where(y < top-.3, pal(g, [stone_b, rock_d]), o)
        en = stop if stop >= 1 else stop+.03*(hash2(np.floor(r/.35), r*0, seed+2)-.5); m = (r > r0)&(y < top)&(y > np.maximum(ln-.45, y0))&(t < en); cb = (k % 3 == 1)&(r > Ri-1.1)&(y < ln-.35)&(y > ln-.45-.8*np.clip((r-Ri+1.1)/1.1, 0, 1))&(t < en-.02)&(y > y0); o = np.where(cb, stone_c, o); m = m|cb
        if rail:
            b = np.abs(r-r0-.1); post = np.abs(((t*n/3) % 1)-.5)*3*span/n*math.pi/180*r < .06; rl = (b < .055)&(y > top-.1)&((np.abs(y-ln-1.1) < .05)|(np.abs(y-ln-.65) < .035)|post&(y < ln+1.18))&(t < en-.03)&(t > .02)&(hash2(np.floor(t*n/3), k*0, seed+7) > .15); o = np.where(rl, np.where(g > .7, rust, iron), o); m = m|rl
        if wall_until: ww = (r < r0)&(r > r0-.42)&(t*span < wall_until-a0)&(y < np.maximum(ln+1.15, y0+3.7)-.25*hash2(np.floor(a/3), k*0, 4)); ju, nu = courses(np.radians(a)*r0, y, .45, seed+30); o = np.where(ww, np.where(ju < .04, stone_gap, pal(mixn(nu, g), [stone_b, stone_a, white_d])), o); m = m|ww
        return np.where((t < 1)&m, o, 0)
    def near(r, a, y): ln = y0+((a-a0) % 360)/span*(y1-y0); return (y < ln+.4)&(y > ln-1.4)|(np.abs(r-r0-.1) < .1)&(y < ln+1.4)&(y > ln-.2)|(r < r0+.05)&bool(wall_until)&(y < np.maximum(ln+1.4, y0+3.8))
    shell(w, y0, y1+1.4, r0-.45, Ri+.1, f, a0, a1, only=near)
def portal(w, y, hh=2.75):
    """The wall with a doorway across the ring at a = 180 (the way north onto a stair)."""
    x0, x1 = TX-Ri-.1, TX-4.58; B = Brush((x0, y, TZ-.35), (x1, y+3.75, TZ+.35)); g = grain(B.X, B.Y, B.Z, 3); j, n = courses(B.X+9, B.Y, .45, 81); B.paint(True, np.where(j < .04, stone_gap, pal(mixn(n, g), [stone_b, stone_a, white_d]))); c = (TX-Ri+.2+TX-5.08)/2; hw = .85
    B2 = Brush((x0, y, TZ-.5), (x1, y+3.75, TZ+.5)); q = np.abs(B2.X-c); v = B2.Y-y; B2.paint((q < hw+.24)&(v < hh+.3), pal(grain(B2.X, B2.Y, B2.Z, 4), [stone_c, white_b, white_d])); B2.paint((q < .2)&(v > hh-.02)&(v < hh+.5), brass); w.put(B.o, B.a); w.put(B2.o, B2.a); A = Brush((c-hw, y, TZ-.5), (c+hw, y+hh, TZ+.5)); A.paint(True, AIR); w.put(A.o, A.a); return c, hw
def rubble(w, name, c, size, seed=0):
    """Fallen stone that a bomb clears: the box holds only cracked_rock and air."""
    B = Brush([c[i]-size[i]/2 for i in range(3)], [c[i]+size[i]/2 for i in range(3)]); r = np.random.default_rng(seed); n = 60; pts = r.random((n, 3))*np.array(size)+B.o*V; d1 = np.full(B.a.shape, 9., np.float32); d2 = d1.copy()
    for p in pts: d = np.sqrt((B.X-p[0])**2+(B.Y-p[1])**2+(B.Z-p[2])**2); d2 = np.minimum(np.maximum(d, d1), d2); d1 = np.minimum(d, d1)
    ax = 0 if size[0] < size[2] else 2; e = np.abs((B.X, B.Y, B.Z)[ax]-c[ax])/(size[ax]/2); B.a[:] = AIR; B.paint(((d2-d1) > .06*(.4+e))&(e < .62+.38*hash2(np.floor(B.Y/.2), np.floor((B.X+B.Z)/.3), seed))|(e < .35), cracked_rock); LAST.append(B); lo, hi = B.o*V, (B.o+B.a.shape)*V; place('crack', name, (lo+hi)/2, size=tuple(float(q) for q in hi-lo))
def gear(w, c, n, R, thick=.3, teeth=16, spokes=6, mt=None, turn=0.0):
    """A cogwheel at c standing across the direction n."""
    n = np.array(n, float); n /= np.linalg.norm(n); u = np.cross(n, (0, 1, 0)) if abs(n[1]) < .9 else np.array((1., 0, 0)); u /= np.linalg.norm(u); v = np.cross(n, u); e = R+.3; B = Brush([q-e for q in c], [q+e for q in c]); X, Y, Z = B.X-c[0], B.Y-c[1], B.Z-c[2]; h = X*n[0]+Y*n[1]+Z*n[2]; p = X*u[0]+Y*u[1]+Z*u[2]; q = X*v[0]+Y*v[1]+Z*v[2]; r = np.hypot(p, q); a = np.arctan2(q, p)+turn
    pitch = 2*math.pi*R/teeth; tooth = np.abs((a*teeth/(2*math.pi)) % 1-.5) < .27; rim = (r < R)&(r > R*.8); m = rim|(r < R+min(.28, pitch*.4))&(r >= R)&tooth|(r < R*.22); sp = np.abs((a*spokes/(2*math.pi)) % 1-.5)*2*math.pi/spokes*r < .055*R+.05; m = (m|sp&(r < R*.85))&(np.abs(h) < thick/2); m = m|(r < R*.16+.05)&(np.abs(h) < thick*1.3)
    g = grain(B.X, B.Y, B.Z, 3); o = pal(mixn(noise2(p+c[1], q, .7, 5), g, .4), mt or [rust, rust_l, rust_l, copper]); B.paint(m, o); B.paint((np.abs(np.abs(h)-thick/2+.03) < .045)&((np.abs(r-R*.9) < .04)), 0); w.put(B.o, B.a)
def chain(w, a, b, s=.42, mt=None):
    a = np.array(a, float); b = np.array(b, float); L = np.linalg.norm(b-a); d = (b-a)/L; n = max(2, int(L/s)); q = np.cross(d, (.3, .1, 1.)); q /= np.linalg.norm(q); q2 = np.cross(d, q)
    for i in range(n):
        p = a+d*(i*L/n); e = p+d*(L/n*1.18); s_ = (q if i % 2 else q2)*.1
        for k in (-1, 1): capsule(w, p+s_*k, e+s_*k, .045, .045, mt or (rust if i % 5 == 0 else iron))
def cocoon(w, c, s=1.0, seed=0, hang=None):
    """A pale wrapped cocoon with teal light in its slits; hang = height of the ceiling it hangs from."""
    r = random.Random(seed); ln = (r.uniform(-.2, .2), r.uniform(-.2, .2)); B = Brush((c[0]-s, c[1]-s*1.5, c[2]-s), (c[0]+s, c[1]+s*1.5, c[2]+s)); v = (B.Y-c[1])/(s*1.35); X = B.X-c[0]-ln[0]*(B.Y-c[1]); Z = B.Z-c[2]-ln[1]*(B.Y-c[1]); a = np.arctan2(Z, X); R = .58*s*np.sqrt(np.clip(1-v*v, 0, 1))*(1+.12*np.sin(v*17+a*2+seed)+.1*np.sin(a*3+seed)); q = np.hypot(X, Z); g = grain(B.X, B.Y, B.Z, seed); m = q < R; wrap = np.sin(v*22+a*3+seed*2); B.paint(m, np.where(wrap*.5+g*.6 > .25, silk_a, silk_b)); B.paint(m&(np.abs(wrap+.75) < .16)&(q > R-.16)&(noise2(a*2, v*3, .8, seed) > .5), gloom_glow); w.put(B.o, B.a)
    if hang: 
        for k in range(3): capsule(w, (c[0], c[1]+s*1.2, c[2]), (c[0]+r.gauss(0, .5), hang, c[2]+r.gauss(0, .5)), .05, .09, silk_a)
def web(w, pts, seed=0):
    """Threads of silk between points on the walls, with little lights caught in them."""
    r = random.Random(seed)
    for p, q in zip(pts, pts[1:]):
        L = [rope_line(w, p, q, sag=r.uniform(.2, .9)+k*.5, r=.04, m=SILK[k % 2], n=9) for k in range(3)]
        for i in range(2, 8):
            capsule(w, L[0][i], L[2][min(9, i+r.randint(-1, 1))], .03, .03, silk_b)
            if r.random() < .3: b = L[2][i]; B = Brush([z-.2 for z in b], [z+.2 for z in b]); B.ball(b, .11, gloom_glow); w.put(B.o, B.a)
def silk_wall(w, a, y, s, seed=0, inside=True):
    """A mat of silk grown over the wall round angle a, height y, s metres wide, with a glowing heart."""
    def f(r, an, x, z, yy):
        t = adiff(an, a)*math.pi/180*Ri; q = np.hypot(t, (yy-y)*.8)/s; th = .32*(1-q)+.12*(noise2(t, yy, .45, seed)-.4); an2 = np.arctan2(yy-y, t); vein = np.abs(np.sin(an2*7+seed+q*3)) < .25; o = np.where(vein|(grain(x, yy, z, seed) > .75), silk_a, silk_b); o = np.where((noise2(t, yy, .5, seed+3) > .72)&(q < .6), gloom_glow, o); return np.where((Ri-r < th)&(q < 1.1), o, 0)
    shell(w, y-s*1.3, y+s*1.3, Ri-.6, Ri+.06, f, a-s*10, a+s*10)
def pipe(w, pts, r=.16, mt=None):
    for p, q in zip(pts, pts[1:]): capsule(w, p, q, r, r, mt or copper)
    for p in pts[1:-1]: B = Brush([z-r*2 for z in p], [z+r*2 for z in p]); B.ball(p, r*1.5, brass); w.put(B.o, B.a)
def wheel_valve(w, c, n, R=.35): gear(w, c, n, R, .1, 12, 5, [canvas_red, rust])
def tank(w, x, y, z, r=1.1, h=2.8, seed=0):
    B = Brush((x-r-.2, y, z-r-.2), (x+r+.2, y+h+1, z+r+.2)); q = np.hypot(B.X-x, B.Z-z); v = B.Y-y; g = grain(B.X, B.Y, B.Z, seed); dome = np.sqrt(np.clip(1-(q/r)**2, 0, 1))*.6; an = np.arctan2(B.Z-z, B.X-x); o = pal(mixn(noise2(an*r, v, .8, seed)*.8+.1, g), [verd_b, copper, copper, verd_a]); B.paint((q < r)&(v < h+dome)&(v > .3), o); B.paint((q < r+.09)&((np.abs(v-.6) < .1)|(np.abs(v-h+.1) < .1)|(np.abs(v-h/2) < .06)), iron); B.paint((q < r+.07)&(q > r-.05)&(np.abs(v-h/2-.0) < .16)&(np.abs((an*6/3.1416) % 1-.5) < .1), brass)
    for k in range(4): B.box((x+math.cos(k*1.571+.78)*r*.7-.12, y, z+math.sin(k*1.571+.78)*r*.7-.12), (x+math.cos(k*1.571+.78)*r*.7+.12, y+.5, z+math.sin(k*1.571+.78)*r*.7+.12), iron)
    w.put(B.o, B.a)
def rocks_in(w, a, r, y, n, seed, s=.5):
    R = random.Random(seed)
    for k in range(n): p = P(a+R.gauss(0, 7), r+R.gauss(0, .4), y); boulder(w, p[0], p[1]-.05, p[2], s*R.uniform(.4, 1), seed*7+k, [stone_b, stone_a, rock_b])
def brazier_foot(w, x, y, z, h=.5):
    B = Brush((x-.7, y, z-.7), (x+.7, y+h+.1, z+.7)); B.cyl(x, z, y, y+h, .6, stone_c, .42); B.cyl(x, z, y, y+.14, .68, stone_a); B.cyl(x, z, y+h-.12, y+h, .5, brass); w.put(B.o, B.a)

def sconce(w, a, y, r=None):
    """A keepers' night-light: a small oil lamp on an iron arm; they show the way up."""
    c = P(a, (r or Ri)-.42, y); capsule(w, P(a, (Ri+.05) if not r else 7.95, y-.32), (c[0], y-.3, c[2]), .05, .05, iron); B = Brush([q-.45 for q in c], [q+.5 for q in c]); q = np.hypot(B.X-c[0], B.Z-c[2]); v = B.Y-y; B.paint((q < .15)&(np.abs(v) < .19), lamp_glow); B.paint((q < .19)&(np.abs(v+.24) < .06), brass); B.paint((q < .2-.35*(v-.19))&(v >= .19)&(v < .42), iron); B.paint((q < .18)&(np.abs(v) < .2)&((np.abs(B.X-c[0]) < .035)|(np.abs(B.Z-c[2]) < .035))&(q > .13), iron); w.put(B.o, B.a)
SCONCES = [(66, 24.6), (114, 24.6), (292, 24.4), (350, 27.0), (80, 30.2), (176, 30.9), (250, 33.4), (318, 36.2), (222, 36.2), (350, 36.4), (40, 37.2), (110, 40.0), (160, 42.2), (226, 44.2), (345, 42.3), (325, 47.8), (28, 47.7), (98, 47.0), (186, 53.2), (262, 53.2), (300, 59.2), (30, 58.9), (172, 59.8), (108, 59.2), (250, 62.2), (330, 65.3), (110, 65.3), (222, 65.3)]
def f0(w):
    """The flooded foot: a broken landing at the door, black water, the stair's first stones on the far side."""
    def land(a0, a1, r0, seed):
        def f(r, a, x, z, y):
            g = grain(x, y, z, seed); rr = r0+.5*(noise2(np.radians(a)*6, a*0, .6, seed)-.4); e = np.minimum((a-a0) % 360, (a1-a) % 360); m = (r > rr)&(e > 3*noise2(r, r*0, .5, seed+2)); j, n = flags(x, z, .8, 7); o = np.where(j < .04, stone_gap, pal(mixn(n, g), FLAG)); o = np.where(y < 21.7, pal(mixn(noise2(x, y+z, .5, 5), g), [rock_moss, soot, stone_b]), o); under = r > rr+np.clip(21.3-y, 0, 3)*.75; return np.where(m&under&(y < F0-.063*((j < .04)*1)), o, 0)
        shell(w, 18.5, F0, r0-.5, Ri+.1, f, a0, a1)
    land(66, 114, 4.6, 1); land(236, 301, 4.6, 2)
    # an islet: the drowned great wheel and a heap of stones
    gear(w, (4.0, 20.9, TZ+.6), (.25, 1, .1), 1.9, .35, 18, 6); gear(w, (-3.6, 20.2, TZ-.6), (.9, .25, .5), 2.3, .4, 20, 8); boulder(w, 4.2, 20.7, TZ+.4, 1.15, 5, [stone_b, stone_a, rock_b])
    B = Brush((3.1, 20.8, TZ-.6), (5.3, 21.95, TZ+1.5)); B.cyl(4.2, TZ+.45, 20.8, 21.9, 1.05, stone_a, .95); B.paint((B.a > 0)&(hash2(np.floor(B.X/.4), np.floor(B.Z/.5), 4) > .6), stone_b); w.put(B.o, B.a)
    for k, (a, r) in enumerate(((150, 5.8), (205, 5.2), (20, 6.2), (130, 3.2), (290, 2.2))): p = P(a, r, 17.5); boulder(w, *p, 1.4, 40+k, [rock_d, soot, rock_moss]); 
    for k, (a, r, y) in enumerate(((160, 5.7, 18.6), (30, 5.9, 18.2), (220, 4.4, 17.8), (100, 2.0, 16.4))): p = P(a, r, y); cocoon(w, p, .9, 60+k)
    for k in range(3): p = P(140+k*22, 6.4-k*.3, 21.2); barrel(w, p[0], 20.75, p[2], .9, k)
    silk_wall(w, 158, 25, 1.7, 3); silk_wall(w, 215, 24.3, 1.3, 5); web(w, [P(140, 6.9, 26.8), P(200, 6.9, 26.2), P(228, 6.9, 25)], 4)
    chain(w, (-1.2, 57, TZ+.6-1.6), (-1.2, 34.1, TZ-1.0)); place('glimmers', 'over_the_water', (0, 22.4, TZ), points=[(0, 22.3, TZ+3.6), (-.4, 22.3, TZ+1.6), (-.5, 22.3, TZ-.6), (-.4, 22.3, TZ-2.8), (.3, 22.9, TZ-5.4)])
def f1(w):
    floor(w, F1, r0=2.9, slots=[(357, 427, 4.95)], kind='wood', seed=1, ragged=.5); spiral(w, 180, 307, F1, F2, seed=2, wall_until=262); c, hw = portal(w, F1); rubble(w, 'tower_rubble_1', (c, F1+1.375, TZ), (2*hw, 2.75, 1.0), 3); rocks_in(w, 172, 6.6, F1, 3, 9, .3); rocks_in(w, 176, 4.7, F1, 2, 10, .3)
    slot_rail(w, F1, 357, 424); ring_guard(w, F1, 3.15, 70, 330, 5); silk_wall(w, 150, 31, 1.5, 7); cocoon(w, P(152, 6.4, F1+1.0), .85, 11); cocoon(w, P(136, 6.5, F1+.7), .6, 12); cocoon(w, P(320, 5.9, 32.0), 1.1, 13, F2-.5); cocoon(w, P(20, 3.6, 31.9), .9, 14, F2-.5)
    for k, (a, r) in enumerate(((104, 6.2), (112, 6.3), (108, 5.5))): p = P(a, r, F1); (barrel if k else crate)(w, p[0], F1, p[2], .9, k)
    pipe(w, [P(45, 6.72, 22), P(45, 6.72, 33.4)], .17); pipe(w, [P(49, 6.75, 22), P(49, 6.75, 30), P(75, 6.7, 30), P(75, 6.7, 33.4)], .12, verd_b); wheel_valve(w, P(49, 6.5, 29.2), (-.7, 0, -.7))
def slot_rail(w, y, a0, a1, r=4.88):
    """The iron rail beside a stair hole, and across its deep end."""
    ring_rail(w, y, r-.08, a0, a1, h=1.0, post=9, broken=.1, seed=int(y)); n = 7
    for k in range(n+1): p = P(a0-.6, r+(Ri-r)*k/n, y); capsule(w, p, (p[0], y+1.0, p[2]), .05, .05, iron)
    for h in (.5, 1.0): capsule(w, P(a0-.6, r-.05, y+h), P(a0-.6, Ri, y+h), .05, .05, iron)
def ring_guard(w, y, r, a0, a1, seed): ring_rail(w, y, r, a0, a1, h=1.0, post=20, broken=.35, seed=seed, mt=rust)
def f2(w):
    """The oil room: tanks and pipes, and a wall across it whose arch has fallen in."""
    floor(w, F2, slots=[(237, 307, 4.95)], kind='flag', seed=2); slot_rail(w, F2, 237, 304); zw = TZ+1.2
    B = Brush((-Ri-.1, F2, zw), (Ri+.1, F3-.4, zw+.6)); g = grain(B.X, B.Y, B.Z, 2); j, n = courses(B.X+20, B.Y, .5, 91); m = np.hypot(B.X-TX, B.Z-TZ) < Ri+.05; B.paint(m, np.where(j < .04, stone_gap, pal(mixn(n, g), [stone_b, stone_a, stone_c, white_d]))); w.put(B.o, B.a)
    B = Brush((-2.3, F2, zw-.25), (2.3, F2+4.6, zw+.85)); v = B.Y-F2; x = np.abs(B.X); arc = lambda e: (x < 1.5+e)&(v < 2.0)|(B.X**2+(v-2.0)**2 < (1.5+e)**2)&(v >= 2.0); k = np.floor(np.where(v < 2, v/.5, np.arctan2(v-2, B.X)*2.6)); B.paint(arc(.4), pal(mixn(hash2(k, np.sign(B.X), 2), grain(B.X, B.Y, B.Z, 1)), [stone_c, white_d, stone_a])); w.put(B.o, B.a)
    A = Brush((-1.5, F2, zw-.25), (1.5, F2+2.875, zw+.85)); A.paint(True, AIR); w.put(A.o, A.a); rubble(w, 'tower_rubble_2', (0, F2+1.4375, zw+.3), (3.0, 2.875, 1.1), 7); rocks_in(w, 60, 1.6, F2, 3, 12, .4)
    tank(w, -4.6, F2, TZ-1.6, 1.15, 3.0, 1); tank(w, 5.3, F2, TZ-.4, 1.0, 2.6, 2); pipe(w, [(-4.6, F2+3.5, TZ-1.6), (-4.6, F2+4.6, TZ-1.6), (-1, F2+4.6, TZ-2.4), (5.3, F2+4.6, TZ-.4), (5.3, F2+3.2, TZ-.4)], .15); pipe(w, [(-1, F2+4.6, TZ-2.4), (-1, F3-.5, TZ-2.4)], .15); wheel_valve(w, (-3.42, F2+1.3, TZ-1.5), (1, 0, 0), .4)
    pipe(w, [P(45, 6.72, F2), P(45, 6.72, F3)], .17); 
    for k, (x, z) in enumerate(((-5.6, .3), (-5.2, -3.3), (3.6, -.2))): barrel(w, x, F2, TZ+z, 1, 20+k)
    silk_wall(w, 200, 37, 1.5, 21); silk_wall(w, 335, 37.4, 1.4, 22); cocoon(w, (1.6, F2+4.0, TZ-1.2), 1.0, 23, F3-.5); cocoon(w, (-2.4, F2+1.0, TZ-5.6), 1.0, 24); web(w, [P(200, 6.9, 38.6), P(270, 6.9, 38.9), P(335, 6.9, 38.4)], 25)
    spiral(w, 20, 147, F2, F3, seed=4); cocoon(w, P(158, 5.9, F2+.9), .8, 26); silk_wall(w, 165, 36.4, 1.2, 27); crate(w, *P(128, 6.0, F2), .9, 5); crate(w, *P(120, 5.2, F2), .7, 6)
def f3(w):
    """The broken shaft: 17 m high, the stair torn off the wall, wind roaring up through it."""
    floor(w, F3, slots=[(77, 147, 4.95)], kind='flag', seed=3); slot_rail(w, F3, 77, 144); spiral(w, 190, 370, F3, F3+8.5, stop=.235, seed=5)
    for a0, a1, y in ((281, 293, 43.6), (18, 27, 48.6), (62, 74, 50.4), (130, 146, 53.4), (300, 316, 54.4)):   # stones of the old stair still in the wall
        def f(r, a, x, z, yy, a0=a0, a1=a1, y=y): t = (a-a0) % 360; k = np.floor(t/3.6); top = y+k*.25; return np.where((yy < top)&(yy > top-.5)&(r > 5.3+.9*hash2(k, r*0, int(y))+.3*(Ri-r)*0), pal(mixn(hash2(k, r*0, 4), grain(x, yy, z, 2)), [stone_b, stone_a, stone_c]), 0)
        shell(w, y-.6, y+1.6, 5.0, Ri+.05, f, a0, a1)
    rocks_in(w, 235, 5.6, F3, 7, 31, .7); rocks_in(w, 296, 6.0, F3, 4, 32, .7); rocks_in(w, 30, 5.6, F3, 4, 33, .6)
    # galleries
    floor(w, G1, r0=4.3, kind='wood', sector=(315, 402), seed=5, ragged=.5); floor(w, 44.5, r0=3.9, kind='flag', sector=(84, 117), seed=6, ragged=.3, beams=False); floor(w, G2, r0=4.2, kind='wood', sector=(172, 292), seed=7, ragged=.5); vent(w, *P(100, 5.4, 44.5)); vent(w, *P(262, 4.2, F3)); 
    ring_rail(w, G1, 4.75, 334, 383, h=1.0, post=12, broken=.2, seed=3); ring_rail(w, G2, 4.65, 202, 268, h=1.0, post=12, broken=.25, seed=4)
    for a, y in ((322, G1), (345, G1), (368, G1), (392, G1), (180, G2), (205, G2), (232, G2), (258, G2), (284, G2), (90, 44.5), (111, 44.5)): capsule(w, P(a, 6.95, y-2.1), P(a, 4.9, y-.55), .13, .13, wood_dark if y != 44.5 else iron); capsule(w, P(a, 6.9, y-2.3), P(a, 6.9, y-.5), .13, .13, wood_dark)
    # the hanging platform: the great clock weight on its chains
    B = Brush((-2.2, 47.6, TZ-2.2), (2.2, 49.2, TZ+2.2)); q = np.hypot(B.X, B.Z-TZ); g = grain(B.X, B.Y, B.Z, 1); B.paint((q < 1.95)&(B.Y < 49)&(B.Y > 48.7), pal(mixn(hash2(np.floor(B.X/.28), B.X*0, 2)+0*q, g), WOOD)); B.paint((q < 2.05)&(q > 1.8)&(B.Y < 49.06)&(B.Y > 48.55), iron); B.paint((q < 1.2-.5*(48.7-B.Y))&(B.Y <= 48.7), pal(g, [iron, rust])); B.paint((q < .7)&(B.Y > 48.9)&(B.Y < 49)&((np.floor(B.X/V) % 3 == 0)), iron); w.put(B.o, B.a)
    for k in range(4): a = 45+k*90; chain(w, P(a, 1.85, 49), P(a, 2.95, F4-.3))
    # the great clockwork on the west and south walls
    gear(w, P(150, 6.35, 48.6), (math.cos(rad(150)), 0, math.sin(rad(150))), 2.3, .35, 22, 6); gear(w, P(122, 6.3, 50.6), (math.cos(rad(122)), 0, math.sin(rad(122))), 1.35, .3, 14, 5, [brass, copper, rust_l]); gear(w, P(48, 6.3, 53.2), (math.cos(rad(48)), 0, math.sin(rad(48))), 2.0, .35, 20, 6); gear(w, P(20, 6.35, 51.4), (math.cos(rad(20)), 0, math.sin(rad(20))), 1.2, .28, 13, 5, [brass, copper, rust_l]); gear(w, P(330, 6.3, 50.8), (math.cos(rad(330)), 0, math.sin(rad(330))), 1.7, .3, 17, 5)
    for a, y in ((150, 48.6), (122, 50.6), (48, 53.2), (20, 51.4), (330, 50.8)): capsule(w, P(a, 5.7, y), P(a, 7.2, y), .16, .16, iron)
    chain(w, P(143, 4.6, F4-.4), P(143, 4.6, 43.2)); chain(w, P(60, 4.4, F4-.4), P(60, 4.4, 46)); B = Brush((1.4, 44.4, TZ+3.0), (3.0, 46.2, TZ+4.6)); p = P(60, 4.4, 45.3); B.cyl(p[0], p[2], 44.6, 46.0, .42, rust); B.cyl(p[0], p[2], 45.2, 45.35, .47, iron); w.put(B.o, B.a)
    pipe(w, [P(45, 6.72, F3), P(45, 6.72, 47), P(41, 6.72, 48), P(41, 6.72, F4)], .17); pipe(w, [P(160, 6.75, F3), P(160, 6.75, 44.5), P(168, 6.75, 45), P(168, 6.75, F4)], .12, verd_b)
    silk_wall(w, 295, 48, 2.0, 41); silk_wall(w, 232, 54.4, 1.7, 42); silk_wall(w, 75, 47.5, 1.6, 43); silk_wall(w, 5, 42.8, 1.2, 44); web(w, [P(295, 6.9, 53.6), P(0, 6.9, 55.6), P(66, 6.9, 55.4)], 45); web(w, [P(175, 6.9, 47.6), P(235, 6.9, 46.4)], 46); cocoon(w, P(250, 6.0, G2+4.2), .9, 47, F4-.5); cocoon(w, P(350, 5.4, 54.6), 1.2, 48, F4-.5); cocoon(w, P(195, 4.6, 55.0), 1.0, 49, F4-.5); cocoon(w, P(20, 5.8, F3+.9), .9, 50)
    # a way out to the small east balcony
    doorway(w, 0, F3, 1.5, 2.8); balcony(w, 0, F3)
def vent(w, x, y, z):
    """The mouth of the wind: an iron grating with a worn stone ring."""
    B = Brush((x-1.5, y-.12, z-1.5), (x+1.5, y+.13, z+1.5)); q = np.hypot(B.X-x, B.Z-z); B.paint((q < 1.45)&(q > 1.12)&(B.Y < y+.12), pal(hash2(np.floor(np.arctan2(B.Z-z, B.X-x)*3), 0*q, 3), [stone_c, white_d])); B.paint((q < 1.15)&(B.Y < y+.06), np.where((np.floor(B.X/V) % 4 == 0)|(np.floor(B.Z/V) % 4 == 0), iron, np.where(B.Y < y-.05, gloom_glow, 0))); w.put(B.o, B.a)
def balcony(w, a, y, hw=1.8, out=1.9):
    ca, sa = math.cos(rad(a)), math.sin(rad(a)); ro = float(Rout(y)); c = P(a, ro+.8, y); B = Brush((c[0]-2.6, y-2.2, c[2]-2.6), (c[0]+2.6, y+1.2, c[2]+2.6)); q = (B.X-TX)*ca+(B.Z-TZ)*sa-ro; t = -(B.X-TX)*sa+(B.Z-TZ)*ca; v = B.Y-y; g = grain(B.X, B.Y, B.Z, 2); e = out-.35*(t/hw)**2; B.paint((q > -.6)&(q < e)&(np.abs(t) < hw)&(v < 0)&(v > -.35), pal(g, [stone_a, stone_c, white_d])); B.paint((q > -.6)&(np.abs(np.abs(t)-1.1) < .2)&(v < -.3)&(v > -2.0+1.0*np.clip(q, 0, 3)**.8*1.05), pal(g, [stone_c, white_d]))
    edge = (q > e-.16)&(q < e-.04)&(np.abs(t) < hw-.04)|(np.abs(np.abs(t)-hw+.1) < .06)&(q > 0)&(q < e-.04); B.paint(edge&(v > 0)&((np.abs(v-1) < .06)|(np.abs((t+q)/.3 % 1-.5) < .14)&(v < 1)), iron); w.put(B.o, B.a)
def f4(w):
    """The clock floor: three braziers and the barred stair to the watch room."""
    floor(w, F4, r0=3.1, kind='wood', seed=8, ragged=.3); spiral(w, 180, 307, F4, F5, seed=9, wall_until=262); c, hw = portal(w, F4); place('door', 'lamp_stair_door', (c, F4, TZ), yaw=90, group='lamp_stair', size=(2*hw, 2.75, .3), model='iron grille with a brass moth lock')
    p = P(318, 5.0, F4); brazier_foot(w, *p); place('brazier', 'lamp_stair_1', (p[0], F4+.5, p[2]), group='lamp_stair')
    q = P(62, 6.2, F4+3.0); B = Brush((q[0]-1, F4+1.4, q[2]-1), (q[0]+1.6, F4+3.1, q[2]+1.6)); v = B.Y-F4-3; B.paint((np.hypot(B.X-q[0], B.Z-q[2]) < .9+.75*np.clip(v, -9, 0)*.6)&(v < 0), pal(grain(B.X, B.Y, B.Z, 1), [stone_c, white_d, stone_a])); w.put(B.o, B.a); brazier_foot(w, *q, .3); place('brazier', 'lamp_stair_2', (q[0], F4+3.3, q[2]), group='lamp_stair')
    q = P(120, 6.1, 53.6); B = Brush((q[0]-1, 52.0, q[2]-1), (q[0]+1, 53.7, q[2]+1)); v = B.Y-53.6; B.paint((np.hypot(B.X-q[0], B.Z-q[2]) < .9+.45*v)&(v < 0), pal(grain(B.X, B.Y, B.Z, 1), [stone_c, white_d, stone_a])); w.put(B.o, B.a); brazier_foot(w, *q, .3); place('brazier', 'lamp_stair_3', (q[0], 53.9, q[2]), group='lamp_stair')
    ring_guard(w, F4, 3.35, 20, 95, 8); ring_guard(w, F4, 3.35, 200, 300, 9)
    # the clock itself: standing wheels on a frame in the south-east, dials on the wall
    gear(w, (4.4, F4+2.2, TZ+3.6), (.6, 0, .8), 1.75, .3, 20, 6, [brass, copper, rust_l]); gear(w, (2.4, F4+1.3, TZ+5.0), (.6, 0, .8), 1.05, .3, 12, 5); gear(w, (5.6, F4+4.1, TZ+2.4), (.6, 0, .8), .9, .25, 11, 5)
    for x, z in ((3.5, 5.4), (5.8, 3.2)): capsule(w, (x, F4, TZ+z), (x, F4+5.2, TZ+z), .15, .15, wood_dark)
    capsule(w, (3.3, F4+5.0, TZ+5.6), (6.0, F4+5.0, TZ+3.0), .16, .16, wood_dark); capsule(w, (3.4, F4+2.2, TZ+2.6), (5.4, F4+2.2, TZ+4.8), .12, .12, iron)
    silk_wall(w, 0, F4+3.2, 1.8, 61); silk_wall(w, 140, F4+3.2, 1.5, 62); cocoon(w, P(345, 5.9, F4+1.0), 1.0, 63); cocoon(w, P(110, 4.7, F4+4.2), .9, 64, F5-.5); web(w, [P(330, 6.9, F4+4.8), P(20, 6.9, F4+4.6), P(100, 6.9, F4+4.8), P(150, 6.9, F4+4.2)], 65); pipe(w, [P(41, 6.72, F4), P(41, 6.72, F5+5.4)], .17)
def f5(w):
    """The watch room: Maren's bed, her desk and charts, the last quiet place."""
    floor(w, F5, slots=[(237, 307, 4.95)], kind='wood', seed=12); slot_rail(w, F5, 237, 304); doorway(w, 90, F5, 1.7, 2.9, 8.4)
    B = Brush((-1.6, F5, TZ-1.6), (1.6, TOP-.8, TZ+1.6)); q = np.hypot(B.X, B.Z-TZ); a = np.degrees(np.arctan2(B.Z-TZ, B.X)) % 360; v = B.Y-F5; j, n = courses(np.radians(a)*1.2, B.Y, .5, 95); g = grain(B.X, B.Y, B.Z, 2); R = 1.0+.35*(v < .4)+.5*np.clip((v-4.4)/1.6, 0, 1)**2; B.paint(q < R, np.where(j < .04, stone_gap, pal(mixn(n, g), [white_d, stone_c, white_b]))); B.paint((q < 1.07)&((np.abs(v-1.4) < .07)|(np.abs(v-3.6) < .07)), brass); w.put(B.o, B.a)
    # bed, desk, chair, shelf, stove
    b = P(200, 5.6, F5); B = Brush((b[0]-.75, F5, b[2]-1.2), (b[0]+.75, F5+1.2, b[2]+1.2)); x, z, v = np.abs(B.X-b[0]), B.Z-b[2], B.Y-F5; B.paint((v < .45)&(v > .2), wood_a); B.paint((v < 1.1)&(z < -1.08)|(v < .8)&(z > 1.08), wood_b); B.paint((x < .68)&(v > .4)&(v < .62+.05*np.sin(B.X*9+B.Z*5))&(np.abs(z) < 1.06), np.where(z > -.5, np.where(np.floor(z/.35) % 2 == 0, canvas_blue, canvas_cream), plaster_a)); B.paint((x < .5)&(v > .6)&(v < .8)&(z < -.6)&(z > -1.0), canvas_cream); w.put(B.o, B.a)
    d = P(20, 5.4, F5); B = Brush((d[0]-.6, F5, d[2]-1.1), (d[0]+.6, F5+1.3, d[2]+1.1)); x, z, v = B.X-d[0], B.Z-d[2], B.Y-F5; B.paint((v > .8)&(v < .9), wood_c); B.paint((np.abs(np.abs(x)-.5) < .08)&(np.abs(np.abs(z)-1.0) < .08)&(v < .85), wood_b); B.paint((v >= .9)&(v < .96)&(np.abs(x) < .4)&(np.abs(z+.1) < .5), canvas_cream); B.paint((np.hypot(x-.2, z-.75) < .1)&(v < 1.25)&(v > .88), brass); B.paint((np.hypot(x-.2, z-.75) < .07)&(v < 1.33)&(v > 1.24), lamp_glow); B.paint((np.abs(x+.1) < .2)&(np.abs(z+.8) < .15)&(v > .9)&(v < 1.15), canvas_red); w.put(B.o, B.a)
    s = P(150, 6.1, F5); B = Brush((s[0]-.6, F5, s[2]-.6), (s[0]+.6, F5+1.5, s[2]+.6)); B.cyl(s[0], s[2], F5+.2, F5+1.2, .42, iron); B.cyl(s[0], s[2], F5+1.15, F5+1.3, .5, iron); B.cyl(s[0], s[2], F5, F5+.25, .34, iron); B.paint((B.X-s[0] > .3)&(np.abs(B.Z-s[2]) < .16)&(np.abs(B.Y-F5-.65) < .14)&(B.a > 0), window_glow); w.put(B.o, B.a); pipe(w, [(s[0], F5+1.2, s[2]), (s[0], F5+4.6, s[2]), P(150, 7.8, F5+4.9)], .11, iron)
    def shelf(r, a, x, z, y):
        v = y-F5; k = np.floor(v/.5); c = np.floor(np.radians(a)*Ri/.11); bk = (hash2(c, k, 3) < .8)&(v/.5-k < .55+.3*hash2(c, k, 4))&(r > 6.6); return np.where((v < 2.3)&(r > 6.5), np.where((v/.5-k < .12)|(np.minimum((a-318) % 360, (350-a) % 360) < .7), wood_b, np.where(bk, pal(hash2(c, k, 5), [canvas_red, canvas_blue, wood_c, leaf_b, plaster_b]), 0)), 0)
    shell(w, F5, F5+2.4, 6.45, Ri+.05, shelf, 318, 350)
    def chart(r, a, x, z, y): v = y-F5; t = adiff(a, 20)/9; return np.where((np.abs(t) < 1)&(v > 1.5)&(v < 2.9)&(r > 6.9), np.where((np.abs(t) > .93)|(v < 1.57)|(v > 2.83), wood_c, np.where(noise2(t*3, v, .6, 9) > .55, canvas_blue, np.where(np.abs(noise2(t*3, v, .6, 9)-.55) < .03, wood_dark, canvas_cream))), 0)
    shell(w, F5+1.4, F5+3, 6.85, Ri+.05, chart, 9, 31); silk_wall(w, 270, F5+3.6, 1.6, 71); web(w, [P(215, 6.9, F5+5), P(330, 6.9, F5+4.8)], 72)
def lighthouse(w):
    body(w)
    for k in range(8): buttress(w, 22.5+45*k)
    crown(w)
    for i, (a, y) in enumerate(((25, 25.6), (335, 23.8), (120, 30), (90, 30.4), (270, 25.8), (212, 30.2), (260, 32.8), (330, 36), (225, 36.3), (180, 36), (60, 38.2), (130, 41.8), (180, 42.4), (300, 42), (90, 46.6), (45, 43.4), (270, 48), (200, 52.8), (270, 52.8), (340, 47.2), (100, 53.6), (15, 59.4), (90, 59.6), (160, 59.2), (270, 60.2), (45, 65), (135, 65), (180, 65.2), (0, 65.2), (330, 65.2))):
        big = y > 64; window(w, a, y, 1.15 if big else 1.0, 2.2 if big else 2.1, .25 if i % 3 == 0 else .6, i, gloom_glow if i in (3, 14, 22) or y > 64 and i % 2 else None)
    porch(w); f0(w); spiral(w, 300, 427, F0, F1, seed=1); f1(w); f2(w); f3(w); f4(w); f5(w); stair_out(w); broken_dome(w); arena_edge(w)
    for a, y in SCONCES: sconce(w, a, y)
    for B in LAST: B.to(w)
    LAST.clear()
    for a in (75, 105, 340, 262): sconce(w, a, 65.6 if a != 340 else 66.3, 8.9)

# ================================================================ the keepers' gate and the great stair
YT = [(-79.2, 6.0), (-85.9, 11.25), (-88.1, 11.25), (-94.9, 16.5), (-97.1, 16.5), (-104.4, 22.0)]
def stair_y(z):
    """Height of the great stair's steps (0.25 m each) at z."""
    zz = [q[0] for q in YT][::-1]; yy = [q[1] for q in YT][::-1]; h = np.interp(z, zz, yy); return 6+np.ceil((h-6)/.25-1e-3)*.25
def cliff(w):
    """Rock shoulders each side of the gate, so that the hill reaches the masonry."""
    for x0, x1 in ((-19, -4), (4, 23)):
        B = Brush((x0, 4.5, -90), (x1, 23.4, -75.4)); n = noise2(B.X, B.Y*.7+B.Z*.2, 3.1, 201)+.45*noise2(B.X+B.Y*.3, B.Y, 1.1, 202); st = np.floor((B.Y+n*.8)/1.25); lean = (B.Y-6)*.13+hash2(st, np.floor(B.X/2.3+st*.4), 203)*.75; far = np.clip(np.abs(B.X)-9, 0, 30)**1.35*.42; front = -77.0-lean-far-n*.9; top = 22.0+.5*(noise2(B.X, B.Z, 3, 204)-.5)-np.clip(np.abs(B.X)-15, 0, 9)*.8*(B.X > 0); m = (B.Z < front)&(B.Y < top)&(np.abs(B.X) > 4.3)
        g = grain(B.X, B.Y, B.Z, 1); cr = hash2(st, np.floor((B.X-B.Z)/1.4+st*.37), 12); o = pal(mixn(cr, g), [rock_d, rock_b, rock_a, rock_c]); o = np.where((n > .95)&(g > .35), rock_moss, o); o = np.where(top-B.Y < .22, pal(g, GRASS), np.where(top-B.Y < .7, pal(g, DIRT), o)); B.paint(m, o); w.put(B.o, B.a)
def keepers_gate(w):
    """A front of dressed stone: a deep carved arch, three sockets, two keepers standing guard."""
    zf = GZ; B = Brush((-8.4, 5.2, zf-3.2), (8.4, 22.6, zf+1.2)); X, Y, Z = B.X, B.Y, B.Z; x = np.abs(X); v = Y-6; g = grain(X, Y, Z, 5); j, n = courses(X+30, Y, .62, 211); o = np.where(j < .05, stone_gap, pal(mixn(n, g), [stone_b, stone_a, stone_c, white_d])); low = noise2(X, Y, 1.1, 213)*.6+g*.4 < .16+.34*np.clip((5-v)/5, 0, 1); o = np.where(low, rock_moss, o)
    top = np.where(x < 4.6, 13.0+np.sqrt(np.clip(4.6**2-x*x, 0, 99))*.55, np.where(x < 7.6, 11.3-(x-4.6)*.45, 0)); bat = .035*np.clip(12-v, 0, 12); wall = (x < 7.4+bat)&(v < top)&(Z < zf-.35+bat*.6)&(Z > zf-3.0); B.paint(wall, o)
    B.paint((v < top+.05)&(v > top-.42)&(x < 7.75)&(Z < zf+.05)&(Z > zf-3.0), pal(g, [white_d, stone_c, white_b])); B.paint((v < top+.3)&(v >= top)&(x < 7.6)&(Z < zf-.2)&(Z > zf-2.8)&(noise2(X, Z, .7, 9)*.7+g*.3 > .5), rock_moss)
    for s in (-1, 1):   # pilasters
        px = X-s*5.35; p = (np.abs(px) < .72)&(v < 11.2)&(Z < zf+.35); B.paint(p, np.where(np.abs((v/1.15) % 1-.5) > .46, stone_gap, pal(mixn(n, g, .5), [stone_a, stone_c, white_d]))); B.paint((np.abs(px) < .92)&((v < .9)|(v > 10.5)&(v < 11.4))&(Z < zf+.55), pal(g, [stone_c, white_d]))
    # the arch: three receding orders
    for e, dz, c in ((1.0, .42, [white_d, stone_c, white_b]), (.62, .1, [stone_a, stone_b]), (.32, -.3, [white_d, stone_c])):
        hw = 3.0+e-1+.0; hs = 5.0; a = (x < hw)&(v < hs)|(X**2+(v-hs)**2*.94 < hw**2)&(v >= hs); k = np.floor(np.where(v < hs, v/.6, np.arctan2(v-hs, X)*3.8)); B.paint(a&(Z < zf+dz)&(Z > zf-1.2), np.where((np.abs(np.where(v < hs, v/.6, np.arctan2(v-hs, X)*3.8)-k) < .07), stone_gap, pal(mixn(hash2(k, np.sign(X), 3), g), c)))
    hw = 2.32; a = (x < hw)&(v < 5.0)|(X**2+(v-5.0)**2 < hw**2)&(v >= 5.0); B.paint(a&(Z > zf-.62), AIR); q = np.hypot(X, v-5.35); an = np.arctan2(v-5.35, X)
    # tympanum: a lighthouse whose rays fill the arch
    ty = a&(Z <= zf-.62)&(Z > zf-1.3); B.paint(ty, pal(g, [stone_b, stone_a])); ray = (np.abs(np.sin(an*7)) < .3)&(q > .5)&(q < 1.75)&(v > 5.3); lh = (x < .32-.05*(v-4.6))&(v < 5.3)|(q < .3); B.paint(ty&(Z > zf-.75)&(ray|lh), 0); B.paint(a&(Z > zf-.75)&(Z <= zf-.6)&(ray|lh), brass)
    B.paint((x < 2.32)&(np.abs(v-4.62) < .2)&(Z < zf-.4)&(Z > zf-1.3), pal(g, [white_d, stone_c])); B.paint((x < 2.0)&(v > 0)&(v < 4.4)&(Z > zf-3.2), AIR); B.paint((x > 2.0)&(x < 2.3)&(v < 4.4)&(Z < zf-.45)&(Z > zf-1.4), pal(mixn(hash2(np.floor(v/.5), np.sign(X), 4), g), [stone_c, white_d])); B.paint((x < 3.4)&(v <= 0)&(v > -.4), pal(mixn(n, g), FLAG)); w.put(B.o, B.a)
    for i, (nm, sx, sy, h) in enumerate((('tide', -2.75, 10.6, hint_tide), ('blast', 0, 11.75, hint_blast), ('gale', 2.75, 10.6, hint_gale))):
        y = 6+sy; B = Brush((sx-1.35, y-1.35, zf-1.4), (sx+1.35, y+1.35, zf+.7)); q = np.hypot(B.X-sx, B.Y-y)/1.2; an = np.arctan2(B.Y-y, B.X-sx); g = grain(B.X, B.Y, B.Z, 6); B.paint((q < 1.08)&(B.Z < zf+.3), pal(mixn(hash2(np.floor(an*3), 0*q, 2), g), [stone_c, white_d, white_b])); B.paint((q < .84)&(q > .66)&(B.Z < zf+.42), brass); B.paint((q < .68)&(B.Z > zf-.55), AIR); B.paint((q < .68)&(B.Z <= zf-.5)&(B.Z > zf-.75), np.where((q > .42)&(q < .56), h, soot)); B.paint((q < 1.0)&(q > .88)&(B.Z < zf+.36)&(np.abs(np.sin(an*4)) < .22), h); w.put(B.o, B.a); place('socket', nm, (sx, y, zf-.15), yaw=90, radius=.8)
    place('door', 'keepers_gate', (0, 6, zf-.95), yaw=90, group='keepers_gate', size=(4.0, 4.4, .5), model='two leaves of dark oak and iron with a brass moth and flame')
def great_stair(w):
    B = Brush((-5.0, 5.0, -106.2), (5.0, 25.2, GZ-2.9)); X, Y, Z = B.X, B.Y, B.Z; x = np.abs(X); st = stair_y(Z); g = grain(X, Y, Z, 5); u = Z; j, n = courses(u+np.where(X > 0, 50, 0), Y, .55, 221); row = np.floor(Y/.25+.5)
    e = 3.5; B.paint((x < 3.75)&(Y >= st)&(Y < 25), AIR); tn = hash2(row, np.floor(X/1.15+(row % 2)*.5), 7); tr = pal(mixn(tn, g), [stone_b, stone_a, stone_c]); worn = (x < 1.1)&(Y > st-.07); nose = np.broadcast_to((stair_y(Z+.1) < st-.1), B.a.shape); B.paint((x < 3.75)&(Y < st)&(Y > st-1.3), tr); B.paint((x < 3.75)&(Y < st)&(Y > st-.13)&nose, white_d); B.paint((x < 3.75)&(Y < st)&(Y > st-.07)&(noise2(X, Z, .9, 8)*.65+g*.35 > np.where(x > 2.4, .5, .74)), rock_moss); B.paint((np.abs(X/1.15+(row % 2)*.5-np.round(X/1.15+(row % 2)*.5)) < .03)&(x < 3.75)&(Y < st)&(Y > st-.3), stone_gap)
    wt = np.maximum(st+1.0, np.where(Z > -80, 14.2, 0)); rim = np.minimum(np.maximum(st+3.2, 22.95), 23.2); wall = (x > 3.45)&(x < 4.55)&(Y < rim)&(Y > st-1); d = x-3.45; o = np.where(j < .045, stone_gap, pal(mixn(n, g), [stone_b, stone_a, stone_c, white_d])); o = np.where(noise2(Z, Y, 1.0, 223)*.6+g*.4 > .66+.05*np.clip(Y-st, 0, 4), rock_moss, o); B.paint(wall, o); B.paint(wall&(d < .063)&((j < .045)|(n > .82)), 0); B.paint((x > 3.35)&(x < 4.7)&(Y > rim-.28)&(Y < rim), pal(g, [stone_c, white_d])); B.paint((x > 3.35)&(x < 3.8)&(Y < st+.45)&(Y > st-.6), pal(mixn(hash2(np.floor(Z/.9), np.sign(X), 3), g), [stone_c, white_d])); w.put(B.o, B.a)
    for zc in (-87.0, -96.0):   # a niche with a keeper on both sides of each landing
        y = float(stair_y(zc))
        for s in (-1, 1): niche(w, s, y, zc); keeper(w, s*3.95, y+.75, zc, 180 if s > 0 else 0, 2.7, int(-zc)+s, lit=(s > 0) == (zc > -90))
    for z, s in ((-80.3, 1), (-82.7, -1), (-90, 1), (-92.2, -1), (-99, 1), (-101, -1)): ivy(w, s*3.45, float(stair_y(z))+1.4, z, 1.5, int(-z), 'x', -s, 22.8)
    for s in (-1, 1):   # great lantern posts at the head of the stair
        p = (s*3.95, 23.2, -105.2); B = Brush((p[0]-.8, 21.4, p[2]-.8), (p[0]+.8, 25.4, p[2]+.8)); q = np.maximum(np.abs(B.X-p[0]), np.abs(B.Z-p[2])); v = B.Y-22; g = grain(B.X, B.Y, B.Z, 3); B.paint((q < .6)&(v < 2.0), np.where(np.abs((v/.5) % 1-.5) > .44, stone_gap, pal(g, [stone_a, stone_c, stone_b]))); B.paint((q < .74)&((v < .3)|(np.abs(v-2.05) < .14)), white_d); B.paint((q < .3)&(v > 2.1)&(v < 2.9), glass_d); B.paint((q < .34)&(v > 2.1)&(v < 2.9)&(np.minimum(np.abs(B.X-p[0]), np.abs(B.Z-p[2])) > .24), iron); B.paint((q < .5*(1-(v-2.9)/.55)+.04)&(v >= 2.9)&(v < 3.4), verd_b); w.put(B.o, B.a)
def niche(w, s, y, zc):
    x0, x1 = (3.2, 5.3) if s > 0 else (-5.3, -3.2); B = Brush((x0, y, zc-1.5), (x1, y+5.2, zc+1.5)); v = B.Y-y; z = np.abs(B.Z-zc); x = np.abs(B.X); g = grain(B.X, B.Y, B.Z, 2); a = lambda e: (z < .95+e)&(v < 3.5)|((B.Z-zc)**2+(v-3.5)**2 < (.95+e)**2)&(v >= 3.5); B.paint(a(.3)&(x > 3.36)&(x < 5.2), pal(mixn(hash2(np.floor(v/.5), np.sign(B.Z-zc), 3), g), [stone_c, white_d, stone_a])); B.paint(a(0)&(x < 4.9), AIR); B.paint(a(0)&(v < .75)&(x > 3.2)&(x < 4.9), pal(g, [stone_a, stone_c])); B.paint((z < 1.05)&(v < .75)&(v > .55)&(x > 3.14)&(x < 4.8), white_d); w.put(B.o, B.a)
    R = random.Random(int(zc*10)+s)
    for k in range(5):   # candles left for the old keepers
        cx = s*R.uniform(3.3, 3.45); cz = zc+R.uniform(-.85, .85); h = R.uniform(.12, .3); B = Brush((cx-.12, y+.7, cz-.12), (cx+.12, y+1.3, cz+.12)); B.cyl(cx, cz, y+.75, y+.75+h, .065, canvas_cream); B.cyl(cx, cz, y+.75+h, y+.85+h, .045, lamp_glow); w.put(B.o, B.a)
def keeper(w, x, y, z, yaw=90, h=2.7, seed=0, lit=False):
    """A stone keeper in a long coat and hood, a lantern raised in one hand, the staff in the other."""
    ca, sa = math.cos(rad(yaw)), math.sin(rad(yaw)); s = h/2.7; B = Brush((x-1.1*s, y, z-1.1*s), (x+1.1*s, y+h+.4*s, z+1.1*s)); X, Z = (B.X-x)/s, (B.Z-z)/s; f = X*ca+Z*sa; t = -X*sa+Z*ca; v = (B.Y-y)/s; g = grain(B.X, B.Y, B.Z, seed); an = np.arctan2(f, t)
    R = np.interp(v, [0, .12, .9, 1.45, 1.95, 2.1, 2.2], [.5, .46, .36, .33, .37, .27, .14]); fold = 1+.09*np.sin(an*9)*np.clip(1.5-v, 0, 1); bodym = ((t/1.12)**2+(f/.82)**2 < (R*fold)**2)&(v < 2.2); hood = (t/.23)**2+((f+.03)/.27)**2+((v-2.38)/.34)**2 < 1; face = (t/.14)**2+((f-.22)/.14)**2+((v-2.34)/.2)**2 < 1; cape = ((t/1.25)**2+((f+.05)/.9)**2 < (np.interp(v, [1.45, 1.55, 2.1, 2.2], [0, .43, .27, .2]))**2)&(v > 1.45)&(v < 2.2)
    o = pal(mixn(noise2(t*2+seed, v*2, .7, seed), g), [stone_b, stone_a, stone_c, white_d]); o = np.where(g*.5+noise2(t+seed, f+v, .5, 3)*.5 < .33, rock_moss, o); B.paint(bodym|hood|cape, o); B.paint(face, soot); B.paint((f > .12)&(np.abs(t) < .035)&(v < 1.5)&bodym&((t/1.12)**2+(f/.82)**2 > (R*fold-.09)**2), stone_gap); w.put(B.o, B.a)
    G = lambda tt, ff, vv: (x+(ca*ff-sa*tt)*s, y+vv*s, z+(sa*ff+ca*tt)*s); capsule(w, G(.32, .02, 1.9), G(.52, .26, 1.62), .13*s, .11*s, stone_a); capsule(w, G(.52, .26, 1.62), G(.5, .58, 1.98), .11*s, .08*s, stone_a); capsule(w, G(-.32, .02, 1.9), G(-.5, .25, 1.45), .13*s, .11*s, stone_a); capsule(w, G(-.5, .25, 1.45), G(-.44, .48, 1.4), .1*s, .08*s, stone_a); capsule(w, G(-.45, .5, 0), G(-.45, .5, 2.75), .05, .05, rust); capsule(w, G(-.45, .5, 2.75), G(-.45, .72, 2.7), .05, .05, rust)
    c = G(.5, .62, 1.66); B = Brush([q-.4 for q in c], [q+.45 for q in c]); q = np.maximum(np.abs(B.X-c[0]), np.abs(B.Z-c[2])); v = B.Y-c[1]; B.paint((q < .15)&(np.abs(v) < .2), lamp_glow if lit else glass_p); B.paint((q < .17)&(np.abs(v) < .2)&(np.minimum(np.abs(B.X-c[0]), np.abs(B.Z-c[2])) > .1), iron); B.paint((q < .2)&((np.abs(v+.22) < .04)|(np.abs(v-.22) < .04)), iron); B.paint((q < .06)&(v > .2)&(v < .36), iron); w.put(B.o, B.a)
def ivy(w, x, y, z, s, seed, ax='x', side=1, ymax=99):
    """Ivy on a wall whose face looks along +-x or +-z."""
    B = Brush((x-.32, y-s*1.6, z-s), (x+.32, y+s*1.6, z+s)) if ax == 'x' else Brush((x-s, y-s*1.6, z-.32), (x+s, y+s*1.6, z+.32)); u, c = (B.Z-z, (B.X-x)*side) if ax == 'x' else (B.X-x, (B.Z-z)*side); v = B.Y-y; q = np.hypot(u, v/1.6)/s; n = noise2(u+seed, v, .55, seed)*.6+hash2(np.floor(u/.12), np.floor(v/.12), seed)*.4; g = grain(B.X, B.Y, B.Z, seed); B.paint((n > .32+q*.42)&(c > -.05)&(c < .05+.2*n*(1-q*.6)+.06*g)&(q < 1)&(B.Y < ymax), pal(g, LEAF+[leaf_a])); w.put(B.o, B.a)
def court(w):
    """The round court before the gate: worn rings of paving, broken pillars, two keepers."""
    c = (0, -67)
    def f(r, a, x, z, y):
        g = grain(x, y, z, 3); h = ground(x, z); ring = np.floor(r/.9); wd = 360/np.maximum(np.round(ring*2*math.pi*.9/1.3), 1); q = a/wd+ring*.37; col = np.floor(q); j = np.minimum(np.minimum(r/.9-ring, ring+1-r/.9)*.9, np.minimum(q-col, col+1-q)*wd*math.pi/180*r); n = hash2(ring, col, 231); lost = noise2(x, z, 1.9, 232)*.75+noise2(x, z, .5, 233)*.25 > .70-.022*np.clip(r-4, 0, 9); o = pal(mixn(n, g), FLAG); o = np.where(np.abs(r-4.5) < .22, pal(g, [white_d, white_b]), o); o = np.where(j < .045, pal(g, [stone_gap, rock_moss]), o); star = np.abs(((a+22.5)/45 % 1)-.5)*45 < 11*(1-r/4.4); o = np.where(star&(r < 4.4)&(j > .045), pal(g, SLATE), o); return np.where((y < h+.10)&(y > h-.3)&~lost&(np.abs(h-6) < .6), o, np.where((y >= h+.1)&(y < h+.6)&~lost&(np.abs(h-6) < .6), AIR, 0))
    shell(w, 5.2, 7.0, 0, 9.6, f, c=c)
    for i, (a, h) in enumerate(((150, 4.4), (195, 2.2), (30, 3.2), (-15, 4.6))): x, z = c[0]+math.cos(rad(a))*8.6, c[1]+math.sin(rad(a))*8.6; pillar(w, x, float(ground(x, z)), z, h, i)
    for s in (-1, 1): plinth(w, s*5.6, 6, -73.2, .8, 1.0); keeper(w, s*5.6, 7.0, -73.2, 90, 3.3, 3+s, lit=True)
    for k, (x, z) in enumerate(((-4.9, -72.3), (-5.6, -72.2), (-6.3, -72.35), (4.8, -72.2), (5.5, -72.35), (6.2, -72.2), (-2.75, -75.6), (2.7, -75.5))): candle(w, x, 6.05, z, k)
    boulder(w, 7.6, 5.9, -65.4, .8, 3); boulder(w, -8.0, 5.8, -70, 1.0, 4)
    for k, (x, z) in enumerate(((-7.2, -73), (7.4, -71.5), (8.2, -68), (-8.3, -64.5))): bush(w, x, float(ground(x, z)), z, .7, 240+k)
def candle(w, x, y, z, k=0):
    h = .14+.16*float(hash2(k, 3, 1)[0]); B = Brush((x-.16, y-.1, z-.16), (x+.16, y+.6, z+.16)); B.cyl(x, z, y-.1, y+h, .075, canvas_cream); B.cyl(x, z, y+h, y+h+.12, .05, lamp_glow); w.put(B.o, B.a)
def plinth(w, x, y, z, r, h):
    B = Brush((x-r-.2, y-.4, z-r-.2), (x+r+.2, y+h, z+r+.2)); q = np.maximum(np.abs(B.X-x), np.abs(B.Z-z)); v = B.Y-y; g = grain(B.X, B.Y, B.Z, 4); B.paint(q < r-.1, pal(g, [stone_b, stone_a, stone_c])); B.paint((q < r+.05)&((v < .22)|(v > h-.18)), pal(g, [stone_c, white_d])); B.paint((q < r+.1)&(v < .5)&(noise2(B.X, B.Z+B.Y, .4, 4) > .62), rock_moss); w.put(B.o, B.a)
def pillar(w, x, y, z, h, seed=0):
    B = Brush((x-.7, y-.4, z-.7), (x+.7, y+h+.4, z+.7)); q = np.hypot(B.X-x, B.Z-z); v = B.Y-y; an = np.arctan2(B.Z-z, B.X-x); g = grain(B.X, B.Y, B.Z, seed); br = h-.5*noise2(B.X, B.Z, .4, seed); B.paint((q < .42-.03*np.abs(np.sin(an*7)))&(v < br), np.where(np.abs((v/1.05) % 1-.5) > .47, stone_gap, pal(g, [stone_a, stone_c, stone_b]))); B.paint((np.maximum(np.abs(B.X-x), np.abs(B.Z-z)) < .56)&(v < .3), stone_c); B.paint((q < .46)&(v < br)&(noise2(an*2+4, v, .6, seed) > .68), rock_moss); w.put(B.o, B.a)

# ================================================================ the keepers' yard
def gy(x, z): return float(ground(x, z))
def yard_paving(w):
    """Flagstones from the stair to the door and in a ring round the tower, sunk in grass."""
    def f(r, a, x, z, y):
        h = ground(x, z); g = grain(x, y, z, 3); j, n = flags(x, z, .95, 301); front = (np.abs(x) < 3.2-.5*noise2(z, x*0, 1.2, 4)*1)&(z > TZ+11)&(z < -104.4); ring = r < 16.2+1.6*(noise2(np.radians(a)*14, a*0, 1.5, 302)-.5); lost = noise2(x, z, 2.1, 303)*.6+noise2(x, z, .6, 304)*.25+n*.15 > np.where(front, .74, .60-.05*np.clip(r-14, 0, 3)); o = np.where(j < .05, pal(g, [rock_moss, stone_gap, dirt_a]), pal(mixn(n, g), FLAG)); m = (front|ring)&~lost&((np.abs(x) > 4.6)|(z < -104.4)); o = np.where((np.abs(x) > 4.6)|(z < -104.4), o, 0); return np.where(m&(y < h+.08)&(y > h-.25), o, np.where(m&(y >= h+.08)&(y < h+.55), AIR, 0))
    shell(w, 21.2, 23.2, 10.4, 19.5, f)
def cottage(w):
    """The keeper's cottage: low, white, a slate roof that sags, one warm window."""
    x0, x1, z0, z1, y = -29.4, -21.4, -117.6, -111.2, 22.0; cx, cz = (x0+x1)/2, (z0+z1)/2; stone_block(w, x0, z0, x1, z1, y-.6, 1.5, .18, 311); H = 3.1
    B = Brush((x0-.2, y, z0-.2), (x1+.2, y+7.5, z1+.2)); X, Y, Z = B.X, B.Y, B.Z; d = np.minimum((x1-x0)/2-np.abs(X-cx), (z1-z0)/2-np.abs(Z-cz)); v = Y-y; rise = 2.9; gab = H+rise*(1-np.abs(Z-cz)/((z1-z0)/2)); g = grain(X, Y, Z, 5); m = (d > 0)&(d < .42)&(v < np.where((x1-x0)/2-np.abs(X-cx) < .42, gab, H)); wr = noise2(X+Z, Y, 1.2, 312)*.75+noise2(X-Z, Y, .4, 313)*.17+g*.08; j, n = courses(X+Z, Y, .4, 313); o = pal(mixn(wr, g), [plaster_b, plaster_a, white_b]); o = np.where(wr > .70, np.where(j < .05, stone_gap, pal(n, STONE)), o); o = np.where(v < .5+.4*wr, pal(mixn(n, g), [stone_b, stone_a, rock_moss]), o); B.paint(m, o); B.paint((d >= .42)&(v < H+2.6), AIR); B.paint((d >= .3)&(v < .0+.06), wood_b); B.paint((d > 0)&(v < .07)&(d >= .42), pal(hash2(np.floor(Z/.26), np.floor(X/2), 3), WOOD))
    zd = -114.0; B.paint((X > x1-.6)&(np.abs(Z-zd) < .92)&(v < 2.62), wood_dark); B.paint((X > x1-.7)&(np.abs(Z-zd) < .74)&(v < 2.45)&(v > .06), AIR)   # door east
    for ax, at, side, wx in (('z', -116.4, 1, x1), ('x', -27.4, 1, z1), ('x', -23.6, 1, z1), ('x', -27.0, -1, z0), ('z', -114.4, -1, x0)):
        u, c = (Z-at, (X-wx)*side) if ax == 'z' else (X-at, (Z-wx)*side); B.paint((np.abs(u) < .62)&(v > .85)&(v < 2.25)&(c > -.5)&(c < .1), wood_b); lit = not (ax == 'x' and side < 0); B.paint((np.abs(u) < .48)&(v > 1.0)&(v < 2.1)&(c > -.5)&(c < .12), 0 if False else AIR); B.paint((np.abs(u) < .48)&(v > 1.0)&(v < 2.1)&(np.abs(c+.22) < .06), window_glow if lit else glass_d); B.paint(((np.abs(u) < .04)|(np.abs(v-1.55) < .04))&(np.abs(u) < .5)&(v > 1)&(v < 2.1)&(np.abs(c+.18) < .08), wood_dark)
    w.put(B.o, B.a); roof(w, cx, cz, y+H, 4.0, 3.2, 2.9, 'x', 'slate', seed=314, sag=.3)
    B = Brush((x0-.9, y-.4, cz-.9), (x0+.5, y+8.2, cz+.9)); v = B.Y-y; j, n = courses(B.X+B.Z, B.Y, .38, 315); e = np.where(v < 3, .8, np.where(v < 3.8, .8-(v-3)*.32, .54)); m = (np.abs(B.Z-cz) < e)&(np.abs(B.X-x0+.15) < e*.8)&(v < 7.4); B.paint(m, np.where(j < .05, stone_gap, pal(mixn(n, grain(B.X, B.Y, B.Z, 1)), STONE))); B.paint((np.abs(B.Z-cz) < .64)&(np.abs(B.X-x0+.15) < .54)&(v > 7.2)&(v < 7.45), stone_c); B.cyl(x0-.15, cz-.22, y+7.4, y+7.95, .17, rust); B.cyl(x0-.15, cz+.24, y+7.4, y+7.8, .15, rust); w.put(B.o, B.a)
    # inside: hearth, table, chair, bed, a coat on its hook
    B = Brush((x0+.4, y, cz-1.1), (x0+1.2, y+3, cz+1.1)); v = B.Y-y; z = np.abs(B.Z-cz); B.paint((v < 2.9), pal(grain(B.X, B.Y, B.Z, 2), STONE)); B.paint((z < .7)&(v < 1.3)&(v > .1), AIR); B.paint((z < .5)&(v < .35)&(v > .08)&(hash2(np.floor(B.X/.12), np.floor(B.Z/.12), 3) > .3), window_glow); B.paint((v > 1.5)&(v < 1.65), wood_b); w.put(B.o, B.a)
    B = Brush((-26, y, -116.9), (-24, y+1.3, -115.5)); v = B.Y-y; B.paint((v > .76)&(v < .86), wood_c); B.paint((v < .8)&(np.abs(np.abs(B.X+25)-.88) < .07)&(np.abs(np.abs(B.Z+116.2)-.58) < .07), wood_b); B.cyl(-24.6, -116.2, y+.86, y+1.06, .06, canvas_cream); B.cyl(-24.6, -116.2, y+1.06, y+1.18, .05, lamp_glow); B.paint((np.abs(B.X+25.3) < .22)&(np.abs(B.Z+116.1) < .16)&(v > .86)&(v < .95), canvas_red); w.put(B.o, B.a); crate(w, -22.3, y+.06, -112.0, .7, 4); barrel(w, -28.6, y+.06, -112.1, .9, 5)
    barrel(w, -20.9, y, -117.0, 1.1, 6); crate(w, -20.8, y, -111.9, .8, 7); ivy(w, x0-.0, y+2.2, -112.2, 1.5, 316, 'x', -1); ivy(w, -21.4, y+2.6, -112.2, 1.1, 317, 'x', 1); ivy(w, -25.6, y+2.0, z1, 1.3, 318, 'z', 1)
def oil_store(w):
    """A long stone vault half sunk in turf: where 300 years of lamp oil were kept."""
    cx, cz, y = 24.5, -109.0, 22.0; L = 4.6; B = Brush((cx-3.6, y-.6, cz-L-.4), (cx+3.6, y+5.2, cz+L+.6)); X, Y, Z = B.X-cx, B.Y, B.Z-cz; v = Y-y; q = np.hypot(X, np.maximum(v-1.3, 0)*1.08); g = grain(B.X, Y, B.Z, 3); j, n = courses(np.where(np.abs(Z) > L-.45, X, Z)+40, Y, .45, 321); st = np.where(j < .045, stone_gap, pal(mixn(n, g), STONE)); B.paint((q < 3.0)&(np.abs(Z) < L), st); B.paint((q < 3.35)&(q > 2.75)&(v > 1.6)&(np.abs(Z) < L-.5), pal(mixn(noise2(B.X, B.Z, .9, 322), g), SLATE+[rock_moss])); B.paint((q < 3.25)&(q > 2.6)&(np.abs(Z) > L-.5)&(np.abs(Z) < L+.12), pal(g, [stone_c, white_d])); B.paint((q < 2.5)&(np.abs(Z) < L-.45)&(v > 0), AIR); B.paint((q < 2.5)&(np.abs(Z) < L)&(v < .02), pal(n, FLAG))
    door = (np.abs(X) < .9)&(v < 1.9)|(np.hypot(X, v-1.9) < .9)&(v >= 1.9); d2 = (np.abs(X) < 1.2)&(v < 1.9)|(np.hypot(X, v-1.9) < 1.2)&(v >= 1.9); B.paint(d2&(Z > L-.6)&(Z < L+.2), pal(g, [stone_c, white_d])); B.paint(door&(Z > L-.7)&(v > 0), AIR); w.put(B.o, B.a)
    for k in range(5): z = cz-3.4+k*1.35; lying(w, cx-1.55, y+.5, z, .48, k); lying(w, cx+1.55, y+.5, z, .48, k+9)
    for k in range(3): lying(w, cx-1.5, y+1.35, cz-2.8+k*1.4, .42, k+20)
    for k, (x, z) in enumerate(((21.0, -103.4), (20.2, -104.2), (27.9, -103.9), (28.4, -103.1))): barrel(w, x, gy(x, z), z, 1.0, 30+k)
    crate(w, 21.9, 22, -103.0, .9, 3); B = Brush((cx+.6, y, cz-4.2), (cx+1.0, y+.4, cz-3.8)); B.ball((cx+.8, y+.15, cz-4), .14, lamp_glow); w.put(B.o, B.a)
def lying(w, x, y, z, r, seed):
    B = Brush((x-.62, y-r-.05, z-r-.05), (x+.62, y+r+.05, z+r+.05)); q = np.hypot(B.Y-y, B.Z-z); R = r*(1-.35*(np.abs(B.X-x)/.6)**2); an = np.floor(np.arctan2(B.Y-y, B.Z-z)*3); B.paint((q < R)&(np.abs(B.X-x) < .58), pal(hash2(an, an*0, seed), WOOD)); B.paint((q < R+.03)&(np.abs(np.abs(B.X-x)-.36) < .05), iron); B.paint((q < R-.06)&(np.abs(B.X-x) > .52), 0); w.put(B.o, B.a)
GARDEN = (-34.0, -138.5, -18.5, -124.5)
def garden(w):
    """The walled garden gone wild: broken walls, beds full of weeds, beanpoles, a sundial."""
    x0, z0, x1, z1 = GARDEN; B = Brush((x0-.5, 21, z0-.5), (x1+.5, 25, z1+.5)); X, Y, Z = B.X, B.Y, B.Z; dx = np.minimum(np.abs(X-x0), np.abs(X-x1)); dz = np.minimum(np.abs(Z-z0), np.abs(Z-z1)); inx = (X > x0-.3)&(X < x1+.3); inz = (Z > z0-.3)&(Z < z1+.3); d = np.minimum(np.where(inz, dx, 9), np.where(inx, dz, 9)); u = np.where(dx < dz, Z, X); fall = noise2(u, u*0+dz*0, 2.6, 331); h = 1.9-1.5*np.clip((fall-.58)*5, 0, 1)+.12*hash2(np.floor(u/.5), 0*u, 3); v = Y-22; j, n = courses(u+60, Y, .36, 332); g = grain(X, Y, Z, 1); m = (d < .3)&(v < h)&(v > -.8); gate = (np.abs(Z+128) < 1.1)&(X > x1-1); B.paint(m&~gate, np.where((j < .05), stone_gap, pal(mixn(n, g), ROCK+[stone_a]))); B.paint(m&~gate&((v > h-.14)|(noise2(u, v, .7, 5) > .74)), rock_moss); w.put(B.o, B.a)
    R = random.Random(5)
    for zz in (-137.4, -134.6): 
        for xx in (-31.6, -27.4, -23.2):
            stone_block(w, xx-1.5, zz-.55, xx+1.5, zz+.55, 21.7, .72, 0, int(-zz+xx), hollow=.18); B = Brush((xx-1.3, 21.9, zz-.4), (xx+1.3, 22.35, zz+.4)); B.paint(True, pal(noise2(B.X, B.Z, .3, 2), DIRT)); w.put(B.o, B.a)
            for k in range(3): bush(w, xx-1+k, 22.3, zz, R.uniform(.35, .6), R.randint(1, 999), [leaf_a, leaf_b, grass_d])
    for k in range(4):   # beanpoles
        x = -31.8+k*1.5; z = -131.4; 
        for s in (-1, 1): capsule(w, (x+s*.45, 21.9, z+s*.3), (x-s*.1, 24.6, z), .045, .04, wood_c)
        leaf_cluster(w, (x, 23.4, z), .55, 500+k, [leaf_b, leaf_a, grass_d]); leaf_cluster(w, (x, 22.6, z), .5, 520+k)
    capsule(w, (-32.2, 24.45, -131.4), (-27, 24.5, -131.4), .045, .045, wood_c)
    plinth(w, -24.5, 22, -129.5, .55, 1.0); B = Brush((-25.2, 22.9, -130.2), (-23.8, 23.6, -128.8)); q = np.hypot(B.X+24.5, B.Z+129.5); B.paint((q < .55)&(B.Y < 23.1), white_d); B.paint((q < .5)&(q > .42)&(B.Y < 23.16), brass); B.paint((np.abs(B.X+24.5) < .04)&(B.Z+129.5 > -.35)&(B.Z+129.5 < .3)&(B.Y < 23.1+(.3-(B.Z+129.5))*.6), brass); w.put(B.o, B.a)
    tree(w, -31.6, 22, -126.6, 4.6, 341, lean=(1.6, 1.0)); bush(w, -20, 22, -137, .9, 6); bush(w, -20.2, 22, -126, .7, 7); bush(w, -33, 22, -135.8, .8, 8)
def graves(w):
    """Seven keepers' graves under a bent tree, behind the whale's jaw."""
    R = random.Random(9)
    for i, (x, z, k) in enumerate(((21.5, -129.0, 0), (24.6, -128.2, 1), (27.6, -129.4, 2), (22.2, -133.6, 2), (25.4, -133.0, 0), (28.4, -134.0, 1), (30.6, -131.2, 0))):
        y = gy(x, z); h = R.uniform(1.1, 1.6); t = R.uniform(-.12, .12); B = Brush((x-.7, y-.4, z-.4), (x+.7, y+h+.7, z+.4)); X = B.X-x-(B.Y-y)*t; Z = B.Z-z-(B.Y-y)*R.uniform(-.1, .1); v = B.Y-y; g = grain(B.X, B.Y, B.Z, i); q = np.hypot(X, v-h)
        if k == 0: m = (np.abs(X) < .42)&(v < h)|(q < .42)&(v >= h)
        elif k == 1: m = (np.abs(X) < .13)&(v < h+.55)|(np.abs(X) < .42)&(np.abs(v-h) < .13)|(q < .36)&(q > .24)
        else: m = (np.abs(X) < .44-.05*v)&(v < h+.2)
        m = m&(np.abs(Z) < .13)|(np.abs(X) < .55)&(np.abs(Z) < .26)&(v < .22); B.paint(m, pal(mixn(noise2(B.X, B.Y+B.Z, .4, i), g), [stone_b, stone_a, stone_c])); B.paint(m&(noise2(B.X+B.Y, B.Z+B.Y, .4, i+7)+.2*(v < .5) > .68), rock_moss); B.paint((np.abs(X) < .12)&(np.abs(v-h*.72) < .2-.1*np.abs(X)*8)&(Z > .06)&(k != 1), brass if i % 3 == 0 else stone_gap); w.put(B.o, B.a)
        B = Brush((x-.6, y-.1, z+.3), (x+.6, y+.5, z+2.1)); m = ((B.X-x)/.52)**2+((B.Z-z-1.2)/.85)**2+((B.Y-y+.05)/.3)**2 < 1; B.paint(m, pal(grain(B.X, B.Y, B.Z, 3), GRASS+[dirt_a])); w.put(B.o, B.a)
        if i in (1, 3, 5): B = Brush((x+.45, y, z+.3), (x+.75, y+.5, z+.6)); B.cyl(x+.6, z+.45, y, y+.24, .065, canvas_cream); B.cyl(x+.6, z+.45, y+.24, y+.33, .045, lamp_glow); w.put(B.o, B.a)
    tree(w, 32, gy(32, -127), -127, 6.5, 351, lean=(-3.4, 2.4), bare=True); keeper(w, 26.0, 22.8, -137.6, 90, 2.9, 77); plinth(w, 26.0, 22, -137.6, .75, .8)
def whale_arch(w):
    """The jaw of a whale set up as an arch over the way to the graves."""
    x = 18.0; z = -124.8
    for s in (-1, 1):
        pts = [(x+.25*math.sin(t*3), 21.6+5.6*t**.92, z+s*(1.75+.55*math.sin(t*2.6)-1.75*t**2.6)) for t in np.linspace(0, 1, 13)]
        for i, (p, q) in enumerate(zip(pts, pts[1:])): capsule(w, p, q, .34-.016*i, .34-.016*(i+1), BONE[i % 2])
    rope_line(w, (x, 24.6, z-2.2), (x, 24.6, z+2.2), .5, .035); c = (x, 23.75, z); B = Brush([q-.4 for q in c], [q+.6 for q in c]); q = np.hypot(B.X-c[0], B.Z-c[2]); v = B.Y-c[1]; B.paint((q < .16)&(np.abs(v) < .2), lamp_glow); B.paint((q < .2)&((np.abs(v-.22) < .05)|(np.abs(v+.22) < .05)), iron); B.paint((q < .04)&(v > .2)&(v < .5), iron); w.put(B.o, B.a)
    for k in range(5):   # ribs lying in the grass
        a = (13.5+k*.0, 0, 0); zz = -139-k*.9; xx = 12+k*.5; h = 2.0-abs(k-2)*.35; pts = [(xx+1.5*math.cos(t), 21.8+h*math.sin(t), zz) for t in np.linspace(.15, 2.2, 7)]
        for p, q in zip(pts, pts[1:]): capsule(w, p, q, .12, .1, BONE[k % 2])
def cliff_walk(w):
    """The walk along the northern edge: trodden earth, a low broken wall, a bench and the old spyglass."""
    pts = [(17, -124), (17.5, -136), (13, -146), (5, -153.5), (0, -156.5), (-7, -153.5), (-14, -146), (-17, -139), (-16.6, -128), (-14.5, -116)]; B = Brush((-20, 21, -160), (22, 23, -112)); X, Z = B.X[:, 0, :], B.Z[:, 0, :]; X, Z = np.broadcast_arrays(X, Z); d, _ = seg_dist(X, Z, pts); d = d+.6*(noise2(X, Z, 1.2, 361)-.5); h = ground(X, Z); n = hash2(np.floor(X/V), np.floor(Z/V), 2); m = (d < 1.15)&(np.hypot(X-TX, Z-TZ) > 14)
    B.paint(m[:, None, :]&(B.Y < h[:, None, :]+.05)&(B.Y > h[:, None, :]-.2), np.broadcast_to(pal(mixn(noise2(X, Z, .7, 362), n, .4), PATH+[dirt_b])[:, None, :], B.a.shape)); B.paint(m[:, None, :]&(B.Y >= h[:, None, :]+.05)&(B.Y < h[:, None, :]+.5), AIR); w.put(B.o, B.a)
    R = random.Random(3); edge = []
    for a in range(236, 306, 4):   # stones along the brink
        for r in np.arange(44, 30, -.25):
            p = (TX+math.cos(rad(a))*r, TZ+math.sin(rad(a))*r)
            if gy(*p) > 21.3: edge.append((p[0]-math.cos(rad(a))*1.4, p[1]-math.sin(rad(a))*1.4)); break
    for i, (p, q) in enumerate(zip(edge, edge[1:])):
        if i % 6 == 4 or math.hypot(q[0]-p[0], q[1]-p[1]) > 5: continue
        n = max(1, round(math.hypot(q[0]-p[0], q[1]-p[1])/.8))
        for k in range(n):
            t = k/n; x, z = p[0]+(q[0]-p[0])*t, p[1]+(q[1]-p[1])*t
            for lv in range(2 if R.random() < .6 else 1): boulder(w, x+R.gauss(0, .06), gy(x, z)+.02+lv*.42, z+R.gauss(0, .06), .42*R.uniform(.85, 1.2), R.randint(1, 9999), [rock_a, stone_a, rock_c, rock_b])
    x, z = 0, -157.2; y = gy(x, z); B = Brush((x-1.2, y-.2, z+1.6), (x+1.2, y+.7, z+2.3)); B.box((x-1.1, y+.4, z+1.65), (x+1.1, y+.52, z+2.2), wood_c); B.box((x-.95, y-.2, z+1.7), (x-.7, y+.4, z+2.15), stone_a); B.box((x+.7, y-.2, z+1.7), (x+.95, y+.4, z+2.15), stone_a); w.put(B.o, B.a)
    for k in range(3): capsule(w, (x+3+math.cos(k*2.1)*.5, gy(x+3, z)-.1, z+math.sin(k*2.1)*.5), (x+3, y+1.35, z), .05, .05, wood_b)
    capsule(w, (x+3, y+1.3, z+.6), (x+3.1, y+1.62, z-.55), .1, .14, brass); capsule(w, (x+3.1, y+1.62, z-.55), (x+3.12, y+1.67, z-.7), .17, .17, copper)
def yard_life(w):
    for i, (x, z, h, lx, lz) in enumerate(((-13.5, -105.2, 5.5, 2.2, 1.5), (14.8, -101, 6.2, 2.6, 1.6), (-33.5, -119.5, 6.0, 3.0, 1.0), (-20, -146.5, 5.0, 1.8, 2.0), (30.5, -117.5, 5.2, -1.0, 2.2))): tree(w, x, gy(x, z), z, h, 370+i, lean=(lx, lz), bare=i == 3)
    R = random.Random(77)
    for k in range(34):
        a = R.uniform(0, 6.283); r = R.uniform(17.5, 35); x, z = TX+math.cos(a)*r, TZ+math.sin(a)*r; y = gy(x, z)
        if not 21.3 < y < 22.8 or abs(x) < 6 and z > -110 or -31 < x < -19.5 and -119 < z < -110 or GARDEN[0]-1 < x < GARDEN[2]+2 and GARDEN[1]-1 < z < GARDEN[3]+1 or 19.5 < x < 33 and (z > -115 or -139 < z < -126): continue
        (bush(w, x, y, z, R.uniform(.4, .8), k*3) if R.random() < .6 else boulder(w, x, y, z, R.uniform(.35, .9), k*7))
    # the signal mast with its yard and stays
    x, z = -9.5, -104.0; y = 22; plinth(w, x, y, z, .6, .7); capsule(w, (x, y+.5, z), (x+.25, y+11.5, z+.1), .17, .09, wood_c); capsule(w, (x-2.4, y+8.6, z), (x+2.7, y+8.9, z+.1), .08, .07, wood_b)
    for q in ((x-3.4, y, z-1.8), (x+2.6, y, z-2.6), (x-.5, y, z+3.3)): capsule(w, (x+.2, y+9.8, z), q, .035, .035, rope); capsule(w, (q[0], y-.3, q[2]), (q[0], y+.35, q[2]), .1, .08, wood_dark)
    for k, c in enumerate((canvas_red, canvas_cream, canvas_blue)): fx = x-1.9+k*1.0; B = Brush((fx, y+7.3-k*.2, z-.1), (fx+.75, y+8.6, z+.2)); B.paint((np.abs(B.Z-z-.05-.06*np.sin(B.X*7+B.Y*3)) < .05)&(B.Y > y+7.5+.35*np.abs(np.sin(B.X*5+k))), np.where(np.abs(B.X-fx-.37) < .1, canvas_cream if k != 1 else canvas_red, c)); w.put(B.o, B.a)
    for k, (px, pz) in enumerate(((9.2, -103.6), (9.9, -104.4), (10.0, -103.2))): crate(w, px, gy(px, pz), pz, [1.0, .8, .7][k], 60+k)
    crate(w, 9.6, 23, -103.8, .6, 65); fence(w, [(-5.6, -105.6), (-8, -101), (-12, -97.4), (-17.5, -95)], 1.05, 7, gy); fence(w, [(5.6, -105.6), (9, -100), (14, -96), (20, -94)], 1.05, 8, gy)
    for k, (ox, oz) in enumerate(((-10.6, -112), (13, -131), (-13.5, -129))): cocoon(w, (ox, 22.7, oz), .9, 80+k)

# ================================================================ places
def places():
    p = lambda k, n, x, y, z, **q: place(k, n, (x, y, z), **q); F = lambda x, z: gy(x, z)
    p('lamp', 'gate_court', 4.6, 6.1, -69.6); p('lamp', 'keepers_yard', 4.4, 22, -106.8); place('lamp', 'tower_store', P(92, 5.7, F1)); place('lamp', 'broken_shaft', P(176, 5.6, F3)); place('lamp', 'clock_floor', P(290, 4.4, F4)); place('lamp', 'watch_room', P(62, 5.0, F5), before='mothking')
    p('chest', 'cottage_chest', -27.6, 22.07, -116.3, yaw=90, item='page'); p('chest', 'cliff_walk_chest', -3.2, F(-3.2, -156.6)-.2, -156.6, yaw=90, item='glimmers'); p('chest', 'drowned_wheel_chest', 4.2, 21.9, TZ+.45, yaw=180, item='oil'); place('chest', 'under_the_stair_chest', P(262, 9.2, F5), yaw=0, item='heart')
    p('boss_arena', 'tower_top', 0, TOP, TZ, radius=12.0, what='mothking'); p('great_lamp', 'great_lamp', 0, TOP+1.15, TZ); p('npc', 'maren', .6, TOP, TZ-4.3, yaw=300, who='maren', state='hurt, lying; shown after the fight')
    def foes(name, what, a=None, r=None, y=None, at=None): 
        for i, wh in enumerate(what): q = at[i] if at else P(a[i], r[i], y); place('enemy', f'{name}_{i+1}', q, what=wh, group=name)
    foes('yard_graves', ['husk', 'gloomling', 'gloomling'], at=[(23.3, F(23.3, -131), -131), (20.6, F(20.6, -131.4), -131.4), (27.0, F(27, -131.6), -131.6)]); foes('yard_garden', ['gloomling', 'gloomling', 'spitter'], at=[(-22, F(-22, -128.5), -128.5), (-24, F(-24, -132.8), -132.8), (-29.5, F(-29.5, -129.2), -129.2)]); foes('far_landing', ['gloomling', 'gloomling'], (262, 278), (5.8, 5.6), F0); foes('store', ['gloomling', 'gloomling', 'spitter'], (120, 150, 330), (4.6, 4.2, 4.0), F1); foes('oil_room', ['husk', 'gloomling', 'gloomling'], (300, 200, 250), (2.2, 3.2, 3.2), F2); foes('shaft_floor', ['gloomling', 'gloomling', 'spitter'], (330, 60, 10), (3.5, 3.0, 5.0), F3); foes('high_gallery', ['spitter', 'gloomling'], (240, 212), (5.8, 5.6), G2); foes('clock', ['husk', 'spitter', 'gloomling'], (20, 130, 345), (4.6, 5.4, 4.6), F4)
    q = P(262, 4.2, F3); place('updraft', 'draft_1', q, radius=2, top=48.0); q = P(100, 5.0, 44.5); place('updraft', 'draft_2', q, radius=1.9, top=53.5); p('updraft', 'draft_3', 0, 49.0, TZ, radius=2, top=59.8)
    for n, a in (('1', [P(262, 4.2, 43), P(262, 4.2, 46.5), P(300, 4.8, 47.3), P(330, 5.6, 46.4)]), ('2', [P(60, 5.2, 46), P(100, 5.0, 48), P(100, 5.0, 52), P(140, 4.8, 53), P(172, 5.2, 52.2)]), ('3', [P(200, 3.2, 51), P(180, 1, 50.4), P(0, 0, 53), P(0, 0, 57), P(0, 0, 59.5)])): place('glimmers', f'shaft_{n}', a[0], points=[tuple(round(float(v), 2) for v in t) for t in a])
    place('glimmers', 'last_stair', P(330, 9.4, 64.8), points=[tuple(round(float(v), 2) for v in P(340-82*t, float(s6r(t)), F5+7*t+1)) for t in (.1, .3, .5, .7, .9)]); p('glimmers', 'great_stair', 0, 8, -80, points=[(0, float(stair_y(z))+.8, z) for z in (-80, -84, -88, -92, -96, -101)])
    p('sign', 'gate_sign', -3.9, 6.1, -71.6, yaw=90, text='Three flames kept the dark from Emberwick. Bring them home, and the keepers will let you by.'); p('sign', 'graves_sign', 19.6, 22, -127.6, yaw=180, text='Here sleep the keepers. The lamp did not go out in their time.'); p('sign', 'door_sign', -2.6, 22, -107.6, yaw=90, text='192 steps. Wipe your boots. M.')
    for n, wh, x, y, z, r in (('gate_wind', 'wind', 0, 14, -90, 18), ('yard_wind', 'wind', 0, 26, -150, 30), ('tower_water', 'water', 0, 21, TZ, 9), ('tower_drips', 'drips', 0, 29, TZ, 9), ('tower_creak', 'tower_creak', 0, 50, TZ, 14), ('shaft_wind', 'wind', 0, 47, TZ, 9), ('hearth', 'fire', -28.6, 22.5, -114.4, 6), ('stove', 'fire', *P(150, 6.1, F5+.5), 6), ('top_wind', 'wind', 0, 72, TZ, 20)): p('sound', n, x, y, z, what=wh, radius=r)
    to = tuple(round(v, 2) for v in P(62, 4.0, F5))   # over the arena's or the balcony's edge: back to the watch room
    for n, c, s in (('fall_e', (17.5, 56, TZ), (15, 5, 50)), ('fall_w', (-17.5, 56, TZ), (15, 5, 50)), ('fall_n', (0, 56, TZ-17.5), (20, 5, 15)), ('fall_s', (0, 56, TZ+17.5), (20, 5, 15))): place('fall_back', n, c, size=s, to=to)
    for n, a, b in (('view_gate', (0, 9, -56), (0, 13, -77)), ('view_tower', (-13, 24.5, -96), (1, 48, -122)), ('view_arena', P(75, 11.4, 74.5), (0, 73, TZ)), ('view_crown', (24, 58, -96), (0, 71, TZ)), ('view_shaft', P(150, 6.0, 41.6), P(330, 2, 52)), ('view_flood', P(90, 6.6, 24.4), P(275, 5, 22.5)), ('view_yard', (12, 30, -98), (-24, 23, -122)), ('view_whale', (12.5, 24, -121.5), (25, 23.5, -131)), ('view_from_balcony', P(105, 9.5, 65), (0, 5, 90))): place('view', n, a, look=tuple(round(float(q), 2) for q in b))

def build(w):
    PLACES.clear()
    for f in (cliff, great_stair, keepers_gate, court, yard_paving, cliff_walk, lighthouse, cottage, oil_store, garden, graves, whale_arch, yard_life): t = time.time(); f(w); TIMES[f.__name__] = round(time.time()-t, 1)
    places()
if __name__ == '__main__':
    t = time.time(); w = World(); build(w); w.save(os.path.dirname(os.path.abspath(__file__))+'/../out/tower.pkl'); print(f'{time.time()-t:.0f} s, {len(PLACES)} places', TIMES)
