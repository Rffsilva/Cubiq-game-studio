"""Movement from poses in words, with feet that stay on the ground (IK), gaits, a second hand on a haft and capes:
the bake of Emberwick's monsters (sources/emberwick/cast/monster_anim.py) fitted to these bodies. bake() gives a clip.

A clip is a list of keys (time, 'part word=number ...; part ...', how it arrives). Words: bend lean twist (trunk),
swing spread twist (limbs), x y z (plain turns, mirrored on the left), fwd up side (metres), at=f,u,r (feet and
hands put at a place), pitch yaw roll (that foot's own turn), ik (0..1), free (0..1: the leg is turned by its angles).
A pose that begins with '+' goes on from the key before, else from the body's stance."""
import math, numpy as np
from scipy.spatial.transform import Rotation as R
FPS = 30
unit = lambda v: v/max(np.linalg.norm(v), 1e-9)
def align(a, b):
    a, b = unit(a), unit(b); c = np.cross(a, b); s = np.linalg.norm(c); d = a@b
    if s < 1e-9:
        if d > 0: return R.identity()
        p = np.cross(a, [0, 0, 1.0]); p = p if np.linalg.norm(p) > 1e-3 else np.cross(a, [0, 1.0, 0]); return R.from_rotvec(unit(p)*math.pi)
    return R.from_rotvec(c/s*math.atan2(s, d))
def frame(a, n):
    x = unit(a); z = unit(n-x*(n@x)); return R.from_matrix(np.column_stack([x, np.cross(z, x), z]))
class Rig:
    """the parts of an engine rig; legs: more 2-bone chains than arm and leg"""
    def __init__(s, rig, legs=None, stance='', lag=.0, grip=None):
        s.parts = rig['parts']; s.names = [p['name'] for p in s.parts]; s.ix = {n: i for i, n in enumerate(s.names)}
        s.par = [s.ix[p['parent']] if p.get('parent') else None for p in s.parts]; s.piv = [np.array(p['pivot'], float) for p in s.parts]
        s.rest = s.fk([(R.identity(), np.zeros(3))]*len(s.parts))[1]
        s.depth = []
        for i, p in enumerate(s.par): s.depth.append(0 if p is None else s.depth[p]+1)
        s.lag = lag; s.stance = stance; s.grip = grip          # grip: where on the right hand's thing the left hand holds it
        s.chains = {}
        for sd in 'rl':
            for a, b, c in (('leg', 'knee', 'foot'), ('arm', 'elbow', 'hand')):
                if all(f'{x}_{sd}' in s.ix for x in (a, b, c)): s.chains[f'{c}_{sd}'] = (f'{a}_{sd}', f'{b}_{sd}', f'{c}_{sd}', None)
        for end, v in (legs or {}).items(): s.chains[end] = v
        s.home = {}
        for e, (a, b, c, tip) in s.chains.items(): s.home[e] = s.rest[s.ix[c]] if c else s.rest[s.ix[b]]+np.array(tip)
        s.base = s.read(stance, {e+'.'+k: (s.home[e][i]) for e in s.chains for i, k in enumerate(('px', 'py', 'pz'))} | {e+'.ik': 1.0 for e in s.chains if not e.startswith('hand')})
    def fk(s, loc):
        Q, P = [], []
        for i in range(len(s.parts)):
            q, d = loc[i]; p = s.par[i]
            if p is None: Q.append(q); P.append(s.piv[i]+d)
            else: Q.append(Q[p]*q); P.append(P[p]+Q[p].apply(s.piv[i]+d))
        return Q, P
    def read(s, text, start):
        out = dict(start)
        for st in filter(None, (x.strip() for x in text.replace('\n', ';').split(';'))):
            w = st.split(); names = [w[0]]
            if w[0] not in s.ix and w[0] not in s.chains:
                names = [w[0]+'_r', w[0]+'_l']
                if names[0] not in s.ix and names[0] not in s.chains: raise ValueError(f'no part {w[0]}: {st}')
            for n in names:
                left = n.endswith('_l'); side = -1 if left else 1; limb = n[-2:] in ('_l', '_r'); stem = n.split('_')[0]
                for kv in w[1:]:
                    k, v = kv.split('=')
                    if k in ('at', 'dir'):
                        v = [float(x) for x in v.split(',')]
                        if len(names) == 2 and left: v[2] = -v[2]
                        pre = 'p' if k == 'at' else 'd'
                        for c, x in zip('xyz', v): out[f'{n}.{pre}{c}'] = x
                        if n.startswith('hand'): out.setdefault(n+'.ik', 1.0)
                        continue
                    if k == 'by':   # moved from home by
                        v = [float(x) for x in v.split(',')]
                        if len(names) == 2 and left: v[2] = -v[2]
                        for c, x, h in zip('xyz', v, s.home[n]): out[f'{n}.p{c}'] = h+x
                        if n.startswith('hand'): out.setdefault(n+'.ik', 1.0)
                        continue
                    v = float(v)
                    if k == 'bend': c, v = 'z', v if stem == 'elbow' else -v
                    elif k == 'point': c, v = 'z', -v
                    elif k == 'swing': c = 'z'
                    elif k == 'spread': c, v = 'x', -v*side
                    elif k == 'lean': c = 'x'
                    elif k == 'twist': c, v = 'y', (v*side if limb else -v)
                    elif k in 'xyz': c, v = k, (v*side if limb and k in 'xy' else v)
                    elif k == 'fwd': c = 'dx'
                    elif k == 'up': c = 'dy'
                    elif k == 'side': c, v = 'dz', (v*side if limb else v)
                    elif k in ('pitch', 'yaw', 'roll', 'ik', 'free', 'g'):       # g: 1 = the left hand holds the haft
                        c = k
                        if k in ('yaw', 'roll') and len(names) == 2: v *= side
                    else: raise ValueError(f'{k}? in {st}')
                    out[f'{n}.{c}'] = v
        return out
def shape(kind, u):
    if kind == 'snap': return u**3*(1+.6*(1-u)) if u < 1 else 1.0
    if kind == 'fall': return u*u
    if kind == 'lin': return u
    if kind == 'out': return 1-(1-u)**3
    if kind == 'over': return 1-(1-u)**2*math.cos(u*4.4)*(1-u*.0) if u < 1 else 1.0
    return u*u*(3-2*u)
def curve(ts, vs, kinds, t, T, loop):
    n = len(ts)
    if n == 1: return vs[0]
    if loop:
        t = t % T; e = list(range(-2, n+2)); K = [(ts[i % n]+T*(i//n), vs[i % n], kinds[i % n]) for i in e]
    else:
        if t <= ts[0]: return vs[0]
        if t >= ts[-1]: return vs[-1]
        K = list(zip(ts, vs, kinds))
    j = max(i for i in range(len(K)) if K[i][0] <= t+1e-9); j = min(j, len(K)-2)
    (t0, v0, _), (t1, v1, k) = K[j], K[j+1]; h = max(t1-t0, 1e-6); u = min(max((t-t0)/h, 0), 1)
    if k != 'flow': return v0+(v1-v0)*shape(k, u)
    def slope(i):
        if i <= 0 or i >= len(K)-1 or K[i][2] not in ('flow',): return 0.0
        a = (K[i][1]-K[i-1][1])/max(K[i][0]-K[i-1][0], 1e-6); b = (K[i+1][1]-K[i][1])/max(K[i+1][0]-K[i][0], 1e-6)
        return 0.0 if a*b <= 0 else 2*a*b/(a+b)
    m0, m1 = slope(j)*h, slope(j+1)*h; u2, u3 = u*u, u*u*u
    return v0*(2*u3-3*u2+1)+m0*(u3-2*u2+u)+v1*(3*u2-2*u3)+m1*(u3-u2)
def gait(period, legs, stride, lift, duty=.62, pitch=22, speed=None):
    """legs: {end: phase}. Feet on the floor go back evenly, then swing over in an arc."""
    def f(t):
        out = {}
        for e, ph in legs.items():
            u = (t/period+ph) % 1
            if u < duty: x, y, p = stride*(.5-u/duty), 0, 0
            else:
                w = (u-duty)/(1-duty); q = w*w*(3-2*w); x = stride*(-.5+q); y = lift*math.sin(math.pi*w)**.8; p = pitch*(math.cos(math.pi*w)*.9)*math.sin(math.pi*min(1, w*1.15+.12))
            out[e+'.px'] = x; out[e+'.py'] = y; out[e+'.pitch'] = p
        return out
    f.speed = speed or stride/(duty*period); return f
def bake(rig, keys, length, loop=False, hits=(), waves=(), add=None, events=(), lag=None, settle=1.0, noise=()):
    """waves: 'part word amount every phase' lines; add: function t -> offsets of channels (a gait)."""
    T = length; n = max(2, int(round(T*FPS))); lag = rig.lag if lag is None else lag
    if isinstance(keys, str): keys = [(0, keys)]
    ks, prev = [], rig.base
    for k in keys:
        txt = k[1]; p = rig.read(txt.lstrip('+'), prev if txt.startswith('+') else rig.base); ks.append((k[0], p, k[2] if len(k) > 2 else 'flow')); prev = p
    chans = set().union(*(k[1] for k in ks)); tr = {}
    ts = [k[0] for k in ks]; kinds = [k[2] for k in ks]
    for c in chans:
        d = rig.base.get(c, 1.0 if c.endswith('.g') and False else 0.0); vs = [k[1].get(c, d) for k in ks]; tr[c] = vs
    W = []
    for w in waves:
        a = w.split(); base = rig.read(f'{a[0]} {a[1]}=1', {}); every = float(a[3]); ph = float(a[4]) if len(a) > 4 else 0
        for c, v in base.items(): W.append((c, v*float(a[2]), every, ph))
    def chan(t):
        o = {}
        for c, vs in tr.items():
            nm, wd = c.rsplit('.', 1); i = rig.ix.get(nm); late = lag*rig.depth[i] if i is not None and wd in 'xyz' and lag else 0
            tt = t-late if loop else max(0, t-late); o[c] = curve(ts, vs, kinds, tt, T, loop)
        for c, v, ev, ph in W: o[c] = o.get(c, 0)+v*math.sin(2*math.pi*(t/ev+ph))
        for nz in noise:     # (from, to, how strong): the ground shakes him
            if nz[0] <= t <= nz[1]:
                k = nz[2]*(1-(t-nz[0])/(nz[1]-nz[0])); o['hips.dy'] = o.get('hips.dy', 0)+k*math.sin(t*95); o['hips.dx'] = o.get('hips.dx', 0)+k*.6*math.sin(t*71+1)
        if add:
            for c, v in add(t).items(): o[c] = o.get(c, 0)+v
        return o
    def body(t):
        o = chan(t); loc = []
        for nm in rig.names:
            e = [o.get(f'{nm}.{c}', 0) for c in 'xyz']; d = np.array([o.get(f'{nm}.d{c}', 0) for c in 'xyz'], float)
            loc.append((R.from_euler('xyz', e, degrees=True), d))
        Q, P = rig.fk(loc)
        if 'cape' in rig.ix:        # a cape falls straight down when he leans back, never through him
            k = rig.ix['cape']; loc[k] = (R.from_euler('z', o.get('cape.z', 0)-5-max(0, o.get('hips.z', 0)+o.get('chest.z', 0)), degrees=True), loc[k][1])
        for e, (a, b, c, tip) in rig.chains.items():
            g = o.get('hand_l.g', 0) if rig.grip and e == 'hand_l' else 0; w = g or o.get(e+'.ik', 0)*(1-o.get(e+'.free', 0))
            if w <= 1e-4: continue
            ia, ib = rig.ix[a], rig.ix[b]; ic = rig.ix[c] if c else None
            Q, P = rig.fk(loc); tgt = P[rig.ix['hand_r']]+Q[rig.ix['hand_r']].apply(rig.grip) if g else np.array([o.get(f'{e}.p{k}', 0) for k in 'xyz'])
            ra = rig.piv[ib]; rb = rig.piv[ic] if c else np.array(tip); la, lb = np.linalg.norm(ra), np.linalg.norm(rb)
            now = P[ic] if c else P[ib]+Q[ib].apply(rb); tgt = now+(tgt-now)*w
            O = P[ia]; v = tgt-O; D = np.linalg.norm(v); D2 = min(max(D, abs(la-lb)*1.02+1e-3), (la+lb)*.9985); vd = unit(v)
            par = Q[rig.par[ia]]; n0 = np.cross(ra, rb)
            if np.linalg.norm(n0) < 1e-3*la*lb or True:
                line = unit(ra+rb); off = ra-line*(ra@line)
                if np.linalg.norm(off) < .02*la: off = np.array([1.0 if e.startswith('foot') else -1.0, 0, 0])
            bias = o.get(e+'.yaw', 0) if e.startswith('foot') else 0
            pole = par.apply(R.from_euler('y', -bias*.5, degrees=True).apply(unit(off))) ; pole = unit(pole-vd*(pole@vd))
            x = (la*la-lb*lb+D2*D2)/(2*D2); h = math.sqrt(max(la*la-x*x, 0)); K = O+vd*x+pole*h; E = O+vd*D2
            nr = np.cross(ra, rb); nr = nr if np.linalg.norm(nr) > 1e-3*la*lb else np.cross(unit(ra), -unit(off)); nw = np.cross(K-O, E-K); nw = nw if np.linalg.norm(nw) > 1e-4*la*lb else np.cross(vd, -pole)
            qa = frame(K-O, nw)*frame(ra, nr).inv(); qb = frame(E-K, nw)*frame(rb, nr).inv()
            loc[ia] = (par.inv()*qa, loc[ia][1]); loc[ib] = (qa.inv()*qb, loc[ib][1])
            if c and (e.startswith('foot') or f'{e}.pitch' in o):
                qf = R.from_euler('y', -o.get(e+'.yaw', 0), degrees=True)*R.from_euler('z', -o.get(e+'.pitch', 0), degrees=True)*R.from_euler('x', o.get(e+'.roll', 0), degrees=True)
                old = loc[ic][0]; loc[ic] = ((R.identity() if w > .999 else old)*R.identity(), loc[ic][1])
                want = qb.inv()*qf; loc[ic] = (want if w > .999 else old*R.from_rotvec((old.inv()*want).as_rotvec()*w), loc[ic][1])
        return loc, o
    F = [body(T*k/n) for k in range(n+1)]
    frames = [f[0] for f in F]; tracks = {}
    for i, nm in enumerate(rig.names):
        qs = [f[i][0] for f in frames]; ps = np.array([f[i][1] for f in frames])
        mag = max(q.magnitude() for q in qs)
        if mag < .004 and abs(ps).max() < .002: continue
        tol = math.radians(1.6); keep = {0, n}; stack = [(0, n)]
        while stack:
            a, b = stack.pop()
            if b-a < 2: continue
            r = (qs[a].inv()*qs[b]).as_rotvec(); u = np.arange(1, b-a)/(b-a)
            est = qs[a]*R.from_rotvec(np.outer(u, r)); err = (est.inv()*R.concatenate(qs[a+1:b])).magnitude()/tol
            err = np.maximum(err, np.linalg.norm(ps[a]+np.outer(u, ps[b]-ps[a])-ps[a+1:b], axis=1)/.009); w = int(err.argmax())
            if err[w] > 1: m = a+1+w; keep.add(m); stack += [(a, m), (m, b)]
        out = []
        for k in sorted(keep):
            if loop and k == n: continue
            d = dict(t=round(min(T, T*k/n), 4), rot=[round(float(x), 1)+0.0 for x in qs[k].as_euler('xyz', degrees=True)], ease='linear')
            if abs(ps[k]).max() > .0005: d['pos'] = [round(float(x), 4)+0.0 for x in ps[k]]
            out.append(d)
        tracks[nm] = out
    ev = [dict(t=round(h, 3), name='hit') for h in hits]+[dict(t=round(t, 3), name=nm) for t, nm in events]
    clip = dict(length=round(T, 4), looping=loop, tracks=tracks, events=sorted(ev, key=lambda e: e['t']))
    if add is not None and getattr(add, 'speed', None): clip['speed'] = round(add.speed, 2)
    clip['_low'] = low(rig, frames); return clip
def halves(c, at):
    """a blow in two: up to `at`, and from there on. The first holds its last pose until the second is asked for."""
    def cut(ks):
        ks = ks if ks[-1]['t'] >= c['length'] else ks+[dict(ks[-1], t=c['length'])]; j = next(i for i, k in enumerate(ks) if k['t'] >= at); a, b = ks[max(0, j-1)], ks[j]; u = (at-a['t'])/max(1e-6, b['t']-a['t']) if j else 0
        q = R.from_euler('xyz', [a['rot'], b['rot']], degrees=True); q = q[0]*R.from_rotvec((q[0].inv()*q[1]).as_rotvec()*u); p = [x+(y-x)*u for x, y in zip(a.get('pos', (0, 0, 0)), b.get('pos', (0, 0, 0)))]
        mid = dict(t=0.0, rot=[round(float(x), 1)+0.0 for x in q.as_euler('xyz', degrees=True)], ease='linear')
        if max(map(abs, p)) > .0005: mid['pos'] = [round(x, 4)+0.0 for x in p]
        return [k for k in ks if k['t'] < at-.004]+[dict(mid, t=round(at, 4))], [mid]+[dict(k, t=round(k['t']-at, 4)) for k in ks if k['t'] > at+.004]
    T = {n: cut(k) for n, k in c['tracks'].items()}; ev = c['events']
    return dict(length=round(at, 4), looping=False, tracks={n: t[0] for n, t in T.items()}, events=[e for e in ev if e['t'] < at]), dict(length=round(c['length']-at, 4), looping=False, tracks={n: t[1] for n, t in T.items()}, events=[dict(e, t=round(e['t']-at, 3)) for e in ev if e['t'] >= at])
def backwards(c): return dict(c, events=[], tracks={n: [dict(k, t=round(c['length']-k['t'], 4)) for k in reversed(t)] for n, t in c['tracks'].items()})
def low(rig, frames):
    """how low the ends of the chains go: to see feet that sink in"""
    m = 9
    for f in frames:
        Q, P = rig.fk(f)
        for e, (a, b, c, tip) in rig.chains.items():
            if e.startswith('hand'): continue
            p = P[rig.ix[c]] if c else P[rig.ix[b]]+Q[rig.ix[b]].apply(tip); m = min(m, p[1]-rig.home[e][1])
    return round(float(m), 3)
