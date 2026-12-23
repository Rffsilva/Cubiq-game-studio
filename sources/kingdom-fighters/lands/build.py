"""The six Open World lands and their gods' arenas: python3 ../build.py PROJECT lands. Env LANDS="1 3 a2" builds only some (a = arena), LANDS=none none: only colours, motes, chests and the pictures of the maps."""
import multiprocessing, os, queue, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'lib')]
import numpy as np
import layout, mats, paint, props
from canvas import MATS, AIR, V
def project_of(m): return m.call('project_info')['root']
def names(): 
    n = ['keep']*256; n[AIR] = 'air'
    for k, v in MATS.items(): n[v['id']] = k
    return n
def materials(m):
    have = {q['name']: q for q in m.call('material_list')['materials'] if q.get('project')}
    for n, v in MATS.items():
        h = have.get(n)
        if h and h['color'].lower() == v['color'].lower() and abs(h.get('emission', 0)-v['emission']) < .01: continue
        m.call('material_define', dict(name=n, color=v['color'], roughness=v['roughness'], emission=v['emission'], variation=v['variation'], metal=v['metal'], liquid=v['liquid'], **(dict(strands=mats.STRANDS[n]) if n in mats.STRANDS else {})))
def painted(w, folder, q):
    """Paints one land (or arena) in a process of its own; the queue holds few columns, so the disk does not fill."""
    i = int(w[-1])-1; n = 0
    for A, x, y, z in paint.tiles(paint.arena(i) if w[0] == 'a' else layout.land(i)):
        if A.any(): f = f'lands_{w}_{n}.npy'; np.save(os.path.join(folder, f), A); q.put((f, x, y, z)); n += 1
    q.put(None)
def world(m, root, which):
    d = os.path.join(root, 'assets/import'); os.makedirs(d, exist_ok=True); nm = names(); m.call('world_open', name='kingdom'); fork = multiprocessing.get_context('fork'); ahead = []; todo = list(which)
    while todo or ahead:
        while todo and len(ahead) < 3: w = todo.pop(0); q = fork.Queue(6); p = fork.Process(target=painted, args=(w, d, q), daemon=True); p.start(); ahead.append((w, q, p))
        w, q, p = ahead.pop(0); t = time.time(); n = 0
        while True:
            try: c = q.get(timeout=5)
            except queue.Empty:
                if p.is_alive(): continue
                raise RuntimeError(f'painting {w} failed')
            if c is None: break
            f, x, y, z = c; m.call('voxels_import', dict(path='assets/import/'+f, materials=nm, at=[x, y, z], label=f'land {w} {x},{z}')); os.remove(os.path.join(d, f)); n += 1
        p.join(); print(f'  {layout.IDS[int(w[-1])-1]}{" arena" if w[0] == "a" else ""}: {n} columns, {time.time()-t:.0f} s', flush=True)
    os.listdir(d) or os.rmdir(d)
def motes(m):
    def save(n, mt, burst, life, speed, direction, gravity, size, radius=3): m.call('effect_save', dict(name='ld_'+n, effect=dict(burst=burst, life=life, speed=speed, direction=direction, spread=60, radius=radius, gravity=gravity, drag=.3, size=size, materials=['ld_'+q for q in mt])))
    save('fireflies', ['fire', 'green'], 3, [2, 3.5], [.2, .5], [0, .5, 0], 0, [.05, 0]); save('wisps', ['blue', 'white'], 2, [2.5, 4], [.15, .4], [0, .6, 0], 0, [.07, 0]); save('ash', ['bone_b', 'wa_mu1'], 4, [2, 3.5], [.6, 1.2], [1, .1, .2], .15, [.06, .03])
    save('spores', ['green', 'blue'], 4, [3, 4.5], [.15, .4], [0, 1, 0], 0, [.06, 0]); save('embers', ['ember', 'fire'], 5, [1.6, 3], [.5, 1.2], [.3, 1, 0], -.2, [.06, 0]); save('snow', ['white'], 9, [2, 3.5], [.8, 1.6], [.8, -1, .2], .1, [.06, .05], 6)
def build(m):
    root = project_of(m); materials(m); motes(m); prefabs(m, root); maps(m, root); world(m, root, [w for w in (os.environ.get('LANDS') or '1 2 3 4 5 6 a1 a2 a3 a4 a5 a6').split() if w != 'none'])
def picture(i, n=264):
    """A land from above, n x n material ids, north first: its ground with an ink line round what can be walked and the far wild dark. A piece of 88 goes on the screen at 2 pixels a cell."""
    L = layout.land(i); F = paint.Field(L, 100); M = props.L[L['id']]; ax = (np.arange(n)+.5)*200/n-100; X, Z = np.meshgrid(ax.astype(np.float32), ax.astype(np.float32)); d = F.at(F.d, X, Z); H = F.at(F.H, X, Z)
    a = paint.ground(L, F, X, Z, np.zeros_like(H), np.minimum(d, 0), np.zeros_like(H)); a = np.where((d < 0) & (F.at(F.road, X, Z) < 2.2), M.mu[1], a); wet = (d > .8) & (H < paint.WL[L['id']]) & paint.F_wet(F, X, Z); a = np.where(d > 0, np.where(d < 7, M.gr[2], mats.char[1]), a); a = np.where(wet, M.liq, a); return np.where((d > 0) & (d < 1.3), mats.black, a).astype(np.uint8)
def maps(m, root):
    """The pictures of the lands' maps, nine pieces each, flat and upright, with one cell of the neighbours round each: ui/land_maps.py lays them together."""
    f = os.path.join(root, 'assets/import/lands_m.npy'); os.makedirs(os.path.dirname(f), exist_ok=True)
    for i, name in enumerate(layout.IDS):
        a = np.pad(picture(i), 1, mode='edge')
        for k in range(9):
            q = a[k//3*88:k//3*88+90, k % 3*88:k % 3*88+90]; np.save(f, q[::-1].T[:, :, None].copy()); m.call('voxels_import', dict(path='assets/import/lands_m.npy', materials=names(), prefab=f'ld_map_{name}_{k+1}', overwrite=True))
    os.remove(f)
def prefabs(m, root):
    P = props; M = mats; d = os.path.join(root, 'assets/import'); os.makedirs(d, exist_ok=True); f = d+'/lands_p.npy'
    def chest(w, open_=False, band=M.iron):
        P.boards(w, (-.55, 0, -.36), (.55, .5, .36), M.wood, 0, 3); B = P.Brush((-.6, 0, -.42), (.6, 1.3, .42)); X, Y, Z = B.X, B.Y, B.Z
        if open_: B.box((-.46, .2, -.28), (.46, .6, .28), M.gold); B.paint((np.abs(X) < .55) & (Z < -.24) & (Z > -.4) & (Y > .5) & (Y < 1.05), M.wood[1])
        else: B.paint((np.abs(X) < .55) & (Y > .5) & (Z*Z+(Y-.5)**2*1.6 < .37**2), M.wood[0]); B.box((-.09, .4, .3), (.09, .6, .42), M.gold)
        B.paint((np.abs(np.abs(X)-.4) < .05) & (Y < (.5 if open_ else .8)) & ((np.abs(Z) > .33) | (Y > .48) & (Z*Z+(Y-.5)**2*1.6 > .33**2) & (Z*Z+(Y-.5)**2*1.6 < .41**2)), band); w.put(B.o, B.a)
    def flame(w, a, b): P.flames(w, 0, 1.5, a, b, 2); P.flames(w, .1, 1, b, a, 5)
    def portal(w, c): B = P.Brush((-1.75, 0, -.12), (1.75, 4.6, .12)); r = np.hypot(B.X, (B.Y-2.2)*.75); n = P.noise2(B.X+r, B.Y, .5, 3); B.paint((r < 1.7) & (np.sin(r*5+np.arctan2(B.Y-2.2, B.X)*3)+n > .1), c); B.paint((r < 1.72) & (B.a == 0) & (n > .3), M.black); w.put(B.o, B.a)
    def bars(w): [P.bar(w, (x, 0, 0), (x, 4.1, 0), .09, M.iron_b) for x in np.arange(-1.6, 1.7, .4)]; [P.bar(w, (-1.75, y, .06), (1.75, y, .06), .08, M.iron) for y in (.8, 2.2, 3.5)]; P.skull(w, 0, 2.2, .1, .34)
    todo = dict(ld_chest=(chest,), ld_chest_open=(chest, True), ld_chest_boss=(chest, False, M.gold), ld_chest_boss_open=(chest, True, M.gold), ld_bars=(bars,), ld_hard_banner=(P.banner, M.red, M.black, 4.6, 2, 2), ld_lantern=(P.urn, [M.iron_b, M.iron, M.iron], M.fire),
        ld_portal_goblin=(portal, M.gold), ld_portal_skeleton=(portal, M.blue), ld_portal_orc=(portal, M.ember), ld_portal_troll=(portal, M.green), ld_portal_demon=(portal, M.fire), ld_portal_dragonkin=(portal, M.white),
        ld_flame_1=(flame, M.ember, M.red), ld_flame_2=(flame, M.fire, M.ember), ld_flame_3=(flame, M.green, M.teal), ld_flame_4=(flame, M.blue, M.white))
    for n, a in todo.items():
        A, o = props.piece(*a); q = np.zeros((2*max(-o[0], o[0]+A.shape[0]), A.shape[1], 2*max(-o[2], o[2]+A.shape[2])), np.uint8); s = (q.shape[0]//2+o[0], q.shape[2]//2+o[2]); q[s[0]:s[0]+A.shape[0], :, s[1]:s[1]+A.shape[2]] = A; np.save(f, q)
        m.call('voxels_import', dict(path='assets/import/lands_p.npy', materials=names(), prefab=n, overwrite=True))
    os.remove(f)
