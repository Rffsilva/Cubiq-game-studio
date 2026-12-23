"""The dungeons' stones and props: prefabs dg_* and their materials."""
import os, sys, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE+'/../lib']
import kit, themes
def sizes():
    """A prefab is stored without its empty rim: dtheme_sizes.luau keeps where the rim was, so that a piece lands where it was drawn."""
    out = []
    for name, (a, detail) in kit.KIT.items():
        if detail != 1: continue
        lo, hi = [], []
        for i in range(3): q = np.flatnonzero((a > 1).any(axis=tuple(j for j in range(3) if j != i))); lo.append(int(q[0])); hi.append(int(q[-1])+1)
        W, H, D = a.shape; out.append(f'{name[3:]}={{{hi[0]-lo[0]},{hi[1]-lo[1]},{hi[2]-lo[2]},{(lo[0]+hi[0]-W)/2:g},{lo[1]},{(lo[2]+hi[2]-D)/2:g},{W},{D}}}')
    f = os.path.abspath(HERE+'/../../../games/kingdom-fighters/scripts/dtheme_sizes.luau')
    open(f, 'w').write('-- world: none\n-- Made by sources/kingdom-fighters/dungeon/build.py. Do not edit.\n-- piece = {width, height, depth, middle x, bottom, middle z (off the drawn box), drawn width, drawn depth}, voxels\nreturn {'+',\n'.join(out)+'}\n')
def build(m, only=None):
    if not kit.KIT: themes.make()
    proj = m.p.args[m.p.args.index('--project')+1]; os.makedirs(proj+'/assets/import', exist_ok=True)
    for d in kit.MATS.values(): m.call('material_define', d)
    for name, (a, detail) in kit.KIT.items():
        if only and not any(name.startswith('dg_'+o) for o in only): continue
        used = np.unique(a[a > 1]); lut = np.zeros(256, np.uint8); lut[used] = np.arange(1, len(used)+1); f = f'assets/import/{name}.npy'; np.save(f'{proj}/{f}', lut[a])
        m.call('voxels_import', dict(path=f, materials=['keep']+[kit.NAMES[u] for u in used], prefab=name, detail=detail, overwrite=True)); os.remove(f'{proj}/{f}')
    sizes()
    print(len(kit.KIT), 'prefabs,', len(kit.MATS), 'materials')
