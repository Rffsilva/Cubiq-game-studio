"""Writes scripts/land_<id>.luau of the game from the layout: python3 write.py [GAME]. Run it after changing layout.py, then build the world again."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE+'/../lib']
import numpy as np
import layout, paint
def lua(v):
    if isinstance(v, dict): return '{'+', '.join(f'{k} = {lua(x)}' for k, x in v.items())+'}'
    if isinstance(v, (list, tuple)): return '{'+', '.join(map(lua, v))+'}'
    return '"'+v+'"' if isinstance(v, str) else f'{v:.2f}'.rstrip('0').rstrip('.') if isinstance(v, float) else str(v)
def main(game):
    for i in range(6):
        L = layout.land(i); F = paint.Field(L, 100); cx, cz = L['cx'], L['cz']; N = L['nodes']; at = lambda x, z, dz=0.: dict(x=float(cx+x), y=round(F.h(x, z+dz), 2), z=float(cz+z+dz)); node = lambda n, dz=0.: at(N[n][0], N[n][1], dz)
        hx, hz = layout.HUB; ox, oz = layout.OUT; c = (np.arange(100)+.5)*2-100; X, Z = np.meshgrid(c, c, indexing='ij'); d = F.at(F.d, X, Z); road = F.at(F.road, X, Z); wet = F.at(F.wet.astype(np.float32), X, Z) > .5
        rows = [''.join('=' if d[x, z] < 1 and road[x, z] < 2.6 else '.' if d[x, z] < 1 else '~' if wet[x, z] else ' ' for x in range(100)) for z in range(100)]
        D = dict(id=L['id'], race=L['race'], x=cx, z=cz, gate=at(0, 93.2), spawn=at(ox, oz-1.5), outpost=dict(at(ox, oz), r=11.5), quartermaster=dict(at(ox+5.4, oz-4.6), use=at(ox+5.4, oz-2.2)), board=at(ox-5.2, oz-2.4), hub=at(hx, hz), god_gate=at(hx, hz-8.3), braziers=[at(hx+a, hz+b) for a, b in paint.BRAZIERS], spring=node('spring'), mast=node('mast'), mouth=node('mouth', -.6),
            camps=[dict(purpose=c['purpose'], **at(c['x'], c['z'])) for c in L['camps']], yards=[dict(boss=y['boss'], **at(y['x'], y['z']), chest=at(y['x'], y['z']-8.2), flame=at(y['x']+4.6, y['z']-8.2)) for y in L['yards']], loops=[[at(x, z) for x, z in l] for l in L['loops']])
        with open(f'{game}/scripts/land_{L["id"]}.luau', 'w') as f:
            f.write('-- world: none\n-- Made by sources/kingdom-fighters/lands/write.py from layout.py: where things stand, metres. rows: the map from north to south, 2 m a letter (= road, . open ground, ~ water, space: wild).\nreturn {\n')
            for k, v in D.items(): f.write(f'    {k} = {lua(v)},\n')
            f.write('    rows = {\n'+''.join(f'        "{r}",\n' for r in rows)+'    },\n}\n')
if __name__ == '__main__': main(sys.argv[1] if len(sys.argv) > 1 else HERE+'/../../../games/kingdom-fighters')
