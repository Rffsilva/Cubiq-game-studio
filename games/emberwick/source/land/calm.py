"""Voxels nobody can see become one plain colour: rock deeper than three voxels has no need of
its own grain, and the island gets 20 times smaller. Columns come from island.py."""
import numpy as np
def calm(a, open_ids, sides=None):
    # sides: what is solid in 3 voxels of the next columns, {(axis, end): [3, y, z] or [x, y, 3]}
    # a: [x, y, z] numbers; open_ids: numbers that let you see through (keep, air, water, glass)
    top = int(a.max())+1; see = np.zeros(max(top, max(open_ids)+1), bool); see[list(open_ids)] = True
    solid = ~see[a]; deep = np.zeros((a.shape[0]+6, a.shape[1], a.shape[2]+6), bool); deep[3:-3, :, 3:-3] = solid
    for (ax, end), w in (sides or {}).items():
        deep[((slice(None, 3), slice(-3, None))[end], slice(None), slice(3, -3)) if ax == 0 else (slice(3, -3), slice(None), (slice(None, 3), slice(-3, None))[end])] = w
    deep[:3, :, :3] = deep[:3, :, -3:] = deep[-3:, :, :3] = deep[-3:, :, -3:] = True
    for _ in range(3):
        d = deep.copy()
        for ax in range(3):
            f = [slice(None)]*3; b = [slice(None)]*3; f[ax] = slice(1, None); b[ax] = slice(None, -1); f, b = tuple(f), tuple(b)
            d[f] &= deep[b]; d[b] &= deep[f]
        deep = d
    deep = deep[3:-3, :, 3:-3]; out = a.copy(); B = 32
    for x in range(0, a.shape[0], B):
        for y in range(0, a.shape[1], B):
            for z in range(0, a.shape[2], B):
                s = (slice(x, x+B), slice(y, y+B), slice(z, z+B)); w = deep[s]
                if w.any(): v = out[s]; v[w] = np.bincount(a[s][w]).argmax()
    return out
