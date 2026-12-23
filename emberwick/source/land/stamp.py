"""Puts painted layers into a Cubiq world.
  python3 stamp.py PROJECT WORLD x0 z0 x1 z1 layer.pkl [layer.pkl ...]   (metres; 'all' instead of the four numbers: the whole island)
Makes the world again from nothing: ground first, then each layer over it."""
import sys, os, time; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ground as G
from canvas import *
from mcp import Mcp
import shutil
def load(p):
    d = pickle.load(open(p, 'rb')); return d['mats'], d['chunks']
def main(project, world, area, layers, m=None):
    T = time.time(); mine = m is None; m = m or Mcp(project if os.path.exists(project+'/voxel.project.toml') else None)
    if mine and not os.path.exists(project+'/voxel.project.toml'): m.call('project_create', dict(path=project))
    base = dict(MATS); L = [load(p) for p in layers]; names = ['keep', 'air']; ix = {}; allm = {}
    for t in [base]+[l[0] for l in L]:
        for n, v in t.items():
            if n in allm and allm[n]['color'] != v['color']: print('WARNING: two colours for', n, allm[n]['color'], v['color'])
            allm.setdefault(n, v)
    have = {q['name']: q for q in m.call('material_list')['materials'] if q.get('project')}
    for n, v in allm.items():
        ix[n] = len(names); names.append(n)
        if n == 'water': continue
        h = have.get(n)
        if h and h['color'] == v['color'] and abs(h.get('emission', 0)-v['emission']) < .01 and bool(h.get('liquid')) == v['liquid']: continue
        m.call('material_define', dict(name=n, color=v['color'], roughness=v['roughness'], emission=v['emission'], variation=v['variation'], metal=v['metal'], liquid=v['liquid']))
    def table(t):
        o = np.zeros(256, np.uint16); o[AIR] = 1
        for n, v in t.items(): o[v['id']] = ix[n]
        return o
    tb = table(base); tl = [table(l[0]) for l in L]
    ws = m.call('world_list'); ws = [w['name'] for w in ws['worlds']]
    if world in ws:
        if len(ws) == 1: m.call('world_create', dict(name='spare', generator='empty'))
        else: m.call('world_open', dict(name=next(w for w in ws if w != world)))
        m.call('world_delete', dict(name=world))
    m.call('world_create', dict(name=world, generator='flat', params=dict(height=0, top='water', under='water'), make_default=True))
    x0, z0, x1, z1 = area; os.makedirs(project+'/assets/import', exist_ok=True); f = project+'/assets/import/piece.npy'; n = 0
    for i in range(int(np.floor(x0/16)), int(np.ceil(x1/16))):
        for k in range(int(np.floor(z0/16)), int(np.ceil(z1/16))):
            js = {c[1] for l in L for c in l[1] if c[0] == i and c[2] == k}|set(range(-2, 8)); col = {}
            for j in sorted(js):
                g = G.chunk(i, j, k); a = np.zeros((CX, CY, CZ), np.uint16) if g is None else tb[g]
                for (_, ch), t in zip(L, tl):
                    c = ch.get((i, j, k))
                    if c is not None: q = np.frombuffer(zlib.decompress(c), np.uint8).reshape(CX, CY, CZ); w = q > 0; a[w] = t[q[w]]
                if j < 0: a[a == 1] = 1
                if a.any(): col[j] = a
            if not col: continue
            lo, hi = min(col), max(col); A = np.concatenate([col.get(j, np.zeros((CX, CY, CZ), np.uint16)) for j in range(lo, hi+1)], axis=1)
            np.save(f, A); m.call('voxels_import', dict(path='assets/import/piece.npy', materials=names, at=[i*16, lo*8, k*16], label=f'land {i},{k}')); n += 1
            if n % 20 == 0: print(f'{n} columns, {time.time()-T:.0f} s', flush=True)
    shutil.rmtree(project+'/assets/import'); print(f'done: {n} columns, {time.time()-T:.0f} s')
    if mine: m.close()
if __name__ == '__main__':
    a = sys.argv[1:]; area = (-176, -176, 176, 176) if a[2] == 'all' else tuple(map(float, a[2:6])); main(os.path.abspath(a[0]), a[1], area, a[3:] if a[2] == 'all' else a[6:])
