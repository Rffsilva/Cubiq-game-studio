"""The house and garden into the project's world:  python3 build.py PROJECT"""
import sys, os, json, tempfile, subprocess, shutil
import numpy as np; H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H+'/../lib')
from mcp import Mcp
LIGHT = dict(time=10, sun_heading=0, sun_height=44, sun_strength=1.2, ambient=1.15, exposure=1.25, fog_m=100000, bloom=.3, saturation=1.05, contrast=1.02, warmth=.1, vignette=.2, room_light=1, wind=.6, fog_sun=0)
TREE = 'model garden_tree "a round garden tree"\nstyle painted\ncolor bark #6b4c35\ncolor leaves #6f9a45 to=#8fb457 along=up\npart main is=tree height=19 crown=1.1 trunk=bark leaves=leaves'
def lamps(project, imp, d):
    """scripts/lamps.luau: the blocks of each lampshade as few boxes, which the game switches between dull and glowing."""
    A = np.concatenate([np.load(f'{imp}/house_{i}.npy', mmap_mode='r') for i in (0, 1)], 0); O = np.array(d['at'][0]); V = 1/16; code = d['mats'].index('lamp_shade'); out = []
    for l in d['places']['lamps']:
        a, b = (np.round((np.array(l[k])-O)/V).astype(int)+e for k, e in (('lo', -1), ('hi', 1))); left = np.array(A[a[0]:b[0], a[1]:b[1], a[2]:b[2]] == code); boxes = []
        while left.any():
            x, y, z = np.argwhere(left)[0]; x1, y1, z1 = x+1, y+1, z+1
            while z1 < left.shape[2] and left[x, y, z1]: z1 += 1
            while y1 < left.shape[1] and left[x, y1, z:z1].all(): y1 += 1
            while x1 < left.shape[0] and left[x1, y:y1, z:z1].all(): x1 += 1
            left[x:x1, y:y1, z:z1] = False; boxes.append([float(v) for v in np.concatenate([(np.array((x, y, z))+a)*V+O, (np.array((x1, y1, z1))+a)*V+O])])
        print(l['name'], len(boxes)); out.append('    %s = { %s },' % (l['name'], ', '.join('{ %s }' % ', '.join('%g' % v for v in q) for q in boxes)))
    open(project+'/scripts/lamps.luau', 'w').write('-- world: none\n-- Written by sources/housecat/house/build.py: the blocks of every lampshade, as boxes (from x, y, z to x, y, z).\nreturn {\n'+'\n'.join(out)+'\n}\n')
def main(project):
    imp = project+'/assets/import'; os.makedirs(imp, exist_ok=True)
    subprocess.run([sys.executable, H+'/house.py', imp], check=True); d = json.load(open(imp+'/house.json')); lamps(project, imp, d); m = Mcp(project)
    for n, q in d['defs'].items():
        if q: m.call('material_define', dict({k: v for k, v in q.items() if k != 'surface'}, name=n, **({'surface': {'texture': q['surface']}} if 'surface' in q else {})))
    w = [x['name'] for x in m.call('world_list')['worlds']]
    if 'house' in w:
        if len(w) == 1: m.call('world_create', name='tmp', generator='flat')
        m.call('world_open', name='tmp' if len(w) == 1 else [x for x in w if x != 'house'][0]); m.call('world_delete', name='house')
    m.call('world_create', name='house', generator='flat', params=dict(height=-.5, top='grass'), make_default=True, description='Chapter 1: your house')
    for n in [x['name'] for x in m.call('world_list')['worlds'] if x['name'] != 'house']: m.call('world_delete', name=n)
    for i in (0, 1): m.call('voxels_import', path=f'assets/import/house_{i}.npy', materials=d['mats'], at=d['at'][i], label='the house')
    for f in os.listdir(imp): os.remove(imp+'/'+f)
    os.rmdir(imp)
    for n, c in (('fence_wood', '#c9a77a'), ('hedge', '#4d7a3f'), ('path_stone', '#a9a397'), ('road', '#4a4c52'), ('kerb', '#b8b4aa'), ('far_wall_a', '#c98d6e'), ('far_wall_b', '#9fb0b8'), ('far_roof', '#6b4438'), ('far_window', '#dfe9ee')): m.call('material_define', name=n, color=c, variation=.1)
    B = lambda lo, hi, mt: dict(op='fill', shape=dict(kind='box', min=lo, max=hi), material=mt)
    ops = [B([-40, -.6, -30], [96, -.45, -14], 'road'), B([-40, -.6, -14], [96, -.3, -11], 'kerb'), B([48.5, -.6, -11], [53, -.4, -1], 'path_stone'), B([10, -.6, 41], [26, -.35, 50], 'path_stone')]
    for x in range(-24, 81, 2): ops += [B([x, -.5, 71.6], [x+1.7, 6.6+.3*(x % 4 == 0), 72], 'fence_wood')]
    for z in range(-10, 72, 2): ops += [B([-24.4, -.5, z], [-24, 6.7, z+1.7], 'fence_wood'), B([80, -.5, z], [80.4, 6.7, z+1.7], 'fence_wood')]
    ops += [B([-24, 2, 72], [80, 2.6, 72.3], 'fence_wood'), B([-24, 5, 72], [80, 5.6, 72.3], 'fence_wood'), B([-23, -.5, 66], [4, 3.4, 70.5], 'hedge'), B([36, -.5, 66], [79, 3, 70.5], 'hedge')]
    for k, x in enumerate((-34, 4, 44, 82)):                                           # the houses over the road and behind the garden
        for z0, z1, zf in ((-62, -40, -40), (92, 114, 92)):
            a = 'far_wall_a' if (k+(z0 > 0)) % 2 else 'far_wall_b'; ops += [B([x-15, -.5, z0], [x+15, 20, z1], a)]
            ops += [B([x-16+j*2, 20+j*1.2, z0-1], [x+16-j*2, 21.2+j*1.2, z1+1], 'far_roof') for j in range(7)]
            ops += [B([x-11+i*8, 3+f*9, zf-.1], [x-6+i*8, 8.5+f*9, zf+.1], 'far_window') for i in range(3) for f in (0, 1)]
    m.call('edit', ops=ops, label='garden and street'); m.call('model_write', name='garden_tree', source=TREE, overwrite=True)
    m.call('edit', ops=[dict(op='stamp', prefab='garden_tree', at=[x, -.5, z], rotation=r) for x, z, r in ((-14, 58, 0), (62, 60, 90), (44, 62, 180), (-16, -4, 270), (70, -5, 90))], label='trees')
    m.call('lighting_set', LIGHT); m.close()
    json.dump(d['places'], open(H+'/places.json', 'w'), indent=1)
if __name__ == '__main__': main(os.path.abspath(sys.argv[1]))
