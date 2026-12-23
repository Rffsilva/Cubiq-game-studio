"""Everything that grows or lies on the open island between the places: woods, bushes, rocks, waymarks, the crossroads.
Keeps out of the way of whatever the other layers painted (their footprints) and of the roads."""
import json, random, math
from terrain import *
from pieces import *
import ground as G
R = random.Random(5); PLACES = []
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'out')
S = 2; N = 400*S                    # a map cell is half a metre
shroom = mat('shroom_glow', '#7fe6d2', .8, glow=.7, var=.1); autumn_a = mat('leaf_rust_a', '#6d5236', .9); autumn_b = mat('leaf_rust_b', '#7e6238', .9); teal_a = mat('leaf_teal_a', '#2b5557', .9); teal_b = mat('leaf_teal_b', '#376867', .9)
def footprint():
    """True where another layer painted something."""
    p = '/tmp/ember-foot.npy'; L = [os.path.join(OUT, f+'.pkl') for f in 'village lowwick mine cliffs tower'.split()]
    if os.path.exists(p) and os.path.getmtime(p) > max(map(os.path.getmtime, L)): return np.load(p)
    F = np.zeros((N, N), bool)
    for f in L:
        for (i, j, k), c in pickle.load(open(f, 'rb'))['chunks'].items():
            q = np.frombuffer(zlib.decompress(c), np.uint8).reshape(CX, CY, CZ)
            if (j+1)*8 < -1: continue
            m = q.any(1).reshape(32, 8, 32, 8).any((1, 3)); x, z = (i*16+200)*S, (k*16+200)*S
            if x >= 0 and z >= 0 and x+32 <= N and z+32 <= N: F[x:x+32, z:z+32] |= m
    np.save(p, F); return F
def grown(F, r):
    from scipy.ndimage import distance_transform_edt as D
    return D(~F)/S < r
_g = (np.arange(N)+.5)/S-200; GX, GZ = _g[:, None], _g[None, :]
def template(fn, r, h):
    """Build a thing once near the origin; stamp copies of it, turned and mirrored."""
    t = World(); fn(t); B = np.zeros((int(2*r/V), int((h+1)/V), int(2*r/V)), np.uint8); o = np.array([-int(r/V), -int(1/V), -int(r/V)])
    for (i, j, k), c in t.c.items():
        b = np.array([i*CX, j*CY, k*CZ]); lo = np.maximum(o, b); hi = np.minimum(o+B.shape, b+[CX, CY, CZ])
        if (hi > lo).all(): s = c[tuple(slice(a-q, e-q) for a, e, q in zip(lo, hi, b))]; d = B[tuple(slice(a-q, e-q) for a, e, q in zip(lo, hi, o))]; d[s > 0] = s[s > 0]
    return B, o
def stamp(w, T, x, y, z, turn=0, flip=False):
    a, o = T; a = np.rot90(a, turn, (0, 2)); a = a[::-1] if flip else a; w.put((round(x/V)+o[0], round(y/V)+o[1], round(z/V)+o[2]), a, only_empty=True)
WEST = (-42, 18)
def corridor(x, z):
    """Lines of sight kept open: the road north to the lighthouse and the look back to the village."""
    return abs(x-(x*0)) < 7 and -70 < z < 60
def build(w):
    F = footprint(); H = ground(GX, GZ); gx, gz = np.gradient(H, .5); slope = np.hypot(gx, gz); rd = road(GX, GZ)
    from village import busy
    import mine
    nh = grown(F, 1.0); clear = ~nh & (H > 1.0) & (slope < .9)
    clear &= ~((GX > 34) & (GX < 86) & (GZ > 8) & (GZ < 46)); clear &= ~((GX > 24) & (GX < 60) & (GZ < -34) & (GZ > -80))
    clear &= np.hypot(GX-GATE[0], GZ-GATE[1]-9) > 17
    def ok(x, z, room, road_room):
        i, k = int((x+200)*S), int((z+200)*S); q = int(room*S)
        return 2 < i < N-3 and 2 < k < N-3 and clear[max(i-q, 0):i+q+1, max(k-q, 0):k+q+1].all() and rd[i, k] > road_room and not (abs(x) < 60 and 55 < z < 150 and busy(x, z, room))
    kinds = [LEAF, LEAF, [teal_a, teal_b, leaf_c], [autumn_a, autumn_b, leaf_a]]
    print('templates'); OAK = [template(lambda t: tree(t, 0, 0, 0, h=h, seed=s, lean=(R.uniform(-.8, .8), R.uniform(-.8, .8)), ids=kinds[s % 4]), 4.8, h*1.25) for s, h in enumerate((5.6, 6.4, 7, 7.6, 6.2, 8.2, 5.2, 6.8))]
    PINE = [template(lambda t: pine(t, 0, 0, 0, h=h, seed=s, lean=(R.uniform(-.6, .6), R.uniform(-.6, .6)), ids=None if s % 3 else [teal_a, leaf_c, teal_b]), 3.6, h+1) for s, h in enumerate((7, 8.5, 10, 11.5, 9, 13))]
    DEAD = [template(lambda t: tree(t, 0, 0, 0, h=h, seed=40+s, bare=True, lean=(R.uniform(-1, 1), 0)), 4.8, h*1.3) for s, h in enumerate((5, 6.4, 5.6))]
    BUSH = [template(lambda t: bush(t, 0, 0, 0, s=z, seed=s, ids=kinds[s % 4]), 1.9, 2.2) for s, z in enumerate((.6, .8, 1., .7, .9, .65))]
    ROCKS = [template(lambda t: boulder(t, 0, 0, 0, s=z, seed=s), 2.8, 3) for s, z in enumerate((.5, .8, 1.2, 1.6, .6, 1., .4))]
    SHROOM = [template(lambda t: shrooms(t, s), .9, .8) for s in range(4)]
    LOG = [template(lambda t: log(t, s), 2.6, 1.2) for s in range(3)]
    taken = []
    def free(x, z, r): return all((x-a)**2+(z-b)**2 > (r+c)**2 for a, b, c in taken)
    def scatter(n, T, room, road_room, dens, r, sink=.12, maxs=.9, minh=1.2, tries=30):
        c = 0
        for _ in range(n*tries):
            if c >= n: break
            x, z = R.uniform(-150, 150), R.uniform(-150, 150)
            if R.random() > dens(x, z) or not ok(x, z, room, road_room) or not free(x, z, r): continue
            h = float(ground(x, z))
            if h < minh: continue
            stamp(w, R.choice(T), x, h-sink, z, R.randrange(4), R.random() < .5); taken.append((x, z, r)); c += 1
        return c
    wood = lambda x, z: float(np.clip((fbm(np.float32(x), np.float32(z), 26, 91, 3)-.42)*4, .03, 1))
    west = lambda x, z: wood(x, z)*(1 if x < -8 or z > 40 else .5)
    crossroads(w); waymarks(w, ok)
    print('oaks', scatter(150, OAK, 1.0, 4.6, lambda x, z: west(x, z), 2.1), 'pines', scatter(150, PINE, .8, 4.2, lambda x, z: 1-.75*wood(x, z), 1.7), 'dead', scatter(26, DEAD, .8, 3.6, lambda x, z: 1, 2.0))
    print('bushes', scatter(260, BUSH, .5, 2.9, lambda x, z: 1, .7), 'rocks', scatter(190, ROCKS, .5, 3.0, lambda x, z: .6, .9, sink=.25), 'logs', scatter(22, LOG, 1.0, 3.0, wood, 1.6), 'shrooms', scatter(70, SHROOM, .3, 2.6, wood, .4, sink=.03))
    # rocks on the shore and in the shallows
    c = 0
    for _ in range(4000):
        a = R.uniform(0, 6.283); r = R.uniform(120, 160); x, z = r*math.cos(a), r*math.sin(a); h = float(ground(x, z)); i, k = int((x+200)*S), int((z+200)*S)
        if not (0 <= i < N and 0 <= k < N) or nh[i, k] or not -2.2 < h < 1.0 or not free(x, z, 1.6) or (abs(x) < 60 and 60 < z): continue
        boulder(w, x, h-.2, z, s=R.uniform(.6, 2.2), seed=c, squash=R.uniform(.7, 1.1)); taken.append((x, z, 2.2)); c += 1
        if c > 90: break
    print('shore rocks', c)
def shrooms(t, s):
    r = random.Random(s)
    for k in range(6): x, z, h = r.gauss(0, .3), r.gauss(0, .3), r.uniform(.1, .32); capsule(t, (x, -.1, z), (x, h, z), .035, .035, canvas_cream); B = Brush((x-.2, h-.05, z-.2), (x+.2, h+.15, z+.2)); B.ball((x, h, z), .13, shroom, (1, .6, 1)); B.paint(B.Y < h, 0); B.to(t)
def log(t, s):
    r = random.Random(s); capsule(t, (-1.9, .22, 0), (1.8, .3, .3), .3, .24, BARK[s % 2]); B = Brush((-2.3, 0, -.6), (2.2, .8, .9)); t2 = World()
    for k in range(3): x = r.uniform(-1.4, 1.4); capsule(t, (x, .3, .1), (x+.3, .9, r.uniform(-.5, .5)), .08, .05, bark_b)
    for k in range(40): x = r.uniform(-1.8, 1.7); B = Brush((x-.2, .3, -.25), (x+.2, .7, .4)); B.ball((x, .46+(x+1.9)*.02, r.uniform(-.05, .25)), .13, rock_moss, (1, .5, 1)); B.to(t, only_empty=True)
def post(w, x, z, h, seed=0, arms=()):
    y = float(ground(x, z)); capsule(w, (x, y-.3, z), (x+.05, y+h, z), .1, .08, wood_b)
    for k, (yaw, L) in enumerate(arms):
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)); q = h-.25-.38*k
        for v in (-.09, 0, .09): capsule(w, (x+c*.05, y+q+v, z+s*.05), (x+c*(L-(.18 if v else 0)), y+q+v, z+s*(L-(.18 if v else 0))), .06, .06, [wood_c, wood_a][k % 2])
    for k in range(5): a = k*1.3; boulder(w, x+.32*math.cos(a), y, z+.32*math.sin(a), s=.2, seed=k+seed)
def crossroads(w):
    """Where the roads meet: a ring of old standing stones and a finger post."""
    cx, cz = CROSS
    for k in range(9):
        a = k*40+12; x, z = cx+9.2*math.cos(math.radians(a)), cz+9.2*math.sin(math.radians(a))
        if float(road(x, z)) < 2.9: continue
        y = float(ground(x, z)); h = [2.6, 3.2, 1.1, 2.9, 2.2, 3.4, 1.6, 2.7, 3.][k]; B = Brush((x-1, y-.5, z-1), (x+1, y+h+.2, z+1)); c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); u = (B.X-x)*c+(B.Z-z)*s; v = -(B.X-x)*s+(B.Z-z)*c
        t = (B.Y-y)/h; n = noise2(B.X+B.Y, B.Z-B.Y*.7, .5, k); m = (np.abs(u+t*.12) < .24+.07*n-.05*t) & (np.abs(v) < .55-.16*t**2+.09*n) & (B.Y < y+h-.35*np.abs(v+.2)+.15*n); B.paint(m, pal(np.broadcast_to(np.clip(n*.7+hash2(np.floor(B.X/V), np.floor(B.Z/V)+np.floor(B.Y/V)*5, k)*.3, 0, .999), B.a.shape), STONE+[rock_d])); B.paint(m & (n > .55) & (t < .6), rock_moss)
        g = m & (u < -.1) & (np.abs(np.hypot(v, (B.Y-y-1.35)) - .28) < .05) & (h > 2); B.paint(g, crystal_blue); B.to(w)
    post(w, 3.4, 21.8, 2.7, 3, [(180+8, 1.15), (32, 1.15), (272, 1.0), (92, 1.0)])
    y = lambda x, z: round(float(ground(x, z)), 2)
    PLACES.append(dict(kind='sign', name='cross_sign', pos=(3.4, y(3.4, 21.8), 21.8), yaw=200, text='WEST: Low Wick, under water. EAST: Rootdeep mine and the cliffs beyond. NORTH: the keepers\' gate. SOUTH: Wickhaven.'))
    PLACES.append(dict(kind='lamp', name='cross_lamp', pos=(-3.6, y(-3.6, 21.4), 21.4), yaw=300))
def waymarks(w, ok):
    """Small things beside the roads: fences, cairns, a broken cart, camps of gloomlings, hidden chests."""
    y = lambda x, z: round(float(ground(x, z)), 2); r = random.Random(3)
    for name, pts in ROADS.items():
        if name == 'beach': continue
        P = np.array(pts, float); D = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
        for s in np.arange(8, D[-1]-6, 13):
            x, z = np.interp(s, D, P[:, 0]), np.interp(s, D, P[:, 1]); x2, z2 = np.interp(s+1, D, P[:, 0]), np.interp(s+1, D, P[:, 1]); nx, nz = -(z2-z), x2-x; side = r.choice((-1, 1))
            if r.random() < .5:
                p = [(x+nx*2.9*side+(x2-x)*q, z+nz*2.9*side+(z2-z)*q) for q in (-3.2, 0, 3.4)]
                if all(ok(a, b, .4, 2.2) for a, b in p): fence(w, p, h=.95, seed=int(s), ground=ground)
            else:
                a, b = x+nx*2.7*side, z+nz*2.7*side
                if ok(a, b, .3, 2.0):
                    h = y(a, b)
                    for k, q in enumerate((.42, .34, .27, .2, .13)): boulder(w, a+r.gauss(0, .03), h, b, s=q, seed=k+int(s), squash=.55); h += q*.62
    def foes(name, x, z, what): PLACES.append(dict(kind='enemy', name=name, pos=(x, y(x, z), z), what=what, spots=[(round(x+1.7*math.cos(k*2.2), 2), y(x+1.7*math.cos(k*2.2), z+1.7*math.sin(k*2.2)), round(z+1.7*math.sin(k*2.2), 2)) for k in range(len(what))]))
    foes('road_foes_south', 2.0, 47, ['gloomling', 'gloomling']); foes('road_foes_west', -31, 17, ['gloomling', 'gloomling', 'gloomling']); foes('road_foes_east', 28, 32, ['gloomling', 'spitter', 'gloomling']); foes('road_foes_north', 0, -22, ['gloomling', 'spitter']); foes('road_foes_cliffs', 24, -37, ['spitter', 'gloomling', 'gloomling'])
    for name, x, z, item in (('wood_chest_west', -34, 44, 'glimmers'), ('wood_chest_north', -27, -34, 'page'), ('wood_chest_east', 24, 2, 'oil'), ('shore_chest_far', -40, -84, 'heart')):
        PLACES.append(dict(kind='chest', name=name, pos=(x, y(x, z), z), yaw=r.choice((0, 90, 180)), item=item))
        for k in range(4): a = k*1.57+.6; boulder(w, x+2*math.cos(a), y(x+2*math.cos(a), z+2*math.sin(a))-.1, z+2*math.sin(a), s=.7+.2*k, seed=k+7)
    gl = lambda n, pts: PLACES.append(dict(kind='glimmers', name=n, pos=(pts[0][0], y(*pts[0])+1, pts[0][1]), points=[(a, y(a, b)+1, b) for a, b in pts]))
    gl('trail_south', [(3, 66), (2.6, 60), (.6, 52), (-1.4, 42), (-1.6, 34)]); gl('trail_west', [(-12, 15.4), (-20, 14), (-28, 15.6), (-36, 17), (-46, 17)]); gl('trail_east', [(10, 22), (18, 26), (24, 30), (30, 34)]); gl('trail_north', [(1.4, 4), (3, -10), (0, -25), (-3, -40), (-1.6, -52)]); gl('trail_cliffs', [(9, -30), (18, -34), (27, -38)])
    for n, x, z, r_ in (('wood_wind_west', -30, 40, 40), ('wood_wind_north', 0, -30, 40), ('wood_wind_east', 25, 10, 30)): PLACES.append(dict(kind='sound', name=n, pos=(x, y(x, z)+4, z), what='wind', radius=r_))
    PLACES.append(dict(kind='view', name='view_cross', pos=(5, 11, 46), look=(0, 22, -60)))
if __name__ == '__main__':
    w = World(); build(w); w.save(os.path.join(OUT, 'nature.pkl')); json.dump(PLACES, open('/tmp/nature-places.json', 'w'))
