"""The courtyard itself: ground, curtain walls, the keep's great hall, every stop and work yard, the estate's land, the moat."""
import layout as L
from paint import *
PX = [p[0] for p in L.OUTLINE]; PZ = [p[1] for p in L.OUTLINE]
def out_dist(X, Z):
    """Metres outside (+) or inside (-) the castle's outline."""
    d = None; ins = np.zeros(np.broadcast(X, Z).shape, bool); n = len(PX)
    for i in range(n):
        ax, az, bx, bz = PX[i], PZ[i], PX[(i+1) % n], PZ[(i+1) % n]; dx, dz = bx-ax, bz-az; t = np.clip(((X-ax)*dx+(Z-az)*dz)/(dx*dx+dz*dz), 0, 1); q = np.hypot(X-ax-dx*t, Z-az-dz*t); d = q if d is None else np.minimum(d, q)
        if az != bz: ins ^= ((Z < az) != (Z < bz)) & (X < ax+(Z-az)*dx/dz)
    return np.where(ins, -d, d)
def inr(X, Z, q, e=0): return (X > q[0]-e) & (X < q[2]+e) & (Z > q[1]-e) & (Z < q[3]+e)
def tiles(X, Z, s, seed, ids, gap=None, brick=True, joint=.06):
    r = Z/s; row = np.floor(r); q = X/s+(row % 2)*.5*brick; k = np.floor(q); row, k = np.broadcast_arrays(row, k); m = pal(hash2(row, k, seed), ids); j = np.minimum(np.minimum(r-row, row+1-r), np.minimum(q-k, k+1-q))*s
    return np.where(j < joint/2, gap or flag_gap, m)
def cobble(X, Z, s, seed, ids=None, gap=None):
    """Rounded stones: the nearest of jittered points."""
    i, k = np.floor(X/s), np.floor(Z/s); b1 = b2 = None; pick = 0
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            u, v = np.broadcast_arrays(i+a, k+b); d = np.hypot(X/s-u-.2-.6*hash2(u, v, seed), Z/s-v-.2-.6*hash2(u, v, seed+1)); n = hash2(u, v, seed+2)
            if b1 is None: b1, b2, pick = d, np.full(d.shape, 9.), n
            else: b2 = np.where(d < b1, b1, np.minimum(b2, d)); pick = np.where(d < b1, n, pick); b1 = np.minimum(b1, d)
    return np.where(b2-b1 < .13, gap or cobble_gap, pal(pick, ids or COBBLE))
def ground(X, Z):
    """The top material of the ground, and how deep it is cut (metres, 0 = flat; negative = water there)."""
    X, Z = np.broadcast_arrays(X, Z); n = fbm(X, Z, 5, 3); f = hash2(np.floor(X/V), np.floor(Z/V), 9); m = pal(np.clip(n*.8+f*.25-.02, 0, .999), [grass_c, grass_a, grass_b, grass_d]).copy(); cut = np.zeros(X.shape, np.float32); od = out_dist(X, Z)
    fl = (hash2(np.floor(X/.19), np.floor(Z/.19), 21) > .986) & (fbm(X, Z, 7, 40) > .53); m[fl] = pal(hash2(np.floor(X/2.5), np.floor(Z/2.5), 5), [flower_white, flower_gold, flower_red, flower_blue])[fl]
    inside = od < 0; edge = noise2(X, Z, .6, 8)*.5
    q = lambda k, e=0: inr(X, Z, L.QUARTERS[k][1], e)
    # quarters: each its own ground, with a ragged edge into the lawn
    rag = lambda k: inr(X, Z, L.QUARTERS[k][1], -.5) & inside | (inr(X, Z, L.QUARTERS[k][1], .4) & inside & (edge > .25))
    earth = pal(np.clip(fbm(X, Z, 2.2, 5)*.8+f*.2, 0, .999), EARTH); w = rag('work'); m[w] = earth[w]; g = w & (fbm(X, Z, 3, 77) > .6); m[g] = pal(f, GRASS)[g]; st = w & (hash2(np.floor(X/.12), np.floor(Z/.3), 4) > .975); m[st] = straw
    w = rag('fighters'); m[w] = pal(np.clip(fbm(X, Z, 2.5, 15)*.7+f*.3, 0, .999), [earth_b, earth_a, earth_c])[w]
    w = rag('friends'); m[w] = tiles(X, Z, .9, 31, FLAG)[w]
    w = rag('market'); m[w] = cobble(X, Z, .42, 6)[w]
    # courts of flagstone before the gates of the south quarter
    for cx, cz, R in ((24.4, 28.6, 6.4), (-27.4, 26.6, 5), (0, 36, 5.4), (-9.7, 35.6, 3.2)): w = inside & (np.hypot(X-cx, Z-cz) < R+edge*.6); m[w] = tiles(X, Z, .8, 12, FLAG)[w]
    # roads
    for pts, hw in L.ROADS:
        d, _ = seg_dist(X, Z, pts); w = d < hw+(edge-.12)*.7; far = od > 1; m[w] = cobble(X, Z, .5, 2, FLAG if hw >= 2 else None, flag_gap if hw >= 2 else None)[w]; b = (np.abs(d-hw) < .2) & ~far; m[b] = pal(hash2(np.floor((X+Z)/.5), np.floor((X-Z)/.5), 3), [wall_a, wall_c])[b]
        w &= far; m[w] = pal(np.clip(fbm(X, Z, 1.6, 25)*.75+f*.25, 0, .999), EARTH)[w]; rut = w & (np.abs(d-hw*.45) < .14); m[rut] = earth_b
    # the square: rings of paving round the well, a compass star
    dx, dz = X-L.SQUARE[0], Z-L.SQUARE[1]; d = np.hypot(dx, dz); an = np.arctan2(dz, dx); R = L.SQUARE[2]; ring = np.floor(d/.75); k = np.floor((an/6.2832+hash2(ring, ring*0, 3))*np.maximum(np.round(ring*4.6), 1)); fr = d/.75-ring; u = ((an/6.2832+hash2(ring, ring*0, 3))*np.maximum(np.round(ring*4.6), 1))
    p = pal(hash2(ring, k, 8), FLAG); p = np.where((fr < .08) | ((u-k)*6.2832*d/np.maximum(np.round(ring*4.6), 1) < .07), flag_gap, p); star = d < 5.6*np.maximum(np.abs(np.cos(an*2))**6*1.0, .55*np.abs(np.sin(an*2))**6); p = np.where(star & (d > 1.8), np.where(((an*4/3.1416) % 1 < .5), tile_red_a, trim), p); p = np.where(np.abs(d-6.1) < .16, slate_a, p); p = np.where(np.abs(d-R+.25) < .2, wall_c, p); w = d < R; m[w] = p[w]
    # training pen, duel ground, threshing floor
    w = inr(X, Z, L.PEN); m[w] = pal(np.clip(fbm(X, Z, 1.8, 51)*.7+f*.3, 0, .999), SAND)[w]
    w = inr(X, Z, L.DUEL); m[w] = pal(np.clip(fbm(X, Z, 1.8, 61)*.7+f*.3, 0, .999), SAND)[w]
    cx, cz = (L.DUEL[0]+L.DUEL[2])/2, (L.DUEL[1]+L.DUEL[3])/2; e = np.hypot((X-cx)/1.35, Z-cz); w = w & ((np.abs(e-5.2) < .14) | (np.abs(X-cx) < .07)); m[w] = tile_red_b
    for x, z in L.MARKS: d = np.hypot(X-x, Z-z); w = d < 1.5; m[w] = np.where(np.abs(d-1.3) < .16, tile_red_a if x < cx else slate_a, tiles(X, Z, .5, 5, FLAG))[w]
    d = np.hypot(X+26, Z+19.6); w = d < 2.6; m[w] = np.where(d > 2.3, wall_c, np.where(hash2(np.floor(X/.1), np.floor(Z/.35), 6) > .45, straw, thatch_b))[w]
    # the great hall: a checkered marble floor and a long red carpet
    k = L.KEEP; w = inr(X, Z, k, -.2); ch = (np.floor(X/1.2)+np.floor(Z/1.2)) % 2; p = np.where(ch > 0, marble_a, marble_b); p = np.where((np.abs((X/1.2) % 1-.5) > .47) | (np.abs((Z/1.2) % 1-.5) > .47), flag_gap, p); c = np.abs(X) < 1.7; p = np.where(c & (Z > -33), np.where(np.abs(X) > 1.45, yellow, np.where((np.floor(X*3)+np.floor(Z*3)) % 2 > 0, carpet, carpet_b)), p); m[w] = p[w]
    # water: the fish pond and the moat
    d = np.maximum(np.abs(X-(L.POND[0]+L.POND[2])/2)-(L.POND[2]-L.POND[0])/2, np.abs(Z-(L.POND[1]+L.POND[3])/2)-(L.POND[3]-L.POND[1])/2)+edge*1.2-.3; w = d < 0; cut[w] = -np.clip(.5-d[w]*1.4, .5, 1.7); b = (d >= 0) & (d < .45); m[b] = pal(hash2(np.floor(X/.4), np.floor(Z/.4), 2), ROCK)[b]
    md = np.abs(od-6.4)-2.9+edge*.8; w = (md < 0) & (np.abs(Z+1.7) > 0); cut[w] = -np.clip(.55-md[w]*.9, .55, 2.3); b = (md >= 0) & (md < .5); m[b] = pal(hash2(np.floor(X/.4), np.floor(Z/.4), 2), [rock_a, earth_b, rock_b])[b]
    # fields of the estate
    for x0, z0, x1, z1, kind in ((-77, -30, -63, -17, 0), (-104, 1, -99, 27, 1), (-86, 28, -66, 37, 0)):
        w = inr(X, Z, (x0, z0, x1, z1)); row = np.floor((X if kind == 0 else Z)/.6) % 2; m[w] = np.where(row > 0, wheat if kind == 0 else leaf_b, earth_b)[w]
    w = np.abs(X+99) < 7.6; w &= np.abs(Z+18.5) < 5; m[w] = pal(noise2(X, Z, .8, 4), ROCK)[w]
    cut[(od > 0) & (od < 1.5) & w] = 0
    return m, cut
def curtain(w):
    n = len(L.OUTLINE); T = 1.9
    H = lambda z: float(np.interp(z, [-34, -16, -6, 8, 26, 39], [6.2, 5.4, 4.2, 3.4, 2.6, 2.4]))
    for i in range(n):
        (ax, az), (bx, bz) = L.OUTLINE[i], L.OUTLINE[(i+1) % n]; Ln = math.hypot(bx-ax, bz-az); ux, uz = (bx-ax)/Ln, (bz-az)/Ln; nx, nz = uz, -ux; parts = max(1, round(Ln/4.4))     # n points outwards
        for k in range(parts):
            s0, s1 = Ln*k/parts, Ln*(k+1)/parts; c = [(ax+ux*s+nx*o, az+uz*s+nz*o) for s in (s0-.1, s1+.1) for o in (-.2, T+.4)]; mx, mz = ax+ux*(s0+s1)/2, az+uz*(s0+s1)/2; h = round(H(mz)*2.4)/2.4
            if az == bz and az > 30: continue                                             # the gatehouse fills the middle of the south side
            B = Brush((min(p[0] for p in c), -2.4, min(p[1] for p in c)), (max(p[0] for p in c), h+1.1, max(p[1] for p in c))); s = (B.X-ax)*ux+(B.Z-az)*uz; o = (B.X-ax)*nx+(B.Z-az)*nz; on = (s >= s0) & (s < s1)
            if bx < -40 and ax < -40: on = on & ~((np.abs(B.Z-L.POSTERN[1]/2-L.POSTERN[2]/2) < 1.7) & (B.Y > 0))
            m = laid(s, B.Y+2.4, .44, i*7+1, WALL); foot = .5*np.clip(1-(B.Y+2.4)/2.4, 0, 1); B.paint(on & (o > 0) & (o < T+foot) & (B.Y < h), m); B.paint(on & (o > .1) & (o < T-.1) & (B.Y > h-.15) & (B.Y < h), tiles(B.X, B.Z, .7, 3, FLAG))
            ph = ((s-s0)/(s1-s0)*3) % 1 < .58; B.paint(on & (o > T-.45) & (o < T+.12) & (B.Y > h-.5) & ((B.Y < h+.32) | (ph & (B.Y < h+.95))), m); B.paint(on & (o > T-.45) & (o < T+.12) & ph & (B.Y > h+.83) & (B.Y < h+.95), trim); B.paint(on & (o < .25) & (o > 0) & (B.Y > h) & (B.Y < h+.25), m); w.put(B.o, B.a)
    for i, (x, z) in enumerate(L.OUTLINE):
        if z > 38: continue
        d = math.hypot(x, z-2); x2, z2 = x+(x/d)*1.2, z+((z-2)/d)*1.2; top = H(z)+(2.6 if z < -10 else 1.3); r = 2.7 if abs(x) > 15 else 2.3
        if abs(x) < 15: continue                                                         # the keep's towers stand there (slots)
        round_tower(w, x2, z2, r, -2.4, top, i+30)
        if z < -10: cone(w, x2, z2, r+.2, top+.05, 3.6, SLATE, i); flag(w, x2, z2, top+3.4, 1.9, red if i % 2 else blue)
        else: flag(w, x2, z2, top, 3, blue if i % 2 else red)
    # climbing plants and small life at the foot of the wall
    r = random.Random(4)
    for i in range(n):
        (ax, az), (bx, bz) = L.OUTLINE[i], L.OUTLINE[(i+1) % n]; Ln = math.hypot(bx-ax, bz-az); s = 3
        while s < Ln-3:
            x, z = ax+(bx-ax)*s/Ln, az+(bz-az)*s/Ln; d = math.hypot(x, z); x -= x/d*r.uniform(.9, 1.6); z -= z/d*r.uniform(.9, 1.6); s += r.uniform(1.6, 4)
            if z < -24 and abs(x) < 27 or abs(z+1.7) < 3.5 or abs(x) < 4.5: continue
            bush(w, x, z, r.uniform(.55, .95), int(s*10)+i, dots=r.choice([None, flower_red, flower_white, flower_gold, flower_blue]))
def gatehouse(w):
    B = Brush((-3, 2.7, 41), (3, 4.4, 42.2)); m = laid(B.X, B.Y, .42, 5, WALL); B.paint(True, m); B.paint((B.Y > 4.2), trim); B.paint((B.Y < 3.6-.75*(B.X/2.5)**2) & (np.abs(B.X) < 2.5) & (B.Y < 3.5), 0); w.put(B.o, B.a); crenels(w, -3, 41, 3, 42.2, 4.4, .7, .35, .55)
    for k in range(9): bar(w, (-2.2+k*.55, 0, 41.8), (-2.2+k*.55, 3.1, 41.8), .055, iron)
    for y in (.5, 1.2, 1.9, 2.6): bar(w, (-2.4, y, 41.8), (2.4, y, 41.8), .05, iron)
    for x0, x1, a, b in ((-9.1, -7.4, 0, 0), (7.4, 9.1, 0, 0)): stone(w, x0, 39.4, x1, 41.4, -2.4, 2.6, 9, cap=trim)
    planks(w, -2.6, -.12, 43, 2.6, .06, 50.5, 4, 'z')
    for s in (-2.6, 2.6): fence(w, [(s, 43.4), (s, 50.4)], 1)
    for s in (-3.1, 3.1): brazier(w, s, 37.6, 1.1)
    planks(w, -63, -.12, -3.4, -54.4, .06, 0, 5, 'x')
    for z in (-3.4, 0): fence(w, [(-62.6, z), (-55.6, z)], 1)
    for z in (-4, .7): stone(w, -55.2, z-.55, -53.6, z+.55, -2, 3.1, 12, cap=trim); brazier(w, -52.2, z*1.05, 1.1, .32)
def keep(w):
    x0, z0, x1, z1 = L.KEEP; T = L.KEEP_T
    stone(w, x0, z0, x1, z0+T, 0, 7.4, 21, course=.5); crenels(w, x0, z0, x1, z0+T, 7.4, .9)
    for s in (-1, 1):
        a, b = (x0, x0+T) if s < 0 else (x1-T, x1)
        for k in range(5):
            za, zb = z0+T+k*(z1-z0-T)/5, z0+T+(k+1)*(z1-z0-T)/5; h = [6.4, 5.6, 4.8, 3.9, 3.0][k]; stone(w, a, za, b, zb, 0, h, 22+k, course=.5, cap=trim); crenels(w, a, za, b, zb, h, .7, .4, .7)
            c = b if s < 0 else a; stone(w, min(c, c+s*-.5), zb-.45, max(c, c+s*-.5), zb+.45, 0, h+.25, 7, [trim, wall_c], .5)
        stone(w, *( (x0-.3, z1-T-.3, x0+T+.3, z1+.3) if s < 0 else (x1-T-.3, z1-T-.3, x1+.3, z1+.3)), 0, 3.6, 5, course=.5, cap=trim); brazier(w, a+T/2, z1-T/2, .1, .5) if 0 else None
        a, b = sorted((s*L.DOOR, s*(x1-T))); stone(w, a, z1-T, b, z1, 0, 1.05, 24, course=.35, cap=trim)
        for k in range(3): c = s*(6+k*2.6); B = Brush((c-.45, 1.05, z1-1.2), (c+.45, 1.7, z1-.35)); B.box((c-.4, 1.05, z1-1.15), (c+.4, 1.3, z1-.4), wood_a); w.put(B.o, B.a); leaves(w, (c, 1.45, z1-.78), .5, k+int(s*5), [leaf_a, flower_red, leaf_b])
        stone(w, *sorted((s*3.5, s*4.5)), 0, 1, 1) if 0 else None
        B = Brush((s*4.2-.6, 0, z1-1.4), (s*4.2+.6, 1.6, z1-.2)); B.paint(True, laid(B.X+B.Z, B.Y, .4, 4, [trim, wall_c])); B.paint(B.Y > 1.4, trim); w.put(B.o, B.a); B = Brush((s*4.2-.5, 1.6, z1-1.3), (s*4.2+.5, 2.5, z1-.3)); d = np.hypot(B.X-s*4.2, B.Z-z1+.8); B.paint((d < .45) & (B.Y < 1.8), iron); B.paint((d < .4*(1-np.clip((B.Y-1.75)/.75, 0, 1))) & (B.Y > 1.75), fire); w.put(B.o, B.a)
    n = z0+T                                                                                     # the north wall's face
    for s in (-1, 1):
        for x in (4.6, 12): panel(w, s*x, n, 2.6, 1.3, 3, 'window')
        banner(w, s*3, n, 1.6, 6.8, 1.3, blue, yellow)
    banner(w, 0, n, 2.6, 7.2, 2.2, red, yellow)
    # the dais with the throne
    B = Brush((-4.6, 0, n), (4.6, .8, -32.9)); B.paint((np.abs(B.X) < 4.6) & (B.Z < -32.9) & (B.Y < .3), trim); B.paint((np.abs(B.X) < 3.9) & (B.Z < -33.5) & (B.Y < .6), marble_a); B.paint((np.abs(B.X) < 1.7) & (B.a > 0), carpet); w.put(B.o, B.a)
    B = Brush((-1.3, .6, -36.2), (1.3, 4.2, -34)); dx = np.abs(B.X); B.paint((dx < 1.05) & (B.Z > -35.7) & (B.Z < -34.3) & (B.Y < 1.35), gold); B.paint((dx < .75) & (B.Z > -35.6) & (B.Z < -34.25) & (B.Y > 1.2) & (B.Y < 1.5), red); back = (B.Z < -35.5) & (dx < 1.05) & (B.Y < 3.3+.7*(1-dx/1.05)); B.paint(back, gold); B.paint((B.Z > -35.65) & (B.Z < -35.44) & (dx < .75) & (B.Y > 1.4) & (B.Y < 3.1), red); B.paint((dx > .75) & (dx < 1.05) & (B.Z > -35.5) & (B.Z < -34.5) & (B.Y < 1.95), gold); B.ball((0, 3.7, -35.6), .22, rune); w.put(B.o, B.a)
    for s in (-1, 1): brazier(w, s*5.6 if s < 0 else 7.4, -35.4, 1.3); bar(w, (s*2.6, .6, -35.4), (s*2.6, 2.4, -35.4), .06, gold); B = Brush((s*2.6-.2, 2.4, -35.6), (s*2.6+.2, 2.9, -35.2)); B.ball((s*2.6, 2.6, -35.4), .18, lamp); w.put(B.o, B.a)
    # the Great Tree: a golden tree in a round bed
    x, z = -9.2, -35; B = Brush((x-2, 0, z-1.7), (x+2, .5, z+1.7)); d = np.hypot((B.X-x)/1.9, (B.Z-z)/1.6); B.paint(d < 1, trim); B.paint((d < .85) & (B.Y > .35), leaf_a); w.put(B.o, B.a); tree(w, x, z, 6.4, 5, [tree_glow, leaf_gold, yellow], bark_b)
    # castle table with a model of the castle, map table, roll of fighters, the Marshal's stand, the Steward's desk
    table(w, -3.3, -27.6, 3.3, -24.5, .95, blue); B = Brush((-2.7, .95, -27.3), (2.7, 2.3, -24.8)); e = np.maximum(np.abs(B.X)/2.5, np.abs(B.Z+26.05)/1.12); B.paint((e < 1.02) & (B.Y < 1.02), grass_b); B.paint((e < .82) & (e > .72) & (B.Y < 1.3), wall_c)
    for x in (-1.95, 1.95):
        for z in (-26.9, -25.2): B.cyl(x, z, 1, 1.5, .2, wall_a); B.cyl(x, z, 1.5, 1.8, .26, slate_a, .02)
    B.box((-.6, 1, -26.8), (.6, 1.55, -26.1), wall_a); B.cyl(0, -26.45, 1.5, 2.2, .35, tile_red_a, .03); B.box((.9, 1, -25.9), (1.4, 1.25, -25.5), wood_c); B.box((-1.4, 1, -26), (-.9, 1.3, -25.5), plaster_a); B.paint((np.abs(B.X) < .15) & (B.Z > -26) & (B.Y < 1.05), trim); w.put(B.o, B.a)
    table(w, -11.7, -27.4, -7.5, -25.1, .95); B = Brush((-11.5, .95, -27.2), (-7.7, 1.25, -25.3)); g = fbm(B.X, B.Z, 1.1, 12); B.paint(B.Y < 1.02, np.where(g > .5, grass_b, np.where(g > .43, sand_a, slate_c))); 
    for k, c in enumerate((red, blue, yellow, red, blue)): B.cyl(-11+k*.72, -26.9+(k*37 % 13)*.1, 1.02, 1.25, .06, c)
    w.put(B.o, B.a)
    B = Brush((7.6, 0, -27.2), (10.4, 1.75, -26)); t = 1.05+(-26-B.Z)*.5; B.paint((np.abs(B.X-9) < .3) & (np.abs(B.Z+26.6) < .3) & (B.Y < 1), wood_b); B.paint((np.abs(B.X-9) < 1.25) & (np.abs(B.Y-t) < .1), wood_a); B.paint((np.abs(B.X-9) < 1.1) & (B.Y > t+.06) & (B.Y < t+.13) & (B.Z > -27.1), np.where((np.floor(B.Z*8) % 2 == 0) & (np.abs(np.abs(B.X-9)-.5) < .38), wood_dark, cream)); B.paint((np.abs(np.abs(B.X-9)-1.17) < .1) & (np.abs(B.Y-t-.1) < .1), gold); w.put(B.o, B.a)
    table(w, 7.4, -24.2, 11, -23, .9); banner(w, 11.9, -23.4, .4, 3.2, .7, red); bar(w, (11.9, 0, -23.45), (11.9, 3.4, -23.45), .06, wood_b); rack(w, 11.2, -28.6, 2.2, 'spear'); B = Brush((7.6, .9, -24), (10.8, 1.2, -23.2)); B.box((7.8, .9, -23.95), (9.6, .95, -23.25), cream); B.box((8, .95, -23.8), (8.9, .97, -23.4), grass_a); [B.cyl(10+i*.25, -23.7+(i % 2)*.2, .9, 1.15, .07, red if i % 2 else blue) for i in range(4)]; w.put(B.o, B.a)
    table(w, 6.4, -35.4, 8.4, -34.4, .95) if 0 else None
    B = Brush((3.95, 0, -34.6), (4.75, 1.4, -34)); B.box((4.1, 0, -34.5), (4.6, 1, -34.1), wood_a); B.box((4, 1, -34.6), (4.7, 1.12, -34), wood_c); B.box((4.08, 1.12, -34.55), (4.62, 1.17, -34.08), cream); w.put(B.o, B.a) if 0 else None
    for x, z in ((-12, -20.6), (12, -20.6), (-12, -30), (12, -30.6)): brazier(w, x, z, 1.2)
    for x in (-10.4, 10.4): table(w, x-1.9, -21.2+.2, x+1.0, -20, .8) if 0 else None
def friends(w):
    # the Herald's tower
    x0, z0, x1, z1 = 17.3, -28.2, 23.5, -23.4; stone(w, x0, z0, x1, z1, 0, 4.4, 41, cap=trim); crenels(w, x0-.15, z0-.15, x1+.15, z1+.15, 4.4); round_tower(w, 20.4, -26.4, 1.9, 4.2, 8, 42); cone(w, 20.4, -26.4, 2.3, 8, 3.4, SLATE, 3); flag(w, 20.4, -26.4, 11.3, 2.2, blue, cream)
    panel(w, 20.4, z1, 0, 1.6, 2.4, 'door'); sign(w, 18.3, 2.3, z1, 'horn'); panel(w, 22.5, z1, 2.4, .8, 1); banner(w, 17.8, z1, .5, 2.1, .1) if 0 else None; bar(w, (22.4, 0, -21.8), (22.4, 2.1, -21.8), .07, wood_b); B = Brush((21.8, 1.1, -21.9), (23, 2.2, -21.6)); B.box((21.8, 1.15, -21.85), (23, 2.15, -21.75), wood_c); [B.box((21.95+i*.5, 1.3+i*.1, -21.75), (22.3+i*.5, 1.95, -21.7), cream) for i in range(2)]; w.put(B.o, B.a)
    for s, x in enumerate((17.9, 22.9)): banner(w, x, z1, .4, 1.9, .5, blue, cream)
    # the tiltyard: rope fence, the stands, corner braziers
    x0, z0, x1, z1 = L.DUEL; g0, g1 = L.DUEL_GATE; fence(w, [(x0-.2, g0), (x0-.2, z0-.2), (x1+.2, z0-.2), (x1+.2, z1+.2), (x0-.2, z1+.2), (x0-.2, g1)], 1, 1.8, True)
    for x, z in ((x0-.2, g0), (x0-.2, g1)): bar(w, (x, 0, z), (x, 2.6, z), .12, wood_b); flag(w, x, z, 2.4, 1.3, red, cream)
    for x, z in ((x0+1.1, z0+1.1), (x1-1.1, z0+1.1)): brazier(w, x, z, 1.1)
    sx0, sz0, sx1, sz1 = L.STANDS
    for k in range(3): planks(w, sx0, 0, sz0-1.2+0, sx1, .55*(k+1), sz1-.93*k, 60+k)
    r = random.Random(2)
    for k in range(3):
        for q in range(9): c = r.choice([red, blue, yellow, plum_b, cream]); box(w, sx0+.6+q*2.05, .55*(k+1), sz1-.93*k-.75, sx0+1.5+q*2.05, .55*(k+1)+.12, sz1-.93*k-.15, c)
    awning(w, sx0, sz0-1.3, sx1, sz0-.1, 3.3, 4, red, yellow); fence(w, [(sx0, sz0-1.2), (sx1, sz0-1.2)], 2.3)
    x, z = 26, -5.2; B = Brush((23.9, 0, -5.6), (24.7, 1.3, -4.6)); B.box((24, 0, -5.4), (24.5, 1, -4.8), wood_a); B.box((23.9, 1, -5.5), (24.7, 1.1, -4.7), wood_c); w.put(B.o, B.a); rack(w, 27, -1.2, 2, 'mix')
    B = Brush((25.2, 0, -14.4), (26.8, 2.9, -14)); bar(w, (26, 0, -14.2), (26, 2.6, -14.2), .09, wood_b); sign(w, 26, 1.5, -14.15, 'shield', red, cream, yellow)
    for x, z, h, s in ((30, -24, 6, 3), (36, -25.4, 6.6, 4), (42.5, -22.6, 5.6, 8), (47.8, -15.8, 5, 12)): tree(w, x, z, h, s)
    for x, z in ((26.6, -20), (17.6, -16)): lamp_post(w, x, z)
def works(w):
    house(w, -41.6, -23, -34.4, -18.4, 2.7, 2.1, THATCH, seed=3, door=-36.2, windows=((-40.4, 1.2), (-38.4, 1.2))); stone(w, -41.2, -22.2, -39.9, -21, 2, 5.6, 9); B = Brush((-41.1, 5.4, -22.1), (-40, 5.75, -21.1)); B.paint(True, fire); w.put(B.o, B.a); sign(w, -34.95, 1.2, -18.4, 'mug', tile_red_b, cream, yellow) if 0 else None
    # hearth: a cauldron over a fire, before the Cookhouse
    x, z = -39.8, -17; B = Brush((x-1.1, 0, z-1), (x+1.1, 2.3, z+1)); d = np.hypot(B.X-x, B.Z-z); B.paint((d < .95) & (d > .65) & (B.Y < .3), pal(hash2(np.floor(np.arctan2(B.Z-z, B.X-x)*3), 0, 1), ROCK)); B.paint((d < .55) & (B.Y < .3*hash2(np.floor(B.X*8), np.floor(B.Z*8), 3)+.12), fire); B.ball((x, .85, z), .55, iron); B.paint((d < .47) & (B.Y > .95), AIR); B.paint((d < .47) & (B.Y > .85) & (B.Y < 1.0), bread); w.put(B.o, B.a)
    for s in (-1, 1): bar(w, (x+s*1, 0, z), (x+s*.0, 2.1, z), .06, wood_b)
    bar(w, (x, 2.1, z), (x, 1.2, z), .03, iron); barrel(w, -42.4, -17.8); barrel(w, -42.6, -16.8, .85); crate(w, -36.9, -17.7, .7); sack(w, -37.6, -17.6)
    for s in (-1, 1): planks(w, -35.4, .4, -16.7+s*1.35-.2, -30.4, .52, -16.7+s*1.35+.2); [bar(w, (q, 0, -16.7+s*1.35), (q, .42, -16.7+s*1.35), .07, wood_b) for q in (-35, -33, -30.8)]
    # threshing floor: sheaves and a flail
    for a in range(5): q = 3.0+a*.75; hx, hz = -26+math.cos(q)*3.1, -19.6+math.sin(q)*-2.9; B = Brush((hx-.5, 0, hz-.5), (hx+.5, 1.4, hz+.5)); B.cyl(hx, hz, 0, .7, .4, straw, .2); B.cyl(hx, hz, .7, 1.3, .2, wheat, .42); B.cyl(hx, hz, .62, .78, .26, wood_b); w.put(B.o, B.a) if hz < -20 else None
    bar(w, (-27.2, .1, -20.6), (-25.6, .1, -20.9), .05, wood_c); bar(w, (-25.6, .1, -20.9), (-25, .1, -20.4), .07, wood_b)
    # woodyard: chopping block with an axe, a saw horse
    x, z = -22.6, -14.9; B = Brush((x-.5, 0, z-.5), (x+.5, .7, z+.5)); B.cyl(x, z, 0, .62, .42, bark_a); B.cyl(x, z, .55, .65, .36, wood_c); w.put(B.o, B.a); bar(w, (x+.05, .7, z), (x+.7, 1.35, z+.15), .045, wood_c); B = Brush((x-.12, .55, z-.1), (x+.2, .95, z+.1)); B.paint(True, steel); w.put(B.o, B.a)
    for s in (-.6, .6): bar(w, (-25+s, 0, -15.6), (-25+s*1, .9, -14.9), .06, wood_b); bar(w, (-25+s, 0, -14.9), (-25+s, .9, -15.6), .06, wood_b)
    bar(w, (-26.2, .85, -15.25), (-23.8, .85, -15.25), .2, bark_b)
    # stoneyard: rough and dressed blocks, a crane
    boulder(w, -39.2, -11.2, .75, 3); boulder(w, -36.8, -11.4, .6, 5); boulder(w, -41, -9.6, .55, 6); stone(w, -38.4, -11.5, -37.4, -10.8, 0, .75, 3, [wall_a, wall_c], .9); bar(w, (-41.8, 0, -12), (-41.8, 3.6, -12), .13, wood_b); bar(w, (-41.8, 3.5, -12), (-39.2, 4, -11.3), .1, wood_a); bar(w, (-39.3, 3.9, -11.3), (-39.3, 1.9, -11.3), .03, rope); stone(w, -39.75, -11.7, -38.85, -10.9, 1.4, 1.95, 1, [wall_c], 1)
    # scaffold: a stretch of wall under construction
    stone(w, -31, -11.2, -27, -10.5, 0, 1.6, 8); stone(w, -31, -11.2, -29, -10.5, 1.5, 2.6, 9)
    for q in (-31.2, -29, -26.8): bar(w, (q, 0, -10.2), (q, 3, -10.2), .07, wood_c); bar(w, (q, 0, -11.6), (q, 3, -11.6), .07, wood_c); bar(w, (q, 1.7, -11.6), (q, 1.7, -10.1), .05, wood_b)
    planks(w, -31.4, 1.72, -10.45, -26.6, 1.84, -9.75, 3); bar(w, (-31.2, .2, -10.2), (-29, 1.7, -10.2), .05, wood_b); sack(w, -26.4, -9.9, 0, .32, cream)
    # pond: pier, reeds, rod
    planks(w, -20, .02, -21.6, -18, .16, -20.9, 4, 'z'); planks(w, -19.6, .02, -22.9, -18.4, .16, -21.5, 5, 'z')
    for x, z in ((-19.6, -22.8), (-18.4, -22.8)): bar(w, (x, -1.5, z), (x, .5, z), .08, wood_b)
    r = random.Random(8)
    for k in range(26): x, z = r.choice([(r.uniform(-23.3, -21), r.uniform(-24.2, -21.4)), (r.uniform(-17.8, -16.7), r.uniform(-24.2, -21.2))]); bar(w, (x, -.8, z), (x+r.gauss(0, .1), r.uniform(.5, 1.1), z+r.gauss(0, .1)), .035, r.choice([leaf_b, leaf_a, grass_d]))
    # the armourer's bench and the forge
    table(w, -23.4, -8, -20.2, -7, .9); B = Brush((-23.4, .9, -8), (-20.2, 1.6, -7)); B.ball((-22.8, 1.12, -7.5), .26, steel, (1, 1.1, 1)); B.box((-22.1, .9, -7.8), (-21.7, 1.0, -7.2), iron); B.cyl(-21, -7.5, .9, 1.0, .35, blue); B.cyl(-21, -7.5, .9, 1.06, .1, gold); w.put(B.o, B.a); rack(w, -21.8, -8.9, 2.8, 'spear', 6)
    forge(w, -40.3, -6.9); anvil(w, -39, -5.6); barrel(w, -41.9, -5.2, .8, 0, water_top)
    for x, z in ((-27, -5.2), (-33.4, -12.6), (-22.6, -17.2)): lamp_post(w, x, z)
    for x, z, h, s in ((-43.6, -20.6, 5.4, 21), (-46.8, -13, 6, 22), (-47.6, -7.4, 5, 23), (-26.4, -30.6, 5.4, 25)): tree(w, x, z, h, s, [leaf_a, leaf_gold, leaf_b] if s % 2 else None)
    crate(w, -36.2, -26.6, .9); barrel(w, -36.9, -25.4); hay(w, -25.4, -23.6); hay(w, -24.6, -24.2, 0, .7); hay(w, -25.2, -23.8, .62, .7)
water_top = slate_c
def forge(w, x, z):
    stone(w, x-.9, z-.7, x+.9, z+.7, 0, .95, 13, DARK, .3); B = Brush((x-.65, .85, z-.45), (x+.65, 1.35, z+.45)); B.paint((B.Y < .95+.35*hash2(np.floor(B.X*7), np.floor(B.Z*7), 2)), fire); w.put(B.o, B.a); stone(w, x-.9, z-1.3, x+.9, z-.7, 0, 2.2, 14, DARK, .3); stone(w, x-.5, z-1.3, x+.5, z-.7, 2.2, 4.3, 15, DARK, .3)
def anvil(w, x, z): B = Brush((x-.6, 0, z-.4), (x+.6, 1.1, z+.4)); B.cyl(x, z, 0, .5, .32, bark_a); B.box((x-.16, .5, z-.13), (x+.16, .75, z+.13), iron); B.box((x-.35, .75, z-.17), (x+.3, .95, z+.17), iron); B.box((x+.3, .82, z-.08), (x+.55, .95, z+.08), iron); w.put(B.o, B.a)
def fighters(w):
    # the Armory: stone, blue roof, racks at both sides of the door
    house(w, -32.8, .3, -26.8, 5.6, 3.1, 2.2, SLATE, walls='stone', seed=7, door=-29.8, windows=()); sign(w, -31.7, 1.5, 5.6, 'helm', blue, cream, yellow); sign(w, -27.9, 1.5, 5.6, 'sword', blue, cream, yellow); rack(w, -32.2, 6.2, 1.4, 'mix', 4); rack(w, -27.1, 6.2, 1.4, 'sword', 4)
    B = Brush((-26, 0, 8), (-24.8, 1.7, 9)); x, z = -25.4, 8.5; B.box((x-.3, 0, z-.25), (x+.3, .2, z+.25), wood_b); B.cyl(x, z, .1, 1, .1, wood_a); t = 1.05+(z+.3-B.Z)*.55; B.paint((np.abs(B.X-x) < .5) & (np.abs(B.Z-z) < .36) & (np.abs(B.Y-t) < .07), wood_c); B.paint((np.abs(B.X-x) < .45) & (np.abs(B.Z-z) < .3) & (B.Y > t+.05) & (B.Y < t+.13), np.where(np.abs(B.X-x) < .04, plum_a, np.where((np.floor(B.Z*12) % 2 == 0) & (np.abs(np.abs(B.X-x)-.22) < .15), rune, cream))); w.put(B.o, B.a)
    # the pen
    x0, z0, x1, z1 = L.PEN; g0, g1 = L.PEN_GATE; fence(w, [(x1+.2, g0), (x1+.2, z0-.2), (x0-.2, z0-.2), (x0-.2, z1+.2), (x1+.2, z1+.2), (x1+.2, g1)], 1.05, 1.76)
    for z in (g0, g1): bar(w, (x1+.2, 0, z), (x1+.2, 2.5, z), .13, wood_b); flag(w, x1+.2, z, 2.3, 1.3, blue, cream)
    dummy(w, -42, 5.6) if 0 else None; dummy(w, -45.6, 4.2); dummy(w, -38.6, 4.2)
    for x in (-47.6, -48.4): B = Brush((x-.2, 0, 11), (x+.4, 2, 12.6)) if 0 else None
    x, z = -42, 2.4; B = Brush((x-1, 0, z-.4), (x+1, 2.3, z+.3)); d = np.hypot(B.X-x, B.Y-1.3); B.paint((d < .9) & (np.abs(B.Z-z) < .16), np.where((d % .4) < .2, red, cream)); B.paint((d < .15) & (np.abs(B.Z-z) < .2), yellow); B.paint((np.abs(np.abs(B.X-x)-.6) < .08) & (B.Y < 1) & (B.Z < z), wood_b); w.put(B.o, B.a)
    hay(w, -48.2, 13.6); hay(w, -47.2, 14.2); rack(w, -22.6, 12.7, 3.4, 'mix', 7); rack(w, -32.6, 15.6, 2.4, 'sword', 6); barrel(w, -20.4, 12.8)
    banner(w, -24.6, 12.8, .5, 2.6, .7, plum_a, yellow); bar(w, (-24.6, 0, 12.75), (-24.6, 2.8, 12.75), .06, wood_b); banner(w, -20.9+.3, 12.8, .5, 2.6, .01) if 0 else None
    for x, z in ((-13.2, 12.9), (-28.6, 12.9)): lamp_post(w, x, z)
    for x, z, h, s in ((-24.4, 2.2, 5.6, 31), (-48.6, 18.6, 5.6, 32), (-41, 20, 6.2, 33), (-35, 23, 5, 35)): tree(w, x, z, h, s, [leaf_a, leaf_gold, leaf_b] if s == 33 else None)
    crate(w, -13.7, 4.6, .8); barrel(w, -13.6, 3.4)
def market(w):
    # the Celestial Blacksmith: dark roof, open forge, anvil of stars
    house(w, 20, .2, 25.6, 4.4, 3, 2, DARK, walls='stone', seed=11, windows=()); panel(w, 22.4, 4.4, 0, 2.6, 2.3, 'hole'); B = Brush((21.4, .1, 3.7), (23.4, 1, 4.2)); B.paint(B.Y < .5+.4*hash2(np.floor(B.X*6), 1, 2), fire); w.put(B.o, B.a); stone(w, 24.2, .6, 25.3, 1.7, 3, 6.6, 9, DARK); B = Brush((24.3, 6.4, .7), (25.2, 6.75, 1.6)); B.paint(True, fire); w.put(B.o, B.a); sign(w, 20.75, 1.3, 4.4, 'anvil', dark_a, rune, cream); anvil(w, 24.2, 6.4); barrel(w, 25.4, 5.6, .85, 0, water_top); rack(w, 20.3, 5.4, 1.2, 'sword', 3)
    for k in range(5): B = Brush((21+k*.62-.1, 3.1, 4.5), (21+k*.62+.1, 3.4, 4.7)); B.ball((21+k*.62, 3.25, 4.55), .09, rune); w.put(B.o, B.a)
    # the tavern with the Gambler's table
    house(w, 28.8, .2, 36, 4.6, 3, 2.2, RED, seed=12, door=35, windows=((29.8, 1.3), (31.4, 1.3), (33.2, 1.3))); sign(w, 27.9, 1.6, 4.3, 'mug', tile_red_b, cream, yellow) if 0 else None; bar(w, (36.6, 0, 5), (36.6, 2.9, 5), .07, wood_b); sign(w, 36.6, 1.7, 5.05, 'mug', wood_b, yellow, cream); table(w, 31, 7, 33.8, 7.7, .85, plum_a) ; B = Brush((31, .85, 6.9), (33.9, 1.3, 7.8)); [B.box((31.4+i*.35, .9, 7.2+(i % 2)*.2), (31.55+i*.35, 1.05, 7.35+(i % 2)*.2), cream) for i in range(3)]; [B.cyl(33.2, 7.35, .9, .95+j*.05, .09, gold) for j in range(3)]; w.put(B.o, B.a)
    awning(w, 30.4, 5, 34.4, 6, 2.6, 2.95, plum_b, yellow); barrel(w, 29.4, 5.4); barrel(w, 28.7, 6.2, .85); barrel(w, 29.1, 5.5, .7, .92)
    # the Bank: pillars, a green copper roof, coins
    stone(w, 39.2, -.6, 46, 4.2, 0, 3.6, 14, [marble_a, trim, wall_c], .5); roof(w, 39.2, -.6, 46, 4.9, 3.6, 2, COPPER, over=.35, seed=4, gable=marble_a); [stone(w, x-.25, 4.4, x+.25, 4.9, 0, 3.6, 3, [marble_a, trim], .6) for x in (39.6, 41.3, 43.9, 45.6)]; panel(w, 42.6, 4.2, 0, 1.6, 2.5, 'door'); sign(w, 40.45, 1.5, 4.2, 'coin', copper_a, yellow, gold); B = Brush((40, 0, 4.9), (41, .9, 5.9)); B.box((40.1, 0, 5.05), (40.9, .55, 5.65), wood_b); B.box((40.1, .5, 5.05), (40.9, .62, 5.65), gold); w.put(B.o, B.a)
    # the merchant's stall
    table(w, 44, 8, 47.3, 9, .9); awning(w, 43.8, 6.6, 47.5, 9.1, 2.15, 2.6, blue, cream); B = Brush((44, .9, 8), (47.3, 1.35, 9)); [B.ball((44.4+(i % 5)*.32, 1.0+(i//5)*.13, 8.35+(i//5)*.2), .15, [red, yellow, leaf_b, bread, red][i % 5]) for i in range(10)]; B.box((46.1, .9, 8.2), (47, 1.1, 8.8), blue); B.box((46.2, 1.1, 8.3), (46.9, 1.25, 8.7), carpet_b); w.put(B.o, B.a)
    for x, z in ((27.2, 7.4), (38, 7.4), (18.4, 12.6)): lamp_post(w, x, z)
    crate(w, 47.9, 6.9, .9); sack(w, 48.1, 8.2); crate(w, 37.6, 4.2, .8); crate(w, 37.7, 4.3, .6, .8)
    for x, z, h, s in ((49.4, 2.4, 5.4, 41), (48, 16.4, 6, 42), (41, 22, 6.4, 43), (36, 18.2, 5.2, 44)): tree(w, x, z, h, s, [leaf_a, leaf_gold, leaf_b] if s == 43 else None)
def square(w):
    x, z = L.WELL; B = Brush((x-1.6, 0, z-1.6), (x+1.6, 1.1, z+1.6)); d = np.hypot(B.X-x, B.Z-z); u = np.arctan2(B.Z-z, B.X-x)*1.4; B.paint((d < 1.45) & (d > .95) & (B.Y < .95), laid(u+9, B.Y, .32, 3, WALL)); B.paint((d < 1.5) & (d > .9) & (B.Y > .8) & (B.Y < 1), trim); B.paint((d < .95) & (B.Y < .55), water); w.put(B.o, B.a)
    for s in (-1, 1): bar(w, (x+s*1.25, .9, z), (x+s*1.25, 2.6, z), .09, wood_b)
    roof(w, x-1.5, z-.75, x+1.5, z+.75, 2.5, .8, RED, over=.2, seed=2, thick=.16); bar(w, (x-1.2, 2.2, z), (x+1.2, 2.2, z), .08, wood_a); bar(w, (x, 2.2, z), (x, 1.2, z), .03, rope); B = Brush((x-.25, .9, z-.25), (x+.25, 1.3, z+.25)); B.cyl(x, z, .9, 1.25, .18, wood_c, .23); w.put(B.o, B.a)
    # the Wardrobe: open doors, clothes on a rail, a mirror
    x, z = 7.4, 10.4; planks(w, x-1.7, 0, z-.6, x+1.7, 2.6, z+.35, 8); B = Brush((x-2.6, 0, z-.7), (x+2.6, 3, z+.9)); B.box((x-1.5, .25, z-.35), (x+1.5, 2.35, z+.4), AIR); B.box((x-1.5, .25, z-.4), (x+1.5, 2.35, z-.3), wood_dark); [B.box((x-1.35+i*.45, .75, z-.2), (x-1.02+i*.45, 2.0, z+.12), c) for i, c in enumerate((red, blue, yellow, plum_b, cream, leaf_b))]; B.box((x-1.5, 2.05, z-.1), (x+1.5, 2.12, z), gold); B.box((x-1.8, 2.5, z-.7), (x+1.8, 2.7, z+.45), wood_c); B.box((x-2.35, .1, z+.35), (x-1.7, 2.4, z+.45), wood_a); B.box((x+1.7, .1, z+.35), (x+2.35, 2.4, z+.45), gold); B.box((x+1.8, .2, z+.42), (x+2.25, 2.3, z+.5), rune) if 0 else B.box((x+1.8, .2, z+.42), (x+2.25, 2.3, z+.5), slate_c); w.put(B.o, B.a)
    for a in (68, 112, 225, 315): q = math.radians(a); lamp_post(w, math.cos(q)*8.3, 6+math.sin(q)*8.3)
    x, z = -7.5, 10.2; B = Brush((x-.4, 0, z-.4), (x+.4, 1.6, z+.4)); B.cyl(x, z, 0, 1, .1, wood_b); B.box((x-.35, 1, z-.3), (x+.35, 1.1, z+.3), wood_c); w.put(B.o, B.a); sack(w, -7.7, 11.2, 0, .35, wood_c)
    for z in (-6.6, -12.6, 19, 32.4):
        for s in (-1, 1): lamp_post(w, s*3, z)
    for k, z in enumerate((-4.6, -9.4, -14.4)):
        for s in (-1, 1): bush(w, s*3.6, z, .8, k+int(s)+5, dots=[flower_red, flower_white, flower_gold][k]); 
    for x, z, h, s in ((-10.4, -9, 6, 51), (10.6, -9.4, 6.4, 52), (-11.6, -14.2, 5.4, 53), (12.4, -13.8, 5.6, 54), (12, 17.4, 5.8, 55), (-11.2, 17.6, 5.6, 56)): tree(w, x, z, h, s, [leaf_gold, bread, tile_red_c] if s in (52, 56) else None)
    for x, z in ((-13, 5), (13.6, 4.4), (14, 14.4)): planks(w, x-1, .4, z-.25, x+1, .52, z+.25); [bar(w, (x+s*.8, 0, z), (x+s*.8, .42, z), .08, wood_b) for s in (-1, 1)]
def gates(w):
    # the Clock tower
    x0, z0, x1, z1 = -12, 31.2, -7.4, 34; house(w, -14.4, 31.5, -12, 33.8, 2.2, 1.2, PLUM, seed=5, over=.2); house(w, -7.4, 31.5, -5, 33.8, 2.2, 1.2, PLUM, seed=6, over=.2) if 0 else None; stone(w, x0+.6, z0, x1-.6, z1, 0, 5.6, 51, cap=trim); B = Brush((-11, 3.1, z1-.1), (-8.4, 5.6, z1+.25)); d = np.hypot(B.X+9.7, B.Y-4.35); B.paint((d < 1.12) & (B.Z < z1+.13), gold); B.paint((d < .97) & (B.Z < z1+.18), cream); an = np.arctan2(B.Y-4.35, B.X+9.7); B.paint((d > .75) & (d < .93) & (np.abs((an/6.2832*12) % 1-.5) > .4), wood_dark); B.paint((np.abs(B.X+9.7) < .06) & (B.Y > 4.35) & (B.Y < 5.1), black); B.paint((np.abs(B.Y-4.35) < .06) & (B.X > -9.7) & (B.X < -9.15), black); w.put(B.o, B.a)
    roof(w, x0+.5, z0, x1-.5, z1, 5.6, 2.2, PLUM, over=.35, seed=9, gable=wall_b); B = Brush((-9.9, 7.6, 32.3), (-9.5, 9.6, 32.9)); B.cyl(-9.7, 32.6, 7.6, 9.2, .09, gold); B.ball((-9.7, 9.2, 32.6), .2, rune); w.put(B.o, B.a); panel(w, -9.7, z1, 0, 1.2, 2.1, 'door')
    for s in (-1, 1): B = Brush((-9.7+s*2.2-.4, 0, 34.4), (-9.7+s*2.2+.4, 1.5, 35.2)); cx = -9.7+s*2.2; B.cyl(cx, 34.8, 0, .12, .35, gold); B.cyl(cx, 34.8, .12, .65, .3, rune, .05); B.cyl(cx, 34.8, .65, 1.2, .05, sand_a, .3); B.cyl(cx, 34.8, 1.2, 1.32, .35, gold); w.put(B.o, B.a)
    # the sally port with the Survive door: a scarred brick bastion hung with claws
    x0, z0, x1, z1 = -32, 19.4, -23.2, 23.2; stone(w, x0, z0, x1, z1, 0, 3.3, 61, [tile_red_b, wall_d, tile_red_b, dark_b], .4, cap=wall_d); crenels(w, x0-.1, z0-.1, x1+.1, z1+.1, 3.3, .8); panel(w, -29.6, z1, 0, 2, 2.5, 'hole'); 
    for k in range(6): bar(w, (-30.4+k*.32, 1.5, z1+.05), (-30.4+k*.32, 2.6, z1+.05), .045, iron); 
    sign(w, -27.2, 1.2, z1, 'skull', black, bone, bone); banner(w, -25.9+.1, z1, .4, 2.9, .9, red, black); banner(w, -24.2, z1, .4, 2.9, .9, red, black); banner(w, -31.4, z1, .4, 2.9, .7, red, black); brazier(w, -27.9, 24.3, 1.1); brazier(w, -31.6, 24.3, 1.1)
    for x, z, s in ((-23.4, 25.4, .5), (-22.6, 24.2, .4)): boulder(w, x, z, s, int(s*10)); bar(w, (x, .2, z), (x+.3, 1.4, z-.2), .05, bone)
    # the Descent: a rock mouth with steps going down
    r = random.Random(9)
    for k in range(17): boulder(w, r.uniform(19.8, 29), r.uniform(18.6, 21.6), r.uniform(1.2, 1.9), k, r.uniform(-.2, 1.2))
    for k in range(6): boulder(w, 20.6+k*.4+(3.9 if k > 2 else 0), 23.0, 1.1, 40+k, r.uniform(0, .8)) if 0 else None
    B = Brush((20.6, -1.4, 20.6), (28.2, 5.2, 26.2)); dx = np.abs(B.X-24.4); arch = (dx < 2.1) & (B.Y < 3.2+.9*np.sqrt(np.clip(1-(dx/2.1)**2, 0, 1))-.4); B.paint((dx < 3.2) & (B.Z < 24.6) & (B.Z > 21) & (B.Y > 0) & (B.Y < 4.6-.14*dx**2), laid(B.X+B.Z, B.Y, .5, 71, [rock_a, rock_b, wall_d])); B.paint(arch & (B.Z > 21.8) & (B.Z < 24.7) & (B.Y > -1.3), AIR); step = -1.3+np.clip(np.floor((B.Z-22.2)/.55), 0, 5)*.27; B.paint((dx < 2.1) & (B.Z < 25.1) & (B.Z > 21) & (B.Y < step), tiles(B.X, B.Z, .5, 3, [rock_a, rock_c])); B.paint((dx < 2.1) & (B.Z < 22.1) & (B.Y > -1.3) & arch, black); B.paint((dx < 1.5) & (B.Z < 22.16) & (B.Z > 21.9) & (np.hypot(dx, B.Y-.6) < 1.1) & (noise2(B.X, B.Y, .5, 3) > .55), rune); B.paint((dx < 2.5) & (dx > 2.1) & (B.Z > 24.5) & (B.Z < 24.8) & (B.Y > 0) & (B.Y < 3.2), trim); w.put(B.o, B.a)
    B = Brush((23.7, 3.6, 24.4), (25.1, 5, 25)); B.ball((24.4, 4.35, 24.7), .45, bone); B.paint((np.hypot(np.abs(B.X-24.4)-.18, B.Y-4.35) < .12) & (B.Z > 24.9), rune); B.box((24.15, 3.8, 24.6), (24.65, 4.05, 25), bone); w.put(B.o, B.a)
    for s in (-1, 1): brazier(w, 24.4+s*3, 25.6, 1.2)
    # the Deep's door: a black arch with a violet light
    x, z = 30.6, 26.4; B = Brush((x-1.5, 0, z-.7), (x+1.5, 3.8, z+.7)); dx = np.abs(B.X-x); o = B.Y < 3.6-.5*dx; B.paint(o & (dx < 1.4) & (np.abs(B.Z-z) < .5), dark_a); i = (dx < .85) & (B.Y < 2.9-.5*dx); B.paint(i & (B.Z > z-.1), AIR); B.paint(i & (np.abs(B.Z-z+.1) < .1), np.where(noise2(B.X*1, B.Y, .35, 5) > .5, violet, plum_c)); B.paint((dx > .95) & (dx < 1.15) & (B.Z > z+.42) & ((B.Y*2.2) % 1 < .5) & o, violet); w.put(B.o, B.a)
    for x, z in ((18.6, 24.4), (-20.6, 28), (30.4, 32)): lamp_post(w, x, z)
    for x, z, h, s in ((-17, 21.4, 5.6, 61), (15.6, 21.6, 5.4, 62), (-20, 33, 5.2, 63), (17, 33.4, 5.4, 64), (34.8, 29, 5.6, 65), (-36, 28, 5.2, 66)): tree(w, x, z, h, s) if s % 3 else pine(w, x, z, h+1.4, s)
def outside(w):
    r = random.Random(77); keepout = [(-106, -20, -58, 28)]
    for k in range(430):
        a = r.uniform(0, 6.2832); q = 109*math.sqrt(r.uniform(.2, 1)); x, z = math.cos(a)*q*.98, math.sin(a)*q*.98; od = float(out_dist(np.array([x]), np.array([z]))[0])
        if od < 12.5 or any(x0 < x < x1 and z0 < z < z1 for x0, z0, x1, z1 in keepout) or abs(x-3) < 7 and z > 0 or math.hypot(x, z) > 104 or (-88 < x < -61 and 26 < z < 39) or (-79 < x < -61 and -32 < z < -15): continue
        if fbm(np.array([x]), np.array([z]), 26, 5)[0] < .45+.12*(od < 25): continue
        if r.random() < .5: pine(w, x, z, r.uniform(6, 10), k)
        else: tree(w, x, z, r.uniform(5.5, 8), k, [leaf_a, leaf_gold, leaf_b] if r.random() < .15 else None)
    for k in range(44): pine(w, -107.2+r.uniform(-.9, 1), -46+k*2.1+r.uniform(-.5, .5), r.uniform(6, 9), 700+k)
    for k in range(60):
        a = r.uniform(0, 6.2832); q = r.uniform(62, 105); x, z = math.cos(a)*q, math.sin(a)*q
        if float(out_dist(np.array([x]), np.array([z]))[0]) > 11 and abs(x-3) > 5 and not (-106 < x < -58 and -32 < z < 39): boulder(w, x, z, r.uniform(.4, 1.3), k)
    # the estate: a hedge and fence round it, the quarry's cliff, lamps on the lane
    fence(w, [(-63.4, .4), (-63.4, 27.5), (-97.6, 27.5), (-97.6, 28), (-104.4, 28), (-104.4, -16)], 1.1, 2.4); fence(w, [(-63.4, -3.8), (-63.4, -16.2), (-90, -16.2)], 1.1, 2.4)
    for k in range(26): boulder(w, r.uniform(-104, -91), r.uniform(-21, -16.6), r.uniform(1.2, 2.4), 200+k, r.uniform(-.5, 1.4), [wall_a, wall_b, wall_d, rock_a])
    for x in (-66, -77.5, -89, -100): lamp_post(w, x, .3); lamp_post(w, x, 12.6)
    x, z = -65.6, -3.4; bar(w, (x, 0, z), (x, 2.4, z), .09, wood_b); B = Brush((x-1.2, 1.6, z-.1), (x+1.2, 2.3, z+.15)); B.box((x-1.1, 1.65, z), (x+1.1, 2.25, z+.1), wood_c); w.put(B.o, B.a)
def paint_all():
    w = World(); [f(w) for f in (curtain, gatehouse, keep, friends, works, fighters, market, square, gates, outside)]; return w
