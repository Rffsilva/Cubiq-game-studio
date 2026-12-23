"""Builds the castle: the courtyard's ground and walls into world `kingdom`, and the pieces that change with the Kingdom as models.
  python3 build.py PROJECT [yard|stages]   on a copy; the game's own build.py calls build(m)."""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE+'/../lib']
import numpy as np
import layout, yard, stages
from canvas import MATS, AIR, V, CX, CY, CZ
DEEP = 2.5
def names(m):
    """Defines the materials; gives the table from the painters' numbers to the import's list."""
    have = {q['name']: q for q in m.call('material_list')['materials'] if q.get('project')}; out = ['keep', 'air']; t = np.zeros(256, np.uint16); t[AIR] = 1
    for n, v in MATS.items():
        t[v['id']] = len(out); out.append(n); h = have.get(n)
        if n == 'water' or h and h['color'] == v['color'] and abs(h.get('emission', 0)-v['emission']) < .01: continue
        m.call('material_define', dict(name=n, color=v['color'], roughness=v['roughness'], emission=v['emission'], variation=v['variation'], metal=v['metal'], liquid=v['liquid']))
    return out, t
def yard_in(m, root, out, t):
    w = yard.paint_all(); f = root+'/assets/import/castle.npy'; d = int(DEEP/V); Y = (np.arange(d)-d+.5)*V
    for i in range(-7, 7):
        for k in range(-7, 7):
            X = (np.arange(CX)+i*CX+.5)*V; Z = (np.arange(CZ)+k*CZ+.5)*V; X, Z = np.meshgrid(X.astype(np.float32), Z.astype(np.float32), indexing='ij'); top, cut = yard.ground(X, Z); here = (np.abs(X) < 110) & (np.abs(Z) < 110)
            js = sorted(c[1] for c in w.c if c[0] == i and c[2] == k); lo = min(js+[-1]); hi = max(js+[-1]); lo = min(lo, -1)
            A = np.zeros((CX, (hi-lo+1)*CY, CZ), np.uint8); z0 = -lo*CY                 # row of y = 0
            g = np.where((Y > -.3)[None, :, None], top[:, None, :], yard.earth_b); bed = cut[:, None, :]; y = Y[None, :, None]
            g = np.where((bed < 0) & (y > bed), np.where(y < -.45, yard.water, AIR), g); g = np.where((bed < 0) & (y <= bed), yard.sand_b, g); A[:, z0-d:z0] = np.where(here[:, None, :], g, 0)
            for j in js: c = w.c[(i, j, k)]; q = c > 0; A[:, (j-lo)*CY:(j-lo+1)*CY][q] = c[q]
            A[~here[:, None, :].repeat(A.shape[1], 1)] = 0
            np.save(f, t[A]); m.call('voxels_import', dict(path='assets/import/castle.npy', materials=out, at=[i*16, lo*8, k*16], label=f'courtyard {i},{k}'))
def stages_in(m, root, out, t):
    f = root+'/assets/import/castle.npy'
    for n, a in stages.all():
        np.save(f, t[a]); m.call('voxels_import', dict(path='assets/import/castle.npy', materials=out, prefab=n))
def build(m, what=('yard', 'stages')):
    T = time.time(); layout.write() if hasattr(layout, 'write') else None; root = m.call('project_info')['root']; os.makedirs(root+'/assets/import', exist_ok=True); m.call('world_open', name='kingdom'); out, t = names(m)
    if 'yard' in what: yard_in(m, root, out, t); print(f'castle: courtyard {time.time()-T:.0f} s', flush=True)
    if 'stages' in what: stages_in(m, root, out, t); print(f'castle: pieces {time.time()-T:.0f} s', flush=True)
    os.remove(root+'/assets/import/castle.npy'); os.listdir(root+'/assets/import') or os.rmdir(root+'/assets/import')
if __name__ == '__main__':
    from mcp import Mcp
    m = Mcp(os.path.abspath(sys.argv[1])); build(m, sys.argv[2:] or ('yard', 'stages')); m.close()
