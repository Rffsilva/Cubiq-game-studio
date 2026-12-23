"""What people wear and hold: the original's models cut into the pieces that hang on our joints."""
import sys
import numpy as np
import forge as F
from forge import A, W, H, LK, FS, Mesh
from bones import at
CAPE = 254.          # the opacity that marks cloth hanging down the back
def _mark(f):
    def g(*a, **k):
        m = f(*a, **k); m.cols[:, 3] = CAPE; return m
    return g
for name in ('cape', 'cloak'):
    old = {getattr(x, name) for x in list(sys.modules.values()) if getattr(x, '__file__', None) and 'lowpoly' in str(x.__file__) and callable(getattr(x, name, None))}
    new = {f: _mark(f) for f in old}
    for x in list(sys.modules.values()):
        if getattr(x, '__file__', None) and 'lowpoly' in str(x.__file__) and getattr(x, name, None) in new: setattr(x, name, new[getattr(x, name)])
clean = lambda m: F.pick(m, ~m.hold)
part = lambda m, keep: F.pick(m, keep) if keep.any() else None
def hat(m): return F.on(clean(m).apply(F.head_pt), 'hat')
def chest(m):
    """-> chest, skirt, cape"""
    m = clean(m); c = m.cols[:, 3] == CAPE; hang = c | ((m.tris[:, :, 1].max(1) < -7) & (m.tris[:, :, 2].min(1) < 40))
    if not c.any() and np.linalg.norm(np.cross(m.tris[hang, 1]-m.tris[hang, 0], m.tris[hang, 2]-m.tris[hang, 0]), axis=1).sum() < 160: hang[:] = False
    cp, b = part(m, hang), part(m, ~hang); out = {}
    if cp: out['cape'] = F.on(cp.apply(F.body_pt), 'cape')
    if b:
        up, low = F.crop(b, 2, 31, np.inf), F.crop(b, 2, -np.inf, 31)
        if len(up.tris): out['chest'] = F.on(up.apply(F.body_pt), 'chest')
        if len(low.tris): out['skirt'] = F.on(low.apply(F.body_pt), 'hips')
    return out
def gloves(m):
    m = clean(m).apply(F.arm_pt); y = at('elbow_r')[1]-at('arm_r')[1]; out = {}
    up, low = F.crop(m, 1, y-.03, np.inf), F.crop(m, 1, -np.inf, y+.03)
    if len(up.tris): out['arm'] = up
    if len(low.tris): out['elbow'] = low.move(0, -y, 0)
    return out
def pants(m):
    m = clean(m); out = {}
    leg = F.pick(m, (m.tris[:, :, 0].mean(1) < -.6))
    def cut(a, b, bone): 
        c = F.crop(leg, 2, a, b)
        if len(c.tris): out[bone] = F.on(c.apply(F.body_pt), bone+'_r')
    cut(4.6, 15.2, 'knee'); cut(-np.inf, 4.6, 'foot')
    hip = F.crop(m, 2, 23, np.inf)
    if len(hip.tris): out['skirt'] = F.on(hip.apply(F.body_pt), 'hips')
    return out
def thigh(): return F.on(F.crop(F.pick(q := clean(H.base_legs(0)), q.tris[:, :, 0].mean(1) < -.6), 2, 13, 26).apply(F.body_pt), 'leg_r')
def worn(key):
    """All pieces of one of the original's sets: {bone: Mesh}."""
    out = {}
    for slot, (folder, fn) in A.SETS[key].items(): out.update(piece(slot, fn, out))
    return out
def piece(slot, fn, have=None):
    have = have or {}
    if slot == 'helm': return dict(hat=hat(fn()))
    q = chest(fn()) if slot == 'chest' else gloves(fn()) if slot in ('gloves', 'arm') else pants(fn(0))
    if 'skirt' in q and 'skirt' in have: q['skirt'] = have['skirt']+q['skirt']
    return q
DETAIL = dict(hat=8, face=8, hair=8, beard=8)
THICK = dict(cape=.012, skirt=.012, hat=.012, hair=.02, beard=.015, chest=.012)
AXIS = dict(cape=(.3, 0, 0))
# The list ------------------------------------------------------------------------------------------------------------
TIERS = dict(barbarian='tribesman warlord bloodbear jotun_king', wizard='apprentice arcane archmage starweaver', ranger='poacher duelist falconer stormfeather', cleric='acolyte dawn_vestments hierophant sun_pontiff',
             gladiator='pit_fighter gladiator myrmidon imperator', crusader='squire templar lionheart seraph', druid='grove_tender barkhide thornwarden worldroot', assassin='cutpurse shadowweave frostfang gloam_wraith',
             scholar='scribe runescribe archivist loremaster', monk='novice pilgrim iron_lotus ascended')
def sets():
    """The original's sets that people wear: classes, uniques, forms, the Kingdom's soldiers and its folk."""
    import npc_armor
    mine = set(" ".join(TIERS.values()).split())
    return [k for k in A.SETS if k in mine or k in ('leather', 'standalone', 'grunt', 'champion', 'elite') or k in npc_armor.SETS or k == 'npc_acolyte' or k.startswith(('unique_', 'form_', 'kingdom_'))]
def under(slot):
    return gloves(H.base_arm()) if slot == 'gloves' else pants(H.base_legs(0)) if slot == 'pants' else {}
def beast(kind):
    """The head a Druid wears as the wolf or the bear."""
    f, l, n, w = ('#7d8494', '#c9ced6', '#2e282c', 1.0) if kind == 'wolf' else ('#5e3c22', '#a3825f', '#2e282c', 1.12); z = H.HEAD_Z; s, c, b, t = F.sphere, F.cone, F.box, F.tube
    m = s((0, -1, z+2), (15*w, 15*w, 15), 9, 6, f)+s((0, 9, z-3), (9*w, 9, 8), 8, 5, l)
    long = 25 if kind == 'wolf' else 20
    m += t([(0, 10, z-2), (0, long, z-5)], [7*w, 4.2*w], 7, f)+t([(0, 9, z-7), (0, long-2, z-9)], [5.5*w, 3*w], 6, l)+s((0, long, z-2.5), (3, 2.4, 2.2), 6, 4, n)
    for x in (-1, 1):
        m += c((x*9*w, -1, z+12), (x*13, -3, z+(29 if kind == 'wolf' else 21)), 5.5, 5, f) if kind == 'wolf' else s((x*11, -1, z+15), (5, 3, 5.5), 7, 4, f)+s((x*11, 1, z+15), (3, 2, 3.4), 6, 4, l)
        m += s((x*6.4, 13.4*w, z+4), (2.2, 1.6, 1.8), 6, 4, '#ffd47a', glow=True)+c((x*3, long-3, z-7), (x*3, long-3, z-12), 1.3, 4, '#ece4d0')
        for k in range(3): m += c((x*(12+k), -2-k*3, z-3-k*4), (x*(18+k*2), -8-k*3, z-12-k*4), 5, 4, f)
    return hat(m)
def pieces():
    """(armor id, bone) -> Mesh, with the bare limb under it."""
    out = {}
    for k in sets():
        for slot, (folder, fn) in A.SETS[k].items():
            q = piece(slot, fn); u = under(slot)
            for b in sorted(set(q) | set(u)):
                if b in u and b == 'skirt' and b in q: continue
                out[folder, b] = u[b]+q[b] if b in u and b in q else q.get(b) or u[b]
    for k in ('wolf', 'bear'): out['form_'+k, 'hat'] = beast(k)
    for slot, f in (('gloves', H.base_arm), ('pants', lambda: H.base_legs(0)), ('chest', H.base_body)):
        for b, q in piece(slot, (lambda fr=0, f=f: f()) if slot == 'pants' else f).items(): out['bare_'+slot, b] = q
    return out
def heads():
    """-> faces {(sex, i)}, hair {(sex, i)}, beards {i}"""
    neck = tube_neck(); on = lambda q: hat(q)
    def face(q): q.glow[:] = False; return on(q)                       # eyes do not shine
    return ({(s, i): face(LK.face_mesh(s, i)+neck) for s in (0, 1) for i in range(10)},
            {(s, i): on(q) for s in (0, 1) for i in range(10) if (q := LK.hair_mesh(s, i)) is not None},
            {i: on(q) for i in range(1, 10) if (q := LK.facial_hair_mesh(i)) is not None})
def tube_neck(): return F.tube([(0, -.5, 51), (0, 0, 60)], [6.2, 6.2], 8, H.SKIN)
def vox(a): (key, mesh, bone), pal = a, F.Palette(); return key, bone, F.voxels(mesh, pal, DETAIL.get(bone, 4), THICK.get(bone, 0), AXIS.get(bone))
