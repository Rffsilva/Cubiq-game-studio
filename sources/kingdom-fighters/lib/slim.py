"""Makes the rig files small, because the engine reads a whole one inside a game's tick: python3 slim.py PROJECT
Keys that the ones around them already say go (half a degree to a degree and a half), numbers lose digits nobody sees."""
import glob, json, os, sys, tomllib
from multiprocessing import Pool
import numpy as np
TURN, SHIFT = np.radians(1.4), .004
def quat(r):
    x, y, z = (np.radians(np.array(r))/2).T; a, b, c = np.cos(x), np.cos(y), np.cos(z); s, t, u = np.sin(x), np.sin(y), np.sin(z)
    return np.stack([a*b*c+s*t*u, s*b*c-a*t*u, a*t*c+s*b*u, a*b*u-s*t*c], 1)
def off(q, a, b, f):
    """How far each q is from the turn between a and b, radians."""
    d = a@b; b = b if d >= 0 else -b; w = np.arccos(min(abs(d), 1)); f = f[:, None]
    m = a+(b-a)*f if w < 1e-4 else (np.sin((1-f)*w)*a+np.sin(f*w)*b)/np.sin(w)
    return 2*np.arccos(np.clip(np.abs((q*m).sum(1))/np.linalg.norm(m, axis=1), 0, 1))
def thin(keys):
    if len(keys) < 3 or any(k.get('ease') != 'linear' for k in keys): return keys
    t = np.array([k['t'] for k in keys]); q = quat([k.get('rot', [0, 0, 0]) for k in keys]); p = np.array([k.get('pos', [0, 0, 0]) for k in keys], float); keep = {0, len(keys)-1}; todo = [(0, len(keys)-1)]
    while todo:
        i, j = todo.pop()
        if j-i < 2: continue
        s = slice(i+1, j); f = (t[s]-t[i])/max(t[j]-t[i], 1e-9)
        bad = np.maximum(off(q[s], q[i], q[j], f)/TURN, np.abs(p[i]+(p[j]-p[i])*f[:, None]-p[s]).max(1)/SHIFT); k = int(bad.argmax())
        if bad[k] > 1: keep.add(i+1+k); todo += [(i, i+1+k), (i+1+k, j)]
    return [keys[k] for k in sorted(keep)]
def num(v, n): s = f'{v:.{n}f}'.rstrip('0').rstrip('.') if n else f'{v:.0f}'; return '0' if s in ('-0', '') else s
def key(k, ease):
    o = 't='+num(k['t'], 3); r = [num(v, 1) for v in k.get('rot', [0, 0, 0])]; p = [num(v, 3) for v in k.get('pos', [0, 0, 0])]
    if r != ['0']*3: o += ',rot=['+','.join(r)+']'
    if p != ['0']*3: o += ',pos=['+','.join(p)+']'
    return '{'+o+(f',ease="{ease}"' if ease else '')+'}'
def track(name, keys):
    keys = thin(keys); flow = len(keys) > 1 and keys[0].get('ease') == 'flow'      # the first key's "flow" speaks for the whole track
    if all(key(k, None) == '{t='+num(k['t'], 3)+'}' for k in keys): keys = keys[:1]
    still = len({key(dict(k, t=0), None) for k in keys}) == 1
    if still: keys = keys[:1]
    return name+'=['+','.join(key(k, None if still or flow and i or k.get('ease', 'smooth') == 'smooth' else k['ease']) for i, k in enumerate(keys))+']'
def value(v): return json.dumps(v, ensure_ascii=False) if not isinstance(v, (dict, list)) else '['+', '.join(map(value, v))+']' if isinstance(v, list) else '{'+', '.join(f'{k} = {value(x)}' for k, x in v.items())+'}'
def text(r):
    out = [f'{k} = {value(v)}' for k, v in r.items() if k not in ('parts', 'clips') and not isinstance(v, dict)]
    out += [f'\n[{k}]\n'+'\n'.join(f'{a} = {value(b)}' for a, b in v.items()) for k, v in r.items() if isinstance(v, dict) and k != 'clips']
    for p in r.get('parts', []): out.append('\n[[parts]]'); out += [f'{k} = {value(v)}' for k, v in p.items()]
    for n, c in r.get('clips', {}).items():
        out.append(f'\n[clips.{n}]'); out += [f'{k} = {value(v)}' for k, v in c.items() if k != 'tracks']
        if c.get('tracks'): out.append(f'[clips.{n}.tracks]'); out += [track(k, v) for k, v in c['tracks'].items()]
    return '\n'.join(out)+'\n'
def one(f):
    a = open(f).read(); b = text(tomllib.loads(a)); tomllib.loads(b)
    if len(b) < len(a): open(f, 'w').write(b)
    return len(a), min(len(a), len(b))
def main(project):
    with Pool() as pool: n = pool.map(one, sorted(glob.glob(project+'/assets/rigs/*.toml')))
    with open(project+'/scripts/look_rigs.luau', 'w') as o:
        o.write('-- world: none\n-- Made by sources/kingdom-fighters/lib/slim.py: every rig and its clips. Do not edit.\nreturn {\n')
        for f in sorted(glob.glob(project+'/assets/rigs/*.toml')): o.write(f'["{os.path.basename(f)[:-5]}"]="{" ".join(tomllib.load(open(f, "rb")).get("clips", {}))}",\n')
        o.write('}\n')
    print(f'{len(n)} rigs: {sum(a for a, _ in n)/1e6:.1f} MB, now {sum(b for _, b in n)/1e6:.1f} MB, the largest {max(b for _, b in n)//1000} KB')
if __name__ == '__main__': main(os.path.abspath(sys.argv[1]))
