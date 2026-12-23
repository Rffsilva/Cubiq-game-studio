"""Secondary movement for the people of Emberwick: coat panels, scarf, braid, hanging lantern and the pole in the hand.
sway(rig, clip, hints) adds tracks for these parts to a clip made with Kata; the body's own tracks stay as they are."""
import re, math
import numpy as np
from scipy.spatial.transform import Rotation as R
HZ = 120; OUT = 30
def rot(e): return R.from_euler('xyz', e, degrees=True)
def unit(v): return v/max(float(np.linalg.norm(v)), 1e-9)
def align(a, b):
    a, b = unit(a), unit(b); c = np.cross(a, b); s = np.linalg.norm(c); d = float(a@b)
    if s < 1e-9: return R.identity() if d > 0 else R.from_rotvec([0, 0, math.pi])
    return R.from_rotvec(c/s*math.atan2(s, d))
class Track:
    """One part's keys, read the way the engine reads them."""
    def __init__(s, keys, length, loop):
        s.k = keys; s.t = [k['t'] for k in keys]; s.L = length; s.loop = loop; s.q = [rot(k.get('rot', [0, 0, 0])) for k in keys]; s.p = [np.array(k.get('pos', [0, 0, 0]), float) for k in keys]
    def K(s, j):
        n = len(s.k)
        if 0 <= j < n: return s.q[j], s.p[j], s.t[j]
        if not s.loop: return None
        return s.q[j % n], s.p[j % n], s.t[j % n]+s.L*(j//n)
    def at(s, t):
        n = len(s.k)
        if n == 1 or (not s.loop and t <= s.t[0]): return s.q[0], s.p[0]
        if not s.loop and t >= s.t[-1]: return s.q[-1], s.p[-1]
        i = int(np.searchsorted(s.t, t, side='right'))-1; a, b = s.K(i), s.K(i+1); h = max(b[2]-a[2], 1e-6); f = min(max((t-a[2])/h, 0), 1)
        ease = s.k[i % n].get('ease', 'smooth'); d = (a[0].inv()*b[0]).as_rotvec()
        if ease != 'flow':
            f = {'linear': f, 'step': 0.0}.get(ease, f*f*(3-2*f)); return a[0]*R.from_rotvec(d*f), a[1]+(b[1]-a[1])*f
        def slope(j, w):
            k, p, q = s.K(j), s.K(j-1), s.K(j+1); v = (lambda x, y: (x[0].inv()*y[0]).as_rotvec()/max(y[2]-x[2], 1e-6)) if w else (lambda x, y: (y[1]-x[1])/max(y[2]-x[2], 1e-6))
            if p and q:
                h0, h1 = k[2]-p[2], q[2]-k[2]; A, B = v(p, k), v(k, q)
                return np.zeros(3) if np.linalg.norm(A) < 1e-9 or np.linalg.norm(B) < 1e-9 else (A*h1+B*h0)/(h0+h1)
            return v(p, k) if p else v(k, q)
        L = lambda x, y, w: x*R.from_rotvec((x.inv()*y).as_rotvec()*w)
        c1, c2 = a[0]*R.from_rotvec(slope(i, 1)*h/3), b[0]*R.from_rotvec(-slope(i+1, 1)*h/3)
        p01, p12, p23 = L(a[0], c1, f), L(c1, c2, f), L(c2, b[0], f); q = L(L(p01, p12, f), L(p12, p23, f), f)
        h01 = f*f*(3-2*f); p = a[1]+(b[1]-a[1])*h01+slope(i, 0)*h*(f**3-2*f*f+f)+slope(i+1, 0)*h*(f**3-f*f)
        return q, p
class Rig:
    def __init__(s, rig):
        s.parts = rig['parts']; s.names = [p['name'] for p in s.parts]; s.ix = {n: i for i, n in enumerate(s.names)}
        s.par = [s.ix.get(p.get('parent')) if p.get('parent') else None for p in s.parts]; s.piv = [np.array(p['pivot'], float) for p in s.parts]
        kids = {n: [m for m in s.names if s.par[s.ix[m]] == s.ix[n]] for n in s.names}
        s.panels = [(n, next(k for k in kids[n] if 'hem' in k)) for n in s.names if re.match(r'(coat|skirt)', n) and any('hem' in k for k in kids[n])]
        s.chains = []
        for root in ('tail', 'braid'):
            c = [root] if root in s.ix else []
            while c and any(re.match(root+r'\d', k) for k in kids[c[-1]]): c.append(next(k for k in kids[c[-1]] if re.match(root+r'\d', k)))
            if c: s.chains.append(c)
        s.pole = next((n for n in s.names if n.startswith('pole')), None); s.lamp = next((n for n in s.names if n.startswith('lantern')), None)
    def fk(s, loc):
        n = len(s.parts); Q, P = [None]*n, [None]*n
        for i in range(n):
            q, d = loc.get(i, (None, None))
            piv = s.piv[i] if d is None else s.piv[i]+d
            if s.par[i] is None: Q[i] = q or R.identity(); P[i] = piv
            else: j = s.par[i]; Q[i] = Q[j]*q if q is not None else Q[j]; P[i] = P[j]+Q[j].apply(piv)
        return Q, P
def curve(text, t):
    """'0:0 0.3:0.2' read at t, eased."""
    ks = [tuple(float(x) for x in w.split(':')) for w in text.split()]
    if t <= ks[0][0]: return ks[0][1]
    for a, b in zip(ks, ks[1:]):
        if t <= b[0]: f = (t-a[0])/max(b[0]-a[0], 1e-6); f = f*f*(3-2*f); return a[1]+(b[1]-a[1])*f
    return ks[-1][1]
def settle(clip, hints=None):
    """The body's own tracks: the jump where a loop closes is spread over its last part, shaking is smoothed; straight keys, 60 a second at most."""
    h = hints or {}
    if 'pace' in h:   # the same steps, slower or quicker
        v = float(h['pace']); clip = dict(clip, length=clip['length']/v, speed=clip.get('speed', 0)*v, events=[dict(e, t=e['t']/v) for e in clip.get('events', [])], tracks={a: [dict(k, t=k['t']/v) for k in ks] for a, ks in clip['tracks'].items()})
    T = clip['length']; loop = clip.get('looping', True); n = max(4, int(round(T*60))); dt = T/n; out = {}
    soft = float(h.get('soft', .012))/dt
    for nm, ks in clip['tracks'].items():
        tr = Track(ks, T, False); qs = [tr.at(min(k*dt, ks[-1]['t']))[0] for k in range(n)]; ps = [tr.at(min(k*dt, ks[-1]['t']))[1] for k in range(n)]
        if not loop: qs.append(tr.at(T)[0]); ps.append(tr.at(T)[1])
        N = len(qs); Q = np.array([q.as_quat() for q in qs]); P = np.array(ps)
        for i in range(1, N):
            if Q[i]@Q[i-1] < 0: Q[i] = -Q[i]
        if loop and N > 4:   # where the last moment leads, against where the loop begins
            sg = 1 if Q[0]@Q[-1] > 0 else -1; err = (R.from_quat(Q[-1]).inv()*R.from_quat(Q[0])).as_rotvec(); pe = P[0]-P[-1]; step = np.linalg.norm((R.from_quat(Q[0]).inv()*R.from_quat(Q[1])).as_rotvec()); last = (R.from_quat(Q[-2]).inv()*R.from_quat(Q[-1])).as_rotvec()
            err = err-last; pe = pe-(P[-1]-P[-2]); w = max(3, int(min(.35*T, .5)/dt))
            if np.linalg.norm(err) > 2*step+.01 or np.linalg.norm(pe) > .004:
                for i in range(w): f = (i+1)/w; f = f*f*(3-2*f); j = N-w+i; Q[j] = (R.from_quat(Q[j])*R.from_rotvec(err*f)).as_quat(); P[j] = P[j]+pe*f
                for i in range(1, N):
                    if Q[i]@Q[i-1] < 0: Q[i] = -Q[i]
        s_ = soft*(1 if re.match(r'arm|elbow|hand|neck|head', nm) else .5)
        if s_ > .2:
            m = np.arange(-int(4*s_)-1, int(4*s_)+2); K = np.exp(-.5*(m/s_)**2); K /= K.sum(); Q0, P0 = Q.copy(), P.copy()
            for i in range(N):
                ix = (i+m) % N if loop else np.clip(i+m, 0, N-1); q = Q0[ix]*np.sign(Q0[ix]@Q0[i]+1e-12)[:, None]; Q[i] = unit((q*K[:, None]).sum(0)); P[i] = (P0[ix]*K[:, None]).sum(0)
        if loop: Q = np.vstack([Q, Q[0]]); P = np.vstack([P, P[0]])
        rs = R.from_quat(Q); keep = {0, len(Q)-1}
        def split(a, b):
            if b-a < 2: return
            v = (rs[a].inv()*rs[b]).as_rotvec(); f = (np.arange(a+1, b)-a)/(b-a); e = np.maximum((((rs[a]*R.from_rotvec(v*f[:, None])).inv()*rs[a+1:b]).magnitude())/.007, np.linalg.norm(P[a]+(P[b]-P[a])*f[:, None]-P[a+1:b], axis=1)/.002)
            i = int(e.argmax())
            if e[i] > 1: at = a+1+i; keep.add(at); split(a, at); split(at, b)
        split(0, len(Q)-1); E = rs.as_euler('xyz', degrees=True); out[nm] = []
        for i in sorted(keep):
            if loop and i == len(Q)-1: continue
            d = dict(t=min(round(i*dt, 4), math.floor(T*1e4)/1e4), rot=[round(float(x), 1) for x in E[i]], ease='linear')
            if np.abs(P).max() > .0005: d['pos'] = [round(float(x), 4) for x in P[i]]
            out[nm].append(d)
    return dict(clip, tracks=out)
def sway(rig, clip, hints=None):
    h = hints or {}; r = Rig(rig); T = clip['length']; loop = clip.get('looping', True)
    free = {x for p in r.panels for x in p} | {x for c in r.chains for x in c} | {x for x in (r.lamp, r.pole) if x}
    tr = {r.ix[n]: Track(k, T, loop) for n, k in clip['tracks'].items() if n in r.ix and n not in free}
    air = np.array([-float(h.get('wind', clip.get('speed') or 0)), float(h.get('rise', 0)), float(h.get('side', 0))])
    n = max(2, int(round(T*HZ))); dt = T/n; pi = r.ix.get(r.pole); li = r.ix.get(r.lamp); hi = r.ix['hips']
    slide = h.get('slide', '0:0'); flutter = float(h.get('flutter', min(1.0, np.linalg.norm(air)/5)))
    frames = []; hook = []
    for k in range(n+1):
        t = min(T, k*dt); loc = {i: x.at(t % T if loop else t) for i, x in tr.items()}; Q, P = r.fk(loc)
        if pi is not None:   # the pole: slides through the hand, its hook to the front
            j = r.par[pi]; ax = Q[j].apply(POLE_AXIS)
            f = Q[hi].apply([1, 0, 0]); f = unit(np.array([f[0], 0, f[2]])+1e-6); w = min(1, max(0, (abs(ax@f)-.72)/.24)); w = w*w*(3-2*w); want = f*(1-w)+np.array([0, w*np.sign(ax@f), 0])
            if 'hook' in h: want = Q[hi].apply([float(x) for x in h['hook'].split(',')])
            hook.append(unit(want-ax*(want@ax)))
        frames.append((loc, Q, P))
    if pi is not None:
        X = np.array(hook); w = max(1, int(.035*HZ)); K_ = np.exp(-.5*(np.arange(-3*w, 3*w+1)/w)**2); K_ /= K_.sum(); m_ = np.arange(-3*w, 3*w+1)
        for k in range(n+1):
            loc, Q, P = frames[k]; j = r.par[pi]; ax = Q[j].apply(POLE_AXIS); i_ = (k+m_) % n if loop else np.clip(k+m_, 0, n)
            x = (X[i_]*K_[:, None]).sum(0); x = unit(x-ax*(x@ax)); M = R.from_matrix(np.column_stack([x, ax, np.cross(x, ax)])); d = -ax*curve(slide, k*dt)-Q[j].apply(POLE_OUT)
            loc[pi] = (Q[j].inv()*M*POLE_REST.inv(), Q[j].inv().apply(d)); Q, P = r.fk(loc); frames[k] = (loc, Q, P)
    # body velocities are in the movement; the air blows against it
    N = len(r.panels); g = np.array([0, -9.8, 0])
    if N:
        A = [r.ix[a] for a, _ in r.panels]; B = [r.ix[b] for _, b in r.panels]; W = np.array([r.piv[a] for a in A]); U = np.array([r.piv[b] for b in B]); Lw = U*float(h.get('lowlen', 1.0))
        rad0 = np.array([unit(np.array([w[0]/.8, 0, w[2]])) for w in W]); lu, ll = np.linalg.norm(U, axis=1), np.linalg.norm(Lw, axis=1); tan0 = np.cross([0, 1, 0], rad0)
        order = np.argsort(np.arctan2(rad0[:, 2], rad0[:, 0])); nb1, nb2 = np.empty(N, int), np.empty(N, int); nb1[order] = np.roll(order, 1); nb2[order] = np.roll(order, -1)
        nbw = np.array([[.0 if rad0[i]@rad0[j] < .2 else 1.0 for j in (nb1[i], nb2[i])] for i in range(N)])
        legs = [(r.ix[a], r.ix[b], ra, rb) for a, b, ra, rb in (('leg_l', 'knee_l', .095, .085), ('knee_l', 'foot_l', .1, .085), ('leg_r', 'knee_r', .095, .085), ('knee_r', 'foot_r', .1, .085)) if a in r.ix and b in r.ix]
        ks, kd, kc = float(h.get('stiff', 22)), float(h.get('damp', 5)), float(h.get('drag', 1.5))
        flare = np.full(N, float(h.get('flare', .5))); flare = np.where(rad0[:, 0] < .3, np.maximum(flare, float(h.get('back', 0))), flare)
        def lid(x, base, l, f):   # a panel never lifts further out than this
            e = H.inv().apply(x-base); e /= np.maximum(np.linalg.norm(e, axis=1), 1e-6)[:, None]; hi_ = (e[:, 1] > -f) & (f > 0)
            if hi_.any(): s_ = np.linalg.norm(e[:, [0, 2]], axis=1); w_ = np.where(hi_, np.sqrt(1-f*f)/np.maximum(s_, 1e-6), 1); e[:, 0] *= w_; e[:, 2] *= w_; e[:, 1] = np.where(hi_, -f, e[:, 1]); return np.where(hi_[:, None], base+H.apply(e)*l[:, None], x)
            return x
        cp = float(h.get('couple', .12)); shin = float(h.get('shin', 1))
    S = [dict(ix=[r.ix[x] for x in c]) for c in r.chains]
    for s in S:
        s['len'] = [float(np.linalg.norm(r.piv[s['ix'][k+1]])) for k in range(len(s['ix'])-1)]; s['len'].append(s['len'][-1] if s['len'] else .3)
        s['rest'] = [r.piv[s['ix'][k+1]] for k in range(len(s['ix'])-1)]; s['rest'].append(s['rest'][-1] if s['rest'] else np.array([0, -.3, 0]))
    st = None; cyc = 5 if loop else 1; pre = 0 if loop else HZ; out = [None]*(n+1)
    steps = [(0, 0)]*pre+[(c, k) for c in range(cyc) for k in range(n)]+[(cyc-1, n)]
    ph = np.random.default_rng(3).uniform(0, 6.28, 8)
    for c, k in steps:
        loc, Q, P = frames[k]; t = k*dt; H = Q[hi]; hp = P[hi]
        w1, w2 = max(1, round(1.3*T)), max(2, round(2.9*T)); gust = 1+flutter*(.18*math.sin(2*math.pi*w1*t/T+ph[0])+.22*math.sin(2*math.pi*w2*t/T+ph[1]))
        blow = air*gust+flutter*np.array([0, 1.1*math.sin(2*math.pi*w2*t/T+ph[2]), .9*math.sin(2*math.pi*w1*t/T+ph[3])])
        if N:
            top = hp+H.apply(W); r1 = top+H.apply(U); r2 = r1+H.apply(Lw); rad, tan = H.apply(rad0), H.apply(tan0)
        if st is None:
            st = {}
            if N: st.update(a=r1.copy(), b=r2.copy(), va=np.zeros((N, 3)), vb=np.zeros((N, 3)), o1=r1, o2=r2)
            for s in S:
                p = P[s['ix'][0]]; s['x'] = []; q = Q[r.par[s['ix'][0]]]
                for u in s['rest']: p = p+q.apply(u); s['x'].append(p)
                s['v'] = [np.zeros(3) for _ in s['x']]
            if li is not None: st['lamp'] = P[li]+np.array([0, -.165, 0]); st['lv'] = np.zeros(3)
        if N:
            R1, R2 = (r1-st['o1'])/dt, (r2-st['o2'])/dt; st['o1'], st['o2'] = r1, r2
            a, b = st['a'], st['b']; fl = .5*flutter*np.sin(2*math.pi*w2*t/T+np.arange(N)*1.9)[:, None]*rad*9
            va = st['va']+dt*(g*.55+ks*1.6*(r1-a)-kd*(st['va']-R1)-kc*(st['va']-blow)*.5+fl*.4); vb = st['vb']+dt*(g*.8+ks*(r2-b)-kd*(st['vb']-R2)-kc*(st['vb']-blow)+fl)
            na, nb = a+va*dt, b+vb*dt
            da, db = na-r1, nb-r2; na = na+cp*((da[nb1]-da)*nbw[:, :1]+(da[nb2]-da)*nbw[:, 1:]); nb = nb+cp*((db[nb1]-db)*nbw[:, :1]+(db[nb2]-db)*nbw[:, 1:])
            for _ in range(3):
                for (i, j, ra, rb) in legs:
                    pa, ab = P[i], P[j]-P[i]; L2 = ab@ab
                    if not shin and r.names[i][:4] == 'knee': continue
                    for w, upper in ((.5, 1), (1.0, 1), (.5, 0), (1.0, 0))[:4 if shin else 2]:
                        base, end = (top, na) if upper else (na, nb); x0 = base+(end-base)*w
                        for lat in (-.075, 0, .075):
                            x = x0+tan*lat; f = np.clip(((x-pa)@ab)/L2, 0, 1); dd = x-(pa+ab*f[:, None]); rr = ra+(rb-ra)*f+.012; tt = (dd*tan).sum(1); s_ = (dd*rad).sum(1); up_ = dd-tan*tt[:, None]-rad*s_[:, None]
                            m = rr*rr-tt*tt-(up_*up_).sum(1); need = np.sqrt(np.maximum(m, 0))-s_; need = np.where((m > 0) & (need > 0) & (s_ > -.4), need, 0)[:, None]*rad
                            if upper: na = na+need*w
                            else: nb = nb+need*w; na = na+need*(1-w)
                # never inside the body
                inn = ((na-top)*rad).sum(1); na = na+rad*np.maximum(0, -.02-inn)[:, None]
                na, nb = lid(na, top, lu, flare), nb; nb = lid(nb, na, ll, flare*.6)
                e = na-top; na = top+e*(lu/np.maximum(np.linalg.norm(e, axis=1), 1e-6))[:, None]
                e = nb-na; nb = na+e*(ll/np.maximum(np.linalg.norm(e, axis=1), 1e-6))[:, None]; nb[:, 1] = np.maximum(nb[:, 1], .02)
            st['va'], st['vb'] = np.clip((na-a)/dt, -14, 14), np.clip((nb-b)/dt, -14, 14); st['a'], st['b'] = na, nb
        for s in S:
            p = P[s['ix'][0]]; q = Q[r.par[s['ix'][0]]]; ch = r.ix['chest']; body = [(P[ch]+Q[ch].apply([0, .1, 0]), .235), (P[ch]+Q[ch].apply([0, -.05, 0]), .2), (hp+H.apply([0, .05, 0]), .2)]
            for m in range(len(s['x'])):
                x, v = s['x'][m], s['v'][m]; free_ = p+q.apply(HANG)*s['len'][m]; fl = flutter*3.5*np.array([.2, math.sin(2*math.pi*w2*t/T-m*1.1), math.cos(2*math.pi*w1*t/T-m*.9)])
                v = v+dt*(g+(free_-x)*float(h.get('hold', 9 if m == 0 else 3))-float(h.get('taildrag', 4))*(v-blow)+fl); y = x+v*dt
                for cc, rr in body:
                    d = y-cc
                    if np.linalg.norm(d) < rr: y = cc+unit(d+Q[ch].apply([-.04, 0, 0]))*rr
                e = q.inv().apply(unit(y-p)); e[1] = min(e[1], float(h.get('tailup', .3))+.12*m); e[0] = min(e[0], -.1+.12*m); e[2] = np.clip(e[2], -.65, .65)
                y = p+q.apply(unit(e))*s['len'][m]; y[1] = max(y[1], .03); s['v'][m] = np.clip((y-x)/dt, -8, 8); s['x'][m] = y; p = y
        if li is not None:
            p = P[li]; v = st['lv']+dt*(g*1.5-4.5*st['lv']+.35*air); e = unit(st['lamp']+v*dt-p); lm = math.radians(float(h.get('lampmax', 48))); a_ = math.acos(max(-1, min(1, -e[1])))
            if a_ > lm: side = unit(np.array([e[0], 0, e[2]])); e = side*math.sin(lm)-np.array([0, math.cos(lm), 0])
            y = p+e*.165; st['lv'] = np.clip((y-st['lamp'])/dt, -9, 9); st['lamp'] = y
        if c == cyc-1:
            res = dict(loc)
            for m in range(N):
                qa = align(U[m], H.inv().apply(na[m]-top[m])); res[A[m]] = (qa, np.zeros(3)); res[B[m]] = (align(Lw[m], (H*qa).inv().apply(nb[m]-na[m])), np.zeros(3))
            for s in S:
                q = Q[r.par[s['ix'][0]]]; p = P[s['ix'][0]]
                for m, i in enumerate(s['ix']): z = align(s['rest'][m], q.inv().apply(s['x'][m]-p)); res[i] = (z, np.zeros(3)); q = q*z; p = s['x'][m]
            if li is not None: q = Q[pi]; res[li] = (align(LAMP_DOWN, q.inv().apply(st['lamp']-P[li])), np.zeros(3))
            out[k] = res
    # keys: 30 a second, those left out that a straight line gives anyway
    marks = [min(n, round(x*n/max(1, round(T*OUT)))) for x in range(max(1, round(T*OUT))+1)]; tracks = {a: b for a, b in clip['tracks'].items() if a not in free}
    if loop and N+len(S):   # close the seam: the first moment is the last one of the cycle before
        pass
    for nm in sorted(free, key=lambda x: r.ix[x]):
        i = r.ix[nm]; qs = [out[k][i][0] for k in marks]; ps = [out[k][i][1] for k in marks]; tol = math.radians(.8 if nm == r.pole else 1.6); keep = {0, len(marks)-1}
        def split(a, b):
            if b-a < 2: return
            v = (qs[a].inv()*qs[b]).as_rotvec(); worst, at = 1.0, None
            for m in range(a+1, b):
                f = (m-a)/(b-a); e = max((((qs[a]*R.from_rotvec(v*f)).inv()*qs[m]).magnitude())/tol, np.linalg.norm(ps[a]+(ps[b]-ps[a])*f-ps[m])/.006)
                if e > worst: worst, at = e, m
            if at: keep.add(at); split(a, at); split(at, b)
        split(0, len(marks)-1); ks = []
        for m in sorted(keep):
            if loop and m == len(marks)-1: continue
            d = dict(t=min(round(T*marks[m]/n, 4), math.floor(T*1e4)/1e4), rot=[round(float(x), 1) for x in qs[m].as_euler('xyz', degrees=True)], ease='linear')
            if np.abs(ps[m]).max() > .0005: d['pos'] = [round(float(x), 4) for x in ps[m]]
            ks.append(d)
        tracks[nm] = ks
    return dict(clip, tracks=tracks)
HANG = unit(np.array([-.12, -1.0, 0]))
# How the pole lies in the hand and the lantern on the pole in the model at rest (wick.clay): set from the rig by people.py.
POLE_OUT = np.array([0, 0, .2]); POLE_AXIS = unit(np.array([1, -.18, 0])); POLE_REST = align(np.array([0, 1.0, 0]), POLE_AXIS); LAMP_DOWN = -POLE_AXIS
