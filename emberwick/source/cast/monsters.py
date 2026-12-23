"""The monsters of Emberwick and the small things of the game: build(m) writes every model, rig and clip into
the project m is open on, from nothing. python3 monsters.py /path/to/project builds a whole project's worth.

build(m, only=[...], force=False): models whose text is already in the project are not built again."""
import json, os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from monster_anim import Rig
import monster_moves
RIGS = ['gloomling', 'spitter', 'husk', 'moth', 'bellringer', 'cinder', 'vane', 'mothking']
# prefab: how fine (4 = voxels of 1.6 cm, 2 = 3.1 cm, 1 = 6.25 cm)
PROPS = dict(gloom_spit=4, ember_bolt=4, bomb=4, moth_dust=4, coal_rock=4, glimmer=4, heart=4, page=4, chest=4, chest_open=4, lamp_post=2, lamp_post_lit=2,
             brazier=4, brazier_lit=4, pedestal=4, flame_tide=4, flame_blast=4, flame_gale=4, flame_ember=4, door_oak=2, gate_door=2, signpost=2, mirror=2, mirror_lit=2, gloom_wall=1)
DETAIL = dict(mothking=2)          # nine metres do not fit in the finest; the others are at 4
COLOURS = dict(gloomling=64, spitter=80, moth=40)
def clay(name):
    p = os.path.join(HERE, 'clay', name+'.clay')
    if not os.path.exists(p): p = os.path.join(HERE, 'clay', 'props', name+'.clay')
    inc = lambda k: open(os.path.join(HERE, 'clay', f'_{k[1]}.def')).read()
    return re.sub(r'^//include (\w+)\s*$', inc, open(p).read(), flags=re.M)
def model(m, name, rig, force=False, log=print):
    src = clay(name)
    if not force:
        have = m.call('model_source', dict(name=name), fail=False)
        if isinstance(have, dict) and not have.get('cut_short') and have.get('source', '').strip() == src.strip(): return False
    t = time.time(); m.call('model_write', dict(name=name, source=src, overwrite=True, rig=rig, detail=DETAIL.get(name, 4) if rig else PROPS[name], colours=COLOURS.get(name, 100) if rig else 40))
    log(f'{name}: model, {time.time()-t:.0f} s'); return True
FINE = dict(mothking=('head', 'eye', 'antenna', 'jaw', 'arm', 'elbow', 'hand'))   # parts of a big body that are made again at the finest detail
def fine(m, name, force=False, log=print):
    """A second model holds only the face and the hands, at 1.6 cm, and lends its parts to the big rig."""
    keep = FINE[name]; two = name+'_fine'; src, on = [], True
    r = m.call('rig_get', dict(name=name))['rig']; want = lambda p: p['name'].split('_')[0] in keep
    if not force and all(p['model'].startswith(two) for p in r['parts'] if want(p)): return
    for l in clay(name).split('\n'):
        w = l.split()
        if w[:1] == ['part']:
            on = w[1] in keep; src.append(l)
            if not on: src.append('  ball size=0.06 color=body')        # the joints stay, their shapes go
        elif w[:1] == ['model']: src.append(l.replace('model '+name, 'model '+two))
        elif w[:1] == ['meant']: pass
        elif on or (w and w[0] in ('def', 'end')): src.append(l); on = on or w[:1] == ['def']
    t = time.time(); m.call('model_write', dict(name=two, source='\n'.join(src), overwrite=True, rig=True, detail=4, colours=100))
    f = {p['name']: p for p in m.call('rig_get', dict(name=two))['rig']['parts']}
    for p in r['parts']:
        if want(p): p['model'], p['offset'] = f[p['name']]['model'], f[p['name']]['offset']
    m.call('rig_save', dict(name=name, rig=r)); m.call('rig_delete', dict(name=two)); log(f'{name}: finer face and hands, {time.time()-t:.0f} s')
def clips(m, name, log=print):
    """bakes the movements on the rig as it is in the project and saves them"""
    r = m.call('rig_get', dict(name=name))['rig']; how, moves = monster_moves.M[name]; body = Rig(r, **how); out = {}
    r['clips'] = {}
    for c, f in moves.items():
        k = f(body); k.pop('_low', None); r['clips'][c] = k
        out[c] = dict(len=k['length'], hits=[e['t'] for e in k['events'] if e['name'] == 'hit'], looping=k['looping'])
        if k.get('speed'): out[c]['speed'] = k['speed']
    m.call('rig_save', dict(name=name, rig=r)); log(f'{name}: {len(out)} clips'); return out
def build(m, only=None, force=False, log=print):
    out = {}; f = os.path.join(HERE, 'clips_monsters.json')
    if only and os.path.exists(f): out = json.load(open(f))
    for n in RIGS:
        if only and n not in only: continue
        new = model(m, n, True, force, log)
        if n in FINE: fine(m, n, new, log)
        out[n] = clips(m, n, log)
    for n in PROPS:
        if only and n not in only: continue
        model(m, n, False, force, log)
    json.dump(out, open(f, 'w'), indent=1); return out
if __name__ == '__main__':
    sys.path.insert(0, os.path.join(HERE, '..', 'lib')); from mcp import Mcp
    m = Mcp(sys.argv[1]); build(m, sys.argv[2:] or None); m.close()
