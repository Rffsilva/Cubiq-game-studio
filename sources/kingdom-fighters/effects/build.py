"""Everything effects are made of: glowing materials (fx_), models (fx_) painted with numpy, rigs whose clips move their
pieces (so an effect is one entity and costs nothing while it plays) and particles (kf_). A project holds 200 rigs, so a
form is one rig with nearly empty parts ('*') and fx.luau attaches the element's models to them (at most 16).
Every flat or area form has a radius of 1 m: the script draws it at the size that hits by its scale."""
import math, os
import numpy as np
# element: glow, core (the original's ArtStyle; night and saffron are its archetype accents)
EL = dict(blunt='c8873a f2d29a', slash='b9c4d8 ffffff', pierce='e0c890 ffffff', arcane='8a48f5 dcc8ff', holy='f2b93a fff0c0', fire='ff5a1c ffd06a', nature='6fae2e d8f59a',
          ice='58c8e8 e8fcff', sacred='e8709a ffe0ea', lightning='4a8cff e8f2ff', ki='2ec9a0 d8fff4', rage='c02430 ff9a80', night='4456e0 ccd6ff', saffron='f0900e ffe8a8')
DECO = dict(rock=('#6b6259', 0), rock2=('#4a433e', 0), steel=('#b4bcc8', 0), wood=('#6b4a32', 0), bark=('#4f3a24', 0), leaf=('#4f8a30', 0), soot=('#1c1613', 0), void=('#0a0512', 0),
            ink=('#241a2e', 0), bone=('#d8cdb4', 0), page=('#d9c391', 0), smoke=('#6a6672', 0), dust=('#a8926e', 0), blood=('#8a1420', .1), poison=('#8ad030', .6), mire=('#33451c', 0),
            frost=('#a8dcec', .15), warn=('#c81810', .35), warn2=('#ff2c18', .5), ally=('#48c060', .5), white=('#fff3dc', 1), stone=('#8d8a92', 0), stone2=('#6c6a74', 0), stun=('#ffd84a', .9))
V = 1/64

def build(m):
    root = m.call('project_info')['root']
    npy = os.path.join(root, 'assets/import/fx_tmp.npy'); os.makedirs(os.path.dirname(npy), exist_ok=True)
    for e, c in EL.items():
        g, k = c.split()
        m.call('material_define', dict(name=f'fx_{e}_a', color='#'+g, emission=.32, variation=0)); m.call('material_define', dict(name=f'fx_{e}_b', color='#'+k, emission=.6, variation=0))
    for n, (c, glow) in DECO.items(): m.call('material_define', dict(name='fx_'+n, color=c, emission=glow, variation=0 if glow else .15, roughness=.35 if n == 'steel' else .85, metal=n == 'steel'))
    rigs = {r['name'] for r in m.call('rig_list')['rigs']}
    for r in rigs:
        if r.startswith('fx_'): m.call('rig_delete', name=r)
    def model(name, a, mats, detail=4):
        """a: 0 empty, i the i-th material. Models are trimmed: returns how far their middle is from the array's."""
        w = np.argwhere(a); lo, hi = w.min(0), w.max(0)+1; c = ((lo+hi)/2-np.array(a.shape)/2)/16/detail; a = a[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
        np.save(npy, a.astype(np.uint8)); m.call('voxels_import', dict(path='assets/import/fx_tmp.npy', materials=['air']+['fx_'+x for x in mats], prefab='fx_'+name, detail=detail, overwrite=True)); return c
    made = set()
    def rig(name, parts, clips):
        """A second rig of a name is left out: the elements share it. parts: (name, model, pivot, offset[, parent]); clips: name -> (length, looping, {part: [(t, pos, rot, ease)]})"""
        if name in made: return
        made.add(name)
        ps = [dict(name=p[0], model='fx_'+p[1].replace('*', 'dot'), pivot=[round(q, 4) for q in p[2]], offset=[round(q, 4) for q in p[3]], **(dict(parent=p[4]) if len(p) > 4 else {})) for p in parts]
        cs = {n: dict(length=l, looping=lo, tracks={k: [dict(t=round(q[0], 3), pos=[round(v, 4) for v in q[1]], rot=[round(v, 2) for v in q[2]], ease=q[3] if len(q) > 3 else 'linear') for q in t] for k, t in tr.items()}) for n, (l, lo, tr) in clips.items()}
        m.call('rig_save', dict(name='fx_'+name, rig=dict(parts=ps, clips=cs)))
    try: models(model); shots(model, rig); forms(model, rig); beasts(model, rig)
    finally:
        if os.path.exists(npy): os.remove(npy)
    particles(m)

def grid(x, y, z, v=V):
    """Voxel centres of a box x by y by z metres; x and z round the middle, y from 0."""
    n = [max(1, round(q/v)) for q in (x, y, z)]
    return np.meshgrid((np.arange(n[0])+.5)*v-n[0]*v/2, (np.arange(n[1])+.5)*v, (np.arange(n[2])+.5)*v-n[2]*v/2, indexing='ij')
def flat():
    X, Y, Z = grid(2, V, 2); return X, Z, np.hypot(X, Z), np.arctan2(Z, X)
def line(X, Z, a, b, w):
    d = np.array(b)-a; t = np.clip(((X-a[0])*d[0]+(Z-a[1])*d[1])/(d@d), 0, 1); return np.hypot(X-a[0]-d[0]*t, Z-a[1]-d[1]*t) < w
def star(X, Z, n, k, r, w, turn=0):
    o = np.zeros(X.shape, bool); p = [(r*math.cos(i*2*math.pi/n+turn), r*math.sin(i*2*math.pi/n+turn)) for i in range(n)]
    for i in range(n): o |= line(X, Z, p[i], p[(i+k) % n], w)
    return o
def bumps(X, Z, seed, f):
    """Smooth random numbers 0..1 for blotches."""
    g = np.random.default_rng(seed); o = 0
    for _ in range(9):
        a = g.uniform(0, 6.28); q = g.uniform(.6, 1.4)*f; o = o+np.sin((X*math.cos(a)+Z*math.sin(a))*q+g.uniform(0, 6.28))
    return .5+o/12

def models(model):
    model('dot', np.ones((1, 1, 1), int), ['ink'], 16)
    X, Z, r, a = flat(); I = np.round(X/V).astype(int); J = np.round(Z/V).astype(int); hatch = (I+J)//4 % 5 == 0; rim = (r < 1) & (r > .955)
    # Warnings: a hatched shape with a hard edge, and the same shape filled denser as the wind-up runs out.
    hatch2 = (I+J)//4 % 5 < 3
    model('warn_disc', np.where(rim, 2, (hatch & (r < 1))*1), ['warn', 'warn2']); model('fill_disc', (hatch2 & (r < 1))*1, ['warn2'])
    model('ally_disc', np.where(rim, 2, (hatch & (r < 1))*1), ['ally', 'white'])
    model('warn_ring', ((r < 1) & (r > .9))*1, ['warn2'])
    for w in (1, 2, 4, 8):   # lanes: 1 m wide by 1, 2, 4, 8... drawn at half scale (0.25 m wide up to 2 m long)
        x, y, z = grid(.25*w, V, .25); i = np.round(x/V).astype(int); j = np.round(z/V).astype(int); e = np.abs(z) > .125-V
        model(f'warn_lane{w}', np.where(e, 2, ((i+j) % 5 == 0)*1), ['warn', 'warn2']); model(f'fill_lane{w}', ((i+j) % 5 < 3)*1, ['warn2'])
    for c in (20, 40, 70, 100, 200):   # cones as they hit: straight sides from the feet to a flat far end at 1 m (200: at half a metre)
        L = 1 if c < 200 else .5; k = c/100; x, y, z = grid(L, V, 2*L*k); f = (x+L/2)/L; h = L*np.maximum(k*f, .12); ins = np.abs(z) < h; i = np.round(x/V).astype(int); j = np.round(z/V).astype(int)
        e = ins & ((np.abs(z) > h-.03*L) | (f > .97)); model(f'warn_cone{c}', np.where(e, 2, (ins & ((i+j)//(2 if c == 200 else 4) % 5 == 0))*1), ['warn', 'warn2'])
        model(f'fill_cone{c}', (ins & ((i+j)//(2 if c == 200 else 4) % 5 < 3))*1, ['warn2'])
    # What lies on the ground: every one ends in a rim exactly where it hits.
    n1, n2 = bumps(X, Z, 1, 9), bumps(X, Z, 2, 20); inn = r < 1; edge = rim; crack = np.abs(n1-.5) < .035
    spoke = lambda n, w: np.abs((a*n/(2*np.pi)) % 1-.5) < w/np.maximum(r, .05)
    def z(name, mats, *layers):
        o = np.zeros(X.shape, int)
        for i, l in enumerate(layers): o[l & inn] = i+1
        model('z_'+name, o, mats)
    z('fire', ['soot', 'fire_a', 'fire_b'], (n1+n2*.4 < .78), crack | (edge & (n2 > .35)), (np.abs(n1-.5) < .012) | (edge & (n2 > .62)))
    z('ice', ['frost', 'ice_a', 'ice_b'], (n1 > .36) & ((I+J) % 2 == 0), star(X, Z, 6, 3, .92, .022) | crack, edge | star(X, Z, 6, 3, .5, .012, .52))
    z('nature', ['mire', 'poison', 'nature_b'], n1 < .62, edge | (np.hypot((X*7) % 1-.5, (Z*7) % 1-.5) < .22) & (n2 > .55), (np.hypot((X*7) % 1-.5, (Z*7) % 1-.5) < .1) & (n2 > .55))
    ankh = line(X, Z, (0, -.02), (0, .5), .05) | line(X, Z, (-.28, .02), (.28, .02), .05) | (np.abs(np.hypot(X/.8, Z+.24)-.2) < .05)
    z('holy', ['holy_a', 'holy_b'], edge | ((r < .84) & (r > .81)) | (spoke(24, .012) & (r > .84)) | (((I+J) % 8 == 0) & (r < .8)), ankh | ((r > .62) & (r < .64)))
    z('heal', ['ally', 'white'], edge | (((I+J) % 5 == 0) & (r < .9)) | ((r > .74) & (r < .77)), (np.abs(X) < .09) & (np.abs(Z) < .32) | (np.abs(Z) < .09) & (np.abs(X) < .32))
    z('sacred', ['sacred_a', 'sacred_b'], edge | ((r > .8) & (r < .83)) | star(X, Z, 8, 3, .8, .014), (spoke(16, .02) & (r > .85) & (r < .94)) | ((r > .3) & (r < .33)))
    z('arcane', ['arcane_a', 'arcane_b'], edge | ((r > .84) & (r < .865)) | star(X, Z, 6, 2, .84, .016), (spoke(20, .016) & (r > .88) & (r < .94)) | star(X, Z, 6, 2, .42, .012, .52) | ((r > .4) & (r < .42)))
    z('night', ['ink', 'night_a', 'night_b'], ((I+J) % 2 == 0) & (n1 > .3), edge | star(X, Z, 5, 2, .85, .016), np.abs(np.hypot(X-.12, Z)-.36) < .02)
    sw = (np.sin(a*3+np.log(np.maximum(r, .03))*6) > .55)
    z('void', ['void', 'arcane_a', 'arcane_b'], (r < .3) | ((I+J) % 2 == 0), edge | (sw & (r > .3) & ((I//2+J//2) % 2 == 0)), sw & (r > .3) & (r < .42))
    zig = lambda s: np.abs(((a*7/(2*np.pi)+.09*np.sin(r*26+s)) % 1)-.5) < .02/np.maximum(r, .1)
    z('lightning', ['ink', 'lightning_a', 'lightning_b'], ((I+J) % 3 == 0) & (n1 > .4), edge | (zig(0) & (r > .1)), zig(0) & (np.abs(n2-.5) < .12))
    z('ki', ['ki_a', 'ki_b'], edge | ((np.sin(r*22-a) > .82) & (r < .95)), (r > .5) & (r < .52))
    z('blunt', ['soot', 'rock2', 'blunt_a'], (n1+r*.35 < .62), spoke(9, .03) & (np.abs(n2-.5) < .34) | (edge & (n2 > .3)), edge & (n2 > .55))
    z('rage', ['blood', 'rage_a'], (n1 < .55) | (edge & (n2 > .5)), edge | crack)
    z('slash', ['soot', 'slash_a'], (np.abs(np.sin(a*2.5+n1*3)) < .12) & (r > .1), edge)
    z('pierce', ['soot', 'pierce_a', 'pierce_b'], ((I+J) % 5 == 0), edge | line(X, Z, (-.95, 0), (.95, 0), .015) | line(X, Z, (0, -.95), (0, .95), .015), (r > .5) & (r < .53))
    z('saffron', ['saffron_a', 'saffron_b'], edge | ((r > .8) & (r < .83)) | (spoke(8, .02) & (r > .25) & (r < .8)), (r > .22) & (r < .25))
    # What a big blow leaves on the floor: no rim, so nobody takes it for a danger.
    sp = np.random.default_rng(5).random((X.shape[0]//2, X.shape[0]//2)).repeat(2, 0).repeat(2, 1).reshape(X.shape); fade = np.clip(1.15-r-n1*.45, 0, 1)
    z('scar_crack', ['rock2', 'soot'], sp < fade*.4, (spoke(9, .04*(1-r).clip(0)) & (np.abs(n2-.5) < .42)))
    z('scar_scorch', ['soot'], sp < fade*.8); z('scar_frost', ['frost'], (sp < fade*.6) | (crack & (r < .85)))
    z('embers', ['soot', 'fire_a', 'fire_b', 'rock2'], inn, crack | (n2 > .8), (np.abs(n1-.5) < .012), edge)
    z('bog', ['mire', 'poison', 'leaf'], inn, n2 > .83, edge); z('blizzard', ['frost', 'ice_a', 'ice_b'], inn, crack, edge)
    z('island', ['stone', 'stone2', 'holy_b'], inn, (np.abs((X*4) % 1) < .06) | (np.abs((Z*4+np.floor(X*4)*.5) % 1) < .06), r > .95)
    z('clock', ['ink', 'sacred_a', 'holy_b'], ((I+J) % 2 == 0), edge | ((r > .74) & (r < .77)) | (r < .05), spoke(12, .024) & (r > .78) & (r < .92))
    # Tombstone, shield shards, stun stars.
    x, y, q = grid(.7, 1.1, .5); t = np.zeros(x.shape, int); t[(y < .18)] = 2; t[(np.abs(q) < .1) & (np.abs(x) < .26) & ((y < .78) | (np.hypot(x, y-.78) < .26))] = 1
    t[(np.abs(q) > .08) & (t == 1) & ((np.abs(x) < .035) & (y > .4) & (y < .88) | (np.abs(y-.7) < .035) & (np.abs(x) < .15))] = 3; model('tomb', t, ['stone', 'stone2', 'holy_a'])
    x, y, q = grid(.24, .24, .24); y = y-.12; model('star', ((np.abs(x)+np.abs(y)+np.abs(q) < .12) | (np.maximum(np.abs(x), np.abs(y))+3*np.abs(q) < .07))*1, ['stun'])

def shots(model, rig):
    for e in EL:
        x, y, z = grid(.6, .6, .6); y = y-.3; r = np.hypot(np.hypot(x, y), z); a = np.where(r < .3, 1+(np.sin(x*17+np.sin(z*13)*1.5+y*9) > .45), 0); model('orb_'+e, a, [e+'_a', e+'_b'])
        # A crescent of force flying along +x: 1 m half width.
        x, y, z = grid(.7, .12, 2); r = np.hypot(x+.75, z); a = ((r < 1.05) & (np.hypot(x+1.1, z*1.02) > 1.12) & (np.abs(y-.06) < .06*(1-np.abs(z)**2)+.012)); model('crescent_'+e, np.where(a & (r > .98), 2, a*1), [e+'_a', e+'_b'])
        x, y, z = grid(1.1, .16, .16); y = y-.08; w = .075*np.clip((.55-x)/.35, 0, 1)*np.clip((x+.55)/.8, .15, 1); r = np.abs(y)+np.abs(z); model('shard_'+e, np.where(r < w*.5, 2, (r < w)*1), [e+'_a', e+'_b'])
        x, y, z = grid(1.9, .26, .26); y = y-.13; r = np.hypot(y, z); model('beam_'+e, np.where(r < .125, 1+(np.sin(np.arctan2(y, z)*3+x*6.6) > .5), 0), [e+'_a', e+'_b'])
    # The solid things people throw. Along +x, tip ahead.
    x, y, z = grid(1.1, .16, .16); y = y-.08; r = np.hypot(y, z); a = (r < .018)*1; a[(x > .42) & (np.abs(y)+np.abs(z) < (.55-x)*.45)] = 2; a[(x < -.36) & ((np.abs(y) < .012) | (np.abs(z) < .012)) & (r < .07)] = 3; model('arrow', a, ['wood', 'steel', 'rage_a'])
    x, y, z = grid(.62, .06, .16); y = y-.03; a = ((np.abs(y) < .016) & (x > -.08) & (np.abs(z) < np.clip((.31-x)*.5, 0, .05)))*1; a[(x <= -.08) & (x > -.28) & (np.hypot(y, z) < .024)] = 2; a[(np.abs(x+.07) < .02) & (np.abs(z) < .07) & (np.abs(y) < .024)] = 3; model('knife', a, ['steel', 'wood', 'blunt_a'])
    x, y, z = grid(2.0, .2, .2); y = y-.1; r = np.hypot(y, z); a = (r < .024)*1; a[(x > .66) & (np.abs(y)*2.4+np.abs(z) < np.minimum((1-x)*.4, (x-.62)*1.2))] = 2; model('spear', a, ['wood', 'steel'])
    x, y, z = grid(.9, .08, .9); y = y-.04; a = ((np.abs(z) < .03) & (np.abs(x) < .42) & (np.abs(y) < .028))*1; a[(np.abs(y) < .02) & (x > .12) & (x < .4) & (np.abs(x-.26) < .06+np.abs(z)*.35) & (np.abs(z) < .3) & (np.hypot(x-.26, z) < .3)] = 2; model('axe', a, ['wood', 'steel'])
    x, y, z = grid(1, 1, 1); y = y-.5; r = np.hypot(np.hypot(x, y), z); n = .05*np.sin(x*11+1)*np.sin(y*13)*np.sin(z*9+2); d = np.maximum(np.maximum(np.abs(x)+np.abs(y)*.6, np.abs(y)+np.abs(z)*.6), np.abs(z)+np.abs(x)*.6)
    body = (r+n < .47) & (d < .58)
    for k, mm in dict(boulder=['rock', 'rock2'], iceball=['frost', 'ice_b'], mudball=['mire', 'poison'], lavaball=['soot', 'fire_b']).items(): model(k, np.where(body & (np.abs(n) < .006), 2, body*1), mm)
    x, y, z = grid(.6, .04, .6); r = np.hypot(x, z); t = np.arctan2(z, x); model('shuriken', ((r < .3*(1-np.abs(((t*2/np.pi) % 1)-.5)*1.5)) & (r > .04))*1, ['steel']); model('chakram', np.where((r < .3) & (r > .2), 1+(r > .27), 0), ['steel', 'slash_b'])
    rig('hold', [('p', '*', (0, 0, 0), (0, 0, 0))], {})
    x, y, z = grid(.34, .1, .2); y = y-.05; model('link', (np.abs(np.hypot(x*.6, z)-.075) < .024)*(np.abs(y) < .03)*1, ['steel'])
    x, y, z = grid(.2, .55, .5); model('palmhand', ((np.abs(x) < .06) & ((np.hypot(y-.17, z) < .17) | ((y > .17) & (y < .5-np.abs(z)*.5) & ((z*9.5+.5) % 1 < .72) & (np.abs(z) < .19)) | ((np.abs(y-.2+z*.0) < .05) & (z > .1) & (z < .24))))*1, ['ki_a'])
    x, y, z = grid(.42, .34, .36); y = y-.17; a = (np.maximum(np.abs(y)*1.15, np.abs(z)) < .16) & (np.abs(x) < .19); a &= ~((x > .13) & ((z*11) % 1 < .16)); model('fisthand', np.where(a & (x > .12), 2, a*1), ['blunt_a', 'blunt_b'])
    q = lambda t, ax: [(k*t/3, (0, 0, 0), tuple(120*k*v for v in ax)) for k in range(4)]; one = [('p', '*', (0, 0, 0), (0, 0, 0))]
    for n, t, ax in (('spin', .4, (0, -1, 0)), ('roll', .7, (0, 0, -1)), ('drill', .4, (1, 0, 0))): rig('turn_'+n, one, dict(loop=(t, True, dict(p=q(t, ax)))))
    # A fireball: a hot core with flames streaming back.
    for e in ('fire', 'holy', 'night'):
        x, y, z = grid(.9, .5, .5); y = y-.25; w = .24*np.clip((x+.5)/.55, 0, 1)*(np.abs(np.sin(np.arctan2(y, z)*3+x*9))*.35+.65); r = np.hypot(y, z); h = np.hypot(np.hypot(x-.12, y), z)
        a = ((h < .24) | ((x < .12) & (r < w)))*1; a[(a == 1) & (x > .1+.05*np.sin(np.arctan2(y, z)*3))] = 2; model('comet_'+e, a, [e+'_a', e+'_b'])

def forms(model, rig):
    O = (0, 0, 0); pol = lambda r, d, y=0: (r*math.cos(math.radians(d)), y, r*math.sin(math.radians(d)))
    MAT = dict(blunt=['rock', 'rock2', 'blunt_a'], ice=['frost', 'ice_a', 'ice_b'], nature=['bark', 'leaf', 'nature_a'], fire=['soot', 'fire_a', 'fire_b'])
    for e in EL:
        g = [e+'_a', e+'_b']
        # wave: a crest running out from the middle to the reach, then into the ground
        x, y, z = grid(.12, .11, .42); model('crest_'+e, np.where(y < .11*np.clip((x+.06)/.09, .1, 1)*(1-np.abs(z)*1.6), 1+(x > .015), 0), g)
        N = 14; rig('wave', [(f'p{i}', '*', O, (0, .05, 0)) for i in range(N)], dict(go=(.5, False, {f'p{i}': [(0, pol(.12, i*360/N), (0, -i*360/N, 0), 'smooth'), (.28, pol(.92, i*360/N), (0, -i*360/N, 0)), (.42, pol(.94, i*360/N), (0, -i*360/N, 0)), (.5, pol(.94, i*360/N, -.2), (0, -i*360/N, 0))] for i in range(N)})))
        # nova: rays shooting out over the floor
        x, y, z = grid(.55, .06, .12); model('ray_'+e, np.where((np.abs(z) < .06*np.clip((.275-x)/.4, 0, 1)) & (y < .05), 1+(np.abs(z) < .02), 0), g)
        N = 12; rig('nova', [(f'p{i}', '*', O, (0, .04, 0)) for i in range(N)]+[('c', '*', O, (0, .2, 0))], dict(go=(.45, False, {**{f'p{i}': [(0, pol(.1, i*360/N), (0, -i*360/N, 0), 'smooth'), (.2, pol(.72, i*360/N), (0, -i*360/N, 0)), (.35, pol(.72, i*360/N), (0, -i*360/N, 0)), (.45, pol(.72, i*360/N, -.2), (0, -i*360/N, 0))] for i in range(N)}, 'c': [(0, O, O), (.12, (0, .2, 0), (0, 90, 0)), (.3, (0, -.6, 0), (0, 180, 0))]})))
        # blades: three crescents round the caster, out to the reach
        x, y, z = grid(1.0, .05, 1.0); r = np.hypot(x+.5, z+.5); t = np.arctan2(z+.5, x+.5); a = (r < 1) & (r > .62+.36*np.clip(t/1.5, 0, 1)) & (t > .05) & (t < 1.52); c = model('blade_'+e, np.where(a & (r > .93), 2, a*1), g); mid = (.5+c[0], 0, .5+c[2])
        rig('spin', [('h', '*', (0, -9, 0), O)]+[(f'p{i}', '*', (0, 9, 0), mid, 'h') for i in range(3)],
            {n: (.36, lo, dict(h=[(k*.12, (0, 0, 0), (0, 120*k, 0)) for k in range(4)], **{f'p{i}': [(0, (0, .32+.1*i, 0), (0, 120*i, 0)), (.36, (0, .32+.1*i, 0), (0, 120*i, 0))] for i in range(3)})) for n, lo in (('loop', True),)})
        # arc: one sweep of a blade across the front; lance: a thrust to the reach
        c = model('cut_'+e, np.where((r < 1) & (r > .7+.27*((t-.65)/.36)**2) & (t > .3) & (t < 1.0), 1+(r > .9), 0), g); mid = (.5+c[0], 0, .5+c[2]); rig('arc', [('p', '*', O, mid)], {n: (.3, False, dict(p=[(q, (0, h, 0), (tilt, (37+w*u) if not tilt else -(37+w*u), 0)) for q, h, u in ((0, .45, 1), (.03, .45, .9), (.12, .45, -.8), (.2, .42, -1), (.3, -.5, -1))])) for n, w, tilt in (('go', 14, 0), ('back', 14, 180), ('wide', 58, 0), ('wideback', 58, 180))})
        rig('lance', [('p', '*', O, O)], dict(go=(.32, False, dict(p=[(0, (-.1, .28, 0), O, 'smooth'), (.09, (.45, .28, 0), O), (.2, (.45, .28, 0), O), (.32, (.2, -.4, 0), O)]))))
        # pillar: light falls from the sky onto the spot
        x, y, z = grid(.07, 1.9, .3); model('slat_'+e, np.where(y < 1.9*(.72+.28*np.cos(z*40)), 1+(np.abs(z) < .05), 0), g)
        N = 9; rig('pillar', [(f'p{i}', '*', O, (0, .95, 0)) for i in range(N)], dict(go=(.8, False, {f'p{i}': [(0, pol(.9, i*40, 6), (0, -i*40, 0)), (.1+.012*i, pol(.9, i*40), (0, -i*40, 0)), (.45, pol(.86, i*40+25), (0, -i*40-25, 0)), (.8, pol(.5, i*40+60, -2.1), (0, -i*40-60, 0))] for i in range(N)})))
        # bolt from the sky
        x, y, z = grid(.7, 1.95, .16); c = .22*(np.abs(((y*1.55) % 1)-.5)*4-1)*np.clip(1.3-y/2, .3, 1); a = (np.abs(x-c) < .075) & (np.abs(z) < .05); model('zap_'+e, np.where(a, 1+(np.abs(x-c) < .035), 0), g)
        rig('zap', [('p', '*', O, (0, .97, 0)), ('q', '*', O, (0, 2.9, 0))], dict(go=(.4, False, dict(p=[(0, (0, 4, 0), O, 'linear'), (.04, O, O, 'step'), (.12, O, (0, 100, 0), 'step'), (.2, O, (0, 200, 0), 'step'), (.3, (0, -5, 0), (0, 200, 0))], q=[(0, (0, 4, 0), O, 'linear'), (.04, O, (0, 180, 0), 'step'), (.12, O, (0, 280, 0), 'step'), (.2, O, (0, 20, 0), 'step'), (.3, (0, -5, 0), (0, 20, 0))]))))
    # spikes: rock, ice, thorns or fire bursting out of the floor up to the reach
    for e, mm in MAT.items():
        x, y, z = grid(.3, .62, .3); w = .15*(1-y/.62)*(1 if e != 'nature' else .7)+.01; cx = .05*np.sin(y*9) if e in ('nature', 'fire') else 0; r = np.maximum(np.abs(x-cx), np.abs(z))*.6+np.hypot(x-cx, z)*.45
        model('spike_'+e, np.where(r < w, np.where(y > .42, 3, 1+((x*31+y*17+z*23) % 1 > .6)), 0), mm)
        N = 15; pl = [(0 if i < 1 else .45 if i < 6 else .86, (i-1)*72+20 if i < 6 else (i-6)*40) for i in range(N)]; lean = lambda i: 0 if i < 1 else 14 if i < 6 else 26
        rot = lambda i: (0, -pl[i][1], -lean(i)); up = lambda i: .02+.1*pl[i][0]; k = lambda i: 1 if i % 2 else .7
        tr = lambda *t: {f'p{i}': [q(i) for q in t] for i in range(N)}
        rig('spikes', [(f'p{i}', '*', O, (0, .3, 0)) for i in range(N)], dict(
            go=(1.2, False, tr(lambda i: (0, pol(pl[i][0]*.9, pl[i][1], -.7), rot(i)), lambda i: (up(i), pol(pl[i][0]*.9, pl[i][1], -.7), rot(i)), lambda i: (up(i)+.07, pol(pl[i][0]*.9, pl[i][1], -.3+.25*k(i)), rot(i)), lambda i: (.8, pol(pl[i][0]*.9, pl[i][1], -.32+.25*k(i)), rot(i)), lambda i: (1.15, pol(pl[i][0]*.9, pl[i][1], -.75), rot(i)))),
            loop=(2, True, tr(lambda i: (0, pol(pl[i][0]*.9, pl[i][1], -.34+.2*k(i)), rot(i), 'smooth'), lambda i: (1, pol(pl[i][0]*.9, pl[i][1], -.28+.2*k(i)), rot(i), 'smooth'), lambda i: (2, pol(pl[i][0]*.9, pl[i][1], -.34+.2*k(i)), rot(i))))))
    # flames that go on burning, over the whole circle; a row of them for walls, lanes and rings of fire
    for e in ('fire', 'holy', 'arcane', 'ice', 'nature', 'night', 'sacred'):
        x, y, z = grid(.36, .52, .3); w = .125*np.clip(y/.1+.35, 0, 1)*(1-y/.52)**.75; c = .05*np.sin(y*11)*(y/.3); a = np.maximum(np.abs(x-c), np.abs(z))*.5+np.hypot(x-c, z)*.55 < w; model('tongue_'+e, np.where(a, 1+(y < .17+.05*np.sin(x*40+z*25)), 0), [e+'_a', e+'_b'])
        pts = [(0, 0)]+[(.42, i*72) for i in range(5)]+[(.84, i*40+15) for i in range(9)]
        loop = lambda P: (.6, True, {f'p{i}': [(k*.15, (q[0], -.02-.12*(.5+.5*math.sin(i*2.3+k*math.pi/2)), q[2]), (0, i*70+k*90, 0)) for k in range(5)] for i, q in enumerate(P)})
        P = [pol(r*.95, d) for r, d in pts]; rig('flames', [(f'p{i}', '*', O, (0, .25, 0)) for i in range(len(P))], dict(loop=loop(P)))
        P = [(0, 0, -.8+.4*i) for i in range(5)]; rig('fireline', [(f'p{i}', '*', O, (0, .25, 0)) for i in range(5)], dict(loop=loop(P)))
        # breath: tongues streaming through a cone, 0.4 as wide as it is long
        pts = [(i % 5, ((i*7) % 5-2)/2.4) for i in range(15)]; tr = {}
        for i, (s, w) in enumerate(pts):
            t0 = s*.1; q = lambda f: (max(.04, f)*.94, .02+.1*f, w*.4*(.25+.75*f)); ph = [((k*.1+t0) % .5)/.5 for k in range(6)]; ks = []
            for k in range(6):
                f = ph[k]
                if k and f < ph[k-1]: ks += [(k*.1-.002, q(1), (0, 0, -80)), (k*.1-.001, q(0), (0, 0, -80))] if f > 0 else [(k*.1-.001, q(1), (0, 0, -80))]
                ks.append((k*.1, q(f), (0, 0, -80)))
            tr[f'p{i}'] = ks
        rig('breath', [(f'p{i}', '*', O, (0, 0, 0)) for i in range(15)], dict(loop=(.5, True, tr)))
    # rain: arrows, blades of light, ice or rocks coming down all over the circle, again and again
    pts = [(.9*math.sqrt((i+.5)/14), i*137.5) for i in range(14)]
    P = [pol(r, d) for r, d in pts]; tr = {}; turn = 0
    for i, p in enumerate(P):
        t = .04*((i*5) % 14); up = (p[0]-.5, 5, p[2]); dn = (p[0], .22, p[2]); tr[f'p{i}'] = [(0, up, (0, 0, turn)), (t, up, (0, 0, turn)), (t+.14, dn, (0, 0, turn)), (.86, dn, (0, 0, turn)), (.96, (p[0], -1.2, p[2]), (0, 0, turn)), (1, (p[0], -1.2, p[2]), (0, 0, turn), 'step')]
    rig('rain', [(f'p{i}', '*', O, O) for i in range(14)], dict(go=(1, False, tr), loop=(1, True, tr)))
    # one big thing falling: a rock, a star, a hammer head, a bell of light
    rig('meteor', [('p', '*', O, O)], dict(go=(.75, False, dict(p=[(0, (-2.4, 6.5, 0), (0, 0, 60)), (.3, (0, .25, 0), O), (.55, (0, .15, 0), O), (.75, (0, -1.4, 0), O)]))))
    x, y, z = grid(.9, .5, .56); y = y-.25; a = (np.abs(x) < .42) & (np.maximum(np.abs(y), np.abs(z)) < .24) & (np.abs(y)+np.abs(z) < .38); a &= ~(np.abs(np.abs(x)-.28) < .03) | (np.maximum(np.abs(y), np.abs(z)) < .2)
    for e in ('blunt', 'holy', 'nature', 'fire', 'saffron', 'rage'):
        model('hammer_'+e, np.where(a & (np.abs(x) > .3), 2, a*1), [e+'_a', e+'_b'], 4)
        rig('slam', [('p', '*', O, O)], dict(go=(.45, False, dict(p=[(0, (-.2, 1.9, 0), (0, 0, 130), 'smooth'), (.08, (0, .26, 0), (0, 0, 90)), (.28, (0, .24, 0), (0, 0, 90)), (.45, (0, -.7, 0), (0, 0, 90))]))))
    rig('punch', [('p', '*', O, O)], dict(go=(.35, False, dict(p=[(0, (-.6, 1, 0), O, 'smooth'), (.07, (0, 1, 0), O), (.22, (.04, 1, 0), O), (.35, (-.5, -.6, 0), O)]))))
    # tornado: rings turning on each other
    for e in ('nature', 'slash', 'ice', 'fire', 'night'):
        for k in range(5):
            x, y, z = grid(1.0, .17, 1.0); r = np.hypot(x, z); t = np.arctan2(z, x); R = .14+.075*k; model(f'whirl{k}_{e}', np.where((np.abs(r-R-.03*y) < .04) & ((t*(2+k % 2)+y*9) % 3.14 < 2.1), 1+(y > .12), 0), [e+'_a', e+'_b'])
        rig('tornado', [(f'p{k}', '*', (0, .1+.21*k, 0), O) for k in range(5)], dict(loop=(.6, True, {f'p{k}': [(j*.2, (.06*math.sin(k+j*2.09), 0, .06*math.cos(k+j*2.09)), (0, 120*j*(1 if k % 2 else 2), 0)) for j in range(4)] for k in range(5)})))
    # vortex: the pull of a black hole; rune and clock floors turn
    x, y, z = grid(.7, .7, .7); y = y-.35; r = np.hypot(np.hypot(x, y), z); model('hole', np.where(r < .17, 1, ((r < .21) & (np.abs(y) < .025))*2), ['void', 'arcane_b'])
    turn = lambda s, d=1: [(k*s/4, O, (0, 90*k*d, 0)) for k in range(5)]
    x, y, z = grid(.22, .03, .03); model('streak', (np.abs(z) < .015)*1, ['arcane_b'])
    N = 8; suck = {f'p{i}': [(0, pol(.95*(1-i/N), i*45, .3*i/N), (0, -i*45, 0)), ((1-i/N)*.8-.001, pol(.05, i*45+130*(1-i/N), .4), (0, -i*45, 0)), ((1-i/N)*.8, pol(.95, i*45+130*(1-i/N)-130, 0), (0, -i*45, 0)), (.8, pol(.95*(1-i/N)+.001, i*45, .3*i/N), (0, -i*45, 0))] for i in range(N)}
    rig('vortex', [('h', 'hole', O, (0, .3, 0)), ('f', 'z_void', O, (0, .02, 0))]+[(f'p{i}', 'streak', O, (0, .06, 0)) for i in range(N)], dict(loop=(.8, True, dict(f=turn(.8), **suck))))
    for e in ('arcane', 'holy', 'sacred', 'ice', 'ki', 'night', 'lightning', 'saffron', 'pierce'):
        rig('rune', [('f', '*', O, (0, .02, 0))], dict(loop=(8, True, dict(f=turn(8, 1 if e != 'holy' else -1)))))
    x, y, z = grid(.8, .05, .07); model('hand', (np.abs(z) < .035*np.clip((.42-x)*2, 0, 1))*1, ['holy_b'])
    rig('clock', [('f', 'z_clock', O, (0, .02, 0)), ('a', 'hand', O, (.4, .08, 0)), ('b', 'hand', O, (.25, .12, 0))], dict(loop=(4, True, dict(a=turn(4, 1), b=[(k, O, (0, 60*k*0+22.5*k, 0)) for k in range(5)]))))
    # stars over a stunned head, a bubble of shards for a ward, a halo
    rig('stars', [(f'p{i}', 'star', O, pol(.34, i*120)) for i in range(3)], dict(loop=(1.2, True, {f'p{i}': [(k*.3, (0, .04*(k % 2), 0), (0, 90*k, 0)) for k in range(5)] for i in range(3)})))
    for e in ('holy', 'arcane', 'stun', 'ice', 'nature'):
        x, y, z = grid(.06, .5, .34); mm = [e+'_a', e+'_b'] if e != 'stun' else ['stun', 'white']; q = np.abs(z)/.17+np.abs(y-.25)/.25; model('ward_'+e, np.where((q < 1) & (q > .72), 1, ((q < .3)*2)), mm)
        rig('ward', [(f'p{i}', '*', O, (.85, 1, 0)) for i in range(6)], dict(loop=(2, True, {f'p{i}': [(k*.5, (0, .1*((i+k) % 2), 0), (0, 60*i+90*k, 0)) for k in range(5)] for i in range(6)})))
    x, y, z = grid(.62, .05, .62); model('halo', (np.abs(np.hypot(x, z)-.27) < .035)*1, ['holy_b'])

def beasts(model, rig):
    """Familiars and shades: small spirits, each built round one body so it reads from above."""
    def body(n, mats, f, size=(1.2, .9, .9)):
        x, y, z = grid(*size); a = np.zeros(x.shape, int); f(a, x, y, z); model('pet_'+n, a, mats)
    el = lambda x, y, z, c, r: ((x-c[0])/r[0])**2+((y-c[1])/r[1])**2+((np.abs(z) if c[2] else z)-c[2])**2/r[2]**2 < 1
    def four(a, x, y, z, s=1, ear=.1, tail=1, bulk=1):
        a[el(x, y, z, (0, .42*s, 0), (.36*s, .17*s*bulk, .15*s*bulk))] = 1; a[el(x, y, z, (.4*s, .58*s, 0), (.17*s, .14*s, .13*s))] = 1; a[el(x, y, z, (.55*s, .53*s, 0), (.1*s, .06*s, .06*s))] = 1
        for q in (.24, -.24): a[(np.abs(x-q*s) < .05*s*bulk) & (np.abs(np.abs(z)-.1*s*bulk) < .045*s) & (y < .42*s)] = 1
        a[(np.abs(x-.36*s) < .04*s) & (np.abs(np.abs(z)-.08*s) < .03*s) & (y > .6*s) & (y < .6*s+.1+ear*s)] = 1
        if tail: a[line(x, y, (-.32*s, .45*s), (-.55*s, .5*s+.16*s*tail), .045*s) & (np.abs(z) < .045*s)] = 1
        a[(a == 1) & (y > .5*s+.1*s*bulk) & (x < .3*s)] = 2; a[(np.abs(x-.52*s) < .03*s) & (np.abs(np.abs(z)-.06*s) < .025*s) & (np.abs(y-.62*s) < .03*s)] = 3
    body('wolf', ['ice_a', 'ice_b', 'fire_b'], lambda a, x, y, z: four(a, x, y, z)); body('cat', ['night_a', 'night_b', 'poison'], lambda a, x, y, z: four(a, x, y, z, .72, .12, 2.4))
    body('bear', ['blunt_a', 'blunt_b', 'fire_b'], lambda a, x, y, z: four(a, x, y, z, 1.05, .02, 0, 1.6), (1.4, 1, 1)); body('beast', ['nature_a', 'nature_b', 'white'], lambda a, x, y, z: four(a, x, y, z, 1, .22, .6, 1.3))
    def bird(a, x, y, z, w=.55):
        a[el(x, y, z, (0, .3, 0), (.26, .13, .12))] = 1; a[el(x, y, z, (.22, .4, 0), (.11, .11, .11))] = 1; a[(np.abs(y-.34) < .025) & (np.abs(z) < w) & (x < .16-np.abs(z)*.3) & (x > -.16-np.abs(z)*.1)] = 2; a[(x < -.2) & (x > -.42) & (np.abs(y-.29) < .025) & (np.abs(z) < .1)] = 2
        a[(np.abs(x-.32) < .05) & (np.abs(z) < .02) & (np.abs(y-.38) < .03)] = 3; a[(np.abs(x-.3) < .03) & (np.abs(np.abs(z)-.05) < .02) & (np.abs(y-.44) < .02)] = 3
    body('owl', ['arcane_a', 'arcane_b', 'stun'], bird, (1, .6, 1.2)); body('raven', ['ink', 'night_a', 'rage_a'], bird, (1, .6, 1.2))
    def serpent(a, x, y, z): c = .16*np.sin(x*9); a[(np.hypot(y-.12-np.clip(x-.2, 0, 1)*.5, z-c) < .075) & (np.abs(x) < .52)] = 1; a[(a == 1) & (y > .15+np.clip(x-.2, 0, 1)*.5)] = 2; a[(a > 0) & (x > .44) & (y > .3)] = 3
    body('serpent', ['nature_a', 'nature_b', 'rage_a'], serpent)
    def dragon(a, x, y, z): four(a, x, y, z, .85, .1, .4, 1.1); a[(np.abs(y-.52) < .025) & (np.abs(z) < .55) & (np.abs(z) > .06) & (np.abs(x+.05) < .22-np.abs(z)*.2)] = 2
    body('dragon', ['fire_a', 'fire_b', 'white'], dragon, (1.2, .9, 1.2))
    def tome(a, x, y, z): a[(np.abs(x) < .24) & (np.abs(z) < .32) & (np.abs(y-.2-np.abs(z)*.35) < .035)] = 1; a[(np.abs(x) < .21) & (np.abs(z) < .29) & (y > .23+np.abs(z)*.35) & (y < .28+np.abs(z)*.35)] = 2; a[(a == 2) & ((x*14) % 1 < .3) & (np.abs(np.abs(z)-.15) < .1) & (y > .26+np.abs(z)*.35)] = 3
    body('tome', ['blood', 'page', 'arcane_a'], tome, (.6, .5, .8))
    def wisp(a, x, y, z): a[np.hypot(np.hypot(x, y-.3), z) < .17] = 1; a[np.hypot(np.hypot(x, y-.3), z) < .1] = 2; a[(np.hypot(x+.08*np.sin(y*9), z) < .1*np.clip((.75-y)*2, 0, 1)) & (y > .3)] = 1
    body('wisp', ['arcane_a', 'arcane_b'], wisp, (.6, .8, .6))
    def shade(a, x, y, z): a[(np.maximum(np.abs(x)/.16, np.abs(z)/.27) < np.clip(.5+y*.45, 0, 1)) & (y < 1.3) & (y > .1)] = 1; a[np.hypot(np.hypot(x-.03, y-1.5), z) < .19] = 1; a[(np.abs(np.abs(z)-.07) < .025) & (np.abs(y-1.52) < .025) & (x > .1) & (np.hypot(np.hypot(x-.03, y-1.5), z) < .21)] = 2; a[(np.abs(np.abs(z)-.3) < .05) & (np.abs(x-.12*(1.3-y)) < .06) & (y < 1.25) & (y > .55)] = 1; a[line(x, y, (.3, .62), (.75, .8), .03) & (np.abs(np.abs(z)-.3) < .02)] = 2
    body('shade', ['ink', 'night_b'], shade, (1.6, 1.8, .9))
    b = lambda t, h, a: [(0, (0, 0, 0), (0, 0, -a), 'smooth'), (t/2, (0, h, 0), (0, 0, a), 'smooth'), (t, (0, 0, 0), (0, 0, -a))]
    rig('bob', [('p', '*', (0, 0, 0), (0, 0, 0))], dict(loop=(1, True, dict(p=b(1, .1, 3))), run=(.36, True, dict(p=b(.36, .09, 9)))))

def particles(m):
    def save(n, **k): m.call('effect_save', dict(name='kf_'+n, effect=k))
    for e in EL:
        f = [f'fx_{e}_b', f'fx_{e}_a']; fall = -7 if e in ('blunt', 'slash', 'pierce', 'rage', 'nature') else 1.5 if e in ('fire', 'holy', 'sacred', 'ki') else -1
        x = dict(blunt=['fx_rock', 'fx_dust'], nature=['fx_leaf'], rage=['fx_blood'], fire=['fx_soot'], ice=['fx_frost']).get(e, [])
        for r, (b, sp, s, l) in enumerate(((7, 3, .08, .3), (11, 4, .1, .36), (18, 5.5, .13, .45), (28, 7, .17, .6), (42, 9, .22, .8)), 1): save(f'hit{r}_{e}', burst=b, life=[l*.5, l], speed=[sp*.35, sp], spread=180, gravity=fall, drag=3, size=[s, .02], materials=f+x)
        save('trail_'+e, burst=3, life=[.15, .35], speed=[.1, .5], spread=180, radius=.06, gravity=0, drag=2, size=[.1, .02], materials=f)
        save('mote_'+e, burst=5, life=[.5, 1], speed=[.4, 1.2], spread=20, radius=.55, gravity=.8, drag=.6, size=[.065, .015], materials=f)
        save('zone_'+e, burst=12, life=[.5, 1.1], speed=[.4, 1.4], spread=25, radius=1.4, gravity=.8 if fall > -2 else 0, drag=.7, size=[.09, .02], materials=f+x)
        save('gather_'+e, burst=14, life=[.3, .5], speed=[.6, 1.6], spread=60, radius=1, gravity=2, drag=1, size=[.08, .02], materials=f)
    save('dust', burst=12, life=[.25, .6], speed=[.6, 2.2], spread=85, radius=.2, gravity=.3, drag=4, size=[.16, .03], materials=['fx_dust', 'fx_smoke'])
    save('dustbig', burst=36, life=[.4, 1], speed=[2, 6], spread=88, radius=.4, gravity=-1, drag=4, size=[.24, .04], materials=['fx_dust', 'fx_smoke', 'fx_rock2'])
    save('block', burst=14, life=[.12, .3], speed=[2.5, 6], spread=70, gravity=-9, drag=1.5, size=[.07, .01], materials=['fx_white', 'fx_stun', 'fx_steel'])
    save('heal', burst=14, life=[.6, 1.1], speed=[.8, 1.8], spread=12, radius=.5, gravity=.6, drag=.6, size=[.09, .02], materials=['fx_white', 'fx_ally'])
    save('level', burst=60, rate=60, duration=.6, life=[.7, 1.4], speed=[2, 5], spread=22, radius=.4, gravity=-1, drag=1, size=[.13, .02], materials=['fx_holy_b', 'fx_holy_a', 'fx_white'])
    save('ko', burst=26, life=[.5, 1.2], speed=[.6, 2.4], spread=70, radius=.4, gravity=1.2, drag=2, size=[.2, .04], materials=['fx_ink', 'fx_smoke'])
