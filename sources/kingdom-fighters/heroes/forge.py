"""The original's own low-poly models (its tools/lowpoly: people, armor, weapons, in 95 px a man) made into voxels
that hang on our skeleton. KF names the original's folder. Everything is measured from the joint it hangs on:
x forward, y up, z right, metres."""
import math, os, sys, zlib
import numpy as np
from scipy import ndimage as nd
KF = os.environ.get('KF', '/home/user/kingdomfighters'); sys.dont_write_bytecode = True
sys.path[:0] = [KF+'/tools/lowpoly', KF+'/tools']
import armor as A, weapons as W, looks as LK, human as H, family_sash as FS   # noqa: E402  the original's
from mesh import Mesh, tube, sphere, box, cone                                # noqa: E402
W1 = .0150          # a pixel's width in metres
# Colours ---------------------------------------------------------------------------------------------------------
SKIN = ['#e6c9b2', '#d9a77c', '#b27a52', '#835436', '#553322']     # the second is the one the models are made in
HAIR = ['#36323a', '#4a3426', '#8a5a3a', '#b5582c', '#d0a75a', '#e6e2da']
FAMILY = ['#c4283a', '#2c7ad6', '#3a9a4a', '#e8b83a', '#8a4ad0', '#ece6d6', '#2ab0a8', '#e0689a']
hexc = lambda h: tuple(int(h[i:i+2], 16) for i in (1, 3, 5)); tohex = lambda c: '#%02x%02x%02x' % tuple(int(max(0, min(255, round(v)))) for v in c)
PAL = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'palette.json')
def lab(c):
    c = np.asarray(c, float)/255; c = np.where(c > .04045, ((c+.055)/1.055)**2.4, c/12.92)
    x = c@np.array([[.4124, .2126, .0193], [.3576, .7152, .1192], [.1805, .0722, .9505]])/np.array([.9505, 1, 1.089]); f = np.where(x > .008856, np.cbrt(x), 7.787*x+16/116)
    return np.stack([116*f[..., 1]-16, 500*(f[..., 0]-f[..., 1]), 200*(f[..., 1]-f[..., 2])], -1)
def colours(meshes, nramp=54, nglow=13):
    """Few colours that stand for all: a list for what is lit and one for what glows."""
    import collections, json
    C, G = collections.Counter(), collections.Counter()
    for m in meshes:
        a = np.linalg.norm(np.cross(m.tris[:, 1]-m.tris[:, 0], m.tris[:, 2]-m.tris[:, 0]), axis=1)
        for c, g, ar in zip(m.cols[:, :3].astype(int), m.glow, a): (G if g else C)[tuple(int(v) for v in c)] += min(ar, 60)
    def group(cnt, k):
        cs = np.array(list(cnt)); w = np.array([cnt[tuple(c)] for c in cs])**.6; L = lab(cs); rnd = np.random.default_rng(5); cen = [L[np.argmax(w)]]
        while len(cen) < min(k, len(cs)):
            d = np.min([((L-c)**2).sum(1) for c in cen], 0); cen.append(L[np.argmax(d*w**.5)])
        cen = np.array(cen)
        for _ in range(40):
            i = np.argmin(((L[:, None]-cen[None])**2).sum(-1), 1); cen = np.array([np.average(L[i == j], axis=0, weights=w[i == j]) if (i == j).any() else cen[j] for j in range(len(cen))])
        i = np.argmin(((L[:, None]-cen[None])**2).sum(-1), 1); return [tohex(np.average(cs[i == j], axis=0, weights=w[i == j])) for j in range(len(cen)) if (i == j).any()]
    json.dump(dict(ramp=group(C, nramp), glow=group(G, nglow)), open(PAL, 'w'), indent=1)
class Palette:
    def __init__(s):
        import json
        p = json.load(open(PAL)); s.r = SKIN+HAIR+FAMILY+p['ramp']; s.g = p['glow']; s.names = ['air']+[f'hr_{n}{i}_{k}' for n, l in (('skin', SKIN), ('hair', HAIR), ('fam', FAMILY), ('c', p['ramp'])) for i in range(1, len(l)+1) for k in range(3)]+[f'hr_glow{i+1}' for i in range(len(s.g))]
        s.lr = lab([hexc(c) for c in s.r]); s.lg = lab([hexc(c) for c in s.g]); s.first = len(SKIN+HAIR+FAMILY)
    def define(s, m):
        n = 1
        for c in s.r:
            b = np.array(hexc(c), float); metal = max(b)-min(b) < 26 and 70 < b.mean() < 235
            for q in (b*[.68, .66, .72], b, b+(255-b)*.20): m.call('material_define', dict(name=s.names[n], color=tohex(q), roughness=.5 if metal else .85, variation=.04)); n += 1
        for c in s.g: m.call('material_define', dict(name=s.names[n], color=c, emission=.85, variation=0, roughness=.6)); n += 1
    def index(s, cols, glow):
        """For each triangle its first material number (dark shade) and how many shades it has."""
        L = lab(cols[:, :3]); i = s.first+np.argmin(((L[:, None]-s.lr[None, s.first:])**2).sum(-1), 1)
        for k, c in enumerate(s.r[:s.first]): i[(np.abs(cols[:, :3]-hexc(c)) < 1.5).all(1)] = k      # skin, hair and family colours are meant exactly
        i[(np.abs(cols[:, :3]-hexc(H.SKIN_DARK)) < 1.5).all(1)] = 1
        return np.where(glow, 1+3*len(s.r)+np.argmin(((L[:, None]-s.lg[None])**2).sum(-1), 1), 1+3*i)
# From triangles to voxels ----------------------------------------------------------------------------------------------
def voxels(m, pal, detail=4, thick=0.0, axis=None, solid=True):
    """m: a Mesh already in metres of its part. -> (array of material numbers, its box's middle from the joint)."""
    v = .0625/detail; T = m.tris; n = np.cross(T[:, 1]-T[:, 0], T[:, 2]-T[:, 0]); ar = np.linalg.norm(n, axis=1)
    ok = ar > 1e-9; T, n, ar = T[ok], n[ok]/ar[ok, None], ar[ok]; first = pal.index(m.cols[ok], m.glow[ok]); glow = m.glow[ok]
    mid = T.reshape(-1, 3); c0 = (mid.min(0)+mid.max(0))/2 if axis is None else np.array(axis, float)
    out = np.sign(((T.mean(1)-c0)*n).sum(1)); n = n*np.where(out == 0, 1, out)[:, None]
    # each facet keeps one shade: lit from above and in front, a little different from its neighbour
    j = ((np.arange(len(T))*2654435761) % 97)/97-.5; lit = .62*n[:, 1]+.30*n[:, 0]+.16*n[:, 2]+.34*j; shade = np.where(lit < -.16, 0, np.where(lit > .36, 2, 1)); num = np.where(glow, first, first+shade)
    P, I = [], []
    e = np.stack([np.linalg.norm(T[:, a]-T[:, b], axis=1) for a, b in ((0, 1), (1, 2), (2, 0))], 1).max(1); k = np.maximum(1, np.ceil(e/(v*.45)).astype(int))
    for q in np.unique(k):
        s = np.nonzero(k == q)[0]; a, b = np.meshgrid(np.arange(q+1), np.arange(q+1), indexing='ij'); u = a+b <= q; a, b = a[u]/q, b[u]/q; w = np.stack([1-a-b, a, b], 1)
        p = np.einsum('kc,tcd->tkd', w, T[s]); P.append(p.reshape(-1, 3)); I.append(np.repeat(s, len(w)))
        if thick: P.append((p-n[s][:, None]*thick).reshape(-1, 3)); I.append(np.repeat(s, len(w)))
    P, I = np.concatenate(P), np.concatenate(I); g = np.floor(P/v+1e-4).astype(int); lo = g.min(0); g -= lo; dim = g.max(0)+1
    # where facets share a voxel the outer one shows, and what glows before what does not
    r = ((P-c0)**2).sum(1)+glow[I]*9; o = np.argsort(r, kind='stable'); a = np.zeros(dim, np.uint8); a[tuple(g[o].T)] = num[I[o]]
    if solid:
        full = nd.binary_fill_holes(a > 0); hole = full & (a == 0)
        if hole.any(): near = nd.distance_transform_edt(a == 0, return_indices=True, return_distances=False); a[hole] = a[tuple(x[hole] for x in near)]
    return a, [round(float(x), 4) for x in (lo+dim/2)*v]
_root = {}
def root(m):
    if id(m) not in _root: r = m.call('project_info'); _root[id(m)] = r.get('path') or r.get('root') or r['project']['path']
    return _root[id(m)]
def reskin(a, k):
    """The same piece on another skin (0 to 4); None when no skin shows."""
    s = (a >= 4) & (a <= 6)
    return np.where(s, a.astype(int)+3*(k-1), a).astype(np.uint8) if s.any() else None
def rehair(a, k):
    h = 3*len(SKIN)+1; s = (a >= h) & (a < h+3); return np.where(s, a.astype(int)+3*k, a).astype(np.uint8)
def save(m, name, vox, pal, detail):
    a, c = vox; p = root(m); os.makedirs(p+'/assets/import', exist_ok=True); f = 'assets/import/hr_tmp.npy'
    np.save(f'{p}/{f}', a); m.call('voxels_import', dict(path=f, materials=pal.names, prefab=name, detail=detail, overwrite=True)); os.remove(f'{p}/{f}'); return c
# The original's measures on our joints -----------------------------------------------------------------------------------
from bones import at                                                        # noqa: E402
def knots(z, a, b): return np.interp(z, a, b)+np.where(z < a[0], (z-a[0])*(b[1]-b[0])/(a[1]-a[0]), 0)+np.where(z > a[-1], (z-a[-1])*(b[-1]-b[-2])/(a[-1]-a[-2]), 0)
BZ = ([0, 4.2, 14, 26, 31.5, 41, 55], [0, .066, at('knee_r')[1], at('hips')[1], at('spine')[1], at('chest')[1]+.0, at('neck')[1]])
def body_pt(p, w=W1): return np.stack([p[:, 1]*w, knots(p[:, 2], *BZ), -p[:, 0]*w], 1)
def head_pt(p, w=W1): return np.stack([p[:, 1]*w+at('head')[0], at('head')[1]+(p[:, 2]-55.6)*w, -p[:, 0]*w], 1)
AZ = ([-25, -20.5, -17.5, -11, 0], [-.58, -.505, at('hand_r')[1]-at('arm_r')[1], at('elbow_r')[1]-at('arm_r')[1], 0])
def arm_pt(p, w=W1): return np.stack([p[:, 1]*w, knots(p[:, 2], *AZ), -p[:, 0]*w], 1)
def pick(m, keep): return Mesh(m.tris[keep], m.cols[keep], m.glow[keep], m.hold[keep])
def crop(m, axis, lo, hi):
    """The part of a mesh between two planes: triangles are cut, not sorted."""
    T, C, G = m.tris, m.cols, m.glow
    for s, d in ((1, lo), (-1, -hi)):
        if not np.isfinite(d): continue
        o, oc, og = [], [], []
        for t, c, g in zip(T, C, G):
            h = t[:, axis]*s-d; k = h >= 0
            if k.all(): o.append(t); oc.append(c); og.append(g); continue
            if not k.any(): continue
            poly = []
            for i in range(3):
                a, b = t[i], t[(i+1) % 3]; ha, hb = h[i], h[(i+1) % 3]
                if ha >= 0: poly.append(a)
                if (ha >= 0) != (hb >= 0): poly.append(a+(b-a)*ha/(ha-hb))
            for i in range(1, len(poly)-1): o.append([poly[0], poly[i], poly[i+1]]); oc.append(c); og.append(g)
        T, C, G = np.array(o).reshape(-1, 3, 3), np.array(oc).reshape(-1, 4), np.array(og, bool)
    return Mesh(T, C, G, np.zeros(len(T), bool))
def on(m, bone):
    """From the standing figure to the joint of a bone."""
    j = np.array(at(bone)); return m.apply(lambda p: p-j)
def tint(m, table):
    """Swaps colours: {old: new}."""
    m = m.copy(); src = m.cols[:, :3].copy()
    for a, b in table.items(): m.cols[(np.abs(src-hexc(a)) < 1).all(1), :3] = hexc(b)
    return m
