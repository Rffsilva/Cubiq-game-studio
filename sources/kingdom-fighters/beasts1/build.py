"""Goblins, skeletons and orcs: every model, rig and clip. build(m) writes them into the project m is open on.
python3 build.py PROJECT [names...]: models are made again only when their text changed; clips are baked on 4 cores."""
import hashlib, json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from concurrent.futures import ProcessPoolExecutor
import goblins, skeletons, orcs, kit
def figs(): return {f.name: f for g in (goblins, skeletons, orcs) for f in (x() for x in g.FIGS)}
def bake_one(a):
    import moves; name, rig = a; return name, moves.clips(figs()[name], rig)
def build(m, only=None, log=lambda s: print(s, flush=True)):
    kit.materials(m); F = figs(); mark = lambda f: hashlib.md5(b''.join(open(os.path.join(HERE, x), 'rb').read() for x in ('anim.py', 'moves.py'))+f.text().encode()).hexdigest()[:12]
    todo = []; t = time.time()
    for n, f in F.items():
        if only and not any(n.startswith(x) for x in only): continue
        src = f.text(); have = m.call('model_source', dict(name=n), fail=False); height = f.k*1.75
        if not (isinstance(have, dict) and have.get('source', '').strip() == src.strip()):
            big = height > 2.6; m.call('model_write', dict(name=n, source=src, overwrite=True, rig=True, detail=1 if height > 5 else 2 if big else 4, close_detail=2 if height > 5 else 4, colours=48)); log(f'{n}: model')
        r = m.call('rig_get', dict(name=n))['rig']; old = r.get('clips', {}).get('idle', {}).get('events') or []
        if not any(e['name'] == 'b1_'+mark(f) for e in old): todo.append((n, dict(r, clips={})))
    log(f'models {time.time()-t:.0f} s; clips to bake: {len(todo)}')
    with ProcessPoolExecutor(3) as pool:
        for (n, r), (_, c) in zip(todo, pool.map(bake_one, todo)):
            c['idle'] = dict(c['idle'], events=[dict(t=0, name='b1_'+mark(F[n]))]); r['clips'] = c; m.call('rig_save', dict(name=n, rig=r)); log(f'{n}: {len(c)} clips')
    log(f'done in {time.time()-t:.0f} s')
if __name__ == '__main__':
    sys.path.insert(0, os.path.join(HERE, '..', 'lib')); from mcp import Mcp
    m = Mcp(sys.argv[1]); build(m, sys.argv[2:] or None); m.close()
