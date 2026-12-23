"""One skeleton for all people: Kata's joints, shorter in the leg and broad in the shoulder as the original's fighters
are, a big head, and sockets for what they wear and hold."""
PIV = dict(hips=(None, (0, .72, 0)), spine=('hips', (0, .0945, 0)), chest=('spine', (0, .1575, 0)), neck=('chest', (0, .236, 0)), head=('neck', (.0, .014, 0)),
           skirt=('hips', (0, 0, 0)), cape=('chest', (-.12, .17, 0)), hat=('head', (0, 0, 0)), hair=('head', (0, 0, 0)), beard=('head', (0, 0, 0)), sash=('chest', (0, 0, 0)))
for s, k in (('l', -1), ('r', 1)):
    PIV.update({f'arm_{s}': ('chest', (0, .160, k*.232)), f'elbow_{s}': (f'arm_{s}', (0, -.25, 0)), f'hand_{s}': (f'elbow_{s}', (0, -.215, 0)), f'grip_{s}': (f'hand_{s}', (0, -.045, 0)),
                f'leg_{s}': ('hips', (0, -.016, k*.093)), f'knee_{s}': (f'leg_{s}', (0, -.322, 0)), f'foot_{s}': (f'knee_{s}', (0, -.325, 0))})
PIV['shield'] = ('elbow_l', (0, -.12, -.06))
SOCKETS = ('skirt', 'cape', 'hat', 'hair', 'beard', 'sash', 'grip_l', 'grip_r', 'shield')
def at(b):
    """The joint in the standing figure."""
    p, v = PIV[b]
    if p is None: return v
    q = at(p); return tuple(a+c for a, c in zip(q, v))
def rig(m, name, centres, clips, description):
    """centres: part -> (prefab, centre of its model from the joint)."""
    parts = []
    for b, (p, v) in PIV.items():
        mod, c = centres[b]; q = dict(name=b, model=mod, pivot=[round(x, 4) for x in v], offset=c)
        if p: q['parent'] = p
        parts.append(q)
    m.call('rig_save', dict(name=name, rig=dict(description=description, parts=parts, clips=clips)))
