"""Puts the whole island into the game's project.
  python3 island.py PROJECT [WORLD] [--only x0 z0 x1 z1] [--fresh]
Paints every 16 m column (ground, then each layer over it) in several processes, keeps the
finished columns in /tmp/ember-cols, and sends only the columns that changed since the last time.
The engine is started again every few columns, which keeps its memory small."""
import sys, os, time, json, shutil, hashlib, glob; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ground as G
from canvas import *
from mcp import Mcp
from calm import calm
from multiprocessing import Pool
LAYERS = 'nature village lowwick mine cliffs tower'.split(); HERE = os.path.dirname(os.path.abspath(__file__)); COLS = '/tmp/ember-cols'; os.makedirs(COLS, exist_ok=True)
BASE = dict(MATS); L = []; ix = {}; names = ['keep', 'air']; allm = {}; BATCH = 60
def setup():
    for f in LAYERS:
        d = pickle.load(open(f'{HERE}/../out/{f}.pkl', 'rb')); L.append((d['mats'], d['chunks']))
    for t in [BASE]+[l[0] for l in L]:
        for n, v in t.items():
            if n in allm and allm[n]['color'] != v['color']: print('two colours for', n, allm[n]['color'], v['color'])
            if n not in allm: allm[n] = v; ix[n] = len(names); names.append('night_water' if n == 'water' else n)
def table(t):
    o = np.zeros(256, np.uint16); o[AIR] = 1
    for n, v in t.items(): o[v['id']] = ix[n]
    return o
def key(i, k):
    h = hashlib.md5(json.dumps(names).encode()+open(G.__file__, 'rb').read()+open(HERE+'/terrain.py', 'rb').read())
    for _, ch in L:
        for j in range(-2, 9): h.update(ch.get((i, j, k), b'-'))
    return h.hexdigest()[:16]
def pack(f, a): open(f, 'wb').write(np.uint32(a.shape[1]).tobytes()+zlib.compress(a.tobytes(), 1))
def unpack(f): b = open(f, 'rb').read(); return np.frombuffer(zlib.decompress(b[4:]), np.uint16).reshape(CX, int(np.frombuffer(b[:4], np.uint32)[0]), CZ)
CALM = '/tmp/ember-calm'; os.makedirs(CALM, exist_ok=True)
def find(i, k): f = glob.glob(f'{COLS}/{i}_{k}_*.z'); return f[0] if f else None
def lowest(f): return int(f.rsplit('_', 1)[1][:-2])
def quiet(t):
    """The column with its unseen inside in one colour (calm.py), looking 3 voxels into its neighbours."""
    i, k, q = t; f = find(i, k)
    if not f: return
    near = {n: find(i+n[0], k+n[1]) for n in ((-1, 0), (1, 0), (0, -1), (0, 1))}; h = hashlib.md5(q.encode()+repr(sorted(os.path.basename(str(v)) for v in near.values())).encode()+open(HERE+'/calm.py', 'rb').read()).hexdigest()[:12]; g = f'{CALM}/{i}_{k}_{h}_{lowest(f)}.z'
    if os.path.exists(g): return
    for o in glob.glob(f'{CALM}/{i}_{k}_*'): os.remove(o)
    a = unpack(f); lo = lowest(f); opens = [0, 1]+[ix[n] for n, v in allm.items() if v['liquid'] or 'glass' in n]; see = np.zeros(len(names), bool); see[opens] = True; sides = {}
    for (dx, dz), n in near.items():
        ax = 0 if dx else 2; end = 1 if dx+dz > 0 else 0; w = np.ones((3, a.shape[1], CZ) if ax == 0 else (CX, a.shape[1], 3), bool)
        if n:
            b = unpack(n); cut = slice(0, 3) if end else slice(-3, None); b = ~see[b[cut] if ax == 0 else b[:, :, cut]]; off = (lowest(n)-lo)*CY; full = np.zeros_like(w); s0, s1 = max(0, off), min(w.shape[1], off+b.shape[1]); full[:, :max(0, off)] = True
            if s1 > s0: full[:, s0:s1] = b[:, s0-off:s1-off]
            w = full
        sides[(ax, end)] = w
    pack(g, calm(a, opens, sides))
def column(a):
    i, k, q = a; f = f'{COLS}/{i}_{k}_{q}'
    if glob.glob(f+'*'): return
    for o in glob.glob(f'{COLS}/{i}_{k}_*'): os.remove(o)
    tb = table(BASE); col = {}
    for j in range(-2, 9):
        g = G.chunk(i, j, k); a = np.zeros((CX, CY, CZ), np.uint16) if g is None else tb[g]
        for m, ch in L:
            c = ch.get((i, j, k))
            if c is not None: q = np.frombuffer(zlib.decompress(c), np.uint8).reshape(CX, CY, CZ); w = q > 0; a[w] = table(m)[q[w]]
        a[a == 0] = 1 if j >= 0 else 0
        col[j] = a if (a > 1).any() or (j < 0 and a.any()) else None
    js = [j for j in col if col[j] is not None]
    if not js: open(f+'.none', 'w'); return
    lo, hi = min(js), max(js); pack(f'{f}_{lo}.z', np.concatenate([col[j] if col[j] is not None else np.full((CX, CY, CZ), 1 if j >= 0 else 0, np.uint16) for j in range(lo, hi+1)], axis=1))
def main(project, world='isle', area=(-176, -176, 176, 176), fresh=False):
    T = time.time(); setup(); todo = [(i, k, key(i, k)) for i in range(int(np.floor(area[0]/16)), int(np.ceil(area[2]/16))) for k in range(int(np.floor(area[1]/16)), int(np.ceil(area[3]/16)))]; G.ground(0, 0)
    with Pool(3) as p:
        for n, _ in enumerate(p.imap_unordered(column, todo, 4)):
            if n % 60 == 59: print(f'painted {n+1} of {len(todo)}, {time.time()-T:.0f} s', flush=True)
        for n, _ in enumerate(p.imap_unordered(quiet, todo, 4)):
            if n % 60 == 59: print(f'calmed {n+1} of {len(todo)}, {time.time()-T:.0f} s', flush=True)
    S = project+'/.island.json'; done = {} if fresh or not os.path.exists(S) else json.load(open(S)); todo = [t for t in todo if done.get(f'{t[0]},{t[1]}') != t[2]]; print(len(todo), 'columns to send', flush=True); first = True; bad = 0; n = 0
    os.makedirs(project+'/assets/import', exist_ok=True); f = project+'/assets/import/piece.npy'
    while todo:
        m = None
        try:
            m = Mcp(project)
            if first:
                have = {q['name']: q for q in m.call('material_list')['materials'] if q.get('project')}
                for a, v in allm.items():
                    a = 'night_water' if a == 'water' else a; c = '#12384a' if a == 'night_water' else v['color']; h = have.get(a)
                    if h and h['color'] == c: continue
                    m.call('material_define', dict(name=a, color=c, roughness=v['roughness'], emission=v['emission'], variation=v['variation'], metal=v['metal'], liquid=v['liquid']))
                ws = [w['name'] for w in m.call('world_list')['worlds']]
                if world in ws and not done:
                    m.call('world_open', dict(name=next(w for w in ws if w != world))); m.call('world_delete', dict(name=world)); ws.remove(world)
                if world not in ws: m.call('world_create', dict(name=world, generator='flat', params=dict(height=0, top='night_water', under='night_water'), make_default=True))
                first = False
            m.call('world_open', dict(name=world)); sent = []
            for i, k, q in todo[:BATCH]:
                p = glob.glob(f'{CALM}/{i}_{k}_*.z')
                if p: np.save(f, unpack(p[0])); m.call('voxels_import', dict(path='assets/import/piece.npy', materials=names, at=[i*16, int(p[0].rsplit('_', 1)[1][:-2])*8, k*16], label=f'land {i},{k}')); n += 1
                sent.append((i, k, q))
            m.close(); todo = todo[BATCH:]; bad = 0
            for i, k, q in sent: done[f'{i},{k}'] = q
            json.dump(done, open(S, 'w')); print(f'{n} sent, {len(todo)} left, {time.time()-T:.0f} s', flush=True)
        except (BrokenPipeError, SystemExit) as e:
            bad += 1; print('engine lost, again', str(e)[-300:], flush=True)
            try: m.slot.close(); m.p.kill()
            except Exception: pass
            if bad > 5: raise
            time.sleep(5)
    shutil.rmtree(project+'/assets/import'); print(f'done: {n} columns, {time.time()-T:.0f} s')
if __name__ == '__main__':
    a = sys.argv[1:]; fresh = '--fresh' in a; a = [q for q in a if q != '--fresh']; area = (-176, -176, 176, 176)
    if '--only' in a: i = a.index('--only'); area = tuple(map(float, a[i+1:i+5])); del a[i:i+5]
    main(os.path.abspath(a[0]), a[1] if len(a) > 1 else 'isle', area, fresh)
