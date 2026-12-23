"""Paints one land (or its god's arena) as 16 m columns: ground from the layout, then the pieces that stand on it."""
import math, random
import numpy as np
from scipy.ndimage import map_coordinates, minimum_filter
from canvas import *
import layout, props as pr
from props import *
Q = .25                              # metres between the points of the coarse fields
WL = dict(scrapmoor=.12, barrowfields=.05, warcamp=.1, deepmoss=.1, ember_marches=.35, cinderspine=.3)
#            how high the wild rises, how much of it is water, height of the step at its foot
WILD = dict(scrapmoor=(2.6, .62, 1), barrowfields=(2.8, .3, 1), warcamp=(5.5, .16, 1.5), deepmoss=(4.6, .3, 1.2), ember_marches=(3.8, .55, 1.2), cinderspine=(7.5, .28, 1.6))
REACH = 13                           # metres of wild worth detail: no camera sees further in

class Field:
    """Coarse height and distance maps of a land; x, z in metres from its centre."""
    def __init__(s, L, half):
        s.L = L; s.half = half; n = int(half*2/Q)+1; ax = np.linspace(-half, half, n, dtype=np.float32); X, Z = np.meshgrid(ax, ax, indexing='ij'); s.ax = ax; N = L['nodes']; sd = s.seed = 11*layout.IDS.index(L['id'])+3
        amp = 0 if L.get('arena') else 3.4
        wx = X+amp*(fbm(X, Z, 13, sd, 3)-.5)*1.6; wz = Z+amp*(fbm(X, Z, 13, sd+50, 3)-.5)*1.6; d = np.full(X.shape, 99., np.float32); num = np.zeros(X.shape, np.float32); den = num+1e-9; road = d.copy()
        for x, z, r, h in N.values(): q = np.hypot(wx-x, wz-z); d = np.minimum(d, q-r); q = np.maximum(0, q-r*.75); w = 3/(q*q+.8)**2; num += w*h; den += w
        for a, b in L['roads']:
            (ax_, az, ra, ha), (bx, bz, rb, hb) = N[a], N[b]; dx, dz = bx-ax_, bz-az; ln = dx*dx+dz*dz; t = np.clip(((wx-ax_)*dx+(wz-az)*dz)/ln, 0, 1); q = np.hypot(wx-ax_-dx*t, wz-az-dz*t); d = np.minimum(d, q-layout.WIDE); road = np.minimum(road, np.hypot(wx-ax_-dx*t, wz-az-dz*t))
            for k in range(1, int(math.sqrt(ln)/2.5)): u = k/int(math.sqrt(ln)/2.5); w = 1/((wx-ax_-dx*u)**2+(wz-az-dz*u)**2+1.2)**2; e = ha+(hb-ha)*smooth(ra*.7/math.sqrt(ln), 1-rb*.7/math.sqrt(ln), u); num += w*e; den += w
        s.d = d; s.road = road; H0 = num/den; opn = d < 0; st = np.full(X.shape, 99., np.float32)
        for k in range(1, n): st[:, k] = np.where(opn[:, k], 0, np.minimum(99, st[:, k-1]+Q))
        st = minimum_filter(st, size=(9, 1)); s.st = st                              # how far north the nearest open ground is
        # nothing south of a path may hide it: the camera looks from 8 m south, 10 m up
        s.cap = np.where(st > 13, 99, .95+1.05*np.maximum(0, st-.8)); hill, wet, foot = WILD[L['id']]; e = np.maximum(d, 0); n1 = fbm(X, Z, 9, sd+7); n2 = fbm(X, Z, 24, sd+9, 2); s.wet = (n2 < .28+wet*.42) & (H0 < 1.9) & (not L.get('dry', False))
        ledge = np.where(e > 0, foot*(.75+.5*noise2(X, Z, 2.5, sd+1)), 0); hh = ledge+hill*smooth(.4, 10, e)*(.35+1.1*n1); st2 = hill/3.2; hh = np.where(L['id'] in ('scrapmoor', 'barrowfields'), hh, ledge+np.floor((hh-ledge)/st2+.35*noise2(X, Z, 3, sd+2))*st2*.85+(hh-ledge)*.15)
        bank = np.where(e < 1.1, .98, np.maximum(.98-(e-1.1)*1.1, WL[L['id']]-H0-.7)); bank = np.where(e > 0, bank, 0); hh = np.where(s.wet, bank, hh); hh = np.where(e > 0, np.maximum(np.minimum(hh, s.cap), np.where(s.wet, -9, .95)), 0)
        s.H0 = H0; s.H = H0+hh+np.where(opn, .16*(fbm(X, Z, 3.5, sd+3, 2)-.5)*smooth(0, 3, -d+0*X), 0)
        # past the detail the land runs out flat
        s.H = np.where(d > REACH, np.minimum(s.H, H0+hill*.8), s.H)
    def at(s, f, x, z): return map_coordinates(f, [(np.asarray(x)+s.half)/Q, (np.asarray(z)+s.half)/Q], order=1, mode='nearest')
    def h(s, x, z): return float(s.at(s.H, [x], [z])[0])

def ground(L, F, X, Z, H, d, slope):
    """Top material of every voxel column: mixed, never one flat colour."""
    k = L['id']; M = L_[k]; sd = F.seed; f = F.at; road = f(F.road, X, Z); speck = np.where(d < 5, .1, 0); n = noise2(X, Z, 6.5, sd+20)*.55+noise2(X, Z, 1.6, sd+21)*.3+hash2(np.floor(X*3.2), np.floor(Z*3.2), sd)*speck+.05-speck/2; fine = noise2(X, Z, .9, sd+22)
    g = pal(np.clip(n*1.3-.15, 0, .99), M.gr); mu = pal(np.clip(fine*.9+hash2(np.floor(X*3.2), np.floor(Z*3.2), sd+4)*.1, 0, .99), M.mu); floor = np.full(X.shape, 9., np.float32)
    for c in L['camps']+L['yards']: floor = np.minimum(floor, np.hypot(X-c['x'], Z-c['z'])/(8.2 if 'purpose' in c else 13.2))
    edge = (fine-.5)*1.5; onroad = (road+edge*1.1 < 2.1) | (floor+edge*.16 < 1); m = np.where(onroad, mu, g); cd, ci, cj = cells(X, Z, dict(barrowfields=.55, deepmoss=1.0, ember_marches=.95, cinderspine=1.2).get(k, .8), sd); ch = hash2(ci, cj, sd+3); ro = pal(ch, M.ro)
    if k == 'scrapmoor':
        rut = (np.abs(np.abs(road+.3*edge)-.62) < .13) & onroad & (floor > 1.05); m = np.where(rut, M.mu[2], m); chip = ch > .955; m = np.where(chip & (cd > .22) & onroad, np.where(ch > .975, rust, iron), m); m = np.where((n > .72) & ~onroad & (hash2(np.floor(X*3), np.floor(Z*3), 5) > .93), ochre, m)
    elif k == 'barrowfields':
        cob = onroad & (ch > .3) & (cd > .055); m = np.where(cob, ro, m); m = np.where(~onroad & (n > .6) & (ch > .82) & (cd > .15), bone_b, m)
    elif k == 'warcamp': m = np.where(onroad & (cd < .035) & (n > .45), M.mu[2], m); m = np.where((fine > .8) & (floor < .9), M.liq, m) if False else m; m = np.where(~onroad & (ch > .95) & (cd > .28), bone, m)
    elif k == 'deepmoss': slab = (road+edge*.6 < 2.3) & (cd > .07) & (ch > .25); m = np.where(slab, np.where(fine > .72, M.gr[1], ro), m)
    elif k == 'ember_marches':
        m = np.where(~onroad, np.where(cd < .05, M.gr[2], np.where(ch > .5, m, M.ro[1])), m); crack = (cd < .05) & (noise2(X, Z, 9, sd+30) > .63) & (road > 2.6) & (floor > 1.1); m = np.where(crack, M.liq, m)
    else:
        m = np.where((cd < .04) & ~onroad, M.gr[2], m); sn = noise2(X, Z, 8, sd+31)*.75+fine*.25; m = np.where((sn > .6) & (road+edge > 1.6) & (floor > 1), np.where(fine > .5, snow, snow_b), m); m = np.where((sn < .24) & ~onroad, M.lf[0], m)
    for y in L['yards']: m = yard_floor(L, y, X-y['x'], Z-y['z'], m, M, sd, fine)
    q = np.hypot(X, Z-layout.HUB[1]); cd2, i2, j2 = cells(X, Z, .8, sd+8, .3); hubm = (q+edge < 11.5) & (cd2 > .05) & (hash2(i2, j2, 7) > .12+.03*q)
    if not L.get('arena'):
        m = np.where(hubm, pal(hash2(i2, j2, 5), M.ro), m); ring = (np.abs(q-9.3) < .22) | (np.abs(q-4.2) < .16); m = np.where(ring, M.lf[1] if k != 'ember_marches' else brass, m); o = np.hypot(X-layout.OUT[0], Z-layout.OUT[1]); m = np.where((o+edge < 7.5) & (cd2 > .05), pal(hash2(i2, j2, 5), stone), m)
    else: m = arena_floor(L, X, Z, m, M, sd, fine)
    # the wild
    wild = d > 0; wg = pal(np.clip(n*1.2-.1, 0, .99), M.gr); steep = slope > .9; strat = pal(np.clip(.5+.5*np.sin(H*5+3*n)*.7+(fine-.5)*.5, 0, .99), M.ro); wm = np.where(steep, strat, wg)
    if k == 'cinderspine': wm = np.where(~steep & (H > 3.6+2*fine), np.where(fine > .5, snow, snow_b), wm)
    if k == 'scrapmoor': wm = np.where(steep & (ch > .55), np.where(ch > .8, rust_b, M.mu[2]), wm)
    return np.where(wild, wm, m)

def yard_floor(L, y, x, z, m, M, sd, fine):
    r = np.hypot(x, z); a = np.arctan2(z, x); inn = r+fine*.5 < 13.6; b = y['boss']; cd, ci, cj = cells(x, z, .9, sd+5, .3); ch = hash2(ci, cj, 3); rim = (np.abs(r-13) < .16); put = lambda q, v: np.where(q & inn, v, m)
    if b == 'snaggle': n = noise2(x, z, 4, 2); m = put(n > .45, M.mu[2]); m = put((n > .72), M.mu[1]); return put(np.abs(r-9-2*n) < .12, M.mu[0])
    if b == 'fenwick': k = np.floor(x/.45); on = (np.abs(x) < 8) & (np.abs(z) < 7) & (hash2(k, np.floor(z/3+hash2(k, k*0)*3), 4) > .15); m = put(on, pal(hash2(k, np.floor(z/3+hash2(k, k*0)*3), 5), wood)); return put(on & (np.abs(x/.45-k) < .1), wood[2])
    if b == 'gutrot': m = put((np.abs(np.abs(x)-.7) < .14) | (np.abs(np.abs(z)-.7) < .14), M.mu[2]); return put(np.abs(r-8) < .15, rust_b)
    if b == 'mazka': m = put((np.abs(r-7) < .13) | (np.abs(r-3) < .1), M.ro[1]); st = np.abs(((a*3/np.pi+9) % 1)-.5) < .02*7/np.maximum(r, 1); return put(st & (r < 7) & (r > 3), char[0])
    if b == 'choir': m = put(cd > .05, pal(ch, stone)); return put((np.abs(r-6) < .13) | (r < 1.5) & (r > 1.3), violet)
    if b == 'knell': g = ((x+20) % 3.4 < 1) & ((z+20) % 3.6 < 2) & (r > 3.5) & (r < 11.5); return put(g, M.mu[2])
    if b == 'marrow': k = (np.floor(x/1.1)+np.floor(z/1.1)) % 2; q = np.maximum(np.abs(x), np.abs(z)); m = put(q < 8, np.where(k > 0, stone[0], stone[2])); return put((q < 8.4) & (q > 8), bone_b)
    if b == 'cartographer': q = np.maximum(np.abs(x), np.abs(z)); s = 3.6; e = np.minimum((x+9) % s, s-(x+9) % s) < .09; e |= np.minimum((z+9) % s, s-(z+9) % s) < .09; m = put(q < 9.05, bone_b); m = put((q < 9.05) & (fine > .6), bone); return put((q < 9.1) & e, ink)
    if b == 'brakka': return put((np.abs(r-10) < .25) | (np.abs(np.abs(x)-np.abs(z)) < .15) & (r > 6) & (r < 10), red)
    if b == 'urzha': return put((np.abs(r-4.5) < .12) | (np.abs(r-9) < .18) & (np.floor(a*8) % 2 == 0), bone_b)
    if b == 'gorrek': m = put(np.abs(x) < .12, bone); return put(np.abs(np.hypot(np.abs(x)-5.5, z)-3) < .15, red)
    if b == 'hakka': n = noise2(x, z, 2.5, 8); return put((r < 9) & (n > .62), M.liq if False else L_['warcamp'].mu[2])
    if b == 'mossback': return put(noise2(x, z, 3, 4) > .4, np.where(fine > .5, M.gr[1], M.gr[3]))
    if b == 'boulderchin': return put(cd > .06, pal(ch, M.ro))
    if b == 'greasetooth': m = put(np.abs(r-4) < .2, stone[1]); return put((noise2(x, z, 2, 6) > .68), hide_b)
    if b == 'stalagmaw': m = put(cd > .05, pal(ch, M.ro)); return put((ch > .9) & (cd > .1), shroom)
    if b == 'cinderwick': m = put(np.abs(r-6.5) < .14, brass); return put((r < 6.4) & (np.abs(np.sin(a*2.5)*r-np.cos(a*2.5)*0) < .1) & (r > 2), brass)
    if b == 'brimstone': m = put(cd > .06, pal(ch, M.ro)); return put((r > 9.5) & (cd <= .06), M.liq)
    if b == 'magistrate': k = (np.floor(x/1.5)+np.floor(z/1.5)) % 2; m = put(r < 11, np.where(k > 0, M.ro[2], M.ro[1])); return put((np.abs(r-11) < .18) | (np.abs(x) < .1) & (r < 11), brass)
    if b == 'axel': m = put((np.maximum(np.abs(x), np.abs(z)) < 9) & (((x+9) % 1.8 > .1) & ((z+9) % 1.8 > .1)), iron_b); return put((np.abs(np.abs(x)-5) < .12) & (np.abs(z) < 9), ember)
    if b == 'skaldrake': return put((np.abs(r-6) < .15) | (np.abs(np.sin(a*4)) < .5/np.maximum(r, .6)) & (r > 6) & (r < 12), blue)
    if b == 'emberquill': n = noise2(x, z, 3, 3); m = put(n > .5, char[0]); return put((n > .78), M.lf[0])
    if b == 'ossuun': m = put(cd > .05, pal(ch, stone)); return put((np.abs(r-7) < .15) | (np.abs(r-3) < .12), scale)
    n = noise2(x, z, 3.5, 4); m = put(True, np.where(fine > .55, ice, L_['cinderspine'].liq)); return put(cd < .03, white)

ARENA_R = 20
def arena_floor(L, x, z, m, M, sd, fine):
    r = np.hypot(x, z); a = np.arctan2(z, x); inn = r < ARENA_R+.6; k = L['id']; cd, ci, cj = cells(x, z, 1.1, sd, .3); ch = hash2(ci, cj, 3); put = lambda q, v: np.where(q & inn, v, m)
    if k == 'scrapmoor': n = noise2(x, z, 5, 1); m = put(True, pal(np.clip(fine*.6+n*.4, 0, .99), [M.mu[0], M.mu[2], hide_b, M.mu[1]])); m = put((ch > .8) & (cd > .2), pal(hash2(ci, cj, 9), [rust, iron, ochre, bone_b, gold])); return put(np.abs(r-15) < .14, gold)
    if k == 'barrowfields': m = put(cd > .05, pal(ch, stone)); t = np.abs(((a*6/np.pi+24) % 1)-.5) > .5-.12*10/np.maximum(r, 6); m = put(t & (r > 15) & (r < 18.5), bone); return put((np.abs(r-14.6) < .16) | (np.abs(r-19) < .2) | (np.abs(r-3) < .12), violet)
    if k == 'warcamp': n = noise2(x, z, 6, 2); m = put(True, pal(np.clip(fine*.6+n*.4, 0, .99), M.mu)); m = put((np.abs(r-12) < .2) | (np.abs(r-19) < .25), red); t = np.abs(np.sin(a*6)); return put((r > 12) & (r < 12+3*t) & (np.abs(np.sin(a*6)) > .8), bone_b)
    if k == 'deepmoss': q = np.maximum(np.abs(x), np.abs(z)); m = put(((x+30) % 3 > .1) & ((z+30) % 3 > .1), pal(hash2(np.floor((x+30)/3), np.floor((z+30)/3), 5)*.6+fine*.39, M.ro)); return put((np.abs(x) < .16) | (np.abs(z) < .16) | (np.abs(r-19) < .2), blue)
    if k == 'ember_marches': m = put(cd > .06, pal(ch, M.ro)); m = put((np.abs(r-19.2) < .25) | (np.abs(r-10) < .16) | (np.abs(r-4) < .12), brass); return put((np.abs(np.sin(a*2.5)) < .22/np.maximum(r, 1)) & (r > 4) & (r < 19), M.liq)
    m = put(cd > .05, pal(ch, M.gr)); m = put(noise2(x, z, 6, 9) > .68, snow); t = np.abs(np.sin(a*8)); return put((np.abs(r-9) < .16) | (np.abs(r-19) < .22) | (r > 9) & (r < 9+5*t) & (t > .93), gold)

L_ = pr.L
NATURAL = (tree, pine, boulder, spire, columns, mound, shroomtree, reeds, junk, log)
def scatter(L, F):
    """What stands where: [(piece, x, z, y offset)]; pieces are made once and laid down turned."""
    k = L['id']; M = L_[k]; race = L['race']; r = random.Random(F.seed); out = []; made = {}
    def P(fn, *a, **kw):
        key = (fn.__name__, repr(a), repr(kw))
        if key not in made:
            q, o = piece(fn, *a, **kw)
            if fn in NATURAL: c = q[1::2, 1::2, 1::2].repeat(2, 0).repeat(2, 1).repeat(2, 2); on = (q[:c.shape[0], :c.shape[1], :c.shape[2]] > 0) & (c > 0); q[:c.shape[0], :c.shape[1], :c.shape[2]][on] = c[on]    # colours in patches of 2 voxels: a smaller file
            made[key] = q, o
        return made[key]
    def put(p, x, z, q=0, dy=0, y=None): out.append((turn(p, q) if q else p, x, z, (F.h(x, z) if y is None else y)+dy))
    N = L['nodes']; arena = L.get('arena')
    # the wild: big growth where the camera allows it
    lf = M.lf
    big = dict(scrapmoor=[lambda s: P(tree, 4.6+s % 3, lf, s), lambda s: P(tree, 5.4, lf, s+3, spread=1.2), lambda s: P(junk, 2.2, s), lambda s: P(junk, 1.5, s+1)],
        barrowfields=[lambda s: P(tree, 5+s % 2, lf, s, char, 1.1, True), lambda s: P(tree, 4, lf, s+5, char, 1.1, True), lambda s: P(mound, 3, None, stone, s), lambda s: P(boulder, 1.1, M.ro, s)],
        warcamp=[lambda s: P(spire, 4.5, M.ro, s, 4), lambda s: P(boulder, 1.8, M.ro, s), lambda s: P(tree, 4.2, lf, s, wood, 1, True), lambda s: P(ribs, 1.6, 5)],
        deepmoss=[lambda s: P(shroomtree, 4.5+s % 3, s), lambda s: P(pine, 6+s % 3, lf, s), lambda s: P(rune, M.ro, None, 3.6, s), lambda s: P(boulder, 1.8, M.ro, s, M.gr[1])],
        ember_marches=[lambda s: P(columns, 2, M.ro, s, None, 1, 4), lambda s: P(tree, 4.4, lf, s, char, 1, True), lambda s: P(spire, 4, char+[M.ro[1]], s, 5, ember), lambda s: P(columns, 1.5, M.ro, s+4, None, .6, 2.8)],
        cinderspine=[lambda s: P(spire, 6, M.ro, s, 5, snow), lambda s: P(spire, 4, [ice, M.liq, snow_b], s, 5), lambda s: P(boulder, 2, M.ro, s, snow), lambda s: P(ribs, 2.2, 6)])[k]
    small = dict(scrapmoor=[lambda s: P(reeds, .9, s, lf), lambda s: P(reeds, .7, s+1, lf), lambda s: P(boulder, .7, M.ro, s, M.gr[0]), lambda s: P(log, 2.2, wood, s), lambda s: P(junk, .8, s)],
        barrowfields=[lambda s: P(grave, s, stone), lambda s: P(grave, s+4, stone), lambda s: P(boulder, .6, M.ro, s), lambda s: P(grave, s+9, M.ro), lambda s: P(bones, .6, s)],
        warcamp=[lambda s: P(boulder, .8, M.ro, s), lambda s: P(bones, .8, s), lambda s: P(reeds, .8, s, lf, .9), lambda s: P(spire, 1.6, M.ro, s, 4), lambda s: P(log, 2, wood, s)],
        deepmoss=[lambda s: P(boulder, .9, M.ro, s, M.gr[1]), lambda s: P(shrooms, s, 1.2), lambda s: P(reeds, .8, s, lf, .9), lambda s: P(rune, M.ro, None, 1.6, s), lambda s: P(shroomtree, 2.4, s)],
        ember_marches=[lambda s: P(columns, 1, M.ro, s, None, .4, 1.4), lambda s: P(boulder, .7, M.ro, s), lambda s: P(vent, M.ro), lambda s: P(spire, 1.5, char, s, 4), lambda s: P(tree, 2, lf, s, char, 1, True)],
        cinderspine=[lambda s: P(boulder, .8, M.ro, s, snow), lambda s: P(spire, 1.6, [ice, snow_b], s, 5), lambda s: P(reeds, .8, s, lf, .5), lambda s: P(spire, 1.8, M.ro, s, 4), lambda s: P(bones, .8, s)])[k]
    lim = F.half-5
    def free(x, z, rad): return all(math.hypot(x-a, z-b) > rad+c for _, _, _, _, (a, b, c) in taken)
    taken = []
    for stp, lo, lst, room in ((4.6, 1.9, big, 2.4), (2.3, .7, small, .8)):
        n = int(2*lim/stp)
        for i in range(n):
            for j in range(n):
                x = -lim+(i+r.random())*stp; z = -lim+(j+r.random())*stp; d = float(F.at(F.d, [x], [z])[0]); cap = float(F.at(F.cap, [x], [z])[0]); up = float(F.at(F.H, [x], [z])[0]-F.at(F.H0, [x], [z])[0])
                if d < lo or d > REACH-1 or r.random() < (.35 if d < 6 else .7): continue
                wet = F.h(x, z) < WL[k]-.15
                if wet and (k != 'scrapmoor' or lst is big or r.random() < .5): continue
                if (lst is big and d < 2.6) or not free(x, z, room): continue
                for _ in range(4):
                    p = r.choice(lst)(r.randrange(3)); top = (p[1][1]+p[0].shape[1])*V
                    if top+up < cap+.25 or cap > 50: put(p, x, z, r.randrange(4) if lst is not small or k != 'barrowfields' else 0); taken.append((0, 0, 0, 0, (x, z, room*.6))); break
    # inside the open ground: tufts and stones at the edges, where nobody fights
    for _ in range(420 if not arena else 0):
        x, z = r.uniform(-lim, lim), r.uniform(-lim, lim); d = float(F.at(F.d, [x], [z])[0]); rd = float(F.at(F.road, [x], [z])[0])
        if -2.6 < d < -1.3 and rd > 3 and all(math.hypot(x-N[q][0], z-N[q][1]) > N[q][2]-1.8 for q in N):
            low = [lambda s: P(reeds, .45, s, lf, .7), lambda s: P(boulder, .32, M.ro, s), dict(barrowfields=lambda s: P(grave, s, stone), scrapmoor=lambda s: P(junk, .5, s), warcamp=lambda s: P(bones, .5, s), deepmoss=lambda s: P(shrooms, s, .7), ember_marches=lambda s: P(boulder, .4, char, s), cinderspine=lambda s: P(boulder, .35, [snow, snow_b], s))[k]]; put(r.choice(low)(r.randrange(4)), x, z)
    if arena: arena_props(L, F, P, put, M); return out
    camp_props(L, F, P, put, M, race)
    for y in L['yards']: yard_props(L, y, P, lambda p, x, z, q=0, dy=0, y=y: put(p, y['x']+x, y['z']+z, q, dy), M)
    ox, oz = layout.OUT; put(P(castle_gate), 0, 95.6, 2); put(P(board), -5.2, oz-3.4); put(P(stall), 5.4, oz-3.6); put(P(sign), 3.4, oz-9.6); put(P(campfire, 1), 0, oz+2.2); put(P(tent, violet, black, 1, 1.15), -8, oz+3); put(P(tent, ochre, hide_b, 2, 1.1), 8.3, oz+2); put(P(barrel), 7.6, oz-4); put(P(crates, 2), -7.8, oz-3.5); put(P(anvil, ember), -6.6, oz+6.6); put(P(cart, 3), 6.4, oz+7.6)
    for a in range(10):
        t = math.radians(200+a*16) if a < 10 else 0
        if abs(t-math.radians(270)) < .42: continue
        put(P(cart, a % 3) if k == 'scrapmoor' else P(stakes, 2.6, a % 3, 1.6), ox+math.cos(t)*11.2, oz+math.sin(t)*11.2, 0)
    hx, hz = layout.HUB; glow = dict(goblin=gold, skeleton=blue, orc=ember, troll=blue, demon=ember, dragonkin=fire)[race]; put(P(godgate, race, M.ro, glow), hx, hz-9)
    for x, z in BRAZIERS: put(P(brazier, stone if k != 'ember_marches' else M.ro), hx+x, hz+z)
    x, z = N['spring'][:2]; put(P(well, M.ro, dict(ember_marches=green).get(k, blue if k in ('barrowfields', 'deepmoss') else g_spring)), x, z); x, z = N['mast'][:2]; put(P(mast, char if k == 'ember_marches' else wood, blue if k == 'barrowfields' else fire), x, z-1.5); x, z = N['mouth'][:2]; put(P(crypt, M.ro, dict(ember_marches=ember, deepmoss=blue).get(k), 1.15), x, z-3.4)
    return out
g_spring = green
BRAZIERS = [(-6.4, -3.4), (-3.9, -6.6), (3.9, -6.6), (6.4, -3.4)]      # from the clearing's middle, in the bosses' order
DECOR = dict(cook='cauldron rack tent0 fire tent1', gambling='barrels tent0 banner fire crates', smithy='forge anvil tent0 fire banner', bomb_shed='bombs tent0 bombs1 fire crates', pig_pen='pen tent0 banner fire tent1',
    ossuary='bones grave shrine candles bones1', vigil='candles coffin grave shrine candles1', gallows='gibbet grave candles bones gibbet', reliquary='crypt urn urn1 candles bones', charnel='bones coffin bones1 candles grave',
    warband='banner tent0 tent1 fire shrine', blood_pit='ring banner banner1 fire bones', war_forge='forge fire anvil rack shrine', drum_hall='drum drum1 tent0 banner fire', wolf_pen='pen rack tent0 fire bones',
    stew_pit='cauldron cauldron1 rack fire shrine', toll_bridge='barrels banner banner1 fire crates', quarry='rocks anvil bombs rack fire', moss_farm='pen shrooms tent0 rack fire', bone_den='rack bones tent0 banner fire',
    hatchery='eggs tent0 fire hoard shrine', scale_forge='forge anvil tent0 fire hoard', hoard_cairn='hoard banner tent0 fire hoard1', sun_shrine='rune banner fire tent0 shrine', frost_cave='ice ice1 tent0 fire crates')
# where the five things of a camp stand, from its heart: the big one to the north, nothing high to the south
SPOTS = [(0, -6.2), (-5.9, -3.9), (5.9, -3.9), (-5.6, 3.2), (6.3, 2.2)]
def camp_props(L, F, P, put, M, race):
    k = L['id']; f, e = (blue, blue) if race == 'skeleton' else (fire, ember); A, B = dict(goblin=(red, ochre), skeleton=(violet, bone_b), orc=(red, black), troll=(ochre, hide), demon=(black, ember), dragonkin=(red, gold))[race]; ta, tb = dict(goblin=(hide, hide_b), skeleton=(violet, black), orc=(red, hide_b), troll=(hide_b, M.gr[2]), demon=(black, red), dragonkin=(scale_b, hide_b))[race]
    S = dict(cauldron=lambda s: P(cauldron, green if race != 'demon' else ember, 1.15), rack=lambda s: P(rack), tent=lambda s: P(tent, ta, tb, s, 1.15), fire=lambda s: P(campfire, s, f, e), barrels=lambda s: P(crates, 5), barrel=lambda s: P(barrel), banner=lambda s: P(banner, A, B, 3, s, dict(orc=2, dragonkin=1, troll=0).get(race, 1)), crates=lambda s: P(crates, s), forge=lambda s: P(forge, M.ro), anvil=lambda s: P(anvil), bombs=lambda s: P(bombs, s),
        pen=lambda s: P(pen, wood if race != 'demon' else [iron_b, iron], ochre if race != 'troll' else M.gr[1]), bones=lambda s: P(bones, 1.1, s), grave=lambda s: P(grave, s+3), shrine=lambda s: P(shrine, race), candles=lambda s: P(candles, s, 9), coffin=lambda s: P(coffin), gibbet=lambda s: P(gibbet), crypt=lambda s: P(crypt), urn=lambda s: P(urn, stone, blue),
        ring=lambda s: P(pen, wood, M.mu[2], 2.4), drum=lambda s: P(drum, 1.2, red), rocks=lambda s: P(boulder, 1.6, M.ro, 4, M.gr[1]), shrooms=lambda s: P(shrooms, s, 1.6), eggs=lambda s: P(eggs), hoard=lambda s: P(hoard, 1.2, s), rune=lambda s: P(rune, M.ro, fire, 2.8), ice=lambda s: P(spire, 2.8, [ice, snow_b, M.liq], s, 6))
    for n, c in enumerate(L['camps']):
        for i, w in enumerate(DECOR[c['purpose']].split()):
            s = int(w[-1]) if w[-1].isdigit() else 0; x, z = SPOTS[i]; x = -x if n % 2 else x
            if (w.startswith(('tent', 'crypt', 'gibbet', 'banner', 'forge', 'rack')) and z > 0): z = -1.0; x = math.copysign(7.4, x)
            put(S[w.rstrip('01')](s), c['x']+x, c['z']+z)
        # two more bits of the race's life at the back
        for x, z in ((-3.2, -8), (3.4, -8.1)): put(S[dict(goblin='barrel', skeleton='grave', orc='bones', troll='shrooms', demon='rocks', dragonkin='bones')[race]](n % 3) if race != 'demon' else P(boulder, .7, char, n % 3), c['x']+x, c['z']+z)
def ringed(n, r, a0=0, a1=360): return [(math.cos(math.radians(a0+(a1-a0)*k/n))*r, math.sin(math.radians(a0+(a1-a0)*k/n))*r) for k in range(n)]
def yard_props(L, y, P, put, M):
    """Each field boss's yard says who lives there; the back (north) is high, the front low, the middle free."""
    b = y['boss']; race = L['race']; back = lambda n, r=12.6: ringed(n, r, 200, 340+140/n); two = [(-11.4, -5), (11.4, -5)]; low = [(-9.5, 8.8), (9.5, 8.8)]
    def row(ps, fs):
        for i, (x, z) in enumerate(ps): put(fs[i % len(fs)], x, z)
    if b == 'snaggle': put(P(pen, wood, M.mu[2], 2.8), 0, -11); row(two, [P(tent, red, hide_b, 1, 1.3), P(cauldron, green, 1.2)]); row(low, [P(log, 2.4, wood, 1), P(junk, .7, 2)]); row([(-6, -10.8), (6.2, -10.8)], [P(totem, 0), P(banner, red, ochre, 3.2, 2)])
    elif b == 'fenwick': row(back(5), [P(rack, iron), P(crates, 1), P(anvil), P(cart, 2), P(bombs, 1)]); row(low, [P(barrel), P(crate, .8, 2)])
    elif b == 'gutrot': put(P(throne), 0, -11.2); row(back(4, 12.4), [P(cart, 1), P(junk, 1.5, 2), P(junk, 1.4, 3), P(cart, 4)]); row(low, [P(barrel), P(cart, 2)])
    elif b == 'mazka': row(back(5), [P(totem, 0, red, ochre, blue), P(cauldron, blue, 1.2), P(shrine, 'goblin'), P(tent, hide, red, 3, 1.2), P(totem, 1, red, ochre, blue)]); row(low, [P(candles, 1, 9, blue), P(bones, .7, 1)])
    elif b == 'choir': row(back(6, 12.8), [P(pillar, stone, blue, 3.6, .5), P(rune, stone, None, 3, 1)]); put(P(crypt, stone, violet, 1.2), 0, -12); row(low, [P(candles, 2, 9), P(candles, 3, 9)])
    elif b == 'knell': row(back(6), [P(grave, 1), P(mound, 2.2, None, stone, 1), P(grave, 3), P(coffin), P(grave, 6), P(tree, 4, M.lf, 2, char, 1.1, True)]); row(low, [P(grave, 2), P(bones, .7, 1)])
    elif b == 'marrow': row(back(5), [P(banner, violet, bone, 3.4, 1, 2), P(pillar, stone, gold, 2.8), P(crypt, stone, None, 1), P(pillar, stone, gold, 2.8), P(banner, violet, bone, 3.4, 2, 2)]); row(low, [P(urn), P(urn)])
    elif b == 'cartographer': row(back(5), [P(pillar, stone, violet, 2.4), P(coffin), P(rune, stone, violet, 3), P(candles, 1, 11), P(pillar, stone, violet, 2.4)]); row(low, [P(candles, 2, 7), P(urn)])
    elif b == 'brakka': row(back(7), [P(banner, red, black, 3.6, 1, 2), P(tent, red, hide_b, 1, 1.3), P(banner, red, black, 3.6, 2, 2), P(shrine, 'orc')]); row(low, [P(bones, .7, 1), P(drum, .9)])
    elif b == 'urzha': row(back(5), [P(drum, 1.8), P(totem, 1), P(drum, 2.2), P(totem, 2), P(drum, 1.8)]); row(low, [P(campfire, 1), P(campfire, 2)])
    elif b == 'gorrek': row(back(6), [P(rack, red), P(rack, bone), P(tent, red, black, 1, 1.3), P(tent, black, red, 2, 1.3), P(rack, red), P(gibbet)]); row(low, [P(bones, .8, 1), P(bones, .8, 2)])
    elif b == 'hakka': row(back(6), [P(stakes, 3, 1, 2.6, wood, red), P(gibbet), P(stakes, 3, 2, 2.6, wood, red), P(bones, 1.4, 1), P(ribs, 1.3, 5), P(totem, 1, red, black)]); row(low, [P(bones, .8, 3), P(stakes, 2, 1, .9)])
    elif b == 'mossback': row(back(6), [P(tree, 5.5, M.lf, 1), P(boulder, 1.5, M.ro, 1, M.gr[1]), P(shroomtree, 4.5, 1), P(tree, 5, M.lf, 2)]); row(low, [P(shrooms, 1, 1.4), P(boulder, .6, M.ro, 2, M.gr[1])])
    elif b == 'boulderchin': row(back(6), [P(boulder, 2, M.ro, k, M.gr[1]) for k in range(4)]); row(low, [P(boulder, .8, M.ro, 5), P(boulder, .7, M.ro, 6)])
    elif b == 'greasetooth': row(back(5), [P(cauldron, ochre, 1.3), P(rack, hide), P(cauldron, green, 1.8), P(barrel), P(tent, hide_b, ochre, 1, 1.3)]); row(low, [P(barrel), P(bones, .8, 1)])
    elif b == 'stalagmaw': row(back(7), [P(spire, 3.6, [M.ro[2], shroom_c], 1, 5), P(spire, 2.4, [blue, shroom_b], 2, 5), P(spire, 4.2, [M.ro[2], shroom_c], 3, 5)]); row(low, [P(spire, 1, [M.ro[2], shroom_c], 4, 5), P(spire, .9, [blue, shroom_b], 5, 5)])
    elif b == 'cinderwick': row(back(5), [P(pillar, char+[M.ro[1]], fire, 3), P(candles, 1, 11, fire), P(pillar, char+[M.ro[1]], ember, 3.6), P(hoard, 1.3, 1), P(pillar, char+[M.ro[1]], fire, 3)]); row(low, [P(candles, 2, 9, fire), P(crate, .8, 1, red)])
    elif b == 'brimstone': row(back(6), [P(vent, M.ro), P(columns, 1.6, M.ro, 1, None, 1, 3.4), P(spire, 3, char, 2, 5, ember)]); row(low, [P(vent, M.ro), P(columns, .9, M.ro, 2, None, .4, 1)])
    elif b == 'magistrate': put(P(throne, (M.ro[1], brass, char[0])), 0, -12); row(back(6), [P(pillar, M.ro, brass, 3.2), P(banner, black, ember, 3.4, 1, 0)]); row(low, [P(urn, M.ro, ember), P(urn, M.ro, ember)])
    elif b == 'axel': row(back(5), [P(forge, M.ro), P(rack, iron), P(forge, M.ro), P(anvil), P(crates, 3)]); row(low, [P(anvil), P(barrel, [iron, iron_b, rust])])
    elif b == 'skaldrake': row(back(6), [P(spire, 5, M.ro, 1, 4, blue), P(pillar, M.ro, blue, 3.4, .3), P(spire, 4, M.ro, 2, 4, blue)]); row(low, [P(spire, 1, M.ro, 3, 4), P(bones, .8, 1)])
    elif b == 'emberquill': put(P(eggs, char[1], ember, 6), 0, -11.4); row(back(6), [P(spire, 3, [M.lf[1], ember, M.lf[2]], 1, 7), P(tree, 4, M.lf, 2, char, 1, True)]); row(low, [P(spire, 1, [M.lf[1], ember], 3, 6), P(boulder, .6, char, 1)])
    elif b == 'ossuun': row(back(5), [P(eggs), P(rune, stone, green, 3), P(shrine, 'dragonkin'), P(rune, stone, green, 3, 2), P(eggs, green, scale_b, 5)]); row(low, [P(candles, 1, 9, green), P(eggs, scale, scale_b, 3)])
    else: row(back(7), [P(spire, 4, [ice, snow_b, M.liq], 1, 6), P(spire, 2.8, [ice, white, M.liq], 2, 6), P(ribs, 1.4, 5)]); row(low, [P(spire, 1, [ice, snow_b], 3, 6), P(spire, .9, [ice, snow_b], 4, 5)])
    if b == 'gutrot':
        for x, z in ringed(4, 5.75, 45): put(P(post, M.ro), x, z)
    row([(-13.2, 3.2), (13.2, 3.2)], [P(banner, *dict(goblin=(red, ochre), skeleton=(violet, bone_b), orc=(red, black), troll=(ochre, hide_b), demon=(black, ember), dragonkin=(red, gold))[race], 2.4, 5, 1)])
def post(w, ids): blocks(w, (-.85, -.3, -.85), (.85, 1.25, .85), ids, 3); disc(w, (0, 0), .95, 1.1, 1.3, iron_b)
def arena_props(L, F, P, put, M):
    k = L['id']; R0 = 22.6; hi = ringed(16, R0, 178, 362); lo = ringed(12, R0-.6, 12, 168)
    H = dict(scrapmoor=[P(junk, 3, 1), P(cart, 1), P(junk, 2.6, 2), P(throne), P(junk, 3, 3), P(hoard, 1.8, 1)], barrowfields=[P(pillar, stone, blue, 4.2, .6), P(grave, 2), P(crypt, stone, blue, 1.4), P(grave, 7), P(pillar, stone, blue, 4.2, .6), P(tree, 5, M.lf, 1, char, 1.1, True)],
        warcamp=[P(stakes, 4, 1, 3.6, wood, red), P(banner, red, black, 4.4, 1, 2), P(stakes, 4, 2, 3.6, wood, red), P(spire, 5, [bone, bone_b], 1, 3)], deepmoss=[P(spire, 5, M.ro, 1, 5), P(shroomtree, 5, 1), P(spire, 3, [blue, shroom_b], 2, 6), P(boulder, 2.2, M.ro, 1, M.gr[1])],
        ember_marches=[P(columns, 2.2, M.ro, 1, None, 1, 5), P(pillar, char+[M.ro[1]], ember, 4.4, .6), P(spire, 4.6, char, 2, 5, ember), P(pillar, char+[M.ro[1]], brass, 4.4, .6)], cinderspine=[P(spire, 5.5, M.ro, 1, 5, snow), P(pillar, M.ro, gold, 4.6, .5), P(ribs, 2.2, 5), P(pillar, M.ro, gold, 4.6, .5)])[k]
    W = dict(scrapmoor=[P(junk, 1, 4), P(barrel)], barrowfields=[P(fence, 3, 1), P(grave, 1)], warcamp=[P(stakes, 3, 3, 1), P(bones, 1, 1)], deepmoss=[P(boulder, 1.1, M.ro, 2, M.gr[1]), P(shrooms, 1, 1.4)], ember_marches=[P(columns, 1.1, M.ro, 2, None, .5, 1.2), P(vent, M.ro)], cinderspine=[P(boulder, 1, M.ro, 3, snow), P(spire, 1, [ice, snow_b], 1, 5)])[k]
    for i, (x, z) in enumerate(hi): put(H[i % len(H)], x, z)
    for i, (x, z) in enumerate(lo):
        if abs(x) > 3: put(W[i % 2], x, z)
    put(P(brazier, stone), -3, 21.4); put(P(brazier, stone), 3, 21.4)
def arena(i):
    """The god's arena: one ring, the way out behind the party in the south."""
    L = dict(layout.land(i)); L.update(arena=True, cz=1500, nodes=dict(ring=(0, 0, ARENA_R+1.2, .5)), roads=[], camps=[], yards=[], dry=layout.IDS[i] in ('scrapmoor', 'warcamp', 'barrowfields')); return L

def fill_inside(A):
    """What nobody sees takes the colour of its neighbour to the west: the engine stores runs along x, so the file is half as big, and a coarser look from afar has the right colours."""
    full = (A > 0) & (A < AIR); deep = full.copy()
    deep[1:-1] &= full[2:] & full[:-2]; deep[:, :, 1:-1] &= full[:, :, 2:] & full[:, :, :-2]; deep[:, 1:-1] &= full[:, 2:] & full[:, :-2]; deep[:, -1] = False
    q = deep[:, :-1] & ~deep[:, 1:] & full[:, 1:]; A[:, :-1][q] = A[:, 1:][q]; deep[:, :-1] &= ~q      # two layers of the ground's own colour, for the next coarser look
    for x in range(1, len(A)): np.copyto(A[x], A[x-1], where=deep[x])
def tiles(L):
    """Yields (array of canvas ids, x0, y0, z0 in metres) for each 16 m column of the land."""
    half = 36 if L.get('arena') else 100; west, north, south = (half, 52, 38) if L.get('arena') else (112, 128, 116)      # the last metres are only looked at
    F = Field(L, half); cx, cz = L['cx'], L['cz']; k = L['id']; M = L_[k]; stuff = scatter(L, F); bins = {}
    for (a, o), x, z, y in stuff:
        lo = np.array([round((x+cx)/V), round(y/V), round((z+cz)/V)])+o; hi = lo+a.shape
        for i in range(lo[0]//CX, (hi[0]-1)//CX+1):
            for j in range(lo[2]//CZ, (hi[2]-1)//CZ+1): bins.setdefault((i, j), []).append((a, lo))
    liq = max(1, round(WL[k]/V))
    for i in range(math.floor((cx-west)/16), math.ceil((cx+west)/16)):
        for j in range(math.floor((cz-north)/16), math.ceil((cz+south)/16)):
            # the ground is worked out in patches of 2 x 2 voxels: a quarter of the time and of the file
            x = (np.arange(-1, CX//2+1)+.5)*2*V+i*16-cx; z = (np.arange(-1, CZ//2+1)+.5)*2*V+j*16-cz; X, Z = np.meshgrid(x.astype(np.float32), z.astype(np.float32), indexing='ij'); inside = (np.abs(X) < west) & (Z > -north) & (Z < south)
            if not inside.any(): continue
            d = F.at(F.d, X, Z); hm = F.at(F.H, X, Z); h0 = F.at(F.H0, X, Z); hm = np.where(d <= 0, np.minimum(hm, h0), np.where(d < 1, np.maximum(hm, h0+1.28), hm))      # a sharp edge nobody steps over
            far = d > REACH; hm = hm+np.where((d > .9) & (d < 7), .2*(noise2(X, Z, 1.8, F.seed+40)-.5), 0); h = np.round(np.where(far, np.round(hm/.5)*.5, hm)/V).astype(np.int32); h = np.maximum(h, -20)
            gx, gz = np.gradient(hm, 2*V); top = np.where(far, M.gr[0], ground(L, F, X, Z, hm, d, np.hypot(gx, gz))).astype(np.uint8)
            e = np.maximum((np.arange(CX//2+2)-1)//2*2+1, 0); o = d[e][:, e] > 1.5; h = np.where(o, h[e][:, e], h); top = np.where(o, top[e][:, e], top)      # away from the paths patches of 4 x 4
            X, Z, h, top, inside, d = (q.repeat(2, 0).repeat(2, 1)[1:-1, 1:-1] for q in (X, Z, h, top, inside, d)); nb = np.minimum.reduce([h[:-2, 1:-1], h[2:, 1:-1], h[1:-1, :-2], h[1:-1, 2:]]); h, top, inside, d = h[1:-1, 1:-1], top[1:-1, 1:-1], inside[1:-1, 1:-1], d[1:-1, 1:-1]
            wet = (d > .8) & (h < liq) & F_wet(F, X[1:-1, 1:-1], Z[1:-1, 1:-1]); here = bins.get((i, j), []); y0 = min(-2, int(h.min())-2, *[int(l[1]) for _, l in here] or [0]); y1 = max(int(h.max()), liq, *[int(l[1])+a.shape[1] for a, l in here] or [0])+1
            Y = np.arange(y0, y1)[None, :, None]; H = h[:, None, :]; A = np.zeros((CX, y1-y0, CZ), np.uint8); A[np.broadcast_to((Y >= H) & (Y < 0), A.shape)] = AIR; q = np.broadcast_to(Y < H, A.shape); A[q] = M.ro[1]
            q = (Y < H-1) & (Y > nb[:, None, :]-1) & (d[:, None, :] > -.4); u, v, w = np.nonzero(q); A[q] = pal(np.clip(.5+.45*np.sin((v+y0)*.42+4*noise2(X[1:-1, 1:-1], Z[1:-1, 1:-1], 5, F.seed)[u, w]), 0, .99), M.ro)
            q = np.broadcast_to((Y < H) & (Y >= H-1), A.shape); A[q] = np.broadcast_to(top[:, None, :], A.shape)[q]
            q = wet[:, None, :] & (Y >= H) & (Y < liq); A[q] = M.liq
            for a, lo in here:
                o = lo-[i*CX, y0, j*CZ]; s0 = np.maximum(o, 0); s1 = np.minimum(o+a.shape, A.shape); src = a[tuple(slice(p-q, r-q) for p, r, q in zip(s0, s1, o))]; dst = A[tuple(slice(p, r) for p, r in zip(s0, s1))]; m = src > 0; dst[m] = src[m]
            fill_inside(A)
            if not inside.all(): A[np.broadcast_to(~inside[:, None, :], A.shape)] = 0
            yield A, i*16, y0*V, j*16
def F_wet(F, X, Z): return F.at(F.wet.astype(np.float32), X, Z) > .3
