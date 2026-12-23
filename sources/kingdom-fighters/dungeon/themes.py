"""Every prefab of the six themes. Theme letters: cry, grv, war, trl, emb, dra. dungeon.luau's dtheme_*.luau name them."""
import math, numpy as np
from kit import *
# shared --------------------------------------------------------------------------------------------------------------------------
bone, bone2 = mat('bone', '#b9af90', tex='bark', size=.6, relief=.4, round_=.6), mat('bone_dark', '#877c60', round_=.6)
wood, wood2, wood3 = mat('wood', '#6b4a2c', tex='planks', size=.7), mat('wood_dark', '#4a3220', tex='planks', size=.7), mat('wood_pale', '#8a6a42', tex='planks', size=.7)
iron, iron2 = mat('iron', '#4a4c55', .45, metal=True), mat('iron_dark', '#2a2c33', .5, metal=True); gold, gold2 = mat('gold', '#e0b440', .28, metal=True), mat('gold_dark', '#a87c24', .35, metal=True)
fire, fire2 = mat('fire', '#ff7418', glow=.8, var=.4), mat('fire_core', '#ffb03c', glow=.95, var=.2); wax, blood = mat('wax', '#dcd2b0', .5), mat('blood', '#5a1a20', .35); charc = mat('charcoal', '#1c1817'); portal = mat('portal', '#ffe9b0', glow=1, var=.05)
gem_r, gem_b, gem_g = mat('gem_red', '#c8283a', .1, .25), mat('gem_blue', '#3a78d8', .1, .25), mat('gem_green', '#38b060', .1, .25); soot, spring = mat('soot', '#2c2826'), mat('spring', '#7fd8f0', .1, .45, .1)

def brazier(name, metal, glow, core, legs=True, h=16):
    b = Box(16, h+10, 16)
    for g in range(3): a = g*2.094+.5; b.bar((8+6*math.cos(a), 0, 8+6*math.sin(a)), (8+2.5*math.cos(a), h-5, 8+2.5*math.sin(a)), 1.1, metal)
    b.cyl(8, 8, h-6, h, 4, metal, 7.5); b.cyl(8, 8, h-2, h+.5, 5.8, charc); n = hash2(np.arange(16)[:, None], np.arange(16)[None], 4)[:, None, :]
    b.paint(((b.X-8)**2+(b.Z-8)**2 < 27) & (b.Y > h-1) & (b.Y < h+1+n*7*np.clip(1-((b.X-8)**2+(b.Z-8)**2)/30, 0, 1)), glow); b.cyl(8, 8, h, h+5, 2.4, core, .8); put(name, b)
def sconce(name, metal, glow, core, h=42):
    b = Box(9, h, 9); b.box(3, h-20, 0, 6, h-12, 2, metal); b.bar((4.5, h-17, 1), (4.5, h-15, 5), 1, metal); b.cyl(4.5, 5, h-16, h-12, 1.4, metal, 3.4); b.ball(4.5, h-11, 5, 2.4, core); b.cyl(4.5, 5, h-10, h-5, 2, glow, .6); put(name, b)
def banner(name, cloth, trim, sign, h=42, w=15):
    b = Box(w+4, h, 4); b.box(0, h-6, 1, w+4, h-4, 3, gold2); d = np.abs(b.X-(w+4)/2); b.paint((d < w/2) & (b.Y < h-5) & (b.Y > h-32+d*.7) & (b.Z < 2.2) & (b.Z > 1), cloth); b.on((d > w/2-1.6) & (d < w/2) & (b.Y < h-6), trim)
    b.paint((d+np.abs(b.Y-h+17) < 5) & (b.Z < 3) & (b.Z > 1), sign); b.paint((d < 1.2) & (np.abs(b.Y-h+17) < 8) & (b.Z < 3) & (b.Z > 1), sign); put(name, b)
def rug(name, cloth, cloth2, trim, w=5, d=3):
    a = np.zeros((tiles(w), 1, tiles(d)), np.uint8); W, D = a.shape[0], a.shape[2]; x, z = np.mgrid[0:W, 0:D]; e = np.minimum(np.minimum(x, W-1-x), np.minimum(z, D-1-z)); u = np.abs(x-W/2)/(W/2); v = np.abs(z-D/2)/(D/2)
    m = np.where((e > 3) & (e < 6), trim, np.where((np.abs(u+v-.62) < .045) | (u+v < .14), trim, np.where((u+v < .62) & ((x+z) % 9 > 1), cloth2, cloth))); m = np.where((e == 0) & ((x+z) % 2 == 0), KEEP, m); worn = fbm(x, z, 9, W) < .27; a[:, 0] = np.where(worn, KEEP, m); put(name, a)
def bones(name, seed, n=7, skulls=1, w=26, heap=0):
    b = Box(w, 10+heap, w); r = rnd('bones', seed)
    for _ in range(n):
        x, z = 5+r.random(2)*(w-10); g = r.random()*6.28; y = 1+r.random()*heap*max(0, 1-math.hypot(x-w/2, z-w/2)/(w/2)); l = 2.2+r.random()*2; m = bone if r.random() < .7 else bone2
        p, q = (x-l*math.cos(g), y, z-l*math.sin(g)), (x+l*math.cos(g), y+r.random(), z+l*math.sin(g)); b.bar(p, q, .6, m); b.ball(*p, .9, m); b.ball(*q, .9, m)
    for _ in range(skulls):
        x, z = 7+r.random(2)*(w-14); y = heap*.8 if heap else 0; b.ball(x, y+2.4, z, 2.5, bone); b.box(x-1.4, y, z, x+1.4, y+1.6, z+2.8, bone)
        for e in (-1.3, 1.3): b.ball(x+e*.8, y+2.6, z+2.3, .7, soot)
    put(name, b)
def rubble(name, seed, rocks, n=9, w=26, top=4):
    b = Box(w, 12, w); r = rnd('rub', seed)
    for _ in range(n): x, z = 4+r.random(2)*(w-8); q = .8+r.random()**2*top; b.ball(x, q*.3, z, q, rocks[int(r.integers(len(rocks)))], (1+r.random()*.4, .8, 1))
    put(name, b)
def barrel(name, w1, w2, band):
    b = Box(14, 17, 14); r = 5.2+1.4*np.sin(np.clip(b.Y/16, 0, 1)*3.14); d = np.sqrt((b.X-7)**2+(b.Z-7)**2); b.paint((d < r) & (b.Y < 16), w1); b.on((np.floor(np.arctan2(b.Z-7, b.X-7)*3.2) % 2 == 0), w2); b.on(((np.abs(b.Y-3.5) < 1) | (np.abs(b.Y-12.5) < 1)) & (d > r-1.3), band); b.paint((d < 4.2) & (b.Y > 15), AIR); put(name, b)
def crate(name, w1, w2):
    b = Box(16, 16, 16); b.a[:] = w1; e = [(b.X < 2) | (b.X > 14), (b.Y < 2) | (b.Y > 14), (b.Z < 2) | (b.Z > 14)]; b.paint((e[0] & e[1]) | (e[1] & e[2]) | (e[0] & e[2]) | (np.abs(b.X-b.Y) < 1.2) & e[2] | (np.abs(b.Z-b.Y) < 1.2) & e[0] | (np.abs(b.X-b.Z) < 1.2) & e[1], w2); put(name, b)
def urn(name, clay, trim):
    b = Box(12, 15, 12); r = np.interp(b.Y, [0, 2, 7, 11, 12, 15], [2.6, 3.4, 5.4, 2.6, 2.4, 3.6]); d = np.sqrt((b.X-6)**2+(b.Z-6)**2); b.paint(d < r, clay); b.on((np.abs(b.Y-7) < 1) | (b.Y > 14), trim); b.paint((d < 2) & (b.Y > 11), soot); put(name, b)
def candles(name, seed):
    b = Box(14, 12, 14); r = rnd('cand', seed)
    for _ in range(5): x, z = 3+r.random(2)*8; h = 2+r.random()*5; b.cyl(x, z, 0, .9, 2.2, wax); b.cyl(x, z, 0, h, 1.2, wax); b.cyl(x, z, h, h+2.4, .9, fire2, .5)
    put(name, b)
def flat(name, f, w=26):
    """A stain or crack, one voxel thick, lying on the floor."""
    a = np.zeros((w, 1, w), np.uint8); x, z = np.mgrid[0:w, 0:w]; a[:, 0] = f(x, z, np.hypot(x-w/2+.5, z-w/2+.5)/(w/2)); put(name, a)
def stain(name, seed, mt, mt2, size=.95): flat(name, lambda x, z, d: np.where(d+fbm(x, z, 7, seed)*.9 < size, np.where(d+fbm(x, z, 7, seed)*.9 < size*.75, mt2, mt), KEEP))
def spikes(name, metal, tip):
    b = Box(T, 15, T)
    for i in range(4):
        for j in range(4): x, z = 3.2+i*6.5, 3.2+j*6.5; b.cyl(x, z, 0, 10, 1.9, metal, 1.1); b.cyl(x, z, 10, 15, 1.1, tip, .4)
    put(name, b)
def spikefloor(name, plate, hole, rim):
    a = np.full((T, FL, T), plate, np.uint8); x, z = np.mgrid[0:T, 0:T]+.5; d = np.hypot((x-3.2+3.25) % 6.5-3.25, (z-3.2+3.25) % 6.5-3.25); a[:, FL-1] = np.where(d < 2.5, AIR, plate); a[:, FL-2] = np.where(d < 2.5, hole, plate); e = np.minimum(np.minimum(x, T-x), np.minimum(z, T-z)) < 1; a[:, FL-1][e] = rim; put(name, a)
def pillar(name, stone, stone2, trim, h=44, r=6.5, broken=0):
    b = Box(20, h, 20); top = h if not broken else broken; b.cyl(10, 10, 3, top-3, r, stone); a = np.arctan2(b.Z-10, b.X-10); b.on((np.sin(a*8) > .55) & ((b.X-10)**2+(b.Z-10)**2 > (r-1)**2), AIR); b.box(1, 0, 1, 19, 4, 19, stone2)
    if broken: n = fbm(b.X, b.Z, 6, 3); b.paint(b.Y > top-9+n*10, AIR)
    else: b.box(1, h-4, 1, 19, h, 19, stone2); b.box(1, h-5, 1, 19, h-4, 19, trim)
    b.box(2, 4, 2, 18, 5, 18, trim) if trim else None; put(name, b)
def posts(name, stone, cap, glow, r=5):
    """Door posts: a tall one with a light on it and a low one for the south side."""
    for tag, h in (('', 46), ('_low', 22)): b = Box(T, h, T); b.box(3, 0, 3, 23, h-7, 23, stone); b.box(1, 0, 1, 25, 5, 25, cap); b.box(1, h-11, 1, 25, h-7, 25, cap); b.box(10, h-7, 10, 16, h-6, 16, charc); b.cyl(13, 13, h-6, h-3, r*.62, glow, r*.5); b.cyl(13, 13, h-3, h, r*.45, glow, .5); put(name+tag, b)
def outside(name, f, n=256, h=6):
    """A patch of the ground around the floor: f(x, z) -> material, height in voxels (1..h). 16 m a side."""
    x, z = np.mgrid[0:n, 0:n]; m, hgt = f(x, z); hgt = np.broadcast_to(hgt, (n, n)); a = np.zeros((n, h, n), np.uint8); y = np.arange(h)[None, :, None]; a[:] = np.where(y < np.clip(hgt, 1, h)[:, None, :], m[:, None, :], KEEP); put(name, a)
def wrap(x, z, n, k):   # noise that joins at the patch's edge
    u, v = x/n, z/n; return lambda sc, sd: (fbm(x, z, sc, sd)*(1-u)*(1-v)+fbm(x+n*0-n, z, sc, sd)*u*(1-v)+fbm(x, z-n, sc, sd)*(1-u)*v+fbm(x-n, z-n, sc, sd)*u*v-.5)*(1+.9*np.sin(np.pi*u)*0)*1.25+.5
def floors(t, fn, small=1):
    for v in range(2): put(f'{t}_f4_{v+1}', fn(4, 40+v)); put(f'{t}_f3_{v+1}', fn(3, 30+v)); put(f'{t}_f2_{v+1}', fn(2, 20+v)); put(f'{t}_f1_{v+1}', fn(1, 10+v))
def corridors(t, fn):
    for v in range(2): put(f'{t}_c3_{v+1}', fn(3, 60+v)); put(f'{t}_c1_{v+1}', fn(1, 70+v))
def walls(t, tall, low, n=3):
    for v in range(n): put(f'{t}_w{v+1}', tall(v)); put(f'{t}_l{v+1}', low(v))

def crypt():
    f = [mat('cry_floor_'+q, c, tex='rock', size=1.2, relief=.6) for q, c in zip('abcd', ('#4a4046', '#564a4c', '#61544f', '#6d5f55'))]; j = mat('cry_joint', '#1d181e'); w = [mat('cry_wall_'+q, c, tex='rock', size=.9, relief=.8) for q, c in zip('abc', ('#4b4256', '#574c62', '#40384a'))]; mo = mat('cry_mortar', '#221c28')
    tp = [mat('cry_top_'+q, c, tex='rock', size=.9) for q, c in zip('ab', ('#6d6178', '#7d7086'))]; dark = [mat('cry_void_a', '#17131c'), mat('cry_void_b', '#1f1925')]; red, green = mat('cry_red', '#7a2a30', tex='cloth'), mat('cry_green', '#3f5a34', tex='cloth'); cloth = mat('cry_rug', '#5a1f2c', tex='cloth'); cloth2 = mat('cry_rug_b', '#3d1a30', tex='cloth')
    floors('cry', lambda n, s: crack(slabs(n, s, f, j, 11, 24, (11, 16)), s, j, max(n-1, 0))); corridors('cry', lambda n, s: slabs(n, s, f[:3], j, 7, 12, (6, 9)))
    walls('cry', lambda v: bricks(WALL, v, w, mo, tp), lambda v: bricks(LOW, v+5, w, mo, tp)); posts('cry_post', w[1], tp[0], fire)
    def out(x, z): who, e = cells(256, 3, 26); q = hash2(who, 1, 2); return pick(hash2(who, 4, 2)*.7+hash2(x, z)*.3, dark), np.where(e < 2, 3, 4+q*4).astype(int)
    outside('cry_out', out, h=8); brazier('cry_brazier', iron2, fire, fire2); sconce('cry_sconce', iron2, fire, fire2); banner('cry_banner', red, gold2, gold); banner('cry_banner2', green, bone2, bone); rug('cry_rug', cloth, cloth2, gold2); rug('cry_rug_s', cloth2, cloth, bone2, 3, 2)
    for k, lid in (('cry_tomb', 1), ('cry_tomb_open', 0)):   # a stone coffin on its step
        b = Box(38, 18, 22); b.box(0, 0, 0, 38, 3, 22, tp[0]); b.box(3, 3, 3, 35, 12, 19, w[1]); b.on((b.Y > 5) & (b.Y < 10) & ((b.Z < 4) | (b.Z > 18)) & (((b.X-3) % 8) > 6), w[2]); b.on((np.abs(b.Y-10.5) < .6) & (b.X > 2) & (b.Y > 9), gold2)
        if lid: b.box(2, 12, 2, 36, 15, 20, tp[1]); b.bar((9, 15.5, 11), (29, 15.5, 11), 2.4, tp[0]); b.ball(9, 16, 11, 2.8, tp[0])
        else: b.box(6, 6, 6, 32, 13, 16, AIR); b.box(6, 5, 6, 32, 6, 16, soot); b.bar((11, 7, 11), (28, 7, 11), 1.2, bone); b.ball(9, 8, 11, 2.6, bone); b.bar((14, 14, 17), (34, 2, 21), 1.4, tp[1])
        put(k, b)
    b = Box(20, 34, 10); d = np.abs(b.X-10); wd = np.interp(b.Y, [0, 22, 34], [5, 9, 5]); b.paint((d < wd) & (b.Z < 8), wood2); b.paint((d < wd-1.5) & (b.Z > 6) & (b.Z < 9) & (b.Y > 1.5) & (b.Y < 32), wood); b.paint((d < 1) & (b.Y > 12) & (b.Y < 28) & (b.Z > 7), gold2); b.paint((d < 4) & (np.abs(b.Y-23) < 1) & (b.Z > 7), gold2); put('cry_coffin', b)
    pillar('cry_pillar', tp[0], w[1], gold2); pillar('cry_pillar_b', tp[0], w[1], 0, broken=26); b = Box(22, WALL, 6)   # an alcove of skulls
    b.box(0, 8, 0, 22, 32, 3, tp[0]); b.box(2, 10, 0, 20, 30, 4, soot)
    for y in (13, 20, 27):
        for x in (5, 11, 17): b.ball(x, y, 2, 2.6, bone if (x+y) % 3 else bone2); [b.ball(x+e, y+.4, 4, .7, soot) for e in (-1, 1)]
        b.box(2, y-3.6, 0, 20, y-2.6, 5, tp[0])
    put('cry_skulls', b); b = Box(10, WALL, 5)
    for x in (2.5, 7): [b.ring(x, y, 2.5, 1.6, .6, iron, 'z' if i % 2 else 'x') for i, y in enumerate(np.arange(8 if x < 5 else 16, 36, 2.4))]
    put('cry_chains', b); spikes('cry_spikes', iron, bone2); spikefloor('cry_spikefloor', iron2, soot, iron); rubble('cry_rubble', 1, w+tp); stain('cry_puddle', 5, mat('cry_water', '#28303e', .35, var=.05), mat('cry_water', '#38506e'))

def graveyard():
    s = [mat('grv_stone_'+q, c, tex='rock', size=.8, relief=.7) for q, c in zip('abc', ('#6a7070', '#7c8280', '#8f9490'))]; soil = mat('grv_soil', '#2f2a20'); gr = [mat('grv_grass_a', '#46603a', strands=dict(kind='grass', length=.09, density=.5)), mat('grv_grass_b', '#3b5234', strands=dict(kind='grass', length=.13, density=.6)), mat('grv_earth', '#4a4030')]
    wild = [mat('grv_wild_a', '#24382a', strands=dict(kind='grass', length=.3, density=.6)), mat('grv_wild_b', '#1c2c24', strands=dict(kind='grass', length=.2, density=.5))]; moss = mat('grv_moss', '#4a7a38', strands=dict(kind='grass', length=.05, density=.5)); w = [mat('grv_wall_'+q, c, tex='rock', size=.9) for q, c in zip('abc', ('#4c5450', '#5c645e', '#6c746c'))]
    irn, tip = mat('grv_iron', '#20262a', .5, metal=True), mat('grv_tip', '#7c8a86', .4, metal=True); glow, core = mat('grv_glow', '#a8e860', glow=.9), mat('grv_glow_core', '#e8ffc0', glow=1); vio = mat('grv_violet', '#a48ae8', glow=.12); white = mat('grv_white', '#e8e4f0'); red = mat('grv_cap', '#b8323a'); dead = [mat('grv_bark', '#3a322c', tex='bark'), mat('grv_bark_b', '#4a4038', tex='bark')]
    floors('grv', lambda n, q: cobble(n, q, s, soil, gr, .30)); corridors('grv', lambda n, q: cobble(n, q, s, soil, gr[1:], .85))
    for v, way in enumerate('xzo'): put(f'grv_w{v+1}', fence(38, v, way, w, moss, irn, tip)); put(f'grv_l{v+1}', fence(16, v+4, way, w, moss, irn, tip))
    posts('grv_post', w[1], w[2], glow, 4); N = 256
    def out(x, z): q = wrap(x, z, N, 1); a, b = q(40, 5), q(18, 9); return np.where(b > .68, soil, pick(np.clip(a*1.3-.15, 0, .99), wild)), (3+a*5).astype(int)
    outside('grv_out', out, h=8); brazier('grv_brazier', irn, glow, core); banner('grv_banner', mat('grv_cloth', '#4a4558', tex='cloth'), tip, vio, 38); rug('grv_rug', mat('grv_rug_a', '#3a3450', tex='cloth'), mat('grv_cloth', '#4a4558'), tip); rug('grv_rug_s', mat('grv_cloth', '#4a4558'), mat('grv_rug_a', '#3a3450'), tip, 3, 2)
    b = Box(14, 40, 14); b.cyl(7, 7, 0, 3, 5, w[1]); b.cyl(7, 7, 3, 30, 1.3, irn); b.box(4, 29, 4, 10, 30.5, 10, irn); b.box(4.6, 30.5, 4.6, 9.4, 36, 9.4, glow); b.box(6, 31, 6, 8, 35, 8, core); [b.box(x, 30, z, x+1, 37, z+1, irn) for x in (4, 9) for z in (4, 9)]; b.cyl(7, 7, 36, 40, 4.5, irn, .6); put('grv_lantern', b); put('grv_sconce', b)
    def stone(k, shape):
        b = Box(18, 24, 26); r = rnd('grave', k); m = s[k % 3]; d = np.abs(b.X-9)
        if shape == 'round': b.paint((b.Z > 3) & (b.Z < 7) & (d < 6) & ((b.Y < 13) | (d**2+(b.Y-13)**2 < 36)), m)
        elif shape == 'cross': b.paint((b.Z > 3.5) & (b.Z < 7) & (((d < 2) & (b.Y < 21)) | ((d < 6.5) & (np.abs(b.Y-14) < 2))), m); b.box(4, 0, 2, 14, 3, 9, s[0])
        else: b.paint((b.Z > 3) & (b.Z < 7) & (d < 5.5) & (b.Y < 17-np.abs(d-2)*(.3)), m); b.paint((b.Y > 9+fbm(b.X, b.X, 4, k)*9), AIR)
        b.on((fbm(b.X+b.Z, b.Y, 6, k) > .6) & (b.Y < 12), moss); [b.paint((d < 3.4) & (np.abs(b.Y-y) < .5) & (b.Z > 6) & (b.Z < 7), soil) for y in (8, 10.5) if shape != 'cross']
        b.ball(9, -1, 16, 9, soil, (.75, .42, 1.05)); b.on((b.Z > 8) & (hash2(b.X.astype(int), b.Z.astype(int), k) > .6) & (b.Y > 1), gr[0]); put(f'grv_grave_{k+1}', b)
    for k, q in enumerate(('round', 'cross', 'slab')): stone(k, q)
    b = Box(30, 7, 44); b.box(0, 0, 0, 30, 5, 44, soil); b.on(fbm(b.X, b.Z, 7, 3)*7 < b.Y, AIR); b.box(6, 0, 6, 24, 7, 38, AIR); b.box(6, 0, 6, 24, 1, 38, soot); b.box(8, 1, 8, 22, 3, 36, wood2); b.box(9, 2, 9, 21, 4, 35, AIR); b.bar((15, 2.2, 13), (15, 2.2, 30), 1.1, bone); b.ball(15, 3, 11, 2.4, bone); put('grv_open', b)
    b = Box(70, 74, 70); r = rnd('tree', 5); c = np.array([35., 0, 35.]); p = c.copy(); g = 0
    b.bar(c, c+[2, 20, 1], 4.6, dead[0], 3.2); b.bar(c+[2, 20, 1], c+[-2, 40, 3], 3.2, dead[0], 2)
    for k in range(9): a = k*2.4; q = c+[2-k*.4, 18+k*2.6, 1+k*.2]; e = q+[math.cos(a)*(16-k*.7), 9+r.random()*9, math.sin(a)*(16-k*.7)]; b.bar(q, e, 1.9, dead[k % 2], .9); b.bar(e, e+[math.cos(a+.7)*9, 6, math.sin(a+.7)*9], .9, dead[1], .55); b.bar(e, e+[math.cos(a-.8)*8, 8, math.sin(a-.8)*8], .9, dead[1], .55)
    for k in range(5): a = k*1.3; b.bar(c+[0, 2, 0], c+[math.cos(a)*9, 0, math.sin(a)*9], 1.8, dead[0], .8)
    put('grv_tree', b); b = Box(26, 5, 26); r = rnd('flowers')
    for _ in range(16): x, z = 2+r.random(2)*22; b.bar((x, 0, z), (x, 2.4, z), .6, gr[0]); b.ball(x, 3, z, 1.1, white if r.random() < .6 else vio)
    put('grv_flowers', b); b = Box(20, 9, 20)
    for _ in range(7): x, z = 4+r.random(2)*12; h = 2+r.random()*3.5; b.cyl(x, z, 0, h, .8, bone); b.ball(x, h, z, 2.6, red, (1, .6, 1)); b.ball(x+.8, h+1.2, z, .8, white)
    put('grv_shrooms', b); b = Box(24, 50, 24)   # a hooded angel
    b.box(1, 0, 1, 23, 5, 23, w[0]); b.box(4, 5, 4, 20, 10, 20, w[2]); b.cyl(12, 12, 10, 32, 6, s[1], 4); b.ball(12, 35, 12, 4, s[2]); b.ball(12, 34, 15, 2.4, soot); [b.bar((12+e*2, 30, 9), (12+e*10, 42, 6), 2.2, s[1], 1) for e in (-1, 1)]; [b.bar((12+e*3, 28, 9), (12+e*10, 30, 6), 2, s[0], .8) for e in (-1, 1)]; b.bar((9, 26, 16), (15, 26, 16), 1.6, s[2]); b.on(fbm(b.X, b.Y+b.Z, 8, 3) > .64, moss); put('grv_angel', b)
    b = Box(T, 38, 5); r = rnd('vines'); [b.bar((x, 0, 2), (x+r.normal()*3, 12+r.random()*20, 2), 1, moss) for x in range(3, 24, 4)]; put('grv_vines', b); spikes('grv_spikes', bone2, bone); spikefloor('grv_spikefloor', w[0], soot, w[1]); rubble('grv_rubble', 2, s); stain('grv_puddle', 6, mat('grv_water', '#2c4450', .08, var=.05), mat('grv_water', '#2c4450'))

def warcamp():
    e = [mat('war_earth_'+q, c, tex='rock', size=2, relief=.4) for q, c in zip('abcd', ('#5c4530', '#6b5138', '#775b3e', '#846747'))]; peb, straw = mat('war_pebble', '#8f7d64'), mat('war_straw', '#b89a54'); lg = [mat('war_log_'+q, c, tex='bark', size=.8) for q, c in zip('abc', ('#6a4628', '#7a5432', '#5a3a22'))]; tip = mat('war_log_cut', '#c8a068'); rope = mat('war_rope', '#a88c58')
    red, red2, hide, hide2 = mat('war_red', '#a8251e', tex='cloth'), mat('war_red_dark', '#6e1712', tex='cloth'), mat('war_hide', '#a8855c', tex='leather'), mat('war_hide_dark', '#7c5c3c', tex='leather'); out_ = [mat('war_out_a', '#3a2c1e'), mat('war_out_b', '#46361f'), mat('war_out_c', '#4e4a28', strands=dict(kind='grass', length=.22, density=.35))]
    floors('war', lambda n, q: earth(n, q, e, peb, straw)); corridors('war', lambda n, q: planks(n, q, [lg[0], lg[1], wood3], out_[0])); walls('war', lambda v: stakes(WALL, v, lg, tip, rope), lambda v: stakes(LOW, v+4, lg, tip, rope)); posts('war_post', lg[2], lg[1], fire)
    def out(x, z): q = wrap(x, z, 256, 1); a, b = q(44, 3), q(16, 4); return pick(np.clip(a*1.4-.2+b*.15, 0, .99), out_), (3+a*4).astype(int)
    outside('war_out', out, h=8); brazier('war_brazier', iron2, fire, fire2); banner('war_banner', red, bone, bone); banner('war_banner2', red2, tip, tip); rug('war_rug', hide2, hide, red); rug('war_rug_s', red2, red, tip, 3, 2)
    b = Box(12, WALL+2, 12); b.bar((6, 14, 0), (6, 30, 7), 1.5, lg[2]); b.ball(6, 33, 7, 3.6, fire, (1, 1.4, 1)); b.ball(6, 32, 7, 2, fire2); b.ring(6, 29, 6.5, 2, .8, rope); put('war_sconce', b)
    b = Box(64, 52, 64); d = np.sqrt((b.X-32)**2+(b.Z-32)**2); r = 30*(1-b.Y/46)+1.2; a = np.arctan2(b.Z-32, b.X-32)   # a hide tent, its mouth to the south
    b.paint((d < r) & (d > r-2.2) & (b.Y < 46), hide); b.on(np.abs(np.sin(a*5+.4)) < .12, hide2); b.on((np.abs(b.Y-9) < 2) | (np.abs(b.Y-26) < 1.5), red); m = (np.abs(b.X-32) < 8*(1-b.Y/34)) & (b.Z > 32); b.paint(m, AIR); b.on((np.abs(np.abs(b.X-32)-8*(1-b.Y/34)-1) < 1.2) & (b.Z > 32) & (b.Y < 32), red2); b.paint((d < 27) & (b.Y < 1), hide2)
    [b.bar((32+math.cos(q)*30, 0, 32+math.sin(q)*30), (32-math.cos(q)*5, 52, 32-math.sin(q)*5), 1.1, lg[2]) for q in (.3, 1.2, 2.0, 2.9, 4.1, 5.3)]; put('war_tent', b)
    b = Box(34, 26, 34); [b.bar((17+math.cos(q)*13, 1, 17+math.sin(q)*13), (17-math.cos(q)*2, 15, 17-math.sin(q)*2), 2, lg[k % 3]) for k, q in enumerate(np.arange(7)*.9)]; [b.ball(17+math.cos(q)*14.5, 1, 17+math.sin(q)*14.5, 2.6, peb) for q in np.arange(14)*.449]; b.cyl(17, 17, 0, 2, 11, charc)
    n = noise2(np.arange(34)[:, None], np.arange(34)[None], 4, 2)[:, None, :]; dd = (b.X-17)**2+(b.Z-17)**2; b.paint((dd < 60) & (b.Y > 1) & (b.Y < 8+n*20*np.clip(1-dd/70, 0, 1)) & (n > .3), fire); b.paint((dd < 18) & (b.Y > 1) & (b.Y < 14*n+6), fire2); put('war_bonfire', b)
    b = Box(36, 30, 12); [b.bar((x, 0, 3), (x, 26, 3), 1.6, lg[2]) for x in (3, 33)]; b.bar((1, 20, 4), (35, 20, 4), 1.3, lg[0]); b.bar((1, 8, 4), (35, 8, 4), 1.3, lg[0])
    for x in (8, 26): b.bar((x, 1, 8), (x, 27, 5), .9, wood3); b.paint((np.abs(b.X-x) < 5-np.abs(b.Y-23)*.7) & (np.abs(b.Z-5.5) < 1) & (b.X > x-1), iron)
    b.cyl(17, 0, 0, 0, 0, iron); b.ring(17, 13, 7, 4.6, 1, iron, 'z'); b.paint(((b.X-17)**2+(b.Y-13)**2 < 21) & (np.abs(b.Z-7) < 1), red); b.ball(17, 13, 8, 1.6, iron); put('war_rack', b)
    b = Box(26, 24, 26); d = np.sqrt((b.X-13)**2+(b.Z-13)**2); b.paint((d < 9+2*np.sin(b.Y/20*3.14)) & (b.Y < 20) & (b.Y > 2), lg[0]); b.paint((d < 9.5) & (b.Y > 19) & (b.Y < 21), hide); b.on((d > 8.5) & (np.abs(((np.arctan2(b.Z-13, b.X-13)*2.6+b.Y*.25) % 1)-.5) < .12) & (b.Y < 20), rope); b.on((d > 8) & ((b.Y > 18.4) | (b.Y < 4)), red2); put('war_drum', b)
    b = Box(16, 40, 14); b.bar((8, 0, 6), (8, 34, 6), 1.4, lg[2]); b.ball(8, 34, 8, 5, bone, (1, .95, 1)); b.box(5, 28, 8, 11, 31, 12, bone); [b.ball(8+k*2, 34, 12, 1.3, soot) for k in (-1, 1)]; [b.bar((8+k*4, 36, 7), (8+k*7, 40, 7), 1.2, bone2, .6) for k in (-1, 1)]; b.bar((3, 22, 6), (13, 22, 6), .9, rope); b.paint((np.abs(b.X-8) < 4) & (b.Y < 22) & (b.Y > 12+np.abs(b.X-8)) & (np.abs(b.Z-7) < .6), red); put('war_skull', b)
    b = Box(44, 20, 24); [b.bar((2, y, z), (42, y, z), 3.6, lg[k % 3]) for k, (y, z) in enumerate(((3.6, 4), (3.6, 11.5), (3.6, 19), (10, 7.8), (10, 15.2), (16, 11.5)))]; b.on((b.X < 3) | (b.X > 41), tip); put('war_logs', b)
    b = Box(24, WALL, 6); d = np.sqrt((b.X-12)**2+(b.Y-24)**2); b.paint((d < 10) & (b.Z < 3), lg[1]); b.paint((d < 10) & (d > 8.4) & (b.Z < 4), iron); b.paint((np.abs(b.X-12) < 1.3) & (d < 9) & (b.Z < 4), red); b.ball(12, 24, 3, 2.4, iron); b.bar((4, 10, 4), (20, 38, 4), .9, wood3); put('war_shield', b)
    spikes('war_spikes', lg[1], tip); spikefloor('war_spikefloor', lg[2], soot, lg[0]); rubble('war_rubble', 3, [peb, e[0]]); stain('war_puddle', 7, e[0], out_[0])

def caverns():
    s = [mat('trl_rock_'+q, c, tex='rock', size=1.6, round_=.5) for q, c in zip('abcd', ('#454c55', '#525a61', '#5e676b', '#6c7674'))]; dk = [mat('trl_deep_a', '#1b242b', tex='rock', round_=.6), mat('trl_deep_b', '#232e35', tex='rock', round_=.6)]; moss = [mat('trl_moss_a', '#4e6444', strands=dict(kind='grass', length=.05, density=.5)), mat('trl_moss_b', '#43583c')]; pool = mat('trl_pool', '#1d4650', .06, .06, .04)
    gem, gem2 = mat('trl_crystal', '#58f0b0', .15, .8, .15), mat('trl_crystal_core', '#d4ffe8', .1, 1, .05); cap, cap2, stem = mat('trl_cap', '#3f8f78', round_=1), mat('trl_cap_glow', '#7dffa0', glow=.75), mat('trl_stem', '#c9d0b0', round_=1); vio = mat('trl_violet', '#8a6cf0', .15, .7, .1)
    floors('trl', lambda n, q: cave(n, q, s, moss, pool)); corridors('trl', lambda n, q: cave(n, q, s[:3], moss, pool)); walls('trl', lambda v: crag(WALL, v, s[:3], moss[0], gem if v == 2 else None), lambda v: crag(LOW-1, v+7, s[:3], moss[0])); 
    for tag, h in (('', 46), ('_low', 24)): b = Box(T, h, T); b.a[:] = 0; k = fbm(b.X+b.Z, b.Y, 7, 2); b.paint((b.X-13)**2+(b.Z-13)**2 < (11.5-b.Y/h*5+k*4)**2, s[2]); b.paint(b.Y > h-6, AIR); [b.bar((13, h-9, 13), (13+math.cos(q)*5, h-1, 13+math.sin(q)*5), 2, gem, .7) for q in (0, 2, 4)]; b.bar((13, h-9, 13), (13, h, 13), 2, gem2, .7); put('trl_post'+tag, b)
    def out(x, z):
        q = wrap(x, z, 256, 1); a, b = q(36, 6), q(15, 7); lake = a < .52; return np.where(lake, pool, np.where(b > .66, moss[1], pick(np.clip(b, 0, .99), dk))), np.where(lake, 4, 4+(a-.52)*26).astype(int)
    outside('trl_out', out, h=10)
    def crystal(name, seed, n, w, h, a, c):
        b = Box(w, h, w); r = rnd('cry', seed); m = w/2
        for k in range(n): g = k*2.4+r.random(); l = h*(.95 if k == 0 else .35+r.random()*.4); t = 0 if k == 0 else .3+r.random()*.5; p = (m+math.cos(g)*t*3, 0, m+math.sin(g)*t*3); e = (m+math.cos(g)*t*m*1.2, l, m+math.sin(g)*t*m*1.2); b.bar(p, e, w*.11, a, .7); b.bar(p, (np.array(p)+np.array(e))/2, w*.05, c)
        b.cyl(m, m, 0, 2.5, w*.33, s[0], w*.2); put(name, b)
    crystal('trl_crystal', 1, 7, 26, 30, gem, gem2); crystal('trl_crystal_v', 2, 6, 24, 24, vio, vio); crystal('trl_brazier', 3, 6, 18, 24, gem, gem2)
    b = Box(12, WALL, 9); [b.bar((6, 22+k, 0), (6+math.cos(q)*5, 27+k*3, 6), 1.8, gem, .6) for k, q in enumerate((0, 1.5, 3, 4.4))]; b.bar((6, 22, 0), (6, 32, 6), 1.8, gem2, .6); b.ball(6, 21, 0, 5, s[1], (1, .8, .8)); put('trl_sconce', b)
    for k, (h, r) in enumerate(((40, 9), (24, 7), (15, 5))): b = Box(26, h, 26); n = fbm(b.X+b.Z*.6, b.Y, 7, k); b.paint((b.X-13)**2+(b.Z-13)**2 < (r*(1-(b.Y/h)**.7)+n*3-.6)**2, s[1+k % 2]); b.on(((b.Y.astype(int)+k) % 9 < 1), s[3]); b.on((b.Y < 6) & (n > .55), moss[1]); put(f'trl_stalag_{k+1}', b)
    for k, (h, r) in enumerate(((30, 13), (17, 8))): w = 2*r+2; b = Box(w, h+3, w); m = w/2; b.bar((m, 0, m), (m+1.5, h-5, m), r*.26, stem, r*.18); d = np.sqrt((b.X-m)**2+(b.Z-m)**2); dome = h-8+8*np.sqrt(np.clip(1-(d/r)**2, 0, 1)); b.paint((d < r) & (b.Y > h-8) & (b.Y < dome+1), cap); b.on((b.Y < h-6.5) & (b.Y > h-8.5), cap2); w_, e_ = cells(w, k+3, 7); b.on((e_ > 3.4)[:, None, :] & (b.Y > dome-.6), cap2); put(f'trl_shroom_{k+1}', b)
    b = Box(22, 9, 22); r = rnd('small')
    for _ in range(9): x, z = 3+r.random(2)*16; h = 2+r.random()*3; b.cyl(x, z, 0, h, .8, stem); b.ball(x, h+.5, z, 2, cap2, (1, .6, 1))
    put('trl_shrooms', b); b = Box(T, WALL, 5); [b.bar((x, WALL-2, 2), (x+r.normal()*3, 8+r.random()*20, 2), 1, moss[x % 2]) for x in range(3, 24, 4)]; put('trl_vines', b)
    rug('trl_rug', mat('trl_hide', '#5a5038', tex='fur'), mat('trl_hide_b', '#6e6446', tex='fur'), moss[1]); rug('trl_rug_s', mat('trl_hide_b', '#6e6446'), mat('trl_hide', '#5a5038'), stem, 3, 2); banner('trl_banner', mat('trl_hide', '#5a5038'), bone2, bone)
    b = Box(34, 28, 34); b.paint(((b.X-17)**2+(b.Z-17)**2 < 200) & (b.Y < 2), charc); b.cyl(17, 17, 5, 18, 9, iron2, 11); b.cyl(17, 17, 16, 18.2, 9, cap2); [b.bar((17+math.cos(q)*15, 0, 17+math.sin(q)*15), (17+math.cos(q)*3, 28, 17+math.sin(q)*3), 1.3, wood2) for q in (0.5, 2.6, 4.7)]; [b.ball(17+math.cos(q)*6, 2, 17+math.sin(q)*6, 2.4, fire) for q in np.arange(5)*1.25]; put('trl_cauldron', b)
    spikes('trl_spikes', s[3], bone); spikefloor('trl_spikefloor', s[0], soot, s[1]); rubble('trl_rubble', 4, s); stain('trl_puddle', 8, pool, pool)

def forge():
    p = [mat('emb_plate_'+q, c, .55, metal=True) for q, c in zip('abc', ('#4a4044', '#585054', '#675c5c'))]; riv = mat('emb_rivet', '#9a7c60', .35, metal=True); seam = mat('emb_seam', '#1a1214'); hot = mat('emb_hot', '#ff5a18', glow=.85, var=.35); core = mat('emb_core', '#ffc850', glow=1, var=.15); bas = [mat('emb_basalt_'+q, c, tex='rock', size=1.2) for q, c in zip('abc', ('#2a2226', '#342a2d', '#3f3336'))]
    copper = mat('emb_copper', '#b8683a', .35, metal=True); wl = [mat('emb_wall_'+q, c, .5, metal=True) for q, c in zip('abc', ('#3c3338', '#483e42', '#544649'))]; crust = [mat('emb_crust_a', '#1e1416', tex='rock'), mat('emb_crust_b', '#2c1a18', tex='rock')]; lava = [mat('emb_lava_a', '#d83a0c', glow=.7, var=.25), mat('emb_lava_b', '#ff6a18', glow=.9, var=.25), mat('emb_lava_c', '#ffb03a', glow=1, var=.2)]
    floors('emb', lambda n, q: plates(n, q, p, riv, seam, hot, .16)); corridors('emb', lambda n, q: plates(n, q, p, riv, seam, hot, .5))
    walls('emb', lambda v: ironwall(WALL, v, wl, riv, hot, bas, v == 2), lambda v: ironwall(LOW, v+4, wl, riv, hot, bas)); posts('emb_post', wl[1], riv, hot)
    def out(x, z):
        q = wrap(x, z, 256, 1); a = q(40, 2); who, e = cells(256, 5, 30); k = hash2(who, 2, 4); land = (e > 3+4*a) & (k > .42); flow = np.clip(q(22, 8)*1.5-.3, 0, .99); return np.where(land, pick(hash2(who, 1, 1)*.7+hash2(x, z)*.3, crust), pick(flow, lava)), np.where(land, 2+(e > 6)+(k > .8), 1).astype(int)
    outside('emb_out', out); brazier('emb_brazier', riv, hot, core, h=15); sconce('emb_sconce', copper, hot, core); red = mat('emb_red', '#6a1a10', tex='cloth'); ash = mat('emb_ash', '#3a2420', tex='cloth'); banner('emb_banner', red, copper, core); rug('emb_rug', red, ash, copper); rug('emb_rug_s', ash, red, copper, 3, 2)
    b = Box(34, 22, 18); b.box(9, 0, 3, 25, 9, 15, wood2); b.box(8, 2, 2, 26, 4, 16, iron2); b.box(12, 9, 5, 22, 13, 13, iron2); b.box(7, 13, 3, 27, 19, 15, iron); b.bar((26, 16.5, 9), (34, 17.5, 9), 2.4, iron, .7); b.box(9, 19, 7, 20, 20, 10, hot); b.box(12, 19.4, 7.5, 17, 21, 9.5, core); put('emb_anvil', b)
    b = Box(30, 26, 30); d = np.sqrt((b.X-15)**2+(b.Z-15)**2); b.paint((d < np.interp(b.Y, [2, 8, 22], [6, 12, 13])) & (b.Y > 3) & (b.Y < 22), wl[2]); b.on((np.abs(b.Y-19) < 1.5) | (np.abs(b.Y-8) < 1), riv); b.paint((d < 11) & (b.Y > 19), AIR); b.paint((d < 11) & (b.Y > 17) & (b.Y < 20), lava[2]); b.paint((d < 11) & (b.Y > 19) & (b.Y < 20) & (d > 7), lava[1]); [b.bar((15+math.cos(q)*13, 0, 15+math.sin(q)*13), (15+math.cos(q)*11, 10, 15+math.sin(q)*11), 1.8, iron2) for q in (.8, 2.4, 3.9, 5.5)]; put('emb_crucible', b)
    b = Box(52, 46, 30); b.box(0, 0, 0, 52, 30, 28, bas[1]); xs = b.X; b.on(((b.Y % 7) < 1) | (((xs+np.floor(b.Y/7)*6) % 13) < 1), seam); b.cyl(26, 12, 28, 46, 11, bas[2], 7); b.cyl(26, 12, 40, 46, 5, hot); m = ((b.X-26)**2+np.clip(b.Y-9, 0, 99)**2 < 81); b.paint(m & (b.Z > 14), AIR); b.paint(m & (b.Z > 12) & (b.Z < 17), hot); b.paint(((b.X-26)**2+np.clip(b.Y-4, 0, 99)**2 < 25) & (b.Z > 12) & (b.Z < 21), core); b.paint(((b.X-26)**2+np.clip(b.Y-9, 0, 99)**2 < 121) & ~m & (b.Z > 26), riv); put('emb_furnace', b)
    b = Box(30, 14, 20); [b.box(x+(y//4 % 2)*3, y, z, x+(y//4 % 2)*3+7, y+3.4, z+17, copper if (x+y) % 3 else gold2) for y in (0, 4, 8) for x in range(1+y//2, 24-y//2, 8) for z in (1,)]; put('emb_ingots', b)
    b = Box(30, 30, 8); d = np.sqrt((b.X-15)**2+(b.Y-15)**2); g = np.arctan2(b.Y-15, b.X-15); b.paint((d < 11.5+2.6*(np.sin(g*9) > 0)) & (d > 7) & (b.Z < 5), copper); b.paint((d < 8) & (b.Z < 4) & ((np.abs(b.X-15) < 1.6) | (np.abs(b.Y-15) < 1.6)), copper); b.paint(d < 3, riv); put('emb_gear', b)
    b = Box(12, WALL, 5); [[b.ring(x, y, 2.5, 1.7, .65, riv, 'z' if i % 2 else 'x') for i, y in enumerate(np.arange(y0, 38, 2.5))] for x, y0 in ((3, 14), (9, 6))]; put('emb_chains', b)
    flat('emb_crack', lambda x, z, d: np.where((np.abs(noise2(x, z, 9, 4)-.5) < .035) & (d < .95), np.where(d < .5, lava[2], hot), np.where((np.abs(noise2(x, z, 9, 4)-.5) < .085) & (d < 1), seam, KEEP)), 40)
    spikes('emb_spikes', iron, hot); spikefloor('emb_spikefloor', wl[0], hot, riv); rubble('emb_rubble', 5, bas); stain('emb_puddle', 9, seam, soot)

def roost():
    s = [mat('dra_stone_'+q, c, tex='rock', size=1.4, relief=.5) for q, c in zip('abcd', ('#56625f', '#626e69', '#6f7a72', '#7c857a'))]; line = mat('dra_line', '#363c3a'); w = [mat('dra_wall_'+q, c, tex='rock', size=1.2, relief=.6) for q, c in zip('abc', ('#7c8e90', '#8c9d9d', '#9caca8'))]; wl = mat('dra_mortar', '#46565a'); tp = [mat('dra_top_a', '#a8b6b0', tex='rock'), mat('dra_top_b', '#bac4ba', tex='rock')]
    teal, teal2, red = mat('dra_teal', '#2f7a68', .4), mat('dra_teal_dark', '#1d4c42', tex='cloth'), mat('dra_red', '#a82a24', tex='cloth'); tealc = mat('dra_teal_cloth', '#2f7a68', tex='cloth'); f, c = mat('dra_fire', '#ffc060', glow=.95), mat('dra_fire_core', '#fff4c8', glow=1); mist = [mat('dra_mist_'+q, k, 1, g, .05, round_=1) for q, k, g in (('a', '#8fa6b4', .1), ('b', '#a9bcc6', .12), ('c', '#c6d4da', .15))]; cliff = [mat('dra_cliff', '#5e6a6c', tex='rock', size=2, round_=.6), mat('dra_cliff_b', '#4c585c', tex='rock', size=2, round_=.6)]; egg = [mat('dra_egg', '#2f8a78', .3, round_=1), mat('dra_egg_red', '#b04030', .3, round_=1)]
    floors('dra', lambda n, q: scales(n, q, s, line, gold2)); corridors('dra', lambda n, q: slabs(n, q, s, line, 12, 25, (12, 14), .04, gold2)); walls('dra', lambda v: ashlar(WALL, v, w, wl, gold, teal, tp), lambda v: ashlar(LOW, v+4, w, wl, gold, teal, tp)); posts('dra_post', w[1], gold2, f)
    def out(x, z): q = wrap(x, z, 256, 1); a, b = q(52, 4), q(20, 5); return pick(np.clip(a*1.3-.2+b*.2, 0, .99), mist), (1+a*20+b*5).astype(int)
    outside('dra_out', out, h=26); brazier('dra_brazier', gold2, f, c, h=18); sconce('dra_sconce', gold2, f, c); banner('dra_banner', tealc, gold, gold); banner('dra_banner2', red, gold, gold); rug('dra_rug', teal2, tealc, gold); rug('dra_rug_s', red, teal2, gold, 3, 2)
    def hoard(name, w_, h, seed, items):
        b = Box(w_, h+8, w_); x, z = np.mgrid[0:w_, 0:w_]; d = np.hypot(x-w_/2+.5, z-w_/2+.5)/(w_/2); hg = np.clip((1-d**1.4)*h+(hash2(x, z, seed)-.5)*2.4, 0, h); b.paint((b.Y < hg[:, None, :]) & (d < .97)[:, None, :], np.broadcast_to(pick(hash2(x, z, seed+1), [gold, gold, gold2])[:, None, :], b.a.shape)); r = rnd('hoard', seed)
        for _ in range(items): q = r.random(2)*w_*.6+w_*.2; y = hg[int(q[0]), int(q[1])]; b.ball(q[0], y, q[1], 1.6, [gem_r, gem_b, gem_g][int(r.integers(3))])
        q = w_*.5; b.bar((q-3, h-2, q), (q+4, h+6, q+3), .9, iron); b.bar((q-1, h+1.5, q-2.4), (q+1.6, h+3, q+3.6), .9, gold2); b.ring(q-6, h*.75, q+4, 2.6, 1, gold); put(name, b)
    hoard('dra_gold_1', 40, 13, 1, 9); hoard('dra_gold_2', 26, 7, 2, 4)
    b = Box(36, 20, 36); d = np.sqrt((b.X-18)**2+(b.Z-18)**2); r = rnd('nest')
    for _ in range(60): q = r.random()*6.28; k = 12+r.random()*4; b.bar((18+math.cos(q)*k, 1+r.random()*5, 18+math.sin(q)*k), (18+math.cos(q+.6)*k, 1+r.random()*6, 18+math.sin(q+.6)*k), .9, [wood2, wood3, bone2][int(r.integers(3))])
    b.paint((d < 12) & (b.Y < 2), wood2); [b.ball(18+math.cos(q)*5.5, 8, 18+math.sin(q)*5.5, 4.6, egg[k % 2], (1, 1.5, 1)) for k, q in enumerate((.3, 2.4, 4.5))]; b.on((hash2((b.X/2).astype(int), (b.Y/2).astype(int), 3) > .8) & (b.Y > 5) & (d < 11), gold2); put('dra_nest', b)
    b = Box(44, 26, 60); b.ball(22, 12, 20, 13, bone, (1, .8, 1.05)); b.bar((22, 9, 28), (22, 6, 52), 8, bone, 4.6); b.box(12, 0, 24, 32, 3, 54, bone2); [b.ball(22+e*8, 15, 27, 3.4, soot) for e in (-1, 1)]; [b.ball(22+e*3, 9, 55, 1.4, soot) for e in (-1, 1)]; [b.bar((22+e*8, 18, 12), (22+e*17, 25, 1), 2.6, bone2, .8) for e in (-1, 1)]; [b.bar((22+e*(6.5-k*.35), 6, 34+k*4), (22+e*(6.5-k*.35), 1, 34+k*4), 1.2, bone, .5) for e in (-1, 1) for k in range(5)]; put('dra_skull', b)
    pillar('dra_pillar', tp[1], w[1], gold, h=48); pillar('dra_pillar_b', tp[1], w[1], gold, broken=24); b = Box(30, WALL, 6); b.box(3, 8, 0, 27, 34, 2, tp[0]); b.paint((np.abs(b.X-15) < 12) & (np.abs(b.Y-21) < 13) & ((np.abs(b.X-15) > 10.6) | (np.abs(b.Y-21) > 11.6)) & (b.Z < 3), gold); [b.ring(15+math.cos(q)*5, 21+math.sin(q)*5, 2, 3.2, 1.1, teal, 'z') for q in (0.5, 2.6, 4.7)]; b.ball(15, 21, 2, 2.6, gem_r); put('dra_relief', b)
    b = Box(T, 112, T); xs, zs = b.X, b.Z; n = fbm(xs+zs*.8, b.Y, 14, 3); e = np.minimum(np.minimum(xs, T-xs), np.minimum(zs, T-zs)); b.a[:] = cliff[0]; b.on(n > .5, cliff[1]); b.paint((e < 1.6) & (n < .42), AIR); put('dra_cliff', b)
    spikes('dra_spikes', gold2, bone); spikefloor('dra_spikefloor', w[0], soot, gold2); rubble('dra_rubble', 6, w+tp); stain('dra_puddle', 10, gold2, gold, .7)

def common():
    barrel('barrel', wood, wood3, iron); crate('crate', wood3, wood2); urn('urn', mat('clay', '#a8623c', .7), mat('clay_trim', '#e0c890')); [bones(f'bones_{k+1}', k, 6, k) for k in range(2)]; bones('bone_pile', 5, 26, 3, 30, 6); candles('candles', 1); stain('blood', 3, blood, mat('blood_dark', '#3c1016', .3))
    # the exit gate: 3 tiles wide inside, two towers; the bars are an entity that rises; low: the same for a south wall
    st, st2 = mat('gate_stone', '#57535c', tex='rock'), mat('gate_stone_light', '#7c7680', tex='rock')
    for tag, h in (('', 66), ('_low', 24)):
        b = Box(132, h, 30)
        for x in (0, 106): b.box(x, 0, 0, x+26, h-6, 30, st); b.on((((b.Y+3) % 9) < 1) & (b.X > x) & (b.X < x+26), st2); b.box(x, 0, 0, x+26, 6, 30, st2) if 0 else None; b.box(x, h-8, 0, x+26, h-4, 30, st2); b.ball(x+13, h-3, 15, 7, fire, (1, .5, 1))
        if not tag: b.box(20, 48, 2, 112, 60, 28, st); b.box(20, 57, 0, 112, 60, 30, st2); b.box(26, 47, 1, 106, 49, 29, gold2); b.ball(66, 54, 28, 6, bone, (1, 1, .5)); [b.ball(66+e*2.4, 55, 30.4, 1.5, soot) for e in (-1, 1)]; b.box(26, 0, 0, 106, 48, 4, soot)
        put('gate'+tag, b)
    b = Box(80, 47, 6); [b.box(x, 0, 1, x+3, 47, 5, iron) for x in range(2, 80, 8)]; [b.box(0, y, 2, 80, y+3, 4, iron) for y in (8, 22, 36)]; [b.cyl(x+1.5, 3, 0, 4, .4, iron, 2) for x in range(2, 80, 8)]; put('gate_bars', b); b = Box(80, 16, 6); [b.box(x, 0, 1, x+3, 16, 5, iron) for x in range(2, 80, 8)]; [b.box(0, y, 2, 80, y+2, 4, iron) for y in (4, 12)]; put('gate_bars_low', b)
    b = Box(80, 46, 2); b.a[:] = portal; put('gate_glow', b); a = np.zeros((80, 1, 26), np.uint8); x, z = np.mgrid[0:80, 0:26]; a[:, 0] = np.where(hash2(x, z, 3) > (z+2)/30, portal, KEEP); put('gate_mat', a)   # light that spills in, thinner with every step
    b = Box(40, 14, 40); d = np.sqrt((b.X-20)**2+(b.Z-20)**2); who, e = cells(40, 3, 9); b.paint((d < 19) & (d > 12) & (b.Y < 9), st); b.on((b.Y > 7) & (e > 1.4)[:, None, :], st2); b.paint((d < 13) & (b.Y < 6), spring); b.cyl(20, 20, 0, 12, 3.4, st2, 2.4); b.ball(20, 12, 20, 3, spring); put('spring', b)   # the rest room's well

def make():
    common(); crypt(); graveyard(); warcamp(); caverns(); forge(); roost()
