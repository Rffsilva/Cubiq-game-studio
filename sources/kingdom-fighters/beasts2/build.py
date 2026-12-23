"""The trolls, demons and dragonkin: build(m) makes every model, rig and movement again.
python3 build.py PROJECT [name ...] builds only these. A model whose text and movements have not changed is left as it is."""
import json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'lib')]
import b2_kit as kit, b2_moves as moves, trolls, demons, dragons
GAME = os.path.join(HERE, '..', '..', '..', 'games', 'kingdom-fighters')
def models(): return trolls.all()+demons.all()+dragons.all()
def detail(m): return m.detail or (4 if m.size < 2.2 else 2)       # voxels of 1.6 cm, of 3.1 cm on the big ones
def make(m, M, log=print):
    t = time.time(); src = M.text(); had = m.call('model_source', dict(name=M.name), fail=False); new = not (isinstance(had, dict) and not had.get('cut_short') and had.get('source', '').strip() == src.strip())
    if new:
        r = m.call('model_write', dict(name=M.name, source=src, overwrite=True, rig=True, colours=128, detail=detail(M))); rep = r.get('new_materials', r.get('saved', {}).get('new_materials') if isinstance(r, dict) else None)
        if rep: log(f'  {M.name}: {rep} colours outside the palette')
    rig = m.call('rig_get', dict(name=M.name))['rig']; rig['clips'] = moves.bake_all(M, rig); rig['description'] = M.about[:200]
    m.call('rig_save', dict(name=M.name, rig=rig)); log(f'  {M.name}: {len(rig["parts"])} parts, {len(rig["clips"])} clips, {time.time()-t:.1f} s')
    return {k: round(min(e['t'] for e in c['events'] if e['name'] == 'hit'), 3) for k, c in rig['clips'].items() if any(e['name'] == 'hit' for e in c['events'])}
def build(m, only=None, log=print):
    kit.materials(m); out = {}
    for M in models():
        if only and M.name not in only: continue
        out[M.name] = make(m, M, log)
    return out
if __name__ == '__main__':
    from mcp import Mcp
    m = Mcp(os.path.abspath(sys.argv[1]))
    try: build(m, sys.argv[2:] or None)
    finally: m.close()
