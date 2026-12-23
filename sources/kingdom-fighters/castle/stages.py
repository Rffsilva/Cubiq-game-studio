"""What changes with the Kingdom: buildings by stage, estate outbuildings, stores, banners, trophies. Each is one model that fills its slot (layout.SLOTS) and is stamped by castle.luau."""
import layout as L
from paint import *
LAND = [mat('cs_land_%d' % i, c) for i, c in enumerate(('#6f8f3a', '#b9b39a', '#a63a32', '#3f8f86', '#d0742c', '#7a54a8'), 1)]
def cut(slot, paint):
    """Paints round (0, 0) and cuts out the slot's box."""
    w = World(); paint(w); _, _, a, h, d = L.SLOTS[slot]; n = [int(round(q/V)) for q in (a, h, d)]; o = [-(n[0]//2), 0, -(n[2]//2)]; out = np.zeros(n, np.uint8)
    for (i, j, k), c in w.c.items():
        b = np.array([i*CX, j*CY, k*CZ]); lo = np.maximum(o, b); hi = np.minimum(np.array(o)+n, b+[CX, CY, CZ])
        if (lo < hi).all(): out[tuple(slice(l-q, e-q) for l, e, q in zip(lo, hi, o))] = c[tuple(slice(l-q, e-q) for l, e, q in zip(lo, hi, b))]
    out[out == AIR] = 0; return out
def stakes(w, x0, z0, x1, z1):
    for x in (x0, (x0+x1)/2, x1):
        for z in (z0, z1): bar(w, (x, 0, z), (x, .75, z), .06, wood_c); B = Brush((x-.09, .6, z-.09), (x+.09, .76, z+.09)); B.paint(True, red); w.put(B.o, B.a)
    for a, b in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))): bar(w, (a[0], .6, a[1]), (b[0], .6, b[1]), .03, rope)
def keep_t(w, s, m):
    h = (6.4, 8, 9.4, 10.8)[s]; r = 2.15; stone(w, -r, -r, r, r, 0, h, 3, course=.5, cap=trim)
    if s < 1: crenels(w, -r, -r, r, r, h); return
    stone(w, -r-.3, -r-.3, r+.3, r+.3, h-.8, h, 5, cap=trim); crenels(w, -r-.3, -r-.3, r+.3, r+.3, h, .8)
    for y in ((4.2,), (4, 6.4), (4, 6, 8.2))[s-1]: panel(w, 0, r, y, .9, 1.3)
    if s > 1: roof(w, -1.7, -1.7, 1.7, 1.7, h+.2, 1.9 if s == 2 else 2.4, SLATE, over=.25, gable=wall_c)
    if s > 2: banner(w, -1.45, r, 3, 7.4, .8, red); banner(w, 1.45, r, 3, 7.4, .8, blue)
    flag(w, 0, 0, h+(2 if s == 2 else 2.4 if s > 2 else 0), 1.5, red if m else blue)
def gate_t(w, s):
    h = (3.4, 4, 4.6, 5.2)[s]; round_tower(w, 0, 0, 1.75, 0, h, 8)
    if s: panel(w, 0, 1.72, 1.5, .6, 1.1)
    if s > 1: cone(w, 0, 0, 1.6, h+.1, 2.2+.4*(s-2), RED)
    if s > 2: flag(w, 0, 0, h+2.7, 1.6, blue)
def watch(w, s):
    if s == 0: stakes(w, -1.8, -1.8, 1.8, 1.8); stone(w, -1.5, -1.5, 1.5, 1.5, 0, .5, 3); return
    h = (0, 5, 7, 9)[s]
    if s == 1:
        for x in (-1.5, 1.5):
            for z in (-1.5, 1.5): bar(w, (x*1.15, 0, z*1.15), (x, h, z), .13, wood_b)
        for y in (1.6, 3.4): [bar(w, (-1.6, y, z), (1.6, y+1.2, z), .07) for z in (-1.6, 1.6)]
        planks(w, -1.9, h-.2, -1.9, 1.9, h, 1.9); fence(w, [(0, 0), (0, 0.01)], .1) if 0 else None
    else: stone(w, -1.6, -1.6, 1.6, 1.6, 0, h, 6, batter=.35); stone(w, -2, -2, 2, 2, h-.5, h, 7, cap=trim); [panel(w, 0, 1.6, y, .6, 1.1) for y in range(2, int(h)-1, 3)]
    for x in (-1.75, 1.75):
        for z in (-1.75, 1.75): bar(w, (x, h, z), (x, h+1.9, z), .09, wood_b)
        bar(w, (x, h+.8, -1.75), (x, h+.8, 1.75), .06, wood_c)
    for z in (-1.75, 1.75): bar(w, (-1.75, h+.8, z), (1.75, h+.8, z), .06, wood_c)
    B = Brush((-.4, h, -.4), (.4, h+1, .4)); B.cyl(0, 0, h, h+.5, .35, iron); B.cyl(0, 0, h+.5, h+.95, .3, fire, .05); w.put(B.o, B.a); roof(w, -1.8, -1.8, 1.8, 1.8, h+1.9, 1.3, THATCH if s == 1 else RED, over=.2, gable=wood_c); flag(w, 0, 0, h+3.1, 1.6, red)
def barracks(w, s):
    if s == 0: stakes(w, -3.2, -2.4, 3.2, 2.4); crate(w, 1, 0); planks(w, -2, 0, -1, 0, .3, .4); return
    if s == 1: house(w, -3, -2.3, 2.6, 1.7, 2.3, 1.5, THATCH, seed=2, door=0, windows=((-1.8, 1.25),), over=.3)
    else: house(w, -3.4, -2.5, 3.4, 1.7, 2.6+.3*(s-2), 1.7, RED if s == 2 else SLATE, walls='timber' if s == 2 else 'stone', seed=3, door=0, windows=((-2, 1.3), (2, 1.3)), over=.3)
    rack(w, -2.4, 2.2, 1.6, 'spear', 4); rack(w, 2.3, 2.2, 1.6, 'shield', 3) if s > 1 else None
    if s > 2: banner(w, -1.05, 1.7, .9, 2.8, .55, red); banner(w, 1.05, 1.7, .9, 2.8, .55, red)
    flag(w, 3.1, -2, 2.6+.5*s, 2.4, red)
def store(w, s):
    if s == 0: stakes(w, -4.2, -2.4, 4.2, 2.4); [sack(w, x, .3) for x in (-1, 0, 1.1)]; return
    b = (0, 3.2, 3.9, 4.4)[s]; house(w, -b, -2.4, b, 1.6, (0, 2.4, 2.8, 3.1)[s], (0, 1.7, 1.9, 2)[s], THATCH if s == 1 else RED if s == 2 else COPPER, walls='timber' if s < 3 else 'stone', seed=5, over=.3); B = Brush((-1.2, 0, 1.3), (1.2, 2.4, 1.8)); B.box((-1.1, 0, 1.55), (1.1, 2.2, 1.7), wood_a); B.paint((B.a == wood_a) & ((np.abs(B.X) < .05) | (np.abs(np.abs(B.X)-(B.Y*.5)) < .07)), wood_dark); w.put(B.o, B.a)
    barrel(w, -b+.5, 2.1, .9); crate(w, b-.5, 2.1, .8); s > 1 and (barrel(w, -b+1.3, 2.2, .8), sack(w, b-1.4, 2.2)); s > 2 and (crate(w, b-.6, 2.1, .6, .8), hay(w, -2.1, 2.2, 0, .8))
def farm(w, s):
    B = Brush((-6.4, 0, -4.8), (6.4, .16, 4.8)); f = (B.X > (-6.4 if s < 2 else -1.2)) ; B.paint(True, np.where(np.floor(B.X/.4) % 2 > 0, earth_a, earth_b)); w.put(B.o, B.a)
    r = random.Random(3); rows = (0, 7, 11, 15)[s]
    for k in range(rows):
        x = 6-k*.8; B = Brush((x-.22, .1, -1.0 if x < 1 else -4.4), (x+.22, 1.3, 4.4)); hh = .75+.4*hash2(np.floor(B.X/.12), np.floor(B.Z/.12), k); B.paint((B.Y < hh) & (hash2(np.floor(B.X/.12), np.floor(B.Z/.12), k+50) > .3), np.where(B.Y > hh-.28, wheat, straw if k % 4 else leaf_b)); w.put(B.o, B.a)
    if s == 0: stakes(w, -5.8, -4.2, 5.8, 4.2); return
    house(w, -6, -4.5, -1.2 if s < 3 else .2, -1.5, 2.2, 1.6, THATCH if s < 3 else RED, seed=9, door=-3.4, windows=((-5, 1.2),), over=.25); hay(w, -5.4, -.6); s > 1 and hay(w, -4.2, -.7, 0, .7)
    if s > 1: bar(w, (3, 0, 0), (3, 1.9, 0), .06, wood_b); bar(w, (2.3, 1.4, 0), (3.7, 1.4, 0), .05, wood_b); B = Brush((2.6, 1, -.4), (3.4, 2.4, .4)); B.ball((3, 1.3, 0), .3, blue); B.ball((3, 1.95, 0), .24, straw); B.cyl(3, 0, 2.05, 2.3, .33, wood_b, .06); w.put(B.o, B.a)
def lumber(w, s):
    r = random.Random(5)
    for k in range(3+s): B = Brush((-6+k*1.6-.4, 0, -4.6), (-6+k*1.6+.4, .5, -3.8)); B.cyl(-6+k*1.6, -4.2, 0, .45, .33, bark_a); B.cyl(-6+k*1.6, -4.2, .38, .47, .28, wood_c); w.put(B.o, B.a)
    if s == 0: stakes(w, -5.8, -3, 5.8, 4.2); return
    house(w, 1.4, -4.4, 5.8, -1.4, 2.1, 1.5, (0, THATCH, SLATE, SLATE)[s], base=.5, seed=4, door=3.6, over=.3)
    for q in range(s):
        for lv in range(3):
            for k in range(3-lv): y = .3+lv*.5; z = 1.2+(k+lv/2)*.6-(1.2 if q > 1 else 0)+(2.0 if q == 1 else 0); x = -5.4 if q < 2 else -.9; bar(w, (x, y, z), (x+3.6, y, z), .28, BARK[(k+lv) % 2]); [bar(w, (e, y, z), (e+(.04 if e > x else -.04), y, z), .22, wood_c) for e in (x-.24, x+3.84)]
    for a in (-.7, .7): bar(w, (3+a, 0, 1.6), (3+a, 1, 2.4), .07, wood_b); bar(w, (3+a, 1, 1.6), (3+a, 0, 2.4), .07, wood_b)
    bar(w, (1.6, .95, 2), (4.6, .95, 2), .2, bark_b)
    if s > 1: B = Brush((-1, 0, -3.4), (1, 2.2, -2.9)); d = np.hypot(B.X, B.Y-1.05); B.paint(d < 1+.07*np.sign(np.sin(np.arctan2(B.Y-1.05, B.X)*18)), steel); B.paint(d < .16, iron); w.put(B.o, B.a); planks(w, -1.6, .5, -3.9, 1.1, .65, -3.3)
def quarry(w, s):
    for k in range(5+2*s): r = random.Random(k); boulder(w, -5.4+k*1.05, -3.8+r.random(), r.uniform(.6, 1+.18*s), k, 0, WALL)
    if s == 0: stakes(w, -5.8, -1.6, 5.8, 4.2); return
    for q in range(1+2*s): x, z = -4.6+(q % 4)*1.5, .6+(q//4)*1.5; stone(w, x, z, x+1.15, z+.85, 0, .75, q, [wall_a, wall_c], .8); q % 2 == 0 and s > 1 and stone(w, x+.1, z+.1, x+1.05, z+.75, .75, 1.4, q+9, [wall_b, wall_c], .8)
    bar(w, (3.6, 0, 0), (3.6, 3.4+.4*s, 0), .15, wood_b); bar(w, (3.6, 3.2+.4*s, 0), (.8, 4+.4*s, .6), .11, wood_a); bar(w, (.9, 4+.4*s, .6), (.9, 1.9, .6), .03, rope); stone(w, .4, .2, 1.4, 1, 1.2, 1.9, 1, [wall_c], .9); s > 1 and house(w, 3.8, 1.8, 6.2, 4, 1.9, 1.1, (THATCH, SLATE)[s-2], base=.6, seed=6, over=.2); crate(w, 5, -1.6)
def feast(w, s):
    table(w, -2.6, -.5, 2.6, .5, .85, None if s < 2 else red)
    r = random.Random(4); t = .85+(.06 if s > 1 else 0)
    for k in range(s*4):
        x = -2.3+4.6*(k+.5)/(s*4); z = .22*(-1)**k; B = Brush((x-.3, t, z-.3), (x+.3, t+.5, z+.3)); q = k % 4
        if q == 0: B.cyl(x, z, t, t+.05, .24, cream); B.ball((x, t+.16, z), .17, bread, (1.2, .8, 1))
        elif q == 1: B.cyl(x, z, t, t+.24, .09, wood_c); B.cyl(x, z, t+.2, t+.27, .08, cream)
        elif q == 2: B.cyl(x, z, t, t+.05, .24, steel); [B.ball((x+a, t+.12, z+b), .09, c) for a, b, c in ((-.1, 0, red), (.1, .05, leaf_b), (0, -.1, yellow))]
        else: B.cyl(x, z, t, t+.05, .26, steel); B.ball((x, t+.12, z), .2, fish, (1.2, .5, .5))
        w.put(B.o, B.a)
    if s > 2: B = Brush((-.4, t, -.3), (.4, t+.5, .3)); B.ball((0, t+.18, 0), .28, tile_red_c, (1.3, .8, .9)); w.put(B.o, B.a)
def pile(w, kind, s):
    r = random.Random(7)
    if kind == 'food':
        for k in range(s*3): lv = k//6; q = k % 6; sack(w, -.95+(q % 3)*.85+lv*.15, -.4+(q//3)*.75, lv*.55, .4, [rope, cream, rope][k % 3])
        if s > 2: barrel(w, 1.1, .5, .8)
    elif kind == 'timber':
        n = 0
        for lv in range(4):
            for k in range(4-lv):
                if n < s*2.5: y = .22+lv*.38; z = -.65+(k+lv/2)*.44; bar(w, (-1.2, y, z), (1.2, y, z), .2, BARK[n % 2]); [bar(w, (e, y, z), (e*1.02, y, z), .15, wood_c) for e in (-1.4, 1.4)]
                n += 1
    else:
        for k in range(s*3): lv = k//6; q = k % 6; stone(w, -1.3+(q % 3)*.9, -.8+(q//3)*.8, -.5+(q % 3)*.9, -.1+(q//3)*.8, lv*.5, lv*.5+.48, k, [wall_a, wall_c, wall_b], .6)
def fishes(w, s):
    for x in (-1, 1): bar(w, (x, 0, 0), (x, 1.7, 0), .06, wood_b)
    bar(w, (-1.05, 1.6, 0), (1.05, 1.6, 0), .05, wood_b)
    for k in range(s*2): x = -.8+k*.23; B = Brush((x-.1, .9, -.1), (x+.1, 1.6, .1)); B.ball((x, 1.28, 0), .1, fish, (.6, 2.6, .8)); B.box((x-.05, .95, -.03), (x+.05, 1.05, .03), slate_c); w.put(B.o, B.a)
def kits(w, s):
    crate(w, -.6, 0, .8)
    for k in range(s): B = Brush((-1+k*.55-.3, 0, .2), (-1+k*.55+.4, 1.3, .7)); x = -.8+k*.5; d = np.hypot(B.X-x, B.Y-.45); B.paint((d < .4) & (np.abs(B.Z-.45-(B.Y-.4)*-.2) < .07), [blue, red][k % 2]); B.paint((d < .1) & (np.abs(B.Z-.45) < .14), gold); w.put(B.o, B.a)
    [bar(w, (.5+.2*k, 0, -.2), (.6+.2*k, 1.9, -.4), .04, wood_c) for k in range(s)]
def steels(w, s):
    for k in range(s*3): lv = k//4; q = k % 4; B = Brush((-1, lv*.2, -.6), (1, lv*.2+.2, .6)); a = -.75+q*.4; B.box(((a, lv*.2, -.4) if lv % 2 == 0 else (-.75, lv*.2, -.5+q*.27)), ((a+.3, lv*.2+.17, .4) if lv % 2 == 0 else (.75, lv*.2+.17, -.3+q*.27)), steel); w.put(B.o, B.a)
def crates(w, s): [crate(w, *p) for p in ((-.6, -.3, .8), (.4, -.3, .8, 0, 2), (-.1, -.3, .7, .8, 3), (.8, .4, .6))[:s]]; s > 2 and sack(w, -.8, .5)
def order(w, s):
    if s == 0: return
    for x in (-1.2, 0, 1.2): [bar(w, (x, 0, z), (x, 2.7, z), .06, wood_c) for z in (-.7, .7)]
    planks(w, -1.4, 1.3, -.8, 1.4, 1.42, .8); bar(w, (-1.2, .2, .75), (0, 1.3, .75), .04, wood_b); stone(w, -.9, -.4, .9, .2, 0, 1.2, 4); B = Brush((.1, 1.6, .7), (1.3, 2.6, .85)); B.box((.15, 1.65, .72), (1.2, 2.5, .8), blue); [B.box((.3, 1.8+i*.25, .78), (1.05-i*.15, 1.86+i*.25, .84), cream) for i in range(3)]; w.put(B.o, B.a); sack(w, .9, 1.42*0+.4, 1.42, .3, cream)
def flags(w, step, c):
    stone(w, -.4, -.4, .4, .4, 0, .4, 2, cap=trim)
    if step == 0: bar(w, (0, .3, 0), (0, 2, 0), .06, wood_b); return
    bar(w, (0, .3, 0), (0, 4.6, 0), .07, wood_b); bar(w, (-.6, 4.4, 0), (.6, 4.4, 0), .05, wood_b); banner(w, 0, .05, 4.4-.55*step-.6, 4.4, 1.05, c, cream); B = Brush((-.2, 4.5, -.2), (.2, 5, .2)); B.ball((0, 4.7, 0), .14, gold); w.put(B.o, B.a)
def trophy(w, k):
    stone(w, -.55, -.5, .55, .5, 0, .8, 3, [trim, wall_c], .4, cap=marble_a); B = Brush((-.7, .8, -.6), (.7, 2.4, .6))
    if k == 'none': return
    if k == 'skull': B.ball((0, 1.25, 0), .36, bone, (1, 1, 1)); B.box((-.2, .85, 0), (.2, 1.05, .32), bone); [B.ball((s*.14, 1.25, .3), .11, black) for s in (-1, 1)]
    elif k == 'horns': B.ball((0, 1.2, 0), .33, bone); [B.ball((s*(.35+q*.05), 1.3+q*.12, 0), .13-.012*q, wood_dark if q > 5 else bone) for s in (-1, 1) for q in range(8)]; [B.ball((s*.13, 1.2, .28), .09, fire) for s in (-1, 1)]
    elif k == 'mark': d = np.hypot(B.X, B.Y-1.55); B.paint((np.abs(d-.45) < .1) & (np.abs(B.Z) < .1), gold); B.paint((d < .25) & (np.abs(B.Z) < .08), rune); B.cyl(0, 0, .8, 1.1, .12, gold)
    else: B.paint(np.abs(B.X)+np.abs(B.Y-1.5)*.6+np.abs(B.Z) < .42, violet); B.cyl(0, 0, .8, 1, .25, dark_a)
    w.put(B.o, B.a)
def board(w, s):
    for x in (-1.1, 1.1): bar(w, (x, 0, 0), (x, 2.5, 0), .08, wood_b)
    B = Brush((-1.2, .7, -.1), (1.2, 2.3, .15)); B.box((-1.15, .75, -.05), (1.15, 2.2, .05), wood_a); r = random.Random(5)
    for k in range(s*3): x = -.95+(k % 4)*.5; y = .85+(k//4)*.45; B.box((x, y, .05), (x+.38, y+.36, .11), [cream, bone, plaster_b][k % 3]); B.box((x+.15, y+.28, .1), (x+.22, y+.34, .15), red)
    w.put(B.o, B.a); roof(w, -1.2, -.25, 1.2, .25, 2.35, .4, RED, over=.15, thick=.12)
def muster(w, s): rack(w, -.9, -.4, 1.6, 'spear', 2+s); s > 1 and rack(w, .95, -.4, 1.6, 'shield', 3); s > 2 and (crate(w, -1.3, .5, .7), bar(w, (1.6, 0, .5), (1.6, 2.8, .5), .05, wood_b)); s > 3 and banner(w, 1.4, .52, 1, 2.7, .7, red)
def farmyard(w, base):
    B = Brush((-4.3, 0, -3.8), (4.3, .1, 3.8)); B.paint(True, pal(noise2(B.X, B.Z, .8, 3), base)); w.put(B.o, B.a)
def out(kind):
    """An estate outbuilding by the id's flavour; three stages grow the same idea."""
    def f(w, s):
        k = s-1; farmyard(w, EARTH if kind not in ('garden', 'pens') else GRASS); H = 2.2+.3*k; R = [THATCH, RED, SLATE][k]
        if kind == 'garden':
            for q in range(3+2*k): x = -3.4+q*1.05; B = Brush((x-.35, 0, -.5), (x+.35, .3, 3.2)); B.paint(True, earth_b); w.put(B.o, B.a); [bush(w, x, z*.7, .38, q*9+z, dots=[flower_red, flower_gold, flower_blue, flower_white][q % 4]) for z in range(0, 5)]
            house(w, -1.8, -3.4, 1.8, -1.2, H, 1.3, R, seed=3, door=0, over=.25)
        elif kind == 'pens':
            house(w, -3.6, -3.5, .4, -1.1, H, 1.3, R, seed=4, door=-1.6, over=.25); fence(w, [(-3.8, -.8), (3.8, -.8), (3.8, 3.4), (-3.8, 3.4), (-3.8, -.8)], 1); hay(w, 2.4, -2.4)
            for q in range(2+k): x, z = -2.4+q*1.7, .8+(q % 2)*1.2; B = Brush((x-.6, .1, z-.4), (x+.8, 1.1, z+.4)); B.ball((x, .6, z), .38, cream, (1.3, .85, .9)); B.ball((x+.55, .75, z), .19, wood_dark); [B.box((x+a-.05, .1, z+b-.05), (x+a+.05, .4, z+b+.05), wood_dark) for a in (-.25, .25) for b in (-.17, .17)]; w.put(B.o, B.a)
        elif kind == 'market':
            for q in range(1+k): x = -2.6+q*2.7; awning(w, x-1.3, -2.6, x+1.2, -.4, 2, 2.5, [blue, red, plum_b][q]); table(w, x-1.1, -1.2, x+1, -.5, .85); [box(w, x-.9+j*.45, .85, -1.1, x-.6+j*.45, 1.1, -.7, [red, yellow, leaf_b, bread][(j+q) % 4]) for j in range(4)]
            [crate(w, -3+j*1.5, 1.6, .7) for j in range(1+k)]; barrel(w, 3.2, 1.6, .85)
        elif kind == 'mill':
            round_tower(w, -.6, -1.2, 1.7, 0, 3.4+.5*k, 5, [plaster_a, plaster_b, wall_c], False); cone(w, -.6, -1.2, 2.1, 3.4+.5*k, 1.6, R); panel(w, -.6, .48, 0, 1, 1.9, 'door'); y = 3.3+.4*k; bar(w, (-.6, y, -.4), (-.6, y, 1), .12, wood_b)
            for q in range(4): a = q*1.5708+.5; dx, dy = math.cos(a), math.sin(a); bar(w, (-.6, y, .95), (-.6+dx*2.3, y+dy*2.3, .95), .06, wood_b); [bar(w, (-.6+dx*r-dy*.05, y+dy*r+dx*.05, .95), (-.6+dx*r-dy*.6, y+dy*r+dx*.6, .95), .09, cream) for r in np.arange(.7, 2.3, .14)]
            [sack(w, 1.8+j*.8, .8) for j in range(1+k)]
        else:
            house(w, -3.2, -3.4, 2.4+.4*k, -.6, H, 1.6, R, walls='stone' if k == 2 else 'timber', seed=6, door=-.4, windows=((-2.2, 1.2), (1.4, 1.2)), over=.25); stone(w, 1.5, -3.2, 2.2, -2.5, H, H+2.1, 3, DARK); barrel(w, -2.9, .1); crate(w, 2.2, .3); k and (barrel(w, -2, .3, .9), crate(w, 3.1, .5, .7)); k > 1 and awning(w, -2.6, -.6, 1.8, .6, 2, 2.4, blue)
            if kind == 'sawmill': B = Brush((-3.4, 0, 1.6), (-1.2, 2, 2)); d = np.hypot(B.X+2.3, B.Y-.9); B.paint(d < .85+.06*np.sign(np.sin(np.arctan2(B.Y-.9, B.X+2.3)*16)), steel); w.put(B.o, B.a); planks(w, -4, .6, 1.2, -.4, .75, 2.4); [bar(w, (.6, .25+(j//2)*.4, 1.4+(j % 2)*.5+(j//2)*.2), (3.6, .25+(j//2)*.4, 1.4+(j % 2)*.5+(j//2)*.2), .22, BARK[j % 2]) for j in range(2+k)]
            if kind == 'stonemason': [stone(w, -3.4+j*1.5, 1.5, -2.3+j*1.5, 2.4, 0, .8, j, [wall_a, wall_c], .8) for j in range(2+k)]; boulder(w, 3, 2.6, .7, 4, 0, WALL)
            if kind == 'granary': [hay(w, -3+j*1.4, 1.7, 0, .9) for j in range(2+k)]; [sack(w, 1.8+j*.7, 1.8, 0, .4, cream) for j in range(1+k)]
            if kind == 'workshop': table(w, -3, 1.2, 0, 2.2, .85); anvil_(w, 1.4, 1.8); rack(w, 2.8, .9, 1.4, 'mix', 3)
    return f
def anvil_(w, x, z): B = Brush((x-.6, 0, z-.4), (x+.6, 1, z+.4)); B.cyl(x, z, 0, .5, .3, bark_a); B.box((x-.35, .5, z-.17), (x+.45, .8, z+.17), iron); w.put(B.o, B.a)
def looks(i): return dict(stables='pens', infirmary='garden').get(i, i)
def ids():
    import re
    t = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../games/kingdom-fighters/scripts/realm_rules.luau')).read(); m = re.search(r'OUTBUILDINGS\s*=\s*\{(.*?)\}', t, re.S); return re.findall(r'"(\w+)"', m.group(1))
def all():
    for s in range(4):
        yield f'cs_keep_{s}', cut('keep_w', lambda w: keep_t(w, s, 1)); yield f'cs_gate_{s}', cut('gate_w', lambda w: gate_t(w, s))
        for n, f in (('watchtower', watch), ('barracks', barracks), ('storehouse', store), ('farm', farm), ('lumber_camp', lumber), ('quarry', quarry)): yield f'cs_{n}_{s}', cut(n, lambda w: f(w, s))
    def plot(w): farmyard(w, GRASS); stakes(w, -3.9, -3.4, 3.9, 3.4)
    yield 'cs_plot_empty', cut('plot1', plot); yield 'cs_plot_closed', cut('plot1', lambda w: [boulder(w, x, z, .6+.1*(i % 3), i) for i, (x, z) in enumerate(((-3, -2), (-1.6, 1), (.6, -1.5), (2.4, 1.6), (3, -2.4)))]+[bush(w, 0, 2.2, .8, 3), bush(w, -3.1, 2.4, .7, 5)])
    for i in ids():
        for s in (1, 2, 3): yield f'cs_out_{i}_{s}', cut('plot1', lambda w: out(looks(i))(w, s))
    for s in range(5):
        for k in ('food', 'timber', 'stone'): yield f'cs_pile_{k}_{s}', cut('pile_'+k, lambda w: planks(w, -1.4, 0, -.9, 1.4, .08, .9) or pile(w, k, s))
        for n, f in (('fish', fishes), ('kits', kits), ('steel', steels), ('feast', feast), ('crates', crates), ('board', board), ('muster', muster)):
            if n == 'steel' and s == 0: continue
            if n == 'crates' and s == 0: continue
            yield f'cs_{n}_{s}', cut(n, lambda w: f(w, max(s, 1) if n in ('kits', 'muster') and s == 0 and False else s))
    yield 'cs_order_1', cut('order', lambda w: order(w, 1))
    for i in range(1, 7):
        for s in range(1, 7): 
            if s in (1, 3, 6): yield f'cs_banner_{i}_{s}', cut('banner1', lambda w: flags(w, min(s, 5), LAND[i-1]))
    yield 'cs_banner_none', cut('banner1', lambda w: flags(w, 0, red))
    for s in range(1, 5): yield f'cs_standard_{s}', cut('standard_w', lambda w: flags(w, s, blue if s < 3 else red))
    for k in ('none', 'skull', 'horns', 'mark', 'depth'): yield f'cs_trophy_{k}', cut('trophy1', lambda w: trophy(w, k))
