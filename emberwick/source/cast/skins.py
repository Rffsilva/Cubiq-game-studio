"""Smooth skins for the creatures, for Soot the cat and for Pip, from the same Clay texts as the voxel models:
python3 skins.py PROJECT [names]. Writes assets/clay/NAME.glb and .clay; `wear` names them in rigs of a game."""
import os, re, sys, time, json
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'lib')]
import monsters, people
CREATURES = ['gloomling', 'spitter', 'husk', 'bellringer', 'cinder', 'vane', 'mothking', 'soot', 'pip']
# cloth and soft parts that bend with what they lie on
CLING = dict(pip=('skirtj',))
def text(n):
    t = people.clay(n) if n in people.RIGS else monsters.clay(n)
    t = re.sub(r'^(model .*)$', r'\1\noutput smooth', t, count=1, flags=re.M)
    for p in CLING.get(n, ()): t = re.sub(rf'^(part {p} .*)$', r'\1 cling', t, flags=re.M)
    return t
def make(m, n, out=None):
    t = time.time(); r = m.raw('model_write', dict(name=n, source=text(n), overwrite=True, rig=True, detail=2, colours=60)); s = [c['text'] for c in r['content'] if c['type'] == 'text']
    if r.get('isError'): print(n, 'FAILED', s[0][:1500], flush=True); return
    print(n, round(time.time()-t), 's', s[0][:700].replace('\n', ' '), flush=True)
if __name__ == '__main__':
    from mcp import Mcp
    m = Mcp(sys.argv[1])
    for n in sys.argv[2:] or CREATURES: make(m, n)
    m.close()
