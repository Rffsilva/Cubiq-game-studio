"""The house, voxel by voxel, at 4 times real size (a voxel is 1.5 cm to a cat).
x = east, y = up, z = south; the floor is y 0. Rooms, in metres of the game:
  bedroom x 0-20 z 0-13 | bathroom x 20.5-31 z 0-13 | study x 31.5-46 z 0-13 | entry x 46.5-56 z 0-17.5
  hall x 0-46 z 13.5-17.5 | living x 0-26 z 18-40 | kitchen x 26.5-56 z 18-40
  python3 house.py OUTDIR   writes house_0.npy, house_1.npy and house.json (materials, places)"""
import numpy as np, json, sys
V = 1/16; O = np.array([-2., -1., -2.]); HI = np.array([58.5, 12.5, 42.5])
N = np.round((HI-O)/V).astype(int); A = np.zeros(tuple(N), np.uint8)
AIR = 1; MATS = ['keep', 'air']; DEF = {}
def mat(n, color=None, **k):
    if n not in MATS: MATS.append(n); DEF[n] = dict(color=color, **k) if color else None
    return MATS.index(n)
rng = np.random.default_rng(7)
# ---------------------------------------------------------------- brushes
def grid(lo, hi):
    a = np.maximum(np.floor((np.array(lo, float)-O)/V+1e-6).astype(int), 0); b = np.minimum(np.ceil((np.array(hi, float)-O)/V-1e-6).astype(int), N)
    sl = tuple(slice(int(p), int(max(q, p))) for p, q in zip(a, b))
    ax = [(np.arange(s.start, s.stop)+.5)*V+o for s, o in zip(sl, O)]
    return sl, ax[0][:, None, None], ax[1][None, :, None], ax[2][None, None, :]
def put(sl, mask, m):
    w = A[sl]; mask = np.broadcast_to(mask, w.shape)
    if np.ndim(m): m = np.broadcast_to(m, w.shape); w[mask] = m[mask]
    else: w[mask] = m
def box(lo, hi, m): A[grid(lo, hi)[0]] = m
def rbox(lo, hi, m, r=.2):
    sl, X, Y, Z = grid(lo, hi); lo = np.array(lo, float); hi = np.array(hi, float); c = (lo+hi)/2; h = (hi-lo)/2; r = min(r, *h)
    q = [np.maximum(np.abs(P-c[i])-h[i]+r, 0) for i, P in enumerate((X, Y, Z))]
    put(sl, q[0]**2+q[1]**2+q[2]**2 <= r*r+1e-6, m)
def cyl(x, z, y0, y1, r, m, r1=None, ax='y'):
    R = max(r, r1 or r)
    if ax == 'y': sl, X, Y, Z = grid((x-R, y0, z-R), (x+R, y1, z+R)); a, b, t = X-x, Z-z, Y
    elif ax == 'x': sl, X, Y, Z = grid((y0, x-R, z-R), (y1, x+R, z+R)); a, b, t = Y-x, Z-z, X      # x = height, z
    else: sl, X, Y, Z = grid((x-R, z-R, y0), (x+R, z+R, y1)); a, b, t = X-x, Y-z, Z                # x, z = height
    q = r if r1 is None else r+(r1-r)*np.clip((t-y0)/(y1-y0), 0, 1)
    put(sl, a*a+b*b <= q*q, m)
def ball(c, r, m, s=(1, 1, 1)):
    e = r*np.array(s); sl, X, Y, Z = grid(np.array(c)-e, np.array(c)+e)
    put(sl, ((X-c[0])/s[0])**2+((Y-c[1])/s[1])**2+((Z-c[2])/s[2])**2 <= r*r, m)
def rod(a, b, r, m):
    a = np.array(a, float); b = np.array(b, float); sl, X, Y, Z = grid(np.minimum(a, b)-r, np.maximum(a, b)+r); d = b-a
    t = np.clip(((X-a[0])*d[0]+(Y-a[1])*d[1]+(Z-a[2])*d[2])/(d@d), 0, 1)
    put(sl, (X-a[0]-t*d[0])**2+(Y-a[1]-t*d[1])**2+(Z-a[2]-t*d[2])**2 <= r*r, m)
def h2(i, j, s=0):
    h = (np.asarray(i).astype(np.int64)*374761393+np.asarray(j).astype(np.int64)*668265263+s*982451653) & 0xffffffff
    h = ((h ^ (h >> 13))*1274126177) & 0xffffffff; return ((h ^ (h >> 16)) & 0xffff)/65536
def boards(U, W, wide, long, ids, seam, s=0):
    """A floor pattern: boards along U, `wide` across W."""
    j = np.floor(W/wide); u = U+h2(j, 5, s)*long; i = np.floor(u/long)
    k = np.array(ids)[(h2(i, j, s+1)*len(ids)).astype(int)]
    return np.where((W-j*wide < V*1.01) | (u-i*long < V*1.01), seam, k)
# ---------------------------------------------------------------- materials
oak = [mat('oak_a', '#b98553', roughness=.55, variation=.08), mat('oak_b', '#ad7a4a', roughness=.55, variation=.08), mat('oak_c', '#c28f5d', roughness=.55, variation=.08)]; oakseam = mat('oak_seam', '#8d613a', roughness=.7)
white = mat('trim_white', '#efe9dd', roughness=.6, variation=.02); ceil = mat('ceiling', '#f1ede4', variation=.02); brickw = mat('house_wall', '#d8cbb6', variation=.08)
W_LIV = mat('wall_sage', '#b3bfa2', variation=.03); W_KIT = mat('wall_butter', '#ecd9a8', variation=.03); W_BED = mat('wall_dusk', '#8fa3b8', variation=.03)
W_BATH = mat('wall_foam', '#cfe0db', variation=.03); W_STU = mat('wall_pine', '#5f7564', variation=.03); W_HALL = mat('wall_cream', '#e9dcc3', variation=.03)
tileA = mat('tile_white', '#e8e6df', roughness=.25, variation=.03); tileB = mat('tile_teal', '#6fa3a0', roughness=.25, variation=.03); grout = mat('grout', '#bdb8ac'); tileK = mat('tile_terra', '#c98a63', roughness=.4, variation=.06); tileK2 = mat('tile_sand', '#ddb48a', roughness=.4, variation=.06)
walnut = mat('walnut', '#6d4a30', roughness=.5, variation=.08); walnut2 = mat('walnut_dark', '#543722', roughness=.5, variation=.08); pine = mat('pine', '#d9b27c', roughness=.6, variation=.08)
steel = mat('steel_soft', '#b9bec4', roughness=.3, metal=True); black = mat('black_soft', '#25262b', roughness=.4, variation=.02); glass = mat('glass')
sofa = mat('sofa_rust', '#b5573a', variation=.08, surface='cloth'); sofa2 = mat('sofa_rust_light', '#c76a4b', variation=.08, surface='cloth'); cream = mat('cloth_cream', '#eadfc8', variation=.06, surface='cloth'); mustard = mat('cloth_mustard', '#d7a441', variation=.06, surface='cloth'); teal = mat('cloth_teal', '#3f7d84', variation=.06, surface='cloth'); navy = mat('cloth_navy', '#34466b', variation=.06, surface='cloth')
rugA = mat('rug_red', '#9e4338', variation=.1, surface='cloth'); rugB = mat('rug_cream', '#e4d3b0', variation=.1, surface='cloth'); rugC = mat('rug_blue', '#3c5a78', variation=.1, surface='cloth')
curtain = mat('curtain', '#e8c98f', variation=.05, surface='cloth'); sisal = mat('sisal', '#cdb083', variation=.2, surface='cloth'); plush = mat('plush', '#dcc9ac', variation=.12, surface='cloth')
card = mat('cardboard', '#b98d5b', variation=.06); card2 = mat('cardboard_dark', '#96703f', variation=.06); tape = mat('tape', '#dcc58d', roughness=.4)
leaf = mat('houseplant', '#4f8a4a', variation=.15); leaf2 = mat('houseplant_light', '#74ab58', variation=.15); soil = mat('dirt'); terra = mat('terracotta', '#c06f49', variation=.06)
paper = mat('paper', '#f3efe2', variation=.02); red = mat('red_soft', '#c8433a'); green = mat('bottle_green', '#3b6e4f', roughness=.3); blue = mat('blue_soft', '#4a78a8'); yellow = mat('yellow_soft', '#e8bf4c'); violet = mat('violet_soft', '#7a5b91'); pinks = mat('pink_soft', '#d98f95')
lampoff = mat('lamp_shade', '#ecd6a8', roughness=.8); LAMP = mat('lamp_glow', '#ffd89a', emission=.9); hole = mat('mouse_dark', '#17120f', variation=0); screen = mat('screen_off', '#15181f', roughness=.15, variation=0); screenon = mat('screen_on', '#7fb7e6', emission=.55, variation=.1); odd = mat('odd_glow', '#59f0c0', emission=.7); crate = mat('crate_metal', '#5a626c', roughness=.35, metal=True); crate2 = mat('crate_dark', '#3a4048', roughness=.4, metal=True)
water = mat('water'); litter = mat('litter', '#c9c2b4', variation=.3); granite = mat('counter_top', '#4b4f55', roughness=.25, variation=.2); cab = mat('cabinet_blue', '#5b7f93', roughness=.5, variation=.03); cab2 = mat('cabinet_line', '#46677a', roughness=.5); sky = mat('art_sky', '#87b7d6'); hill = mat('art_hill', '#7f9f5a'); sun = mat('art_sun', '#f2b84b')
BOOKS = [red, green, blue, yellow, violet, navy, teal, cream, walnut2, pinks]
P = dict(windows=[], lamps=[], holes=[], screens=[])       # places the game reads
# ---------------------------------------------------------------- shell
H = 10.4; XW, ZW = 56, 40
box((-1, -1, -1), (XW+1, 0, ZW+1), brickw); box((-1, 0, -1), (XW+1, H+.5, ZW+1), brickw); box((0, 0, 0), (XW, H, ZW), AIR); box((0, H, 0), (XW, H+.5, ZW), ceil); box((-1.5, H+.5, -1.5), (XW+1.5, H+1, ZW+1.5), mat('roof'))
def room(x0, z0, x1, z1, wall, floor):
    """Paint the walls round a room and lay its floor."""
    t = V*2
    for lo, hi in [((x0-t, 0, z0), (x0, H, z1)), ((x1, 0, z0), (x1+t, H, z1)), ((x0, 0, z0-t), (x1, H, z0)), ((x0, 0, z1), (x1, H, z1+t))]:
        s = grid(lo, hi)[0]; w = A[s]; w[w > AIR] = wall
        s = grid(lo, (hi[0], .55, hi[2]))[0]; w = A[s]; w[w > AIR] = white         # skirting
        s = grid((lo[0], H-.3, lo[2]), hi)[0]; w = A[s]; w[w > AIR] = white
    sl, X, Y, Z = grid((x0, -.25, z0), (x1, 0, z1)); put(sl, True, floor(X, Z))
wood = lambda X, Z: boards(X, Z, .56, 5.2, oak, oakseam)
wood2 = lambda X, Z: boards(Z, X, .56, 5.2, oak, oakseam, 3)
def tiles(size, a, b):
    def f(X, Z):
        i, j = np.floor(X/size), np.floor(Z/size); return np.where((X-i*size < V*1.01) | (Z-j*size < V*1.01), grout, np.where((i+j) % 2 == 0, a, b))
    return f
wall = lambda lo, hi: box((lo[0], 0, lo[1]), (hi[0], H, hi[1]), W_HALL)
wall((0, 13), (46.5, 13.5)); wall((0, 17.5), (56, 18)); wall((20, 0), (20.5, 13)); wall((31, 0), (31.5, 13)); wall((46, 0), (46.5, 13.5)); wall((26, 18), (26.5, 24.5))
box((26, 8.8, 18), (26.5, H, 40), W_HALL); wall((26, 38.8), (26.5, 40))
# window and door holes are cut through the outer walls before painting, then framed
def window(side, a, b, y0, y1, bars=1, sill=True, cur=True):
    P['windows'].append([side, a, b, y0, y1]); d = 1.1
    if side in 'NS':
        z0, z1 = (-1, 0) if side == 'N' else (ZW, ZW+1); inz = 0 if side == 'N' else ZW; s = 1 if side == 'N' else -1
        box((a, y0, z0-.1), (b, y1, z1+.1), AIR); m = (z0+z1)/2
        for p, q in [((a, y0), (b, y0+.25)), ((a, y1-.25), (b, y1)), ((a, y0), (a+.25, y1)), ((b-.25, y0), (b, y1))]+[((a+(b-a)*k/(bars+1)-.1, y0), (a+(b-a)*k/(bars+1)+.1, y1)) for k in range(1, bars+1)]: box((p[0], p[1], m-.16), (q[0], q[1], m+.16), white)
        sl = grid((a, y0, m-V), (b, y1, m))[0]; w = A[sl]; w[w == AIR] = glass
        if sill: box((a-.3, y0-.2, min(inz, inz+s*.9)), (b+.3, y0, max(inz, inz+s*.9)), white); box((a, y0-.2, min(m, inz)), (b, y0, max(m, inz)), white)
        if cur: drape('z', inz+s*.42, a, b, y1)
    else:
        x0, x1 = (-1, 0) if side == 'W' else (XW, XW+1); inx = 0 if side == 'W' else XW; s = 1 if side == 'W' else -1
        box((x0-.1, y0, a), (x1+.1, y1, b), AIR); m = (x0+x1)/2
        for p, q in [((y0, a), (y0+.25, b)), ((y1-.25, a), (y1, b)), ((y0, a), (y1, a+.25)), ((y0, b-.25), (y1, b))]+[((y0, a+(b-a)*k/(bars+1)-.1), (y1, a+(b-a)*k/(bars+1)+.1)) for k in range(1, bars+1)]: box((m-.16, p[0], p[1]), (m+.16, q[0], q[1]), white)
        sl = grid((m-V, y0, a), (m, y1, b))[0]; w = A[sl]; w[w == AIR] = glass
        if sill: box((min(inx, inx+s*.9), y0-.2, a-.3), (max(inx, inx+s*.9), y0, b+.3), white); box((min(m, inx), y0-.2, a), (max(m, inx), y0, b), white)
        if cur: drape('x', inx+s*.42, a, b, y1)
later = []
def drape(ax, at, a, b, top): later.append((ax, at, a, b, top))
def curtains():
    for ax, at, a, b, top in later:
        for p, q in ((a-1.3, a+.3), (b-.3, b+1.3)):
            lo, hi = ((p, .35, at-.4), (q, top+.5, at+.4)) if ax == 'z' else ((at-.4, .35, p), (at+.4, top+.5, q))
            sl, X, Y, Z = grid(lo, hi); U, W = (X, Z) if ax == 'z' else (Z, X)
            put(sl, np.abs(W-at-.16*np.sin(U*9)) < .12, curtain)
        e = ((a-1.6, top+.55, at), (b+1.6, top+.55, at)) if ax == 'z' else ((at, top+.55, a-1.6), (at, top+.55, b+1.6)); rod(*e, .1, walnut)
def door(ax, at, a, b, top=8.2, leaf_=None):
    """A doorway through an inside wall at x or z = at (its low side), from a to b."""
    if ax == 'z': box((a, 0, at-.1), (b, top, at+.6), AIR); fr = [((a-.3, 0, at-.12), (a, top+.3, at+.62)), ((b, 0, at-.12), (b+.3, top+.3, at+.62)), ((a, top, at-.12), (b, top+.3, at+.62))]
    else: box((at-.1, 0, a), (at+.6, top, b), AIR); fr = [((at-.12, 0, a-.3), (at+.62, top+.3, a)), ((at-.12, 0, b), (at+.62, top+.3, b+.3)), ((at-.12, top, a), (at+.62, top+.3, b))]
    return fr
frames = []
frames += door('z', 13, 14, 17.8)+door('z', 13, 26, 29.6)+door('z', 13, 33, 36.6)+door('z', 17.5, 17, 23.5, 8.8)+door('z', 17.5, 40, 45, 8.8)
box((45.9, 0, 13.6), (46.6, 8.8, 17.4), AIR)
room(0, 0, 20, 13, W_BED, wood); room(20.5, 0, 31, 13, W_BATH, tiles(.8, tileA, tileB)); room(31.5, 0, 46, 13, W_STU, wood2)
room(46.5, 0, 56, 17.5, W_HALL, tiles(1.2, tileK, tileK2)); room(0, 13.5, 46, 17.5, W_HALL, wood); room(0, 18, 26, 40, W_LIV, wood); room(26.5, 18, 56, 40, W_KIT, tiles(1.2, tileK, tileK2))
for x0, x1, z0, z1 in ((14, 17.8, 13, 13.5), (26, 29.6, 13, 13.5), (33, 36.6, 13, 13.5), (17, 23.5, 17.5, 18), (40, 45, 17.5, 18), (46, 46.5, 13.5, 17.5), (26, 26.5, 24.5, 38.8)): box((x0, -.25, z0), (x1, 0, z1), walnut)
for lo, hi in frames: box(lo, hi, white)
window('S', 2.5, 9.5, 2.6, 8.8, 2); window('S', 12.5, 23.5, .15, 9, 1, sill=False); window('S', 30, 40.5, 2.8, 8.8, 2); window('W', 21, 24, 5.4, 8.8, 0, cur=False)
window('W', 3, 9.5, 2.8, 8.8, 1); window('N', 34.5, 42.5, 4.1, 8.8, 1, cur=False); window('N', 23.5, 27, 5.6, 8.8, 0, cur=False); window('E', 26, 33, 4.4, 8.6, 1, cur=False); window('S', 45.5, 51, 2.8, 8.8, 1)
# ---------------------------------------------------------------- small makers
def legs(x0, z0, x1, z1, h, r, m):
    for x in (x0, x1):
        for z in (z0, z1): cyl(x, z, 0, h, r, m, r*1.25)
def books(x0, x1, y, z0, z1, hmax, ax='x', s=0):
    """A row of books standing on y, from x0 to x1 (along ax), backs to the front."""
    g = np.random.default_rng(s); u = x0
    while u < x1-.15:
        w = g.choice([.125, .1875, .25, .3125]); h = hmax*g.uniform(.62, .95); m = BOOKS[g.integers(len(BOOKS))]; e = min(u+w, x1); dz = g.uniform(0, .25)
        if g.random() < .08: u += .5; continue
        lo, hi = ((u, y, z0), (e, y+h, z1-dz)) if ax == 'x' else ((z0, y, u), (z1-dz, y+h, e)); box(lo, hi, m)
        if h > 1: 
            lo2 = list(lo); hi2 = list(hi); lo2[1] = y+h*.7; hi2[1] = y+h*.7+V*2; box(lo2, hi2, paper)
        u = e
def shelf(x0, z0, x1, z1, h, levels, m, ax='x', s=0, fill=.8):
    box((x0, 0, z0), (x1, h, z1), m); t = .19; st = (h-.4)/levels; g = np.random.default_rng(s)
    for k in range(levels):
        y = .4+k*st; lo, hi = ((x0+t, y, z0+t), (x1-t, y+st-t, z1+.1)) if ax == 'x' else ((x0+t, y, z0+t), (x1+.1, y+st-t, z1-t)); box(lo, hi, AIR)
        if ax == 'x': a, b = x0+t, x1-t
        else: a, b = z0+t, z1-t
        c = a+(b-a)*(fill if g.random() < .8 else .45); p, q = (z0+t, z1-.15) if ax == 'x' else (x0+t, x1-.15); books(a, c, y, p, q, st-t, ax, s*31+k)
def plant(x, z, y, r, h, s=0):
    cyl(x, z, y, y+r*1.5, r*.75, terra, r); cyl(x, z, y+r*1.4, y+r*1.7, r*1.08, terra); cyl(x, z, y+r*1.5, y+r*1.7, r*.95, soil); g = np.random.default_rng(s)
    for k in range(int(16+h*4)):
        a = g.uniform(0, 6.28); e = g.uniform(.2, 1); b = np.array([x, y+r*1.6, z]); t = b+np.array([np.cos(a)*r*2.1*(1.1-e*.5), h*e, np.sin(a)*r*2.1*(1.1-e*.5)]); m = leaf if k % 3 else leaf2
        mid = (b+t)/2+np.array([0, h*.12, 0]); rod(b, mid, .05, m); rod(mid, t, .05, m)
        d = np.array([np.cos(a), -.5, np.sin(a)])*r*.55
        for q in np.linspace(0, 1, 7): ball(t+d*(q-.3)*1.5, .07+.24*r*np.sin(np.pi*min(q+.1, 1)), m, (1, .45, 1))
def lamp(x, z, y0, y1, r, name):
    """A lamp: foot, stem, shade; the shade's inside is what the game switches on."""
    cyl(x, z, y0, y0+.15, r*.62, walnut2); cyl(x, z, y0, y1, .09, walnut2); cyl(x, z, y1, y1+r*1.5, r, lampoff, r*.7); P['lamps'].append(dict(name=name, lo=[x-r, y1, z-r], hi=[x+r, y1+r*1.5, z+r], at=[x, y1+r*.7, z], r=r))
def pendant(x, z, y, r, name):
    cyl(x, z, y, H, .06, black); ball((x, y, z), r, lampoff, (1, .7, 1)); box((x-r, y-r, z-r), (x+r, y-r*.25, z+r), AIR); P['lamps'].append(dict(name=name, lo=[x-r, y-r, z-r], hi=[x+r, y+r, z+r], at=[x, y, z], r=r))
def picture(ax, at, a, b, y0, y1, kind=0, s=1):
    """A framed picture on a wall; s = which way it faces."""
    lo, hi = ((a, y0, min(at, at+s*.2)), (b, y1, max(at, at+s*.2))) if ax == 'z' else ((min(at, at+s*.2), y0, a), (max(at, at+s*.2), y1, b)); box(lo, hi, walnut2)
    sl, X, Y, Z = grid(lo, hi); U = (X if ax == 'z' else Z); u = (U-a)/(b-a); v = (Y-y0)/(y1-y0); inn = (u > .08) & (u < .92) & (v > .08) & (v < .92)
    m = np.where(v < .35+.12*np.sin(u*7+kind), hill, np.where((u-.68)**2+(v-.7)**2 < .012, sun, sky)) if kind < 2 else np.where((np.floor(u*5)+np.floor(v*5)+kind) % 3 == 0, mustard, np.where((np.floor(u*5)*2+np.floor(v*5)) % 3 == 0, teal, cream))
    put(sl, inn & (np.abs((Z if ax == 'z' else X)-(at+s*.2)) < V*1.1), m)
def mousehole(ax, at, u, s, room_):
    """An arch in the skirting; s = into the room."""
    lo, hi = ((u-.45, 0, at-.5), (u+.45, .95, at+.5)) if ax == 'z' else ((at-.5, 0, u-.45), (at+.5, .95, u+.45)); sl, X, Y, Z = grid(lo, hi); U, W = (X, Z) if ax == 'z' else (Z, X)
    arch = ((U-u)**2+np.maximum(Y-.45, 0)**2 < .4**2); d = (W-at)*s; w = A[sl]
    put(sl, arch & (d <= 0) & (d > -.38), AIR); put(sl, arch & (d <= -.3) & (d > -.38), hole)
    P['holes'].append(dict(at=[u, 0, at+s*.55] if ax == 'z' else [at+s*.55, 0, u], room=room_))
# ---------------------------------------------------------------- living room
sl, X, Y, Z = grid((4, 0, 21.5), (14, V*2, 34)); u = np.minimum(np.minimum(X-4, 14-X), np.minimum(Z-21.5, 34-Z)); dia = (np.abs(((X-4) % 2.5)-1.25)+np.abs(((Z-21.5) % 2.5)-1.25))
put(sl, True, np.where(u < .3, rugB, np.where(u < .7, rugA, np.where(u < .9, rugB, np.where(dia < .55, rugB, np.where(dia < .85, rugC, rugA))))))
def sofa_x(x0, z0, x1, z1, m, m2, seats, back=1):
    """A sofa whose back is on its +x side (back=1) or -x."""
    f = lambda a, b: (x0+a, x0+b) if back == 1 else (x1-b, x1-a); D = x1-x0
    legs(x0+.4, z0+.4, x1-.4, z1-.4, .5, .12, walnut2); rbox((x0, .4, z0), (x1, 1.25, z1), m, .15)
    a, b = f(D-1.15, D); rbox((a, .5, z0), (b, 3.4, z1), m, .42)
    for q in (z0, z1-.85): rbox((x0, .5, q), (x1-.1 if back == 1 else x1, 2.45, q+.85), m, .4)
    w = (z1-z0-1.7)/seats
    for k in range(seats): z = z0+.85+k*w; a, b = f(.02, D-1.0); rbox((a, 1.15, z+.03), (b, 1.82, z+w-.03), m2, .26); a, b = f(D-1.75, D-.9); rbox((a, 1.75, z+.06), (b, 3.35, z+w-.06), m2, .34)
sofa_x(13.2, 22.5, 17.2, 32.5, sofa, sofa2, 3)
rbox((14.6, 1.8, 23.5), (15.7, 3.1, 25.1), mustard, .4); rbox((14.6, 1.8, 30.2), (15.6, 3.0, 31.6), teal, .4)
sl, X, Y, Z = grid((15.7, 1.2, 27.2), (17.5, 3.6, 29.6)); w = A[sl]                                                  # a throw over the back
box((16.0, 3.36, 27.2), (17.32, 3.5, 29.6), cream); box((17.2, 1.4, 27.2), (17.33, 3.45, 29.6), cream)
for k in range(5): box((17.2, 1.4, 27.4+k*.45), (17.34, 3.5, 27.55+k*.45), navy); box((16.0, 3.44, 27.4+k*.45), (17.3, 3.52, 27.55+k*.45), navy)
rbox((7.2, 1.45, 25), (10.4, 1.75, 30), walnut, .12); legs(7.6, 25.4, 10, 29.6, 1.5, .13, walnut2); box((7.6, .5, 25.5), (10, .62, 29.5), walnut); box((8, .62, 26), (9.4, .74, 27.6), paper); box((8.1, .74, 26.1), (9.3, .9, 27.4), blue)
rbox((.25, .35, 22.5), (2.2, 2, 32.5), walnut, .1); legs(.6, 22.9, 1.9, 32.1, .4, .12, walnut2)
for k in range(4): box((2.14, .6, 22.8+k*2.4), (2.24, 1.75, 25+k*2.4), walnut2); ball((2.28, 1.2, 24.7+k*2.4), .09, steel)
box((.7, 2, 26.2), (1.5, 2.15, 28.8), black); box((1, 2.1, 27.2), (1.15, 2.6, 27.8), black); rbox((.9, 2.5, 23.8), (1.25, 6.5, 31.2), black, .08); box((1.2, 2.65, 23.95), (1.27, 6.35, 31.05), screen); P['screens'].append(dict(name='tv', lo=[1.2, 2.65, 23.95], hi=[1.26, 6.35, 31.05]))
shelf(3, 18.05, 11, 19.6, 7.6, 4, walnut, s=3); plant(4.1, 18.8, 7.6, .5, 1.7, 5); rbox((8, 7.6, 18.3), (9.6, 8.2, 19.3), card, .05)
lamp(19, 20.2, 0, 6, 1.0, 'floor_lamp'); lamp(1.2, 21.1, 2, 3, .55, 'tv_lamp') if False else None
# cat tree by the window
cyl(3.4, 36.6, 0, .4, 2.0, plush); box((1.2, 0, 34.8), (5.2, .3, 38.9), plush)
for x, z, h in ((1.9, 35.6, 6.2), (4.4, 37.9, 4.2), (4.4, 35.6, 2.4)): cyl(x, z, .3, h, .3, sisal)
rbox((3.2, 2.3, 34.7), (5.5, 2.6, 36.9), plush, .12); rbox((3.0, 4.1, 36.6), (5.6, 4.4, 39.0), plush, .12); rbox((.7, 6.1, 34.5), (3.3, 6.4, 37.1), plush, .12); sl, X, Y, Z = grid((.6, 6.3, 34.4), (3.4, 6.9, 37.2)); R = (X-2)**2+(Z-35.8)**2; put(sl, (R < 1.35**2) & (R > 1.05**2), plush)
rbox((1.0, .3, 36.9), (3.2, 2.5, 38.9), plush, .2); rbox((1.3, .5, 36.8), (2.9, 2.2, 38.6), AIR, .6); P['tree'] = [2, 6.4, 35.8]
# armchair facing north-west, its lamp, the box, plants, scratching post
rbox((8, .4, 35.4), (12, 1.3, 38.9), teal, .2); rbox((8, .6, 37.9), (12, 3.7, 38.95), teal, .4); rbox((8, .6, 35.4), (8.85, 2.5, 38.9), teal, .38); rbox((11.15, .6, 35.4), (12, 2.5, 38.9), teal, .38); rbox((8.85, 1.2, 35.35), (11.15, 1.85, 38), teal, .25); legs(8.4, 35.8, 11.6, 38.5, .5, .12, walnut2)
box((18.6, 0, 34.6), (22, 1.7, 37.8), card); box((18.75, .15, 34.75), (21.85, 1.8, 37.65), AIR); box((18.75, .125, 34.75), (21.85, .2, 37.65), card2); box((20.1, 0, 34.55), (20.5, 1.7, 34.65), tape)
for lo, hi in (((18.6, 1.55, 33.3), (22, 1.65, 34.6)), ((17.4, 1.55, 34.6), (18.6, 1.65, 37.8))): box(lo, hi, card)
P['box'] = [20.3, .2, 36.2]
plant(24.6, 38.2, 0, .85, 5.2, 2); plant(24.8, 19.2, 0, .6, 3.2, 9); cyl(23.9, 22.2, 0, .3, 1.0, plush); cyl(23.9, 22.2, .3, 3.4, .36, sisal); ball((23.9, 3.5, 22.2), .5, plush); P['post'] = [23.9, 0, 22.2]
picture('z', 18, 12.5, 15.8, 5, 7.6, 0); picture('x', 0, 33, 34.4, 5, 7, 2)
sl, X, Y, Z = grid((20.5, 0, 26), (24.7, .75, 30.2)); R = np.hypot(X-22.6, Z-28.1); put(sl, (R < 2.0) & (Y < .72-np.abs(R-1.65)*.9), navy); put(sl, (R < 1.45) & (Y < .3), cream); P['bed_cat'] = [22.6, .3, 28.1]      # the cat bed
# ---------------------------------------------------------------- kitchen
CX = 53.4
box((CX+.25, 0, 21.8), (56, .4, 39.9), black); box((CX, .4, 21.8), (56, 3.4, 39.9), cab); box((CX-.15, 3.4, 21.7), (56, 3.62, 40), granite)
for k in range(9):
    z = 21.95+k*2.0
    if 27.9 < z+1 < 31.2 and k == 4: pass
    box((CX-.05, .55, z), (CX+.05, 3.25, z+1.85), cab2); box((CX-.1, .7, z+.15), (CX, 3.1, z+1.7), cab); rod((CX-.2, 2.8, z+.5), (CX-.2, 2.8, z+1.35), .06, steel)
box((CX-.12, .45, 34.8), (CX+.1, 3.3, 37.6), black); box((CX-.18, .9, 35.1), (CX, 2.4, 37.3), screen); rod((CX-.3, 2.75, 35.1), (CX-.3, 2.75, 37.3), .08, steel); box((CX+.1, 3.6, 34.9), (55.8, 3.68, 37.5), black)
for x, z in ((54.1, 35.5), (54.1, 36.9), (55.2, 35.5), (55.2, 36.9)): cyl(x, z, 3.66, 3.72, .42, steel); cyl(x, z, 3.66, 3.75, .3, black)
cyl(55.1, 36.9, 3.75, 4.6, .45, steel); cyl(55.1, 36.9, 4.2, 4.7, .38, AIR); rod((54.8, 4.5, 36.9), (53.7, 4.6, 36.5), .07, black)
rbox((53.9, 2.5, 28.2), (55.4, 3.7, 31), steel, .15); rbox((54.05, 2.65, 28.35), (55.25, 3.8, 30.85), AIR, .15); rod((55.65, 3.6, 29.6), (55.65, 5, 29.6), .08, steel); rod((55.65, 5, 29.6), (54.7, 5.1, 29.6), .08, steel); rod((54.7, 5.1, 29.6), (54.7, 4.8, 29.6), .08, steel)
box((54.5, 5.9, 21.8), (56, 8.8, 25.4), cab); box((54.5, 5.9, 33.7), (56, 8.8, 39.9), cab)
for z in (21.95, 23.65, 33.85, 35.35, 36.85, 38.35): box((54.44, 6.05, z), (54.52, 8.65, z+1.4), cab2); box((54.4, 6.2, z+.12), (54.48, 8.5, z+1.28), cab); ball((54.38, 6.6, z+1.1), .08, steel)
rbox((52.7, 0, 18.1), (56, 7.4, 21.6), white, .18); box((52.64, 4.6, 18.2), (52.72, 4.7, 21.5), steel); rod((52.5, 5, 21.1), (52.5, 6.8, 21.1), .09, steel); rod((52.5, 2, 21.1), (52.5, 4.2, 21.1), .09, steel); box((52.62, 5.6, 18.9), (52.72, 6.7, 19.8), paper); box((52.62, 5.3, 19.9), (52.72, 6.2, 20.6), yellow); box((52.6, 6.6, 19.25), (52.72, 6.75, 19.4), red)
rbox((54, 3.62, 22.3), (55.6, 5.2, 23.6), steel, .3); rbox((54.3, 3.62, 25.2), (55.6, 4.7, 26.4), red, .25); box((54.5, 4.55, 25.35), (55.4, 4.75, 25.6), black); box((54.5, 4.55, 25.95), (55.4, 4.75, 26.2), black); plant(55, 33, 3.62, .35, 1.2, 8)
for k, m in enumerate((yellow, green, red)): cyl(55.3, 38.2+k*.6, 3.62, 4.5-k*.12, .25, m); cyl(55.3, 38.2+k*.6, 4.5-k*.12, 4.6-k*.12, .2, walnut)
TX0, TZ0, TX1, TZ1 = 32.5, 27, 40.5, 31.6
rbox((TX0, 2.75, TZ0), (TX1, 3.02, TZ1), pine, .1); legs(TX0+.5, TZ0+.5, TX1-.5, TZ1-.5, 2.8, .2, pine); box((34.8, 3.02, 27.02), (38.2, 3.06, 31.58), cream); box((35.1, 3.02, 27.02), (35.3, 3.08, 31.58), red); box((37.7, 3.02, 27.02), (37.9, 3.08, 31.58), red)
cyl(36.5, 29.3, 3.06, 3.5, .75, blue, .95); cyl(36.5, 29.3, 3.3, 3.55, .82, AIR); [ball((36.5+.38*np.cos(a), 3.55, 29.3+.38*np.sin(a)), .28, m) for a, m in ((0, red), (2, yellow), (4.2, hill))]
def chair(x, z, s, ax='z', m=pine):
    """A kitchen chair; its back is on side s of ax."""
    rbox((x-.9, 1.7, z-.9), (x+.9, 1.9, z+.9), m, .1); legs(x-.75, z-.75, x+.75, z+.75, 1.7, .11, m)
    for q in (-.75, .75): rod((x+q, 1.8, z+s*.8) if ax == 'z' else (x+s*.8, 1.8, z+q), (x+q, 3.8, z+s*.95) if ax == 'z' else (x+s*.95, 3.8, z+q), .11, m)
    for y in (2.6, 3.2, 3.7): rod((x-.75, y, z+s*.9) if ax == 'z' else (x+s*.9, y, z-.75), (x+.75, y, z+s*.9) if ax == 'z' else (x+s*.9, y, z+.75), .12, m)
    rbox((x-.75, 1.88, z-.75), (x+.75, 2.05, z+.75), mustard, .1)
chair(34.4, 25.9, -1); chair(38.6, 25.4, -1); chair(34.6, 32.9, 1); chair(38.4, 32.7, 1)
pendant(36.5, 29.3, 7, 1.1, 'kitchen'); cyl(51.3, 19.2, 0, 2.6, .7, steel); cyl(51.3, 19.2, 2.6, 2.85, .73, black)
box((47, 0, 18.2), (50.6, .07, 20.6), teal)                                                      # the mat for the bowls
def bowl(x, z, m, fill):
    cyl(x, z, .06, .5, .72, m, .6); cyl(x, z, .2, .6, .46, AIR); cyl(x, z, .19, .32, .46, fill) if fill else None
bowl(48, 19.4, red, None); bowl(49.7, 19.4, blue, water); P['food'] = [48, .2, 19.4]; P['water'] = [49.7, .3, 19.4]
picture('z', 18, 33.5, 37, 5, 7.6, 1); shelf(28, 18.05, 32, 19.3, 4.8, 2, pine, s=11, fill=.7); plant(29, 18.7, 4.8, .4, 1.5, 4)
# ---------------------------------------------------------------- bedroom
box((5.6, .3, .2), (13.4, 1.4, 9.2), walnut); box((5.6, .3, .1), (13.4, 4.4, .5), walnut); legs(6, .7, 13, 8.8, .4, .16, walnut2); rbox((5.8, 1.2, .5), (13.2, 2.1, 9.1), cream, .25)
for x in (6.2, 9.8): rbox((x, 2.0, .7), (x+3, 2.75, 2.5), white if x < 7 else cream, .38)
sl, X, Y, Z = grid((5.5, .7, 3.2), (13.5, 2.5, 9.35)); bump = .06*np.sin(X*3.1)*np.sin(Z*2.7+X); q = ((np.floor(X/1.3)+np.floor(Z/1.3)) % 2 == 0); put(sl, (Y < 2.32+bump) & ((Y > 2.05) | (X < 5.75) | (X > 13.25) | (Z > 9.15)), np.where(q, navy, np.where((np.floor(X/1.3) % 2) == 0, teal, cream)))
for x in (3.9, 13.8): rbox((x, .3, .3), (x+1.5, 2.1, 1.9), walnut, .08); box((x+.1, 1.2, 1.86), (x+1.4, 1.95, 1.96), walnut2); ball((x+.75, 1.55, 2), .09, steel)
lamp(4.6, 1, 2.1, 2.9, .5, 'bed_lamp'); box((14.0, 2.1, .7), (15, 2.25, 1.5), green)
box((17.4, 0, 1), (20, 8.2, 7.4), pine); [box((17.32, .4, 1.15+k*3.1), (17.42, 8, 4.1+k*3.1), white) for k in (0, 1)]; ball((17.25, 4, 3.8), .12, steel); ball((17.25, 4, 4.7), .12, steel); rbox((17.8, 8.2, 2), (19.8, 9.3, 5), card, .06)
rbox((1.5, .3, 11.4), (8, 3.4, 12.95), walnut, .08); [box((1.7+k*2.1, .6+j*1.4, 11.34), (3.6+k*2.1, 1.85+j*1.4, 11.44), walnut2) for k in (0, 1, 2) for j in (0, 1)]; [ball((2.65+k*2.1, 1.25+j*1.4, 11.3), .09, steel) for k in (0, 1, 2) for j in (0, 1)]
box((3, 4.2, 12.85), (6.5, 8, 13), walnut); box((3.2, 4.4, 12.82), (6.3, 7.8, 12.9), steel)
sl, X, Y, Z = grid((4, 0, 6), (15.5, V*2, 11)); R = ((X-9.6)/5.6)**2+((Z-8.6)/2.4)**2; put(sl, (R < 1) & (A[sl] == AIR), np.where(R > .82, mustard, cream)); plant(18.6, 11.6, 0, .7, 3.6, 12); picture('x', 20, 9, 11.8, 5, 7, 3, -1)
# ---------------------------------------------------------------- bathroom
rbox((20.8, 0, .3), (24.2, 2.3, 8), white, .5); rbox((21.2, .5, .7), (23.8, 2.5, 7.6), AIR, .6); rod((22.5, 2.3, .5), (22.5, 3.1, .5), .1, steel); rod((22.5, 3.1, .5), (22.5, 3, 1.1), .1, steel)
cyl(28.9, 1.9, 0, 1.4, .55, white, .8); cyl(28.9, 1.9, 1.4, 1.75, .95, white); cyl(28.9, 1.9, 1.7, 1.85, .95, tileA); rbox((27.9, 1.3, .1), (29.9, 3.6, .95), white, .2)
rbox((28.9, 0, 5), (31, 3.2, 8.4), pine, .08); box((28.7, 3.2, 4.8), (31, 3.45, 8.6), white); cyl(29.9, 6.7, 3.1, 3.5, .85, AIR); rod((30.6, 3.4, 6.7), (30.6, 4.1, 6.7), .08, steel); rod((30.6, 4.1, 6.7), (30.1, 4.05, 6.7), .08, steel); box((30.85, 4.6, 5.2), (31, 8, 8.2), steel)
rbox((24.8, 0, 3), (27.4, V*3, 6.8), pinks, .1); rbox((21, 0, 9.7), (24.6, 1.1, 12.6), blue, .25); rbox((21.25, .25, 9.95), (24.35, 1.3, 12.35), AIR, .2); box((21.3, .2, 10), (24.3, .5, 12.3), litter); P['litter'] = [22.8, .5, 11.1]
rod((20.62, 6, 9), (20.62, 6, 12), .08, steel); box((20.52, 3.4, 9.4), (20.8, 6.05, 11.4), mustard)
# ---------------------------------------------------------------- study: his work
rbox((34.5, 2.7, .3), (43, 3.0, 3.9), walnut, .08); box((34.7, 0, .5), (36.6, 2.7, 3.7), walnut2); legs(42.6, .7, 42.6, 3.5, 2.7, .16, walnut2); [box((34.9, .3+k*.8, 3.66), (36.4, .95+k*.8, 3.76), walnut) for k in range(3)]
box((38, 3, .9), (39.8, 3.1, 1.8), black); box((38.8, 3.1, 1.2), (39, 3.8, 1.4), black); rbox((37, 3.6, 1.1), (40.8, 5.8, 1.35), black, .06); box((37.12, 3.72, 1.32), (40.68, 5.68, 1.39), screen); P['screens'].append(dict(name='monitor', lo=[37.12, 3.72, 1.32], hi=[40.68, 5.68, 1.38]))
box((37.6, 3, 2.4), (40.2, 3.1, 3.1), black); box((37.7, 3.1, 2.5), (40.1, 3.14, 3), steel); [box((34.8+k*.05, 3+k*.06, 1.2-k*.05), (36.3+k*.05, 3.06+k*.06, 3.1-k*.05), paper if k % 3 else yellow) for k in range(9)]; lamp(42, 1.4, 3, 4.2, .5, 'desk_lamp')
cyl(38.9, 5.6, 0, .2, 1.0, black); cyl(38.9, 5.6, .2, 1.6, .13, steel); rbox((37.8, 1.55, 4.6), (40, 1.95, 6.6), black, .2); rbox((37.9, 2.3, 6.4), (39.9, 5, 6.8), black, .2); box((38.8, 1.7, 6.5), (39, 2.5, 6.7), steel); P['desk_chair'] = [38.9, 0, 5.6]
shelf(31.55, 4, 33, 12, 8, 4, walnut2, 'z', s=21); rbox((44, 0, .3), (45.9, 5, 2.6), steel, .06); [box((43.92, .3+k*1.2, .45), (44.02, 1.35+k*1.2, 2.45), crate2) for k in range(4)]
box((45.8, 3.9, 3.6), (46, 8.3, 8.6), pine); box((45.74, 4.1, 3.8), (45.86, 8.1, 8.4), card)                    # the board: a map of odd things, red string between them
pins = [(6.9, 4.5), (7.4, 6.2), (5.2, 5.1), (6.2, 7.6), (4.8, 7.1), (7.3, 7.9)]
for y, z in pins: box((45.68, y-.35, z-.3), (45.76, y+.35, z+.3), paper if z < 7 else sky)
for (a, b), (c, d) in zip(pins, pins[1:]): rod((45.64, a, b), (45.64, c, d), .035, red)
for y, z in pins: ball((45.64, y+.2, z), .08, red)
rbox((42.6, 0, 9), (45.7, 2.7, 12.6), crate, .1); [box((42.55, 0, z), (45.75, 2.75, z+.25), crate2) for z in (9.5, 11.9)]; box((42.53, 1.55, 9.2), (45.72, 1.68, 12.4), odd); box((42.52, .6, 10.4), (42.62, 1.3, 11.2), odd); P['crate'] = [44.1, 2.7, 10.8]
sl, X, Y, Z = grid((35.5, 0, 4.6), (42, V*2, 10.4)); put(sl, A[sl] == AIR, np.where(((X-35.5) % 1.3 < .2) | ((Z-4.6) % 1.3 < .2), mustard, violet))
# ---------------------------------------------------------------- entry and hall
box((48.7, 0, -.9), (52.9, 8.6, .1), white); box((49, 0, -.7), (52.6, 8.3, .12), green); [rbox((49.4+k*1.65, y0, .05), (50.7+k*1.65, y1, .2), walnut2, .05) for k in (0, 1) for y0, y1 in ((.8, 3.4), (4.4, 7.6))]; ball((52.1, 3.9, .3), .2, yellow); box((49, 0, .4), (52.6, V*2, 2.6), card2); P['front_door'] = [50.8, 0, 1.5]
rbox((54.2, .3, 3), (56, 2, 7.5), pine, .08); [rbox((54, 2, 3.4+k*1.1), (55.7, 2.6, 4.2+k*1.1), m, .3) for k, m in enumerate((walnut2, red, navy))]; box((55.8, 5.8, 3), (56, 6.3, 8), walnut)
for k, m in enumerate((navy, mustard, None, green)):
    rod((55.85, 6, 3.6+k*1.2), (55.4, 6.1, 3.6+k*1.2), .07, steel)
    if m: rbox((55.05, 2.9, 3.1+k*1.2), (55.8, 6, 4.1+k*1.2), m, .3)
rod((55.4, 6.1, 5.9), (55.4, 4.6, 6.1), .05, odd); box((55.35, 3.9, 5.7), (55.45, 4.7, 6.3), paper); box((55.32, 4.3, 5.85), (55.4, 4.6, 6.1), odd); P['lanyard'] = [55.3, 0, 6]
pendant(51, 9, 8.6, .9, 'entry'); pendant(10, 15.5, 8.8, .8, 'hall_w'); pendant(34, 15.5, 8.8, .8, 'hall_e'); pendant(10, 6.5, 8.7, 1.0, 'bedroom') if False else None
picture('z', 13.5, 4, 7, 4.6, 7, 0); picture('z', 13.5, 21, 24, 4.6, 7, 2); picture('z', 17.5, 27, 31, 4.6, 7.2, 1, -1); rbox((37.8, 0, 13.55), (39.4, 2.9, 14.6), walnut, .08); plant(38.6, 14.1, 2.9, .4, 1.6, 6)
sl, X, Y, Z = grid((3, 0, 14.3), (44, V*1.5, 16.7)); put(sl, A[sl] == AIR, np.where((Z < 14.55) | (Z > 16.45) | (np.abs((X % 3)-1.5)+np.abs(Z-15.5) < .7), rugB, rugC))
curtains()
mousehole('z', 18, 12.0, 1, 'living'); mousehole('x', 0, 20, 1, 'living'); mousehole('z', 18, 38.9, 1, 'kitchen'); mousehole('x', 46, 4.2-1, -1, 'study') if False else None; mousehole('z', 17.5, 34, -1, 'hall'); mousehole('z', 40, 42.8, -1, 'kitchen')
P['size'] = [XW, H, ZW]
if __name__ == '__main__':
    out = sys.argv[1]; h = N[0]//2; np.save(out+'/house_0.npy', A[:h]); np.save(out+'/house_1.npy', A[h:]); json.dump(dict(mats=MATS, defs=DEF, places=P, at=[list(O), [O[0]+h*V, O[1], O[2]]]), open(out+'/house.json', 'w'))
    print(A.shape, 'materials', len(MATS), 'solid', int((A > 1).sum()))
