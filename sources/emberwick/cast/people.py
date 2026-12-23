"""The people of Emberwick: models (cast/clay), movements (cast/moves), rigs.
build(m) writes everything into the project of m (lib/mcp.py) from nothing and returns {rig: {clip: {len, hits, looping, speed}}}.
The clips are ready made in people_clips.json; `python3 people.py bake [rig[:clip] ...]` makes them again from the Kata texts
(movement in words -> body tracks by the engine -> coat, scarf, braid, lantern and pole by cloth.py)."""
import json, os, re, sys, glob
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'lib')]
RIGS = ['wick', 'maren', 'bram', 'etta', 'hob', 'oda', 'pip', 'tam', 'soot']
FLAMES = dict(ember=('#ffc062', '#fff0c0'), tide=('#58c8ff', '#d8f6ff'), blast=('#ff6a2a', '#ffd08a'), gale=('#a8ffd0', '#f0fff6'), dead=('#2f3a42', '#46525a'))
BAKED = os.path.join(HERE, 'people_clips.json')
def clay(name):
    t = open(f'{HERE}/clay/{name}.clay').read(); return t.replace('//use people', open(f'{HERE}/clay/_people.clay').read())
def props():
    """Small models of their own: the pole alone, and the glow of the lantern in the colour of each flame."""
    t = clay('wick'); cut = lambda a, b: t[t.index(a):t.index(b)]; cols = ''.join(l+'\n' for l in t.split('\n') if re.match(r'color (wood|wrap|iron|brass|glass)\b', l))
    pole = re.sub(r' on hand_r at=\S+ aim=\S+', ' at=0,0.62,0', cut('part pole on', 'pose arm_l'))
    out = {'pole': f'model pole "the lamplighter\'s pole"\nstyle painted grain=0.045 light=0.45 edges=0.9 round=0\n{cols}{pole}'}
    for f, (c, hot) in FLAMES.items():
        g = ('glow=0.95', 'glow=1') if f != 'dead' else ('', '')
        out['pole_lantern_'+f] = f'''model pole_lantern_{f} "the light in the lantern"
style plain
color glass {c} {g[0]}
color hot {hot} {g[1]}
cyl at=0,0.0675,0 r=0.052 height=0.135 color=glass
paint ball at=0,0.055,0 size=0.3,0.075,0.3 color=hot
'''
    return out
# Parts of one model cut holes in each other where they touch at rest (a voxel belongs to one part). Coats and skirts in panels, and what
# is held in a hand, are therefore written as layers of their own and put into the one rig afterwards.
HELD, HANG = ('pole', 'lantern', 'hammer', 'candle'), ('skirtj',)
KIT = 'chest arm elbow hand foot head hips spine neck leg knee toe'.split()
def blocks(name):
    """The model text in pieces: (head, [(kind, part, text)])."""
    t = clay(name); ls = t.split('\n'); head, out, cur = [], [], None
    for l in ls:
        k = re.match(r'(part|to|pose)\s+(\S+)', l)
        if k: cur = [k[1], k[2], [l]]; out.append(cur)
        elif cur is None: head.append(l)
        else: cur[2].append(l)
    return '\n'.join(head), [(a, b, '\n'.join(c)) for a, b, c in out]
def layered(name): return [b for k, b, t in blocks(name)[1] if k == 'part' and ('is=panel' in t.split('\n')[0] or b in HELD+HANG)]
def mirror(t):
    t = re.sub(r'(?<=[\s(=])a=(\d+)', r'a=-\1', t); t = re.sub(r'(cos|sin)\((\d+)\)', r'\1(-\2)', t)
    f = t.split('\n'); return '\n'.join([f[0]]+[re.sub(r'at=([^,\s]+),([^,\s]+),([-\d.]+)', lambda m: f'at={m[1]},{m[2]},{-float(m[3])}', re.sub(r'turn=([-\d.]+),([-\d.]+),([-\d.]+)', lambda m: f'turn={m[1]},{-float(m[2])},{m[3]}', l)) for l in f[1:]])
def layers(name):
    """[(source, {part in it: name in the rig})]: every panel next to one of another layer, so none cuts its neighbour."""
    head, bl = blocks(name); own = layered(name); pan = [n for n in own if n not in HELD+HANG]; out = []
    if not own: return []
    base = '\n'.join(l for l in head.split('\n') if not re.match(r'(meant|bare)\b', l))+'\n'+'\n'.join('bare '+k for k in KIT)+'\nto hips\n  ball at=0,0,0 size=0.04 color=skin\nto hand\n  ball at=0,0,0 size=0.04 color=skin\n'
    pose = '\n'.join(t for k, b, t in bl if k == 'pose')
    for flip in (0, 1):
        t, names = base, {}
        for i, n in enumerate(pan):
            left = (i+flip) % 2
            for k, b, x in bl:
                if b == n: x = x.replace(' pair ', ' ', 1); t += (mirror(x) if left else x)+'\n'
            s = '_l' if left else '_r'; names[n] = n+s; names[n+'_hem'] = n+'_hem'+s
        if not flip:
            for k, b, x in bl:
                if b in own and b not in pan: t += x+'\n'; o = b+'_r' if b in HELD else b; names[o] = o
        if names: out.append((t+pose+'\n', names))
    return out
def body(name):
    own = layered(name); head, bl = blocks(name); head = '\n'.join(re.sub(r'\b('+'|'.join(own)+r')=\d+ ?', '', l) if own and l.startswith('meant') else l for l in head.split('\n'))
    return head+'\n'+'\n'.join(t for k, b, t in bl if b not in own)
def write(m, n, src, **k):
    r = m.raw('model_write', dict(dict(name=n, source=src, detail=4, overwrite=True), **k))
    if r.get('isError'): raise RuntimeError(n+': '+r['content'][0]['text'][:3000])
    return r
def write_models(m, names=None, show=None):
    for n in names or RIGS:
        r = write(m, n, body(n)); extra = []
        for i, (src, ren) in enumerate(layers(n)):
            write(m, f'{n}_x{i+1}', src); ps = {p['name']: p for p in m.call('rig_get', dict(name=f'{n}_x{i+1}'))['rig']['parts']}
            for a, b in ren.items():
                if a not in ps: raise RuntimeError(f'{n}: layer {i+1} has no part {a}: {sorted(ps)}')
                up = ps[a].get('parent'); extra.append(dict(ps[a], name=b, parent=ren.get(up, up)))
        if extra:
            rig = m.call('rig_get', dict(name=n))['rig']; rig['parts'] = [p for p in rig['parts'] if p['name'] not in {e['name'] for e in extra}]+extra; m.call('rig_save', dict(name=n, rig=rig))
        if show: show(n, r)
    if not names or 'wick' in names:
        for n, src in props().items(): write(m, n, src, rig=False)
def info(clips):
    return {c: dict(len=round(x['length'], 3), hits=[e['t'] for e in x.get('events', []) if e['name'] == 'hit'], looping=x.get('looping', True), speed=x.get('speed'), events={e['name']: e['t'] for e in x.get('events', [])}) for c, x in sorted(clips.items())}
def build(m, names=None, models=True):
    if models: write_models(m, names)
    baked = json.load(open(BAKED)); out = {}
    for n in names or RIGS:
        rig = m.call('rig_get', dict(name=n))['rig']; have = {p['name'] for p in rig['parts']}
        rig['clips'] = {c: dict(x, tracks={k: v for k, v in x['tracks'].items() if k in have}) for c, x in baked[n].items()}
        m.call('rig_save', dict(name=n, rig=rig)); out[n] = info(rig['clips'])
    p = f'{HERE}/clips_people.json'; old = json.load(open(p)) if os.path.exists(p) else {}; old.update(out); json.dump(old, open(p, 'w'), indent=1); return out
def soot_sit():
    """Soot sitting, breathing, the tail tip and an ear not quite still: the ready dog_sit is made for longer legs."""
    import math
    T, w = 4.0, 2*math.pi; tr = {}
    still = dict(spine=(0, 0, -3), chest=(0, 0, -4), arm_r=(0, 0, -26), arm_l=(0, 0, -28), elbow_r=(0, 0, -1), elbow_l=(0, 0, 2), hand_r=(0, 0, 0), hand_l=(0, 0, 0), leg_r=(0, -10, 45), leg_l=(0, 10, 45), knee_r=(0, 0, -64), knee_l=(0, 0, -64), foot_r=(0, 0, -15), foot_l=(0, 0, -15))
    for k, r in still.items(): tr[k] = [dict(t=0, rot=list(r), ease='flow')]
    def wave(name, f, n=16): tr[name] = [dict(t=round(T*i/n, 4), ease='flow', **f(i/n)) for i in range(n)]
    pulse = lambda x, c, d: max(0.0, 1-((x-c)/d)**2)
    wave('hips', lambda x: dict(rot=[0, 0, round(33+.6*math.sin(2*w*x), 2)], pos=[.011, -.105, 0]))
    wave('chest', lambda x: dict(rot=[0, 0, round(-4+1.4*math.sin(2*w*x+.5), 2)]))
    look = lambda x: 22*(pulse(x, .3, .16)-.8*pulse(x, .74, .18))
    wave('neck', lambda x: dict(rot=[0, round(.45*look(x), 1), round(-13+math.sin(2*w*x), 1)])); wave('head', lambda x: dict(rot=[round(.25*look(x), 1), round(.6*look(x), 1), -11]))
    wave('ear_r', lambda x: dict(rot=[round(24*pulse(x, .52, .07), 1), 0, 0]))
    for i, (n, z, a) in enumerate((('tail', 38, 10), ('tail2', 4, 16), ('tail3', -12, 26))): wave(n, lambda x: dict(rot=[0, round(12+a*math.sin(w*x-.7*i)+.35*a*math.sin(2*w*x-1.1*i), 1), z]))
    return dict(length=T, looping=True, tracks=tr, events=[])
def bake(m, what=None, tell=print):
    """what: ['wick', 'maren:walk'...]. Tells what the engine sees."""
    import cloth, numpy as np
    from scipy.spatial.transform import Rotation as R
    baked = json.load(open(BAKED)) if os.path.exists(BAKED) else {}; seen = {}
    for f in sorted(glob.glob(f'{HERE}/moves/*.kata')):
        n, c = os.path.basename(f)[:-5].split('__')
        if n not in RIGS or (what and n not in what and f'{n}:{c}' not in what): continue
        src = open(f).read(); h = {k: v for l in re.findall(r'^//!(.*)$', src, re.M) for k, v in re.findall(r'(\w+)=((?:[^=]+?)(?=\s+\w+=|$))', l.strip())}
        k = f'{n}-{c.replace("_", "-")}'; r = m.raw('motion_write', dict(name=k, source=src, rig=n, travel=False, overwrite=True))
        if r.get('isError'): tell(f'!! {n}:{c}: '+r['content'][0]['text'][:1500]); continue
        seen[n, c] = r.get('structuredContent'); rig = m.call('rig_get', dict(name=n))['rig']; clip = rig['clips'][k]
        baked.setdefault(n, {})[c] = cloth.sway(rig, cloth.settle(clip, h), h) if n != 'soot' else cloth.settle(clip, h)
    if not what or 'soot' in what or 'soot:sit' in what: baked.setdefault('soot', {})['sit'] = soot_sit()
    have = {('soot', 'sit')} | {tuple(os.path.basename(f)[:-5].split('__')) for f in glob.glob(f'{HERE}/moves/*.kata')}
    baked = {n: {c: x for c, x in v.items() if (n, c) in have} for n, v in baked.items()}
    json.dump(baked, open(BAKED, 'w'), separators=(',', ':')); return seen
if __name__ == '__main__':
    from mcp import Mcp
    m = Mcp(os.environ.get('PROJECT', '/tmp/ember-people'))
    try:
        if sys.argv[1:2] == ['bake']:
            for k, s in bake(m, sys.argv[2:] or None).items(): print(k, s['seen']['verdict'] if s else '')
        else: print(json.dumps(build(m, sys.argv[1:] or None))[:2000])
    finally: m.close()
