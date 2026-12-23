"""What monsters drop on the ground: the coin and the two potions that scripts/loot.luau lays down (kf_coin, kf_potion_health, kf_potion_mana)."""
import os, numpy as np
MATS = dict(coin=('#e8b838', .3, .25, True), coin_mark=('#ffe48a', .3, .5, True), glass=('#d8e8ec', .1, .1, False), cork=('#8a5c34', .9, 0, False), health=('#d8263a', .2, .5, False), health_top=('#ff7a80', .2, .7, False), mana=('#2c66e0', .2, .5, False), mana_top=('#80b4ff', .2, .7, False))
NAMES = ['keep', 'air']+['kf_'+k for k in MATS]; M = {k: i+2 for i, k in enumerate(MATS)}
def coin():
    a = np.zeros((12, 12, 3), np.uint8); x, y, z = np.ogrid[:12, :12, :3]; r = np.hypot(x-5.5, y-5.5)+z*0
    a[r < 6] = M['coin']; a[(r < 4.3) & (z != 1)] = 0; a[(r < 2.6) & (z != 1)] = M['coin_mark']; return a
def potion(kind):
    a = np.zeros((12, 17, 12), np.uint8); x, y, z = np.ogrid[:12, :17, :12]; r = np.hypot(x-5.5, z-5.5); ball = r*r+(y-5.2)**2
    a[ball < 34] = M['glass']; a[(ball < 34) & (y < 9)] = M[kind]; a[(ball < 34) & (y == 8)] = M[kind+'_top']; a[(ball < 34) & (x < 3) & (y > 4) & (y < 8)] = M[kind+'_top']
    a[(r < 2.4) & (y > 9) & (y < 14)] = M['glass']; a[(r < 3.2) & (y == 13)] = M['glass']; a[(r < 2.2) & (y > 13)] = M['cork']; return a
def build(m):
    proj = m.p.args[m.p.args.index('--project')+1]; os.makedirs(proj+'/assets/import', exist_ok=True)
    for k, (c, rough, glow, metal) in MATS.items(): m.call('material_define', dict(name='kf_'+k, color=c, roughness=rough, emission=glow, metal=metal, variation=.06))
    kit = dict(kf_coin=coin(), kf_potion_health=potion('health'), kf_potion_mana=potion('mana'))
    for name, a in kit.items():
        used = np.unique(a[a > 1]); lut = np.zeros(256, np.uint8); lut[used] = np.arange(1, len(used)+1); f = f'assets/import/{name}.npy'; np.save(f'{proj}/{f}', lut[a])
        m.call('voxels_import', dict(path=f, materials=['keep']+[NAMES[u] for u in used], prefab=name, detail=2, overwrite=True)); os.remove(f'{proj}/{f}')
    print(len(kit), 'prefabs,', len(MATS), 'materials')
