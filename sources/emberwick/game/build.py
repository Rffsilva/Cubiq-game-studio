"""Puts the game (scripts, words, screens, quests, scenes, light) into the project:
  python3 build.py PROJECT [WORLD]
The land comes from land/island.py, the figures from cast/, the sounds from sound/."""
import sys, os, json, glob; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, H+'/../lib']
import text as X
from mcp import Mcp
KINDS = 'lamp sign crack glimmers enemy chest boss_arena flame updraft fall_back sound brazier door npc socket mirror great_lamp'.split()
def lua(v):
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, (int, float)): return ('%.3f' % v).rstrip('0').rstrip('.') if isinstance(v, float) else str(v)
    if isinstance(v, str): return json.dumps(v, ensure_ascii=False)
    if isinstance(v, (list, tuple)): return '{'+', '.join(map(lua, v))+'}'
    if v is None: return 'nil'
    return '{'+', '.join(f'{k} = {lua(q)}' for k, q in v.items() if q is not None)+'}'
def places():
    out = ['-- Where everything stands. Written by build.py from what the map makers left: do not edit.', '-- world: none', 'return {']; seen = {}; start = None
    for f in sorted(glob.glob(H+'/../out/places_*.json')):
        d = json.load(open(f))
        for q in d if isinstance(d, list) else d['places']:
            if q['kind'] == 'start': start = q
            if q['kind'] not in KINDS: continue
            n = q['name']; seen[n] = seen.get(n, 0)+1
            if seen[n] > 1: q['name'] = n = f'{n}_{seen[n]}'; print('name twice:', n)
            out.append('    '+lua({k: v for k, v in q.items() if k not in ('note', 'look', 'after', 'before', 'needs')})+',')
    return '\n'.join(out+['}', '']), start
def main(project, world='isle'):
    m = Mcp(project); src, start = places()
    m.call('world_open', name=world)
    have = {q['name'] for q in m.call('material_list')['materials']}
    for n, (c, e) in X.MATS.items(): m.call('material_define', dict(name=n, color=c, emission=e))
    files = {'places': src}; bad = 0
    for f in sorted(glob.glob(H+'/scripts/*.luau')): files[os.path.basename(f)[:-5]] = open(f).read()
    for n, s in files.items(): m.call('script_write', dict(name=n, source=s))
    for n in files:
        r = m.call('script_check', dict(name=n), fail=False); t = json.dumps(r)
        if r is None or not r.get('ok', r.get('valid', True)) or r.get('errors') or r.get('problems') or r.get('warnings'): bad += 1; print(n, t[:1500])
    for n, d in X.DIALOGUES.items(): m.call('dialogue_save', dict(name=n, dialogue=d))
    for n, d in X.QUESTS.items(): m.call('quest_save', dict(name=n, quest=d))
    for n, d in X.CUTSCENES.items(): m.call('cutscene_save', dict(name=n, cutscene=d))
    for n, d in X.EFFECTS.items(): m.call('effect_save', dict(name=n, effect=d))
    m.call('screen_save', dict(name='hud', screen=X.HUD))
    m.call('lighting_set', dict(sun_heading=300, sun_height=38, sun_strength=2.7, sun_colour='#a9c8ee', ambient=2.8, ambient_colour='#7391b6', sky_colour='#0b1830', horizon_colour='#22384f', ground_colour='#3f4a50', exposure=1.18, fog_m=620, glow=3, contrast=1.05, bloom=.5, saturation=1.08, vignette=.24, fog_height=30, fog_base=0))
    old = m.call('entity_list'); old = old.get('entities', old) if isinstance(old, dict) else []
    for e in old: m.call('entity_delete', dict(id=e['id']))
    m.call('entity_place', dict(kind='spawn', name='beach', pos=start['pos'], yaw=start.get('yaw', 0)))
    print('built,', bad, 'scripts with remarks'); m.close()
if __name__ == '__main__': main(os.path.abspath(sys.argv[1]), *sys.argv[2:3])
