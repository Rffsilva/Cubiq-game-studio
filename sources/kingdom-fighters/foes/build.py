"""What the bosses lay on the ground: prefabs fo_* and their materials. scripts/boss.luau knows how large each is drawn (BASE)."""
import os, numpy as np
MATS, KIT, NAMES = {}, {}, ['keep', 'air']
def mat(name, color, rough=.9, glow=0, var=.16, metal=False, tex=None):
    n = 'fo_'+name; d = dict(name=n, color=color, roughness=rough, emission=glow, variation=var, metal=metal)
    if tex: d['surface'] = dict(texture=tex)
    MATS[n] = d; NAMES.append(n); return NAMES.index(n)
def grid(w, h, d):
    a = np.zeros((w, h, d), np.uint8); x, y, z = np.ogrid[:w, :h, :d]; return a, x-w/2+.5, y+.5, z-d/2+.5
def noise(w, d, cell, seed):
    r = np.random.default_rng(seed); g = r.random((w//cell+3, d//cell+3)); x, z = np.mgrid[:w, :d]/cell; i, j = x.astype(int), z.astype(int); u, v = x-i, z-j; u, v = u*u*(3-2*u), v*v*(3-2*v)
    return (g[i, j]*(1-u)+g[i+1, j]*u)*(1-v)+(g[i, j+1]*(1-u)+g[i+1, j+1]*u)*v
def flat(name, r, tints, cell=5, seed=1, edge=None, rough=0, holes=0, square=False):
    """A patch one voxel thick, r voxels to its rim, of patches of the tints; `rough` a ragged rim, `holes` the share left open."""
    w = r*2; x, z = np.mgrid[:w, :w]-r+.5; far = np.maximum(abs(x), abs(z)) if square else np.hypot(x, z); far = far+(noise(w, w, max(3, r//4), seed+7)-.5)*rough*2; n = noise(w, w, cell, seed)
    a = np.zeros((w, 1, w), np.uint8); q = np.array(tints, np.uint8)[np.clip((n*1.3-.15)*len(tints), 0, len(tints)-1).astype(int)]
    if holes: q[noise(w, w, 3, seed+3) < holes] = 0
    q[far > r-rough] = 0
    if edge is not None: q[(far <= r-rough) & (far > r-rough-max(1.5, r*.06))] = edge
    a[:, 0] = q; KIT['fo_'+name] = a
def ring(name, r, color, dots=0, seed=1, t=1.6):
    w = r*2; x, z = np.mgrid[:w, :w]-r+.5; far = np.hypot(x, z); a = np.zeros((w, 1, w), np.uint8); a[:, 0][(far <= r) & (far > r-t)] = color
    if dots: a[:, 0][(np.random.default_rng(seed).random((w, w)) < dots) & (far < r-t)] = color
    KIT['fo_'+name] = a
def strip(name, w, tints, edge=None, seed=1, holes=0):
    n = noise(128, w, 4, seed); a = np.zeros((128, 1, w), np.uint8); a[:, 0] = np.array(tints, np.uint8)[np.clip((n*1.3-.15)*len(tints), 0, len(tints)-1).astype(int)]
    if holes: a[:, 0][n < holes] = 0
    if edge is not None: a[:, 0, 0] = a[:, 0, -1] = edge
    KIT['fo_'+name] = a
def make():
    mud, mud2, mud3 = mat('mud', '#5a4028', .5), mat('mud_wet', '#46301e', .25), mat('mud_dry', '#6e5236')
    fire, fire2, lava, char = mat('fire', '#ff7a1e', glow=.9, var=.3), mat('fire_hot', '#ffd060', glow=1), mat('lava', '#d83a12', glow=.7, var=.3), mat('char', '#2a1c18')
    ice, ice2, deep = mat('ice', '#b8e4f4', .15), mat('ice_blue', '#7cc0e4', .15), mat('ice_deep', '#173a58', .1)
    stone, stone2, stone3 = mat('stone', '#8a8478'), mat('stone_dark', '#635e56'), mat('stone_light', '#a8a294')
    gold, light, iron, wood, wood2 = mat('gold', '#e8b838', .3, metal=True), mat('light', '#ffe48a', glow=.8), mat('iron', '#5c6068', .4, metal=True), mat('wood', '#7a5534', tex='planks'), mat('wood_dark', '#553822')
    ink, ink2, black, red, bone, gas, gas2, warn, violet = mat('ink', '#1c1830', .3), mat('ink_faint', '#5a4e8a', glow=.25), mat('black', '#15121c'), mat('red', '#b02820'), mat('bone', '#ddd4bc'), mat('gas', '#9ac840', glow=.2), mat('gas_dark', '#6a9430', glow=.1), mat('warn', '#ff9040', glow=.6), mat('violet', '#a070ff', glow=.7)
    # patches: 16 voxels = 1 m to the rim
    flat('mud', 16, [mud2, mud, mud3], rough=2); flat('fire', 16, [char, lava, fire, fire2], 4, rough=2.5); flat('shadow', 16, [black], rough=1); flat('ink', 16, [ink, ink, black], square=True); flat('ink_next', 16, [ink2], square=True, holes=.45)
    flat('hole', 16, [deep], edge=ice, rough=2.5); flat('island', 16, [stone2, stone, stone3], edge=stone2, rough=1); flat('cloud', 32, [gas2, gas], 6, rough=4, holes=.5); flat('slab_warn', 16, [warn], square=True, holes=.55, edge=warn); flat('coin', 8, [gold], edge=fire2)
    # whole floors: 64 voxels = 4 m to the rim
    flat('fire_floor', 64, [char, char, lava, fire], 7, seed=3, rough=2); flat('frost_floor', 64, [ice2, ice, ice], 9, seed=4, rough=2); flat('mud_floor', 64, [mud2, mud, mud3], 9, seed=5, rough=2); flat('dark', 64, [black, black, ink], 11, seed=6)
    flat('sunk', 64, [mud2, char, mud], 9, seed=8, square=True, edge=warn); flat('sinking', 64, [warn], 9, seed=9, square=True, holes=.6)
    ring('light', 32, light, .03); ring('cut_ring', 32, gold)
    strip('plank', 9, [wood2, wood, wood], wood2); strip('hand_fire', 16, [lava, fire, fire2], fire); strip('hand_cold', 16, [char, warn], holes=.45); strip('sunbeam', 11, [fire2, light], light); strip('sunbeam_thin', 3, [light])
    # standing things
    a, x, y, z = grid(32, 10, 9); n = noise(32, 9, 4, 11)[:, None]; k = (y < 5+n*8) & (abs(z) < 4.5-y*.18); a[np.broadcast_to(k, a.shape)] = ice2; a[np.broadcast_to(k & (n > .55), a.shape)] = ice; KIT['fo_icewall'] = a
    a, x, y, z = grid(32, 9, 32); n = noise(32, 32, 5, 12)[:, None]; k = x*x+z*z+(y*2.2)**2 < 210+n*90; a[k & np.ones_like(a, bool)] = mud; a[k & (n > .6)] = mud3; KIT['fo_hump'] = a
    a, x, y, z = grid(32, 3, 32); r = np.hypot(x, z)
    for kind, c in (('spike', red), ('net', bone), ('bounce', gold)):
        b = a.copy(); b[np.broadcast_to((r < 15) & (y < 2), b.shape)] = iron; b[np.broadcast_to((r < 11) & (y < 3), b.shape)] = c; b[np.broadcast_to((r < 7) & (y > 2), b.shape)] = 0
        if kind == 'spike': b[np.broadcast_to((np.floor(x) % 5 == 0) & (np.floor(z) % 5 == 0) & (r < 12), b.shape)] = iron
        KIT['fo_plate_'+kind] = b
    a, x, y, z = grid(32, 40, 32); r = np.hypot(x, z); a[np.broadcast_to((r < 13), a.shape)] = wood; a[np.broadcast_to((r < 15) & ((abs(y-10) < 2) | (abs(y-30) < 2)), a.shape)] = iron; a[np.broadcast_to((r > 15-(y-32)*1.6) & (y > 32), a.shape)] = 0; KIT['fo_post'] = a
    a, x, y, z = grid(32, 26, 28); n = noise(32, 28, 7, 14)[:, None]
    for lit in (0, 1):
        b = a.copy(); b[(x/14)**2+((y-14)/12)**2+(z/12)**2 < 1] = bone; b[(abs(x) < 8) & (y < 7) & (abs(z) < 9)] = bone
        for s in (-1, 1): b[(x-9)**2/36+(y-14)**2/16+(z-s*5)**2/12 + (b != bone) < 1] = violet if lit else black
        b[(x > 9) & (abs(y-8) < 1.5) & (abs(z) < 1.5) & (b == bone)] = black; b[(x > 4) & (y < 4) & (np.floor(z) % 3 == 0) & (b == bone)] = black; KIT['fo_skull'+('_lit' if lit else '')] = b
    a, x, y, z = grid(32, 72, 32); a[np.broadcast_to((x**2+z**2 < 4), a.shape)] = wood; a[np.broadcast_to((abs(x) < 1) & (z > 0) & (z < 15) & (y > 34) & (y < 68-(z > 11)*4), a.shape)] = red; a[np.broadcast_to((abs(x) < 1.2) & (abs(z-7) < 4) & (abs(y-52) < 5), a.shape)] = bone; a[np.broadcast_to((x**2+z**2 < 30) & (y < 5), a.shape)] = stone2; a[(x**2+z**2+(y-70)**2 < 6)] = gold; KIT['fo_banner'] = a
    r = np.random.default_rng(5); a, x, y, z = grid(32, 9, 32)
    for i in range(13): c = r.uniform(-11, 11, 2); q = r.uniform(2.2, 5); a[(x-c[0])**2+(z-c[1])**2+(y-q*.5)**2*1.3 < q*q] = [stone, stone2, stone3][i % 3]
    KIT['fo_rubble'] = a
    a, x, y, z = grid(32, 3, 32); n = noise(32, 32, 5, 15)[:, None]; a[:] = np.where(n > .5, stone, stone3); a[:, :2] = stone2; a[np.broadcast_to(abs(noise(32, 32, 9, 16)-.5)[:, None] < .025, a.shape) & np.broadcast_to(y > 2, a.shape)] = 0; KIT['fo_slab_up'] = a
    a, x, y, z = grid(32, 32, 32); d = x*x+(y-16)**2+z*z; q = np.sin(x*.7)*np.cos(z*.8+y*.5); a[d < 235] = stone; a[(d < 235) & (q > .4)] = stone2; a[(d < 235) & (q < -.5)] = stone3; KIT['fo_roller'] = a
    a, x, y, z = grid(28, 52, 28)
    for cut in (0, 1):
        b = a.copy(); w = 9-y*.09; b[np.broadcast_to(np.maximum(abs(x), abs(z)) < w, b.shape)] = char; b[np.broadcast_to((np.maximum(abs(x), abs(z)) < 13) & (y < 5), b.shape)] = stone2
        b[np.broadcast_to((np.maximum(abs(x), abs(z)) < w) & (np.floor(y) % 9 < 2) & (y > 6), b.shape)] = stone2 if cut else fire
        if not cut: b[x*x+z*z+(y-46)**2 < 28] = fire2
        else: b[np.broadcast_to(y > 34+x*.6, b.shape)] = 0
        KIT['fo_pylon'+('_cut' if cut else '')] = b
    a, x, y, z = grid(32, 2, 32); r = np.hypot(x, z); a[np.broadcast_to(r < 15.5, a.shape)] = stone2; a[np.broadcast_to((r < 13) & (r > 11.5) & (y > 1), a.shape)] = fire; a[np.broadcast_to((r < 4) & (y > 1), a.shape)] = fire2; KIT['fo_brazier'] = a
def build(m):
    if not KIT: make()
    proj = m.p.args[m.p.args.index('--project')+1]; os.makedirs(proj+'/assets/import', exist_ok=True)
    for d in MATS.values(): m.call('material_define', d)
    for name, a in KIT.items():
        used = np.unique(a[a > 1]); lut = np.zeros(256, np.uint8); lut[used] = np.arange(1, len(used)+1); f = f'assets/import/{name}.npy'; np.save(f'{proj}/{f}', lut[a])
        m.call('voxels_import', dict(path=f, materials=['keep']+[NAMES[u] for u in used], prefab=name, detail=1, overwrite=True)); os.remove(f'{proj}/{f}')
    print(len(KIT), 'prefabs,', len(MATS), 'materials')
