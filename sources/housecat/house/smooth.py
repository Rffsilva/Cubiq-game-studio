"""The furniture as smooth Clay models: every brush that house.py paints from the living room on is written down as a
shape, a little larger than its blocks. The blocks stay underneath: cats and mice stand on them and bump into them.
  python3 smooth.py OUTDIR   writes set_NN.clay and set.json (name, place)"""
import sys, os, json, re, colorsys
import numpy as np
H = os.path.dirname(os.path.abspath(__file__)); GROW = .045; START = '# ---------------------------------------------------------------- living room'
FLAT = dict(sofa_rust='#d9805f', sofa_rust_light='#e6957a', cloth_teal='#6fa3a3', cloth_mustard='#e9c26a', cloth_cream='#f5ead2', cloth_navy='#6b7fa8', walnut='#a87a55', walnut_dark='#8a6044', pine='#e6c795',
    trim_white='#f8f1e2', cabinet_blue='#8fb3bd', cabinet_line='#769ca8', counter_top='#737a80', steel_soft='#ccd2d3', black_soft='#4a4a55', houseplant='#74a862', houseplant_light='#9cc77c', plush='#ead9bd', screen_off='#39414c', dirt='#7a5a44')
def tint(c):
    h, l, s = colorsys.rgb_to_hls(*[int(c[i:i+2], 16)/255 for i in (1, 3, 5)])
    return '#'+''.join(f'{int(max(0, min(1, v))*255):02x}' for v in colorsys.hls_to_rgb(h, .30+.68*l, min(1, s*.95)))
def record():
    src = open(H+'/house.py').read(); a, b = src.split(START); ns = dict(__name__='house', __file__=H+'/house.py'); exec(a, ns); R = []
    air = ns['AIR']; name = lambda m: ns['MATS'][m]
    def note(kind, lo, hi, m, **k):
        if np.ndim(m) == 0 and name(int(m)) not in ('glass', 'water', 'keep', 'mouse_dark'): R.append(dict(kind=kind, lo=np.array(lo, float), hi=np.array(hi, float), m=int(m), **k))
    old = {n: ns[n] for n in ('box', 'rbox', 'cyl', 'ball', 'rod', 'picture')}; quiet = [0]
    def wrap(n, f):
        def g(*a, **k):
            if not quiet[0]: f(*a, **k)
            return old[n](*a, **k)
        ns[n] = g
    wrap('box', lambda lo, hi, m: note('box', np.minimum(lo, hi), np.maximum(lo, hi), m, r=.0)); wrap('rbox', lambda lo, hi, m, r=.2: note('box', lo, hi, m, r=r))
    def cyl(x, z, y0, y1, r, m, r1=None, ax='y'):
        q = max(r, r1 or r); note('cyl', (x-q, y0, z-q), (x+q, y1, z+q), m, r=(r, r1 or r))
    wrap('cyl', cyl); wrap('ball', lambda c, r, m, s=(1, 1, 1): note('ball', np.array(c)-r*np.array(s), np.array(c)+r*np.array(s), m))
    wrap('rod', lambda a, b, r, m: note('rod', np.minimum(a, b)-r, np.maximum(a, b)+r, m, a=a, b=b, r=r))
    def picture(ax, at, a, b, y0, y1, kind=0, s=1):
        def B(u0, u1, v0, v1, d0, d1, m):
            u0, u1 = a+(b-a)*u0, a+(b-a)*u1; v0, v1 = y0+(y1-y0)*v0, y0+(y1-y0)*v1; p, q = sorted((at+s*d0, at+s*d1)); lo, hi = ((u0, v0, p), (u1, v1, q)) if ax == 'z' else ((p, v0, u0), (q, v1, u1)); note('box', lo, hi, m, r=0)
        B(0, 1, 0, 1, 0, .2, ns['walnut2']); B(.09, .91, .09, .91, .1, .22, ns['sky'] if kind < 2 else ns['cream']); B(.09, .91, .09, .38, .1, .24, ns['hill'] if kind < 2 else ns['teal'])
        if kind > 1: B(.3, .6, .38, .7, .1, .24, ns['mustard'])
        else: u, v = a+(b-a)*.7, y0+(y1-y0)*.68; c = np.array((u, v, at+s*.2) if ax == 'z' else (at+s*.2, v, u)); e = np.array((.22, .22, .06) if ax == 'z' else (.06, .22, .22)); note('ball', c-e, c+e, ns['sun'])
        quiet[0] += 1; old['picture'](ax, at, a, b, y0, y1, kind, s); quiet[0] -= 1
    ns['picture'] = picture; real = ns['curtains']
    def curtains():
        for ax, at, a, b, top in ns['later']:
            for p, q in ((a-1.3, a+.3), (b-.3, b+1.3)):
                n = 5; w = (q-p)/n
                for k in range(n):
                    u = p+w*(k+.5); o = at+(.05 if k % 2 else -.05); e = w*.62; lo, hi = ((u-e, .33, o-.24), (u+e, top+.5, o+.24)) if ax == 'z' else ((o-.24, .33, u-e), (o+.24, top+.5, u+e)); note('box', lo, hi, ns['curtain'], r=.23)
        real()
    ns['curtains'] = curtains; exec(b, ns); return R, ns
def clusters(R):
    par = list(range(len(R)))
    def f(i):
        while par[i] != i: par[i] = par[par[i]]; i = par[i]
        return i
    for i, a in enumerate(R):
        for j in range(i):
            b = R[j]
            if (a['lo'] < b['hi']+.03).all() and (b['lo'] < a['hi']+.03).all(): par[f(i)] = f(j)
    out = {}
    for i, a in enumerate(R): out.setdefault(f(i), []).append(a)
    return list(out.values())
def clay(n, g, ns):
    lo = np.min([a['lo'] for a in g], 0); hi = np.max([a['hi'] for a in g], 0); O = np.array([(lo[0]+hi[0])/2, lo[1], (lo[2]+hi[2])/2]); used = []; L = ['part main at=0,0,0']; F = lambda v: ','.join(f'{x:.3f}' for x in v)
    for a in g:
        m = ns['MATS'][a['m']]; cut = a['m'] == ns['AIR']; e = -GROW if cut else GROW; t = 'cut ' if cut else ''
        if not cut and m not in used: used.append(m)
        c = '' if cut else f' color={m}'; mid = (a['lo']+a['hi'])/2-O; size = a['hi']-a['lo']+2*e; k = a['kind']
        if size.min() <= .01: continue
        if k == 'box': r = min(max(a['r'], .05 if not cut else 0)+(0 if cut else .02), size.min()*.49); L.append(f'  {t}box at={F(mid)} size={F(size)} round={r:.3f}{c}')
        elif k == 'cyl': p = mid.copy(); q = mid.copy(); p[1] = a['lo'][1]-e-O[1]; q[1] = a['hi'][1]+e-O[1]; rr = a['r']; L.append(f'  {t}cyl {F(p)} {F(q)} r={rr[0]+e:.3f},{rr[1]+e:.3f}{"" if cut else f" round={min(.05, .3*(q[1]-p[1])):.3f}"}{c}')
        elif k == 'ball': L.append(f'  {t}ball at={F(mid)} size={F(size)}{c}')
        else: L.append(f'  {t}tube {F(np.array(a["a"])-O)} {F(np.array(a["b"])-O)} r={a["r"]+e*.8:.3f}{c}')
    col = lambda m: FLAT.get(m) or tint((ns['DEF'].get(m) or {}).get('color') or '#888888'); glow = lambda m: ' glow=0.5' if m in ('odd_glow',) else ''
    return '\n'.join([f'model {n} "a piece of the house"', 'style anime outline=1']+[f'color {m} {col(m)} rough=1{glow(m)}' for m in used]+L+['part bit on main at=0,0.1,0', f'  ball at=0,0,0 size=0.02 color={used[0]}'])+'\n', [float(round(v, 4)) for v in O], [float(v) for v in hi-lo]
if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); R, ns = record(); S = []
    for i, g in enumerate(sorted((g for g in clusters([r for r in R]) if any(a['m'] != ns['AIR'] for a in g)), key=lambda g: tuple(np.min([a['lo'] for a in g], 0)))):
        n = f'set_{i:02d}'; t, at, size = clay(n, g, ns); open(f'{out}/{n}.clay', 'w').write(t); S.append(dict(name=n, at=at, size=size, shapes=len(g))); print(n, at, [round(v, 1) for v in size], len(g), sorted({ns['MATS'][a['m']] for a in g})[:4])
    json.dump(S, open(out+'/set.json', 'w'))
