"""Every movement of the people, written as poses (metres of a 1.75 m person: forward, up, right, counted from where it starts)
and turned into Kata, which works out elbows, knees, wrists and balance. `python3 moves.py PROJECT` writes clips.json;
clips.json fits any rig with the same joint names.
A blow NAME is two clips: NAME_w winds up and holds, NAME_s strikes 0.067 s after it starts, follows through and recovers.
NAME_w2 is a slower wind up for long casts."""
import json, math, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'lib')]
HOLD = dict(one='hold wpn hand_r length=0.8 butt=0.14 blade angle=90', two='hold wpn hand_r length=0.85 butt=0.35 blade angle=90\ngrip hand_l wpn at=-0.26',
            pole='hold wpn hand_r length=1.2 butt=0.7 blade angle=90\ngrip hand_l wpn at=0.42', bow='hold wpn hand_l length=0.6 butt=0.6 angle=90', book='hold wpn hand_l length=0.2 angle=90', none='')
D = dict(t=0, b=0, hl=0, u=0, f=0, r=0, sb=0, st=0, sl=0, nb=0, nt=0, R=None, L=None, w=None, e=None, fl=(.2, -.12), fr=(-.2, .16), x='')
def P(base, **k): return dict(base, **k)
# How each kind of weapon is carried in a fight. t: hips turned right, u: how low, sb: bent forward.
ONE = P(D, t=24, u=-.08, sb=8, R=(.24, 1.04, .36), L=(.27, 1.08, -.22), w=(.5, .85, .15), e='front')
TWO = P(D, t=34, u=-.10, sb=8, R=(.14, 1.0, .20), w=(.25, .9, .42), e='front', fl=(.24, -.13), fr=(-.24, .18))
POLE = P(D, t=46, u=-.10, sb=8, R=(-.12, 1.02, .26), w=(1, .22, -.22), e='down', fl=(.26, -.12), fr=(-.26, .18))
STAFF = P(D, t=14, u=-.03, sb=3, R=(.32, 1.12, .30), L=(.24, 1.02, -.26), w=(.08, 1, .04), e='front')
SCY = P(D, t=36, u=-.11, sb=10, R=(.10, 1.05, .22), w=(-.35, .75, .55), e='front', fl=(.26, -.14), fr=(-.26, .18))
BOW = P(D, t=40, u=-.06, sb=5, L=(.42, 1.12, -.22), R=(.16, 1.04, .22), w=(.25, .95, 0), e='back')
BOOK = P(D, t=8, u=-.02, sb=6, nb=8, L=(.36, 1.16, -.12), R=(.34, 1.24, .20), w=(.72, .68, .1), e='down')
FIST = P(D, t=32, u=-.12, sb=8, R=(.24, 1.28, .14), L=(.42, 1.34, -.10), fl=(.24, -.14), fr=(-.22, .18))
FREE = P(D, t=16, u=-.05, sb=5, R=(.16, .98, .34), L=(.2, 1.0, -.32))
def n(v): return f'{v:.3f}'.rstrip('0').rstrip('.')
def c(v): return ','.join(n(x) for x in v)
def pose(p):
    q = [f'hips turn={n(p["t"])} bend={n(p["b"])} lean={n(p["hl"])} up={n(p["u"])} fwd={n(p["f"])} right={n(p["r"])}', f'spine bend={n(p["sb"]*.5)} twist={n(p["st"]*.5)} lean={n(p["sl"]*.5)}', f'chest bend={n(p["sb"]*.5)} twist={n(p["st"]*.5)} lean={n(p["sl"]*.5)}',
         f'neck bend={n(p["nb"]*.5-p["sb"]*.35-p["b"]*.35)} twist={n(p["nt"]*.5-(p["t"]+p["st"])*.42)}', f'head bend={n(p["nb"]*.5-p["sb"]*.3-p["b"]*.3)} twist={n(p["nt"]*.5-(p["t"]+p["st"])*.42)}']
    if p['R']: q.append(f'hand_r on={c(p["R"])}')
    if p['L']: q.append(f'hand_l on={c(p["L"])}')
    if p['w']: q.append(f'wpn to_on={c(p["w"])}'+(f' edge={p["e"]}' if p['e'] else ''))
    for s in 'lr':
        v = p['f'+s]
        if v: q.append(f'foot_{s} on={n(v[0])},{n(v[2] if len(v) > 2 else 0)},{n(v[1])}'+(f' point={v[3]}' if len(v) > 3 else ''))
    if p['x']: q.append(p['x'])
    return '; '.join(q)
def kata(hold, beats, tail=''):
    """beats: (time, pose, how it arrives)"""
    grip = '\ngrip' in HOLD[hold]; full = [beats[0]]
    for (t0, a, _), (t1, b, h) in zip(beats, beats[1:]):
        # what points nearly the same way at both ends stays on the straight way between them
        if a['w'] and b['w'] and a['R'] and b['R'] and t1-t0 > .06 and h != 'snap':
            cos = sum(x*y for x, y in zip(a['w'], b['w']))/math.dist(a['w'], (0, 0, 0))/math.dist(b['w'], (0, 0, 0))
            if cos > .8: mid = lambda x, y: tuple((i+j)/2 for i, j in zip(x, y)) if isinstance(x, tuple) else (x+y)/2; full.append(((t0+t1)/2, P(b, **{k: mid(a[k], b[k]) for k in 't b hl u f r sb st sl nb nt R w'.split()}, L=mid(a['L'], b['L']) if a['L'] and b['L'] else None, fl=a['fl'], fr=a['fr']), ''))
        full.append((t1, b, h))
    beats = full
    beats = [(t, P(p, L=None) if grip else p, h) for t, p, h in beats]
    return HOLD[hold]+'\n'+'\n'.join(f'pose p{i}: {pose(p)}' for i, (_, p, _) in enumerate(beats))+'\n'+'\n'.join(f'at {n(t)} p{i} {h}' for i, (t, _, h) in enumerate(beats))+'\n'+tail
K = {}        # clip name -> Kata text
LOOPS = set()
def blow(name, hold, st, wind, hit, follow, rec=.42, slow=False, stay=.05, wt=.24, tail=''):
    """Stance, wind up, the blow, where it ends, back to the stance; wind and follow may be lists of poses."""
    wind = wind if isinstance(wind, list) else [wind]; follow = follow if isinstance(follow, list) else [follow]; m = len(wind); W = wind[-1]
    deep = P(W, u=W['u']-.02, sb=W['sb']*1.12)
    K[name+'_w'] = kata(hold, [(0, st, '')]+[(wt*(i+1)/m, w, '') for i, w in enumerate(wind)]+[(wt+.10, deep, 'stop')])
    if slow: K[name+'_w2'] = kata(hold, [(0, st, '')]+[(.6*(i+1)/m, w, '') for i, w in enumerate(wind)]+[(.95, deep, 'stop')])
    t = .067+stay; b = [(0, deep, ''), (.067, hit, 'snap'), (t, P(hit, u=hit['u']-.01), '')]
    for i, f in enumerate(follow): t += .10; b.append((t, f, ''))
    b.append((t+rec*.55, P(st, u=st['u']-.05, t=st['t']*.6+follow[-1]['t']*.4, f=follow[-1]['f']*.4), '')); b.append((t+rec, st, 'stop'))
    K[name+'_s'] = kata(hold, b, tail)
def loop(name, hold, *beats, tail=''): K[name] = kata(hold, [(t, p, '') for t, p in beats], 'loop\n'+tail); LOOPS.add(name)
def once(name, hold, *beats, tail=''): K[name] = kata(hold, [b if len(b) == 3 else b+('',) for b in beats], tail)
STEP = dict(fl=(.44, -.13))

# One hand: axes, hammers, clubs, flails, blades, knives --------------------------------------------------------------
blow('h1_down', 'one', ONE, P(ONE, t=50, st=12, sb=-4, u=-.04, R=(-.12, 1.66, .42), L=(.42, 1.2, -.2), w=(-.45, .88, .15), e='back'),
     P(ONE, t=-14, st=-8, sb=20, u=-.17, f=.12, R=(.66, 1.12, .08), L=(-.02, 1.0, -.4), w=(.92, -.2, -.2), e='down', **STEP),
     P(ONE, t=-24, st=-12, sb=26, u=-.19, f=.13, R=(.36, .80, -.22), L=(-.12, .98, -.42), w=(.4, -.65, -.6), e='left', **STEP), rec=.34)
blow('h1_side', 'one', ONE, P(ONE, t=62, st=22, sb=4, u=-.10, R=(-.22, 1.24, .60), L=(.45, 1.18, -.1), w=(-.8, .25, .5), e='right'),
     P(ONE, t=-6, st=-4, sb=12, u=-.16, f=.10, R=(.66, 1.14, .12), L=(.05, 1.02, -.42), w=(1, -.02, .12), e='left', **STEP),
     [P(ONE, t=-34, st=-18, sb=12, u=-.17, f=.12, R=(.34, 1.14, -.42), L=(-.2, 1.0, -.38), w=(.25, .05, -1), e='back', **STEP), P(ONE, t=-46, st=-22, sb=10, u=-.15, f=.12, R=(.08, 1.2, -.44), L=(-.24, .98, -.34), w=(-.55, .25, -.8), e='back', **STEP)], rec=.38)
blow('h1_crush', 'one', ONE, [P(ONE, t=46, sb=-2, u=-.12, R=(-.1, 1.45, .4), L=(.4, 1.3, -.2), w=(-.5, .85, .1), e='back'), P(ONE, t=30, st=6, sb=-16, u=.0, R=(-.02, 1.90, .2), L=(.32, 1.62, -.22), w=(-.82, .5, 0), e='back')],
     P(ONE, t=-10, sb=38, u=-.28, f=.18, R=(.64, .84, .06), L=(.18, .9, -.42), w=(.86, -.48, 0), e='down', fl=(.5, -.14)),
     P(ONE, t=-12, sb=40, u=-.30, f=.18, R=(.60, .76, .04), L=(.10, .92, -.46), w=(.80, -.6, 0), e='down', fl=(.5, -.14)), rec=.5, stay=.08, wt=.3)
blow('h1_thrust', 'one', ONE, P(ONE, t=66, st=10, sb=2, u=-.14, f=-.08, R=(-.32, 1.20, .34), L=(.48, 1.22, -.12), w=(1, .05, -.08), e='down'),
     P(ONE, t=-16, st=-6, sb=18, u=-.24, f=.24, R=(.86, 1.20, .04), L=(-.22, 1.05, -.44), w=(1, .0, .02), e='down', fl=(.56, -.12), fr=(-.26, .16, 0, 30)),
     P(ONE, t=4, sb=12, u=-.20, f=.18, R=(.52, 1.12, .16), L=(-.05, 1.05, -.38), w=(1, .1, 0), e='down', fl=(.56, -.12), fr=(-.26, .16)), rec=.34)
blow('h1_up', 'one', ONE, P(ONE, t=54, st=10, sb=24, u=-.28, R=(-.14, .70, .44), L=(.4, 1.0, -.2), w=(-.5, -.6, .4), e='down'),
     P(ONE, t=-4, sb=2, u=-.08, f=.12, R=(.58, 1.45, .12), L=(.05, .95, -.42), w=(.7, .72, 0), e='up', **STEP),
     P(ONE, t=-20, sb=-12, u=.0, f=.12, R=(.16, 1.90, .04), L=(-.1, .95, -.42), w=(-.3, .95, -.1), e='back', **STEP), rec=.4)
blow('h1_throw', 'one', ONE, P(ONE, t=62, st=16, sb=-8, u=-.06, f=-.06, R=(-.36, 1.60, .40), L=(.55, 1.42, -.1), w=(-.75, .6, .1), e='back'),
     P(ONE, t=-20, st=-10, sb=20, u=-.16, f=.16, R=(.68, 1.40, .06), L=(-.1, 1.05, -.42), w=(1, .05, 0), e='down', **STEP),
     P(ONE, t=-32, st=-14, sb=30, u=-.18, f=.16, R=(.36, .82, -.28), L=(-.2, 1.05, -.4), w=(.6, -.7, -.4), e='down', **STEP), rec=.36, slow=True)
blow('knife_fan', 'one', ONE, P(ONE, t=-30, st=-24, sb=8, u=-.12, R=(.24, 1.24, -.44), L=(.4, 1.12, -.3), w=(-.3, .2, -.9), e='back'),
     P(ONE, t=20, st=8, sb=8, u=-.14, f=.08, R=(.60, 1.26, .30), L=(.05, 1.05, -.42), w=(.8, .05, .55), e='right', **STEP),
     P(ONE, t=44, st=18, sb=4, u=-.12, f=.08, R=(.12, 1.30, .68), L=(.0, 1.05, -.42), w=(.0, .15, 1), e='back', **STEP), rec=.34)
blow('whip_crack', 'one', ONE, P(ONE, t=50, st=14, sb=-8, u=-.05, R=(-.32, 1.72, .42), L=(.4, 1.2, -.2), w=(-.9, .4, .1), e='back'),
     P(ONE, t=-14, sb=16, u=-.15, f=.12, R=(.70, 1.34, .08), L=(-.05, 1.0, -.42), w=(1, .1, 0), e='down', **STEP),
     [P(ONE, t=-4, sb=10, u=-.12, f=.08, R=(.44, 1.16, .16), L=(-.05, 1.0, -.4), w=(.95, .35, 0), e='down', **STEP), P(ONE, t=6, sb=6, u=-.10, f=.06, R=(.38, 1.2, .24), L=(.1, 1.0, -.36), w=(.9, .4, .2), e='down', **STEP)], rec=.36)
def around(name, hold, st, arm, low=-.18, rounds=1, dur=.42, rec=.34, hop=0):
    """All the way round to the left, what is held far out; arm: pose words counted from the hips."""
    wind = P(st, t=st['t']+40, st=22, u=low, sb=10)
    if '\ngrip' not in HOLD[hold]: wind = P(wind, L=(.3, 1.1, -.2))
    K[name+'_w'] = kata(hold, [(0, st, ''), (.22, wind, ''), (.32, P(wind, u=low-.03), 'stop')])
    h = HOLD[hold]+'\n'+f'pose a: {pose(P(wind, u=low-.03, L=None if "grip" in HOLD[hold] else wind["L"]))}\npose z: {pose(P(st, L=None if "grip" in HOLD[hold] else st["L"]))}\n'
    s = 'at 0 a\n'
    for i in range(1, 9*rounds):
        k = i/(8*rounds); a = wind['t']-360*rounds*k; lift = hop*math.sin(math.pi*min(1, k*1.1))
        s += f'pose r{i}: hips turn={n(a)} up={n(low*(1-.3*k)+lift)}; spine bend=6 twist=-8; chest twist=-8; {arm}; leg_l swing=22 spread=14; leg_r swing=-14 spread=14; knee_l bend=30; knee_r bend=34\nat {n(.03+dur*k)} r{i}\n'
    s += f'at {n(.03+dur+rec)} z stop: hips turn={n(st["t"]-360*rounds)}\n'
    K[name+'_s'] = h+s
around('spin', 'one', ONE, 'arm_r spread=88 swing=10; elbow_r bend=8; arm_l spread=70 swing=-10; elbow_l bend=30; wpn to=right edge=front')
# Two hands on something heavy: mauls, morning stars, great axes ------------------------------------------------------
blow('h2_shove', 'two', TWO, P(TWO, t=56, sb=2, u=-.14, f=-.06, R=(-.12, 1.10, .30), w=(.8, .5, .1), e='down'),
     P(TWO, t=4, sb=18, u=-.20, f=.20, R=(.52, 1.12, .10), w=(1, .06, 0), e='down', fl=(.5, -.14)), P(TWO, t=12, sb=12, u=-.17, f=.14, R=(.36, 1.05, .16), w=(.9, .3, .1), e='down', fl=(.5, -.14)), rec=.4)
blow('h2_sweep', 'two', TWO, P(TWO, t=82, st=26, sb=6, u=-.14, R=(-.26, 1.06, .42), w=(-.85, .12, .55), e='right'),
     P(TWO, t=2, sb=14, u=-.20, f=.12, R=(.46, 1.02, .12), w=(1, -.06, .1), e='left', fl=(.46, -.15)),
     [P(TWO, t=-40, st=-18, sb=12, u=-.20, f=.14, R=(.26, 1.10, -.30), w=(.2, .05, -1), e='back', fl=(.46, -.15)), P(TWO, t=-58, st=-26, sb=8, u=-.16, f=.14, R=(-.02, 1.22, -.34), w=(-.7, .3, -.7), e='back', fl=(.46, -.15))], rec=.52, wt=.3)
blow('h2_smash', 'two', TWO, [P(TWO, t=56, sb=4, u=-.18, R=(-.1, 1.2, .35), w=(-.55, .7, .4), e='back'), P(TWO, t=26, sb=-18, u=.02, R=(-.04, 1.86, .10), w=(-.84, .5, .05), e='back')],
     P(TWO, t=-4, sb=44, u=-.32, f=.22, R=(.62, .82, .03), w=(.88, -.46, 0), e='down', fl=(.56, -.15)),
     P(TWO, t=-6, sb=46, u=-.34, f=.22, R=(.60, .74, .02), w=(.84, -.55, 0), e='down', fl=(.56, -.15)), rec=.66, stay=.12, wt=.34, slow=True)
blow('h2_up', 'two', TWO, P(TWO, t=70, st=16, sb=26, u=-.30, R=(-.14, .74, .36), w=(-.65, -.5, .5), e='down'),
     P(TWO, t=0, sb=0, u=-.10, f=.14, R=(.44, 1.40, .10), w=(.75, .65, 0), e='up', fl=(.46, -.15)), P(TWO, t=-26, sb=-14, u=.0, f=.14, R=(.08, 1.82, -.02), w=(-.35, .9, -.2), e='back', fl=(.46, -.15)), rec=.5)
around('h2_spin', 'two', TWO, 'hand_r at=0.34,1.08,0.24; wpn to=0.55,-0.02,0.8 edge=left', dur=.52, rec=.42)
# Long shafts: spears, halberds; and staves ---------------------------------------------------------------------------
blow('pole_thrust', 'pole', POLE, P(POLE, t=72, st=6, sb=2, u=-.16, f=-.12, R=(-.50, 1.10, .28), w=(1, .06, -.10), e='down'),
     P(POLE, t=14, st=-6, sb=18, u=-.24, f=.26, R=(.36, 1.14, .16), w=(1, .0, -.02), e='down', fl=(.58, -.13), fr=(-.3, .18, 0, 30)), P(POLE, t=36, sb=10, u=-.18, f=.16, R=(.02, 1.08, .24), w=(1, .08, -.1), e='down', fl=(.58, -.13), fr=(-.3, .18)), rec=.36)
blow('pole_sweep', 'pole', POLE, P(POLE, t=92, st=22, sb=4, u=-.14, R=(-.18, 1.12, .20), w=(-.35, .25, 1), e='right'),
     P(POLE, t=20, sb=14, u=-.20, f=.14, R=(.10, 1.06, .20), w=(1, -.08, .05), e='left', fl=(.48, -.15)), P(POLE, t=-28, st=-24, sb=12, u=-.19, f=.14, R=(.12, 1.06, .06), w=(.05, .0, -1), e='back', fl=(.48, -.15)), rec=.46, wt=.3)
blow('pole_hook', 'pole', POLE, P(POLE, t=66, sb=2, u=-.14, f=-.08, R=(-.44, 1.16, .28), w=(1, .10, .2), e='left'),
     P(POLE, t=10, sb=18, u=-.22, f=.24, R=(.34, 1.16, .12), w=(1, .0, -.1), e='left', fl=(.54, -.13)), [P(POLE, t=50, sb=0, u=-.24, f=-.04, R=(-.40, .98, .28), w=(1, -.05, -.2), e='left', fl=(.4, -.13)), P(POLE, t=60, sb=-6, u=-.22, f=-.12, R=(-.52, 1.0, .30), w=(1, .05, -.2), e='left', fl=(.4, -.13))], rec=.42)
blow('pole_smash', 'pole', POLE, P(POLE, t=50, sb=-14, u=.0, R=(-.14, 1.55, .18), w=(-.25, 1, .1), e='back'),
     P(POLE, t=10, sb=30, u=-.24, f=.2, R=(.14, 1.04, .14), w=(.97, -.24, 0), e='down', fl=(.54, -.14)), P(POLE, t=8, sb=32, u=-.26, f=.2, R=(.12, 1.0, .14), w=(.96, -.28, 0), e='down', fl=(.54, -.14)), rec=.55, stay=.1, wt=.3, slow=True)
TH = P(POLE, L=(.5, 1.4, -.12))
blow('pole_hurl', 'one', TH, P(TH, t=70, st=14, sb=-8, u=-.08, f=-.08, R=(-.36, 1.62, .34), w=(1, .14, -.05), L=(.58, 1.46, -.08)),
     P(TH, t=-18, st=-8, sb=22, u=-.2, f=.22, R=(.68, 1.46, .08), w=(1, -.06, 0), L=(-.12, 1.05, -.42), fl=(.54, -.13)), P(TH, t=-30, sb=32, u=-.2, f=.22, R=(.42, .9, -.22), w=(.8, -.5, -.3), L=(-.2, 1.05, -.42), fl=(.54, -.13)), rec=.4, slow=True)
around('pole_spin', 'pole', POLE, 'hand_r at=0.10,1.10,0.26; wpn to=1,0,-0.15 edge=left', dur=.46, rec=.38)
# The scythe: wide and flowing ----------------------------------------------------------------------------------------
blow('reap_cut', 'two', SCY, P(SCY, t=72, st=20, sb=-2, u=-.08, R=(-.20, 1.52, .38), w=(-.6, .7, .5), e='right'),
     P(SCY, t=0, sb=16, u=-.20, f=.12, R=(.50, 1.08, .12), w=(1, -.1, .15), e='left', fl=(.48, -.15)), [P(SCY, t=-40, st=-20, sb=16, u=-.22, f=.13, R=(.24, .92, -.32), w=(.0, -.25, -1), e='back', fl=(.48, -.15)), P(SCY, t=-56, st=-24, sb=10, u=-.18, f=.13, R=(.0, 1.1, -.36), w=(-.75, .1, -.65), e='back', fl=(.48, -.15))], rec=.44)
blow('reap_sweep', 'two', SCY, P(SCY, t=96, st=30, sb=14, u=-.28, R=(-.26, .92, .40), w=(-.7, .0, .75), e='right'),
     P(SCY, t=6, sb=22, u=-.34, f=.12, R=(.46, .86, .14), w=(1, -.12, .15), e='left', fl=(.52, -.18)), [P(SCY, t=-48, st=-24, sb=20, u=-.32, f=.14, R=(.16, .90, -.36), w=(-.1, .0, -1), e='back', fl=(.52, -.18)), P(SCY, t=-74, st=-30, sb=10, u=-.24, f=.14, R=(-.1, 1.0, -.34), w=(-.9, .15, -.4), e='back', fl=(.52, -.18))], rec=.52, wt=.3)
blow('reap_leap', 'two', SCY, [P(SCY, t=50, sb=16, u=-.30, R=(-.1, .95, .36), w=(-.6, .3, .6), e='back'), P(SCY, t=30, sb=-16, u=.12, R=(-.06, 1.96, .14), w=(-.7, .65, .15), e='back', fl=(.12, -.12, .14, 30), fr=(-.26, .14, .10, 40))],
     P(SCY, t=-6, sb=34, u=-.32, f=.2, R=(.58, .86, .0), w=(.9, -.3, -.2), e='down', fl=(.52, -.16)), P(SCY, t=-34, st=-14, sb=30, u=-.32, f=.2, R=(.28, .78, -.3), w=(.1, -.3, -.95), e='left', fl=(.52, -.16)), rec=.56, stay=.08, wt=.36, slow=True)
# Magic ---------------------------------------------------------------------------------------------------------------
blow('cast', 'one', ONE, P(ONE, t=44, st=8, sb=-8, u=-.02, R=(-.06, 1.68, .32), L=(.46, 1.36, -.18), w=(-.35, .92, .1), e='back'),
     P(ONE, t=-12, sb=14, u=-.14, f=.12, R=(.68, 1.38, .06), L=(-.12, 1.12, -.44), w=(1, .12, 0), e='down', **STEP), P(ONE, t=-8, sb=12, u=-.13, f=.12, R=(.64, 1.34, .08), L=(-.1, 1.1, -.42), w=(1, .22, 0), e='down', **STEP), rec=.36, stay=.10, slow=True)
blow('staff_cast', 'one', STAFF, P(STAFF, t=38, st=8, sb=-8, u=-.04, f=-.04, R=(-.04, 1.34, .36), L=(.44, 1.4, -.2), w=(-.45, .9, .1), e='back'),
     P(STAFF, t=-8, sb=16, u=-.16, f=.14, R=(.60, 1.34, .20), L=(.58, 1.34, -.22), w=(.72, .7, 0), e='front', **STEP), P(STAFF, t=-4, sb=13, u=-.14, f=.13, R=(.56, 1.32, .22), L=(.54, 1.38, -.26), w=(.6, .8, 0), e='front', **STEP), rec=.4, stay=.12, slow=True)
blow('staff_raise', 'one', STAFF, P(STAFF, t=10, sb=16, u=-.20, R=(.30, .92, .26), L=(.32, .92, -.24), w=(.25, .97, 0), e='front'),
     P(STAFF, t=0, sb=-12, nb=-16, u=.0, R=(.18, 1.72, .26), L=(.10, 1.70, -.36), w=(.0, 1, .05), e='front'), P(STAFF, t=0, sb=-10, nb=-14, u=-.01, R=(.18, 1.70, .27), L=(.10, 1.66, -.38), w=(.0, 1, .05), e='front'), rec=.46, stay=.24, slow=True)
blow('staff_plant', 'one', STAFF, P(STAFF, t=10, sb=-10, u=.0, R=(.28, 1.62, .22), L=(.28, 1.52, -.22), w=(.0, 1, 0), e='front'),
     P(STAFF, t=0, sb=26, u=-.34, f=.08, R=(.42, .98, .16), L=(.36, .82, -.26), w=(.04, 1, 0), e='front', fl=(.4, -.14)), P(STAFF, t=0, sb=24, u=-.33, f=.08, R=(.42, .99, .16), L=(.34, .84, -.3), w=(.04, 1, 0), e='front', fl=(.4, -.14)), rec=.5, stay=.2, slow=True)
blow('cast_big', 'one', ONE, [P(ONE, t=20, sb=18, u=-.24, R=(.2, .95, .34), L=(.24, .95, -.32), w=(.3, .9, .1)), P(ONE, t=16, sb=-16, nb=-10, u=.02, R=(.02, 1.86, .28), L=(.02, 1.84, -.28), w=(-.4, .9, 0), e='back')],
     P(ONE, t=-4, sb=24, u=-.24, f=.18, R=(.64, 1.26, .14), L=(.64, 1.26, -.16), w=(1, .15, 0), e='down', fl=(.5, -.14)), P(ONE, t=-4, sb=22, u=-.23, f=.18, R=(.60, 1.24, .18), L=(.60, 1.24, -.2), w=(1, .2, 0), e='down', fl=(.5, -.14)), rec=.5, stay=.16, wt=.34, slow=True)
OPEN = BOOK
blow('tome_flick', 'book', BOOK, P(BOOK, t=26, sb=0, L=(.30, 1.18, -.16), R=(.04, 1.42, .36)), P(BOOK, t=-10, sb=12, u=-.08, f=.08, L=(.24, 1.14, -.26), R=(.68, 1.36, .02), fl=(.34, -.12)),
     P(BOOK, t=-16, sb=10, u=-.07, f=.08, L=(.22, 1.14, -.28), R=(.52, 1.22, -.16), fl=(.34, -.12)), rec=.34, slow=True)
blow('tome_raise', 'book', BOOK, P(BOOK, t=4, sb=18, u=-.18, L=(.32, .98, -.14), R=(.32, 1.0, .18)), P(BOOK, t=0, sb=-12, nb=-14, u=.0, L=(.26, 1.64, -.22), R=(.18, 1.80, .30), w=(.5, .85, 0)),
     P(BOOK, t=0, sb=-10, nb=-12, u=.0, L=(.26, 1.60, -.24), R=(.20, 1.74, .36), w=(.5, .85, 0)), rec=.46, stay=.22, slow=True)
blow('unfurl', 'book', BOOK, P(BOOK, t=0, sb=14, u=-.08, L=(.32, 1.22, -.04), R=(.32, 1.22, .06)), P(BOOK, t=0, sb=-6, u=-.04, f=.06, L=(.36, 1.40, -.52), R=(.36, 1.40, .52), fl=(.32, -.14)),
     P(BOOK, t=0, sb=-4, u=-.04, f=.06, L=(.32, 1.34, -.56), R=(.32, 1.34, .56), fl=(.32, -.14)), rec=.4, stay=.14, slow=True)
blow('push', 'none', FREE, P(FREE, t=8, sb=-4, u=-.16, f=-.08, R=(-.02, 1.22, .26), L=(-.02, 1.22, -.26)), P(FREE, t=0, sb=16, u=-.22, f=.20, R=(.80, 1.32, .12), L=(.80, 1.32, -.12), fl=(.52, -.14), fr=(-.26, .16, 0, 25)),
     P(FREE, t=0, sb=13, u=-.20, f=.18, R=(.74, 1.28, .16), L=(.74, 1.28, -.16), fl=(.52, -.14)), rec=.4, stay=.12, slow=True)
# The bow, drawn to the cheek -----------------------------------------------------------------------------------------
DR = P(BOW, t=74, st=8, sb=0, u=-.09, L=(.64, 1.44, -.06), R=(-.16, 1.46, .10), w=(.0, 1, .06), fl=(.26, -.10), fr=(-.26, .14))
blow('bow_shot', 'bow', BOW, [P(BOW, t=62, L=(.56, 1.34, -.08), R=(.44, 1.36, .02), w=(.05, 1, 0)), DR], P(DR, L=(.66, 1.45, -.07), R=(-.34, 1.44, .30), st=14), P(DR, L=(.62, 1.38, -.08), R=(-.36, 1.36, .36), t=66, w=(.35, .95, 0)), rec=.36, stay=.10, wt=.26, slow=True)
SK = P(DR, t=66, sb=-14, L=(.44, 1.86, -.04), R=(-.14, 1.28, .12), w=(-.72, .70, 0), u=-.14, nb=-18)
blow('bow_sky', 'bow', BOW, [P(BOW, t=56, sb=8, u=-.18, L=(.5, 1.2, -.1), R=(.38, 1.2, .04), w=(.05, 1, 0)), SK], P(SK, R=(-.36, 1.12, .32)), P(SK, R=(-.34, 1.1, .36), sb=-8, L=(.46, 1.76, -.06)), rec=.42, stay=.12, wt=.32, slow=True)
blow('bow_bash', 'bow', BOW, P(BOW, t=66, st=18, L=(-.02, 1.3, .22), R=(-.1, 1.0, .4), w=(-.2, .9, .4)), P(BOW, t=-6, sb=14, u=-.16, f=.12, L=(.62, 1.2, -.2), R=(-.05, 1.0, .4), w=(.5, .8, -.4), **STEP), P(BOW, t=-20, sb=10, u=-.14, f=.12, L=(.3, 1.2, -.6), R=(-.1, 1.0, .4), w=(.1, .9, -.6), **STEP), rec=.36)
# Bare hands ----------------------------------------------------------------------------------------------------------
blow('jab', 'none', FIST, P(FIST, t=22, L=(.18, 1.30, -.24), u=-.14), P(FIST, t=52, st=10, sb=10, u=-.15, f=.12, L=(.78, 1.44, -.02), R=(.22, 1.32, .16), fl=(.38, -.12)), P(FIST, t=44, f=.08, L=(.5, 1.36, -.08), fl=(.38, -.12)), rec=.24, stay=.04, wt=.12)
blow('straight', 'none', FIST, P(FIST, t=58, st=12, u=-.16, f=-.04, R=(-.06, 1.26, .32), L=(.5, 1.38, -.06)), P(FIST, t=-26, st=-12, sb=16, u=-.18, f=.18, R=(.90, 1.42, .0), L=(.12, 1.28, -.24), fl=(.44, -.13), fr=(-.2, .16, 0, 30)), P(FIST, t=-10, sb=12, u=-.17, f=.14, R=(.6, 1.36, .05), L=(.16, 1.28, -.22), fl=(.44, -.13)), rec=.3, wt=.16)
blow('haymaker', 'none', FIST, P(FIST, t=72, st=20, sb=2, u=-.16, R=(-.26, 1.30, .56), L=(.46, 1.36, -.1)), P(FIST, t=-20, st=-10, sb=14, u=-.18, f=.16, R=(.66, 1.42, -.02), L=(-.05, 1.2, -.36), fl=(.44, -.14)), P(FIST, t=-50, st=-20, sb=14, u=-.18, f=.16, R=(.24, 1.30, -.42), L=(-.2, 1.15, -.34), fl=(.44, -.14)), rec=.38)
blow('uppercut', 'none', FIST, P(FIST, t=54, sb=26, u=-.34, R=(.0, .78, .34), L=(.4, 1.1, -.12)), P(FIST, t=-20, sb=-8, u=.02, f=.16, R=(.46, 1.74, .02), L=(.05, 1.1, -.3), fl=(.34, -.13), fr=(-.12, .14, 0, 40)), P(FIST, t=-28, sb=-14, u=.05, f=.16, R=(.26, 1.98, .0), L=(-.05, 1.0, -.34), fl=(.34, -.13, .02, 20), fr=(-.08, .14, .02, 40)), rec=.44)
def flurry(name, hold, st, n_, a, b, step=.10):
    K[name+'_w'] = kata(hold, [(0, st, ''), (.18, a[0], ''), (.28, a[0], 'stop')])
    beats = [(0, a[0], '')]; t = .067
    for i in range(n_): beats.append((t, (a if i % 2 == 0 else b)[1], '')); t += step
    K[name+'_s'] = kata(hold, beats+[(t+.05, P(st, u=st['u']-.05), ''), (t+.3, st, 'stop')])
flurry('barrage', 'none', FIST, 9, (P(FIST, t=50, R=(.0, 1.3, .3)), P(FIST, t=-10, sb=14, u=-.18, f=.12, R=(.84, 1.44, .04), L=(.14, 1.3, -.22), **STEP)), (None, P(FIST, t=48, sb=14, u=-.18, f=.12, L=(.84, 1.38, -.04), R=(.12, 1.3, .24), **STEP)))
flurry('stab_flurry', 'one', ONE, 7, (P(ONE, t=56, R=(-.2, 1.2, .34), w=(1, .05, 0), e='down'), P(ONE, t=-6, sb=16, u=-.2, f=.14, R=(.82, 1.24, .05), w=(1, .02, 0), e='down', **STEP)), (None, P(ONE, t=28, sb=12, u=-.18, f=.1, R=(.3, 1.2, .28), w=(1, .1, -.1), e='down', **STEP)), step=.075)
KG = P(FIST, R=(.12, 1.26, .22), L=(.3, 1.34, -.18))
blow('kick', 'none', FIST, P(KG, t=10, sb=4, u=-.06, fl=(.05, -.05), fr=(.12, .12, .62, 40), f=.0), P(KG, t=-20, sb=-22, b=-8, u=-.05, f=.06, fl=(.05, -.05), fr=(.98, .02, 1.02, 10), R=(-.1, 1.15, .4), L=(.2, 1.3, -.3)), P(KG, t=0, sb=-4, u=-.08, f=.08, fl=(.05, -.05), fr=(.34, .12, .42, 30)), rec=.34, stay=.08, wt=.2)
around('spin_kick', 'none', FIST, 'arm_r spread=60 swing=-10; elbow_r bend=50; arm_l spread=60 swing=10; elbow_l bend=50; leg_r spread=78 swing=30; knee_r bend=4', low=-.14, dur=.36, rec=.36)
blow('fly_kick', 'none', FIST, P(KG, t=20, sb=20, u=-.34, R=(-.1, 1.0, .4), L=(.1, 1.0, -.38)), P(KG, t=-10, sb=-10, b=-14, u=.34, f=.24, R=(-.24, 1.6, .4), L=(.2, 1.75, -.36), fl=(.12, -.10, .62, 50), fr=(1.16, .04, 1.12, 20)), [P(KG, t=0, sb=10, u=.16, f=.3, fl=(.2, -.12, .3, 30), fr=(.7, .08, .6, 20), R=(-.1, 1.5, .4), L=(.2, 1.5, -.36)), P(KG, sb=22, u=-.3, f=.2, fl=(.34, -.14), fr=(-.06, .16))], rec=.4, stay=.1)
# Whole body ----------------------------------------------------------------------------------------------------------
W1 = dict(w=(-.3, .6, .6), e='back')
blow('charge', 'one', ONE, P(ONE, t=30, sb=26, u=-.26, f=-.10, R=(-.2, 1.0, .42), L=(.36, 1.1, -.12), fl=(.18, -.12), fr=(-.34, .16, 0, 30), **W1),
     P(ONE, t=44, st=10, sb=34, u=-.24, f=.22, R=(-.24, .92, .44), L=(.56, 1.2, .06), fl=(.56, -.1), fr=(-.44, .14, .05, 50), **W1), [P(ONE, t=44, st=10, sb=36, u=-.25, f=.24, R=(-.26, .92, .44), L=(.56, 1.18, .08), fl=(.56, -.1), fr=(-.44, .14, .05, 50), **W1), P(ONE, t=40, sb=30, u=-.24, f=.22, R=(-.2, .95, .44), L=(.5, 1.15, .02), fl=(.5, -.1), fr=(-.3, .14), **W1)], rec=.34, stay=.12, wt=.16)
blow('leap', 'one', ONE, P(ONE, t=20, sb=34, u=-.38, R=(-.2, .85, .42), L=(-.05, .85, -.40), **W1), P(ONE, t=10, sb=4, u=.34, f=.1, R=(.05, 1.95, .3), L=(.4, 1.7, -.3), w=(-.6, .75, .1), e='back', fl=(.22, -.12, .56, 40), fr=(-.2, .14, .42, 50)),
     [P(ONE, t=0, sb=20, u=.22, f=.16, R=(.3, 1.85, .16), L=(.4, 1.6, -.26), w=(.3, .9, 0), fl=(.3, -.12, .34, 30), fr=(-.1, .14, .3, 40)), P(ONE, t=-10, sb=38, u=-.36, f=.2, R=(.6, .74, .08), L=(.1, .85, -.44), w=(.85, -.45, 0), e='down', fl=(.42, -.15), fr=(-.2, .18))], rec=.46, stay=.12, wt=.18)
blow('slam', 'none', FREE, P(FREE, t=4, sb=-18, u=.04, nb=-12, R=(-.02, 1.96, .14), L=(-.02, 1.96, -.14)), P(FREE, t=0, sb=52, b=14, u=-.44, f=.12, R=(.58, .42, .14), L=(.58, .42, -.14), fl=(.34, -.2), fr=(-.22, .2, 0, 30)), P(FREE, t=0, sb=54, b=14, u=-.46, f=.12, R=(.58, .38, .16), L=(.58, .38, -.16), fl=(.34, -.2), fr=(-.22, .2, 0, 30)), rec=.62, stay=.16, wt=.32, slow=True)
blow('grab', 'none', FREE, P(FREE, t=0, sb=4, u=-.14, f=-.06, R=(.2, 1.25, .62), L=(.2, 1.25, -.62)), P(FREE, t=0, sb=22, u=-.2, f=.2, R=(.72, 1.22, .10), L=(.72, 1.22, -.10), fl=(.48, -.14)), P(FREE, t=0, sb=-4, u=-.16, f=.02, R=(.36, 1.25, .10), L=(.36, 1.25, -.10), fl=(.4, -.14)), rec=.4)
blow('pray', 'none', FREE, P(FREE, t=0, sb=-4, u=.0, R=(.3, 1.6, .08), L=(.3, 1.6, -.08), nb=-10), P(FREE, t=0, sb=18, nb=14, u=-.42, R=(.34, 1.0, .04), L=(.34, 1.0, -.04), fl=(.26, -.12), fr=(-.34, .14, .04, 50)), P(FREE, t=0, sb=14, nb=10, u=-.42, R=(.34, 1.04, .04), L=(.34, 1.04, -.04), fl=(.26, -.12), fr=(-.34, .14, .04, 50)), rec=.5, stay=.3, slow=True)
blow('sky', 'none', FREE, P(FREE, t=0, sb=24, u=-.24, R=(.26, .82, .22), L=(.26, .82, -.22)), P(FREE, t=0, sb=-14, nb=-18, u=.03, R=(.12, 1.92, .30), L=(.12, 1.92, -.30)), P(FREE, t=0, sb=-12, nb=-16, u=.01, R=(.10, 1.86, .38), L=(.10, 1.86, -.38)), rec=.48, stay=.24, wt=.3, slow=True)
blow('burst', 'none', FREE, P(FREE, t=0, sb=26, nb=10, u=-.24, R=(.26, 1.18, -.12), L=(.30, 1.12, .12)), P(FREE, t=0, sb=-12, nb=-8, u=-.06, R=(.10, 1.36, .72), L=(.10, 1.36, -.72), fl=(.14, -.24), fr=(-.14, .24)), P(FREE, t=0, sb=-9, nb=-6, u=-.07, R=(.06, 1.26, .70), L=(.06, 1.26, -.70), fl=(.14, -.24), fr=(-.14, .24)), rec=.46, stay=.18, wt=.28, slow=True)
# States --------------------------------------------------------------------------------------------------------------
def br(p, **k): return P(p, u=p['u']-.018, sb=p['sb']+2.5, **k)      # breathing out
for nm, h, p in (('two', 'two', TWO), ('pole', 'pole', POLE), ('scythe', 'two', SCY), ('staff', 'one', STAFF), ('bow', 'bow', BOW), ('book', 'book', BOOK), ('fist', 'none', FIST), ('one', 'one', ONE)):
    p = P(p, t=0, st=p['t']*.45, fl=(.0, -.1), fr=(.0, .1), u=0); lo = br(p, **{k: tuple(v-(.018 if i == 1 else 0) for i, v in enumerate(p[k])) for k in 'RL' if p[k]})
    loop('hold_'+nm, h, (0, p), (1.3, lo), (2.6, p))
loop('block', 'one', (0, P(ONE, t=10, sb=10, u=-.16, R=(.44, 1.22, .26), L=(.40, 1.36, -.16), w=(.1, .62, -.8), e='front', fl=(.26, -.14))), (.6, P(ONE, t=10, sb=12, u=-.175, R=(.43, 1.20, .26), L=(.39, 1.34, -.16), w=(.1, .62, -.8), e='front', fl=(.26, -.14))), (1.2, P(ONE, t=10, sb=10, u=-.16, R=(.44, 1.22, .26), L=(.40, 1.36, -.16), w=(.1, .62, -.8), e='front', fl=(.26, -.14))))
SH = P(ONE, t=38, st=4, sb=14, u=-.20, R=(-.08, 1.05, .44), L=(.46, 1.26, .06), w=(-.2, .7, .55), e='back', fl=(.30, -.10), fr=(-.26, .18), x='arm_l twist=28')
loop('block_shield', 'one', (0, SH), (.6, P(SH, u=-.215, sb=16)), (1.2, SH))
once('block_hit', 'one', (0, SH), (.05, P(SH, f=-.10, sb=2, u=-.24, L=(.28, 1.22, .06))), (.22, SH, 'stop'))
once('hurt', 'none', (0, P(FREE, t=10, u=-.02)), (.06, P(FREE, t=26, sb=-20, nb=-16, sl=8, u=-.04, f=-.05, R=(.12, 1.2, .5), L=(.3, 1.22, -.46)), 'out'), (.30, P(FREE, t=10, u=-.02), 'stop'))
ST = P(D, sb=22, nb=24, u=-.10, R=(.16, .80, .24), L=(.18, .80, -.24), fl=(.08, -.14), fr=(-.08, .14))
loop('stun', 'none', (0, P(ST, sl=9, r=.03, nt=14)), (.35, P(ST, sb=28, sl=0, f=.03)), (.7, P(ST, sl=-9, r=-.03, nt=-14)), (1.05, P(ST, sb=14, sl=0, f=-.03)), (1.4, P(ST, sl=9, r=.03, nt=14)))
once('roar', 'none', (0, FREE), (.28, P(FREE, t=0, sb=30, nb=20, u=-.26, R=(.2, .95, .3), L=(.2, .95, -.3))), (.40, P(FREE, t=0, sb=-20, nb=-26, u=-.12, R=(-.08, 1.12, .62), L=(-.08, 1.12, -.62), fl=(.16, -.22), fr=(-.16, .22)), 'snap'),
     (.55, P(FREE, t=5, sb=-17, nb=-22, u=-.14, R=(-.05, 1.10, .64), L=(-.05, 1.10, -.64), fl=(.16, -.22), fr=(-.16, .22))), (.7, P(FREE, t=-5, sb=-21, nb=-27, u=-.12, R=(-.08, 1.13, .62), L=(-.08, 1.13, -.62), fl=(.16, -.22), fr=(-.16, .22))), (.85, P(FREE, t=0, sb=-18, nb=-22, u=-.13, R=(-.06, 1.1, .62), L=(-.06, 1.1, -.62), fl=(.16, -.22), fr=(-.16, .22))), (1.25, FREE, 'stop'))
LIE = 'hips bend=-86 up=-0.78 fwd=-0.30; spine bend=2; chest bend=-3; neck bend=8 twist=16; arm_r spread=62 swing=6; arm_l spread=48 swing=12; elbow_r bend=24; elbow_l bend=40; leg_r spread=12 swing=4; leg_l spread=8 swing=22; knee_l bend=38; knee_r bend=8; foot_l point=20; foot_r point=30; hand_r bend=-80; hand_l bend=-80'
K['ko'] = f'pose a: {pose(P(FREE, sb=-14, u=-.05))}\npose b: hips bend=-34 up=-0.34 fwd=-0.16; spine bend=-12; neck bend=-14; arm_r spread=66 swing=40; arm_l spread=60 swing=50; elbows bend=28; leg_r swing=34 spread=8; leg_l swing=48 spread=8; knees bend=62\npose l: {LIE}\nat 0 a\nat 0.22 b\nat 0.46 l: hips up=-0.76\nat 0.56 l: hips up=-0.72\nat 0.70 l stop\nlag 0.02\n'
K['rise'] = f'pose l: {LIE}\npose c: {pose(P(FREE, sb=40, b=10, u=-.46, R=(.3, .55, .28), L=(.25, .7, -.26), fl=(.2, -.14), fr=(-.26, .16, .03, 50)))}\npose s: {pose(FREE)}\nat 0 l\nat 0.4 c\nat 0.8 s stop\n'
K['dodge'] = f'pose a: {pose(P(FREE, sb=30, u=-.34, R=(.36, .7, .2), L=(.36, .7, -.2)))}\npose t: spine bend=34; chest bend=26; neck bend=40; arms swing=60 spread=14; elbows bend=100; legs swing=118; knees bend=126\npose e: {pose(P(FREE, sb=26, u=-.30))}\nat 0 a: hips bend=20\nat 0.08 t: hips bend=110 up=-0.44\nat 0.15 t: hips bend=215 up=-0.52\nat 0.22 t: hips bend=310 up=-0.46\nat 0.29 e: hips bend=360\nat 0.40 e stop: hips bend=360 up=-0.12\n'
K['walk'] = 'base walk\nspine bend=0\n'; K['walk'] = 'base walk'; K['run'] = 'base sprint'; K['idle'] = 'base idle'; LOOPS |= {'walk', 'run', 'idle'}
# The people of the courtyard -----------------------------------------------------------------------------------------
TK = P(D, u=-.01, R=(.30, 1.10, .26), L=(.22, 1.0, -.26), fl=(.05, -.11), fr=(-.03, .11))
loop('talk', 'none', (0, TK), (.5, P(TK, R=(.42, 1.26, .30), nb=4, t=-4)), (.9, P(TK, R=(.38, 1.14, .34), nb=-3)), (1.4, P(TK, R=(.30, 1.05, .24), L=(.36, 1.18, -.30), t=5, nb=5)), (2.0, P(TK, L=(.38, 1.12, -.36), r=.02, nb=-2)), (2.7, TK))
loop('stand', 'none', (0, P(D, R=(.06, .84, .28), L=(.06, .84, -.28), fl=(.04, -.11), fr=(-.03, .11))), (1.6, P(D, sb=2, r=.015, u=-.012, R=(.07, .83, .28), L=(.07, .83, -.28), fl=(.04, -.11), fr=(-.03, .11), nt=10)), (3.2, P(D, R=(.06, .84, .28), L=(.06, .84, -.28), fl=(.04, -.11), fr=(-.03, .11))))
loop('arms_crossed', 'none', (0, P(D, sb=-3, R=(.22, 1.22, -.10), L=(.26, 1.16, .10), fl=(.06, -.15), fr=(-.04, .15))), (1.7, P(D, sb=-1, r=.015, R=(.22, 1.205, -.10), L=(.26, 1.145, .10), nt=-14, fl=(.06, -.15), fr=(-.04, .15))), (3.4, P(D, sb=-3, R=(.22, 1.22, -.10), L=(.26, 1.16, .10), fl=(.06, -.15), fr=(-.04, .15))))
HM = P(ONE, t=10, sb=16, u=-.06, L=(.42, .98, -.14), fl=(.16, -.13), fr=(-.12, .15))
loop('hammer', 'one', (0, P(HM, R=(.40, 1.0, .10), w=(.95, -.1, -.1), e='down')), (.10, P(HM, R=(.38, 1.06, .12), w=(.9, .2, -.1), e='down')), (.50, P(HM, t=20, sb=2, R=(.10, 1.62, .28), w=(-.3, .95, .05), e='back')), (.62, P(HM, t=20, sb=2, R=(.12, 1.62, .28), w=(-.3, .95, .05), e='back')), (.74, P(HM, sb=18, R=(.40, 1.0, .10), w=(.95, -.1, -.1), e='down')), (1.0, P(HM, sb=18, R=(.40, 1.0, .10), w=(.95, -.1, -.1), e='down')))
SI = 'hips bend=0 up=-0.46 fwd=-0.05; spine bend=8; chest bend=4; legs swing=86 spread=8; knees bend=88; arms swing=30 spread=8; elbows bend=62'
K['sit'] = f'pose a: {SI}\npose b: {SI}; head twist=16; neck bend=4\nat 0 a\nat 1.8 b\nat 3.6 a\nloop'; LOOPS.add('sit')
for a in ('cheer', 'wave', 'bow', 'drink'): K[a] = 'base '+a
for a in ('dance',): K[a] = 'base '+a

def cape(clip, name):
    """What hangs on the back: it falls straight while the trunk bends, flies in a run and drags behind every turn."""
    tr = clip['tracks']; L = clip['length']; keys = []
    def val(b, t, ax):
        ks = tr.get(b)
        if not ks: return 0
        p = [k for k in ks if k['t'] <= t+1e-6]; q = [k for k in ks if k['t'] > t+1e-6]
        if not p: return ks[0]['rot'][ax]
        if not q: return p[-1]['rot'][ax]
        a, b_ = p[-1], q[0]; d = (b_['rot'][ax]-a['rot'][ax]+180) % 360-180; return a['rot'][ax]+d*(t-a['t'])/(b_['t']-a['t'])
    N = max(3, min(9, int(L/.12)+1)); run = {'run': 46, 'walk': 9, 'charge_s': 40, 'leap_s': 26, 'dodge': 20, 'fly_kick_s': 30}.get(name, 3)
    for i in range(N if not clip['looping'] else N-1):
        t = L*i/(N-1); back = max(0, t-.07); lean = sum(val(b, t, 2) for b in ('hips', 'spine', 'chest')); lean = max(-60, min(25, lean)) if abs(lean) < 90 else 0
        turn = sum(val(b, t, 1)-val(b, back, 1) for b in ('hips', 'spine', 'chest')); turn = (turn+180) % 360-180
        flap = (5 if name == 'run' else 2)*math.sin(2*math.pi*i/(N-1)*(2 if name == 'run' else 1))
        keys.append(dict(t=round(t, 3), rot=[round(max(-24, min(24, -turn*.5)), 1), 0, round(-run+.55*max(0, -lean)-min(26, abs(turn)*.5)+flap, 1)], ease='flow'))
    tr['cape'] = keys
def quat(r):
    x, y, z = (math.radians(v)/2 for v in r); cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    return (cz*cy*cx+sz*sy*sx, cz*cy*sx-sz*sy*cx, cz*sy*cx+sz*cy*sx, sz*cy*cx-cz*sy*sx)
def slim(ks, tol=2.5, far=.01):
    """Leaves out the keys the others already say (within tol degrees), so that the rig stays small."""
    ks = [k for i, k in enumerate(ks) if i == 0 or k['t'] > ks[i-1]['t']]; q = [quat(k['rot']) for k in ks]
    def off(i, a, b):
        f = (ks[i]['t']-ks[a]['t'])/(ks[b]['t']-ks[a]['t']); d = sum(x*y for x, y in zip(q[a], q[b])); s = 1 if d >= 0 else -1
        m = [x*(1-f)+y*s*f for x, y in zip(q[a], q[b])]; l = math.sqrt(sum(v*v for v in m)) or 1
        g = math.degrees(2*math.acos(min(1, abs(sum(x*y for x, y in zip(m, q[i])))/l))); p = lambda j: ks[j].get('pos', (0, 0, 0))
        return max(g/tol, max(abs(p(a)[n_]*(1-f)+p(b)[n_]*f-p(i)[n_]) for n_ in range(3))/far)
    keep = [0]; 
    while keep[-1] < len(ks)-1:
        a = keep[-1]; b = a+1
        while b+1 < len(ks) and ks[b+1]['t']-ks[a]['t'] < .6 and all(off(i, a, b+1) < 1 for i in range(a+1, b+1)): b += 1
        keep.append(b)
    return [ks[i] for i in keep]
def bake(m, rig='hero', only=None, tell=False):
    """Every movement worked out on the rig: {clip: {length, looping, tracks}}; also what the engine thinks of each."""
    out, bad = {}, []
    for name, src in K.items():
        if only and not re.match(only, name): continue
        loops = name in LOOPS
        if loops and 'base ' not in src and 'loop' not in src: src += '\nloop'
        r = m.raw('motion_write', dict(name='kf', source=src+('' if 'in_place' in src else ''), rig=rig, travel=False, overwrite=True))
        if r.get('isError'): bad.append((name, r['content'][0]['text'][:500])); continue
        c = m.call('rig_get', dict(name=rig))['rig']['clips']['kf']; c['looping'] = loops; c.pop('events', None)
        for ks in c['tracks'].values():
            for k in ks:
                k['rot'] = [round(v, 1) for v in k['rot']]
                if 'pos' in k: k['pos'] = [round(v, 3) for v in k['pos']]
        cape(c, name); c['tracks'] = {b: slim(ks) for b, ks in c['tracks'].items()}; out[name] = c
        if tell: s = r['structuredContent']['seen']; print(name, c['length'], s['verdict'][:230])
    m.call('motion_delete', dict(rig=rig, name='kf'), fail=False)
    return out, bad
if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here+'/../lib')
    from mcp import Mcp
    m = Mcp(os.path.abspath(sys.argv[1])); clips, bad = bake(m); m.close(); print(len(clips), 'clips', *bad)
    if not bad: json.dump(clips, open(here+'/clips.json', 'w'), separators=(',', ':'))
