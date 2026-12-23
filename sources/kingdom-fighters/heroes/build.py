"""The people of Kingdom Fighters: one rig that everybody shares, what they wear and hold, how they move.
python3 build.py PROJECT runs it alone."""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE+'/../lib']
import numpy as np
import forge as F, dress as D, bones as B
from forge import H, W, Mesh
def thin(m, axes, k): return m.apply(lambda p: np.where(np.array(axes), p*k, p))
def base(m, pal):
    """The bare figure inside the clothes, a little thinner than they are. -> {part: (prefab, centre)}"""
    A = B.at; body = D.clean(H.torso(H.LINEN)).apply(F.body_pt); out = {}
    def put(name, mesh, parts, detail=4, **k): c = F.save(m, 'hr_b_'+name, F.voxels(mesh, pal, detail, **k), pal, detail); out.update({p: ('hr_b_'+name, c) for p in parts})
    put('chest', thin(F.on(F.crop(body, 1, A('chest')[1]-.02, 9), 'chest'), (1, 0, 1), .88), ['chest'])
    put('spine', thin(F.on(F.crop(body, 1, A('spine')[1]-.02, A('chest')[1]+.03), 'spine'), (1, 0, 1), .86), ['spine'])
    legs = D.pants(H.base_legs(0)); arms = D.gloves(H.base_arm())
    put('hips', thin(D.clean(H.pelvis()).apply(F.body_pt).apply(lambda p: p-np.array(A('hips'))), (1, 0, 1), .88), ['hips'])
    put('neck', F.tube([(0, -.05, 0), (0, .05, 0)], [.075, .075], 6, H.SKIN), ['neck'])
    put('head', D.hat(H.skull()).scale(.88, .9, .88, about=(0, .2, 0)), ['head'])
    put('arm', thin(arms['arm'], (1, 0, 1), .85), ['arm_l', 'arm_r'])
    y = -.17; e = arms['elbow']; put('elbow', thin(F.crop(e, 1, y, 9), (1, 0, 1), .82), ['elbow_l', 'elbow_r'])
    put('hand', F.box((0, -.03, 0), (.06, .06, .06), H.SKIN), ['hand_l', 'hand_r'])
    put('leg', D.thigh(), ['leg_l', 'leg_r']); put('knee', thin(legs['knee'], (1, 0, 1), .85), ['knee_l', 'knee_r'])
    put('foot', legs['foot'].scale(.88, .85, .88, about=(0, -.05, 0)), ['foot_l', 'foot_r'])
    put('nub', F.box((0, 0, 0), (.012, .012, .012), H.HOSE), B.SOCKETS, 8)
    return out
def short(m, name, clips):
    """The clips written into the rig's file in one line a joint: the engine reads the file again and again while a world
    starts, so it is kept a third of the size it saves by itself."""
    n = lambda v: ('%.3f' % v).rstrip('0').rstrip('.') if abs(v) >= .0005 else '0'; out = []
    for k, c in clips.items():
        out.append(f"[clips.{k}]\nlength = {c['length']:.4f}\nlooping = {str(bool(c.get('looping'))).lower()}\n[clips.{k}.tracks]")
        for b, ks in c['tracks'].items(): out.append(f'{b}=['+','.join('{t='+n(x['t'])+',rot=['+','.join('%d' % round(v) if abs(v) > 3 else n(round(v, 1)) for v in x['rot'])+']'+(',pos=['+','.join(map(n, x['pos']))+']' if any(x.get('pos') or ()) else '')+',ease="flow"}' for x in ks)+']')
    f = f'{F.root(m)}/assets/rigs/{name}.toml'; s = open(f).read(); i = s.find('[clips'); open(f, 'w').write((s if i < 0 else s[:i]).rstrip()+'\n\n'+'\n'.join(out)+'\n')
def weapon_ids():
    """The weapons people can hold here: the game's, the uniques', the folk's tools."""
    ids = set(); root = F.KF+'/data'
    for d in ('weapons', 'npc_gear/tools', 'gear/uniques', 'uniques'):
        for p, _, fs in os.walk(f'{root}/{d}'):
            ids |= {f[:-5] for f in fs if f.endswith('.tres')}
    return sorted(k for k in W.WEAPONS if k in ids or k in W.SHIELDS)
def build(m):
    import multiprocessing as mp
    import arms as A_
    pal = F.Palette(); pal.define(m); C = base(m, pal); clips = json.load(open(HERE+'/clips.json'))
    B.rig(m, 'hero', C, {}, 'People of Kingdom Fighters: everybody shares it; clothes and weapons hang on it.'); short(m, 'hero', clips)
    todo = [(('armor', a), q, b) for (a, b), q in D.pieces().items()]; f, h, b = D.heads()
    todo += [(('face', f'{s}_{i}'), q, 'face') for (s, i), q in f.items()]+[(('hair', f'{s}_{i}'), q, 'hair') for (s, i), q in h.items()]+[(('beard', i), q, 'beard') for i, q in b.items()]
    how = {}
    for k in weapon_ids(): q, how[k] = A_.held(k); todo.append((('weapon', k), q, 'weapon'))
    for k, q in A_.shots().items(): todo.append((('shot', k), q, 'weapon'))
    for k, fn in W.GLOVES.items(): todo += [(('armor', k), q, b) for b, q in D.gloves(H.base_arm()+fn()).items()]
    G = dict(armor={}, face={}, hair={}, beard={}, weapon={}, shot={}); n = 0
    with mp.Pool(3) as pool:
        for (kind, k), bone, (a, c) in pool.imap(D.vox, todo, 8):
            d = D.DETAIL.get(bone, 4)
            on = dict(face='head', weapon='grip_r', arm='arm_r', elbow='elbow_r', knee='knee_r', foot='foot_r').get(bone, bone)
            if kind == 'weapon': on = dict(shield='shield', left='grip_l', book='grip_l', bow='grip_l').get(how[k], 'grip_r')
            o = [round(x-y, 3) for x, y in zip(c, C[on][1])]; name = dict(weapon='w_', shot='shot_').get(kind, f'hr_{kind}_')+str(k)+(f'_{bone}' if kind == 'armor' else '')
            if kind in ('hair', 'beard'): kinds = [(f'{name}_{i+1}', F.rehair(a, i)) for i in range(len(F.HAIR))]
            elif kind in ('weapon', 'shot') or F.reskin(a, 1) is None: kinds = [(name, a)]
            else: kinds = [(f'{name}_{i+1}', F.reskin(a, i)) for i in range(len(F.SKIN))]
            for nm, v in kinds: F.save(m, nm, (v, c), pal, d); n += 1
            if kind == 'armor': G['armor'].setdefault(k, {})[bone] = o+([1] if len(kinds) > 1 else [])
            else: G[kind][k] = o+([how[k]] if kind == 'weapon' else [])
    write(m, G); print(n, 'models')
def lua(v):
    if isinstance(v, dict): return '{'+','.join((k if re.fullmatch('[A-Za-z_]\\w*', str(k)) else f'["{k}"]' if isinstance(k, str) else f'[{k}]')+'='+lua(x) for k, x in v.items())+'}'
    if isinstance(v, (list, tuple)): return '{'+','.join(map(lua, v))+'}'
    return json.dumps(v) if isinstance(v, str) else ('true' if v is True else '%g' % v)
def write(m, G):
    """look_gear.luau: where each piece sits."""
    sys.path.insert(0, F.KF+'/tools'); G['bald'] = {k: True for k in sorted(set(F.A.HIDE_HAIR)) if k in G['armor']}
    G['sets'] = {k: {s: x[0] for s, x in F.A.SETS[k].items()} for k in D.sets() if not k.startswith(('unique_', 'npc_'))}
    open(F.root(m)+'/scripts/look_gear.luau', 'w').write('-- world: none\n-- Made by sources/kingdom-fighters/heroes/build.py: every piece people wear or hold and where it sits on its part. Do not edit.\nreturn {\n'
        + ',\n'.join(f'{k}={{\n'+',\n'.join((a if re.fullmatch('[A-Za-z_]\\w*', str(a)) else f'["{a}"]' if isinstance(a, str) else f'[{a}]')+'='+lua(x) for a, x in v.items())+'}' for k, v in G.items())+'}\n')
    # look_moves.luau: the original's motion of each action, for look_hero to put a clip to
    t = open(F.KF+'/art/human/rig.tres').read(); t = t[t.index('\nattack_motions = {'):]; t = t[:t.index('\n}')]
    q = sorted(re.findall(r'&"([^"]+)": &?"([^"]+)"', t))
    open(F.root(m)+'/scripts/look_moves.luau', 'w').write('-- world: none\n-- Made by sources/kingdom-fighters/heroes/build.py: the original\'s motion for each action. Do not edit.\nreturn {'+','.join((k if re.fullmatch('[A-Za-z_]\\w*', k) else f'["{k}"]')+f'="{v}"' for k, v in q)+'}\n')
if __name__ == '__main__':
    from mcp import Mcp
    m = Mcp(os.path.abspath(sys.argv[1])); build(m); m.close()
