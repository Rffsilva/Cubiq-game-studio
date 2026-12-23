"""Every movement of the monsters: a set for each way of standing (Model.anim), baked on each rig.
A blow is three clips: NAME (the whole of it; only where nothing plays halves), NAME_w (the wind up: there by 0.35 s, then drawn further for as long as the
action waits) and NAME_s (the blow: it lands HIT seconds in, then the way back). look.luau joins the last two on the action's frames."""
from b2_anim import Rig, bake, gait
HIT = .067
STYLES = dict(  # w: how slow; a: how far the body throws itself; stance; walk: period, stride, lift, bob, sway
    troll=dict(w=1.1, a=1.1, stance='chest bend=5; head bend=-6; arm swing=8 spread=14; elbow bend=26', walk=(1.05, .46, .11, .05, 7), breath=4),
    boss_troll=dict(w=1.35, a=1.3, stance='chest bend=6; head bend=-8; arm swing=6 spread=20; elbow bend=30; foot by=0,0,.05', walk=(1.3, .5, .15, .07, 9), breath=6),
    toad=dict(w=1.6, a=.9, stance='arm swing=4 spread=6; elbow bend=8', walk=(1.6, .34, .12, .06, 9), breath=5),
    demon=dict(w=1, a=1, stance='chest bend=-3; head bend=3; arm swing=6 spread=24; elbow bend=38', walk=(.82, .5, .12, .03, 3), breath=2),
    boss=dict(w=1.25, a=1.25, stance='chest bend=-2; head bend=2; arm swing=6 spread=24; elbow bend=36; foot by=0,0,.05', walk=(1.15, .56, .15, .05, 6), breath=5),
    float=dict(w=1.05, a=1, stance='chest bend=-2; arm swing=8 spread=22; elbow bend=40', walk=(1.6, .5, 0, .03, 3), breath=3),
    god_float=dict(w=1.6, a=1, stance='chest bend=-4; arm swing=6 spread=26; elbow bend=34', walk=(2.4, .5, 0, .03, 2), breath=4),
    dragon=dict(w=1, a=1.05, stance='chest bend=6; head bend=-6; arm swing=14 spread=14; elbow bend=44', walk=(.95, .5, .1, .035, 5), breath=3),
    boss_dragon=dict(w=1.4, a=1.25, stance='chest bend=6; head bend=-6; arm swing=8 spread=24; elbow bend=38; foot by=0,0,.06', walk=(1.35, .5, .13, .06, 8), breath=6),
    wyrm=dict(w=1.25, a=1.2, stance='chest bend=8; head bend=-8; arm swing=12 spread=20; elbow bend=46', walk=(1.15, .56, .13, .05, 6), breath=5),
    bird=dict(w=1.05, a=1.15, stance='chest bend=12; head bend=-14; arm swing=16 spread=16; elbow bend=54', walk=(.9, .46, .17, .05, 7), breath=4),
    god=dict(w=1.6, a=1.1, stance='chest bend=3; head bend=0; arm swing=8 spread=24; elbow bend=40', walk=(1.8, .56, .13, .05, 4), breath=4))
def moves(m):
    """(options of the Rig, {clip: function of the rig}) for a model"""
    A = m.anim
    if A.get('prop'): return props(A)
    st = dict(STYLES[A['style']]); w = st['w']*A.get('slow', 1)*A.get('quick', 1); a = st['a']; robe = A.get('robe'); wings = A.get('wings', []); two = A.get('two')
    hold = st['stance']
    if A.get('lean'): hold += f"; hips bend={A['lean']*.6}; chest bend={A['lean']+6}; head bend={-A['lean']*1.4-6}"
    if A.get('hunch'): hold += f"; chest bend={A['hunch']}; head bend={-A['hunch']}"
    if A.get('shoulder'): hold += '; arm_r swing=46 spread=10; elbow_r bend=106; hand_r swing=6'
    elif two: hold += '; arm_r swing=26 spread=4; elbow_r bend=58; hand_r swing=-26; hand_l grip=1'
    elif not (A.get('archer') or A.get('bite')): hold += '; arm_r swing=16 spread=14; elbow_r bend=46; hand_r swing=-12'
    if A['style'] == 'toad': hold += '; arm_r swing=10 spread=30 twist=-45; elbow_r bend=34; hand_r swing=34'      # his staff beside him, not before his face
    if A.get('archer'): hold += '; arm_l swing=26 spread=14; elbow_l bend=40; hand_l swing=-20'
    if A.get('shield'): hold += '; arm_l swing=34 spread=6; elbow_l bend=62'
    if A.get('dual'): hold += '; arm_l swing=20 spread=22; elbow_l bend=50'
    off = 1 if two else 0          # the second hand is on the weapon in every blow
    def W(lift, back=0, tip=0, only=None):      # the wings: raised by, folded back by, their tips folded by
        o = []
        for k, n in enumerate(wings): o.append(f'{n} spread={lift*(1-.35*k)} twist={-back}; {n}tip spread={lift*.4*(1-.3*k)} twist={-tip}')
        return '; '.join(o)
    fold = W(6, 44, 58); flare = W(26, 4, 2); down = W(-34, -8, 0); up = W(44, 14, 10)
    if wings: hold += '; '+fold
    n = lambda x: f'{x*a:.1f}'
    G = f'; hand_l grip={off}' if A.get('grip') else ''
    # name: (wind up, wind up drawn further, blow, follow, seconds of the way back, [poses held after the blow])
    B = {}
    def blow(name, wind, hit, follow, back=.42, w_wing='', h_wing='', more='', stay=0, noise=0, waves=()):
        B[name] = dict(wind=wind+G+('; '+w_wing if wings and w_wing else ''), hit=hit+G+('; '+h_wing if wings and h_wing else ''), follow=follow, back=back, more=more, stay=stay, noise=noise, waves=waves)
    step = lambda f, side='r': '' if robe else f'; foot_{side} by={f},0,.03'
    blow('swing_1', f'hips twist=20 fwd=-.05 up=-.03; chest twist={n(26)} bend=-3; head twist=-34; arm_r swing=14 spread=66; elbow_r bend=62; hand_r swing=-10; arm_l swing=40 spread=12; elbow_l bend=50; tail twist=-14',
         f'hips twist=-16 fwd=.14 up=-.06; chest twist={n(-28)} bend={n(12)}; head twist=34 bend=-8; arm_r swing=78 spread=6; elbow_r bend=10; hand_r swing=-72; arm_l swing=-14 spread=34; elbow_l bend=40; tail twist=18'+step(.26),
         f'+ hips fwd=.16; chest twist={n(-40)}; arm_r swing=62 spread=-34; elbow_r bend=30', .34, W(12, 34, 40), W(20, 20, 24))
    blow('swing_2', f'hips twist=-18 fwd=-.05 up=-.06; chest twist={n(-34)} bend=6 lean=-6; head twist=38; arm_r swing=62 spread=-42; elbow_r bend=72; hand_r swing=-30; arm_l swing=30 spread=30; elbow_l bend=60; tail twist=16',
         f'hips twist=18 fwd=.14 up=-.08; chest twist={n(30)} bend={n(9)}; head twist=-30; arm_r swing=80 spread=30; elbow_r bend=8; hand_r swing=-76; arm_l swing=10 spread=44; elbow_l bend=30; tail twist=-26'+step(.24, 'l'),
         f'+ hips twist=26; chest twist={n(48)}; arm_r swing=64 spread=72; hand_r swing=-60', .44, W(4, 46, 40), flare)
    blow('swing_3', f'hips bend={n(-8)} up=.02 fwd=-.12; chest bend={n(-20)} twist=8; head bend=18; arm swing=164 spread=12; elbow bend=54; hand_r swing=4; tail bend=-12',
         f'hips bend={n(14)} up=-.17 fwd=.2; chest bend={n(30)}; head bend=-26; arm swing=78 spread=-2; elbow bend=8; hand_r swing=-66; tail bend=20'+step(.36),
         f'+ hips up=-.2 fwd=.22; chest bend={n(34)}; arm_r swing=70', .62, up, down, stay=.12, noise=.018)
    blow('slam', f'hips bend={n(-10)} up=.05 fwd=-.1; chest bend={n(-24)}; head bend=20; arm swing=176 spread=30; elbow bend=34; hand_r swing=0; tail bend=-16'+('' if robe else '; foot_l by=.06,.22,.02 pitch=16'),
         f'hips bend={n(20)} up=-.27 fwd=.2; chest bend={n(34)}; head bend=-34; arm swing=74 spread=10; elbow bend=6; hand_r swing=-58; tail bend=24'+('' if robe else '; foot_r by=.28,0,.1; foot_l by=.1,0,.1'),
         f'+ hips up=-.3; chest bend={n(38)}', .8, up, down, stay=.2, noise=.03)
    blow('stomp', f'hips bend={n(-6)} up=.02 side=-.07 lean=-8; chest bend=-10; head bend=12; arm swing=50 spread=62; elbow bend=50; tail bend=-10'+('; hips up=.16' if robe else '; foot_r by=.16,.4,.04 pitch=-14'),
         f'hips bend={n(10)} up=-.15 fwd=.08; chest bend={n(20)}; head bend=-20; arm swing=14 spread=44; elbow bend=20; tail bend=14'+step(.18),
         f'+ hips up=-.17', .55, W(30, 20, 20), W(-14, 10, 10), stay=.12, noise=.03)
    blow('throw', f'hips twist=26 fwd=-.1 up=-.05; chest twist={n(32)} bend=-12; head twist=-40; arm_r swing=150 spread=34; elbow_r bend=84; arm_l swing=80 spread=8; elbow_l bend=14; hand_l grip=0; tail twist=-12',
         f'hips twist=-18 fwd=.18 up=-.07; chest twist={n(-26)} bend={n(22)}; head twist=30 bend=-16; arm_r swing=102 spread=-4; elbow_r bend=6; hand_r swing=-20; arm_l swing=-26 spread=30; elbow_l bend=50; hand_l grip=0'+step(.3, 'l'),
         f'+ arm_r swing=50 spread=-26; chest twist={n(-36)}', .5, W(16, 30, 30), W(22, 20, 20))
    blow('lob', f'hips up=-.12 fwd=-.05; chest bend={n(18)} twist=18; head bend=-24; arm_r swing=-44 spread=18; elbow_r bend=16; arm_l swing=50 spread=14; hand_l grip=0',
         f'hips up=.03 fwd=.1; chest bend={n(-10)} twist=-12; head bend=0; arm_r swing=116 spread=2; elbow_r bend=10; arm_l swing=-10 spread=34; hand_l grip=0'+step(.2),
         '+ arm_r swing=150', .5, W(-10, 30, 30), W(26, 16, 16))
    blow('cast', f'hips twist=-14 up=-.05 fwd=-.05; chest twist={n(-20)} bend=6; head twist=26; arm_r swing=50 spread=30; elbow_r bend=100; hand_r swing=-30; arm_l swing=30 spread=30; elbow_l bend=118; hand_l grip=0',
         f'hips twist=14 fwd=.12 up=-.04; chest twist={n(20)} bend=8; head twist=-26; arm_l swing=96 spread=4; elbow_l bend=4; hand_l swing=40 grip=0; arm_r swing=-10 spread=44; elbow_r bend=50; hand_r swing=-30'+step(.2, 'l'),
         '+ hips fwd=.1', .46, W(14, 36, 40), W(24, 14, 14), stay=.12)
    blow('cast_big', f'hips up=-.14 bend=6; chest bend={n(24)}; head bend=-10; arm swing=64 spread=-14; elbow bend=96; hand_r swing=-30; hand_l grip=0; tail bend=8',
         f'hips up=.05 bend=-5; chest bend={n(-16)}; head bend=-8; arm swing=138 spread=44; elbow bend=20; hand_r swing=-70; hand_l grip=0; tail bend=-8',
         '+ arm swing=146 spread=50', .6, W(-20, 40, 40), W(46, -4, -4), stay=.3)
    blow('call', f'hips up=-.12; chest bend={n(20)} twist=14; head bend=0; arm_r swing=24 spread=30; elbow_r bend=30; hand_r swing=-30; arm_l swing=30 spread=20; elbow_l bend=70; hand_l grip=0',
         f'hips up=.04; chest bend={n(-12)} twist=-8; head bend=-18; arm_r swing=172 spread=8; elbow_r bend=6; hand_r swing=-84; arm_l swing=20 spread=66; elbow_l bend=40; hand_l grip=0',
         '+ hips up=.02', .55, W(-6, 40, 40), up, stay=.4)
    blow('roar', f'hips up=-.1 fwd=-.04; chest bend={n(24)}; head bend=22; arm swing=40 spread=6; elbow bend=96; tail bend=10',
         f'hips up=.02 fwd=.08; chest bend={n(-18)}; head bend=-16; arm swing=-16 spread=66; elbow bend=62; hand_l grip=0; tail bend=-14'+('' if robe else '; foot_r by=.12,0,.08; foot_l by=-.04,0,.06'),
         f'+ hips up=0; chest bend={n(-14)}', .5, W(-14, 50, 60), W(48, -8, -8), stay=.8, noise=.012, waves=['head lean 5 .13', 'chest twist 2 .11'])
    blow('breath', f'hips up=.03 bend=-6 fwd=-.1; chest bend={n(-20)}; head bend=-14; arm swing=10 spread=52; elbow bend=56; tail bend=-10',
         f'hips up=-.1 bend=8 fwd=.12; chest bend={n(24)}; head bend=-22; arm swing=-24 spread=48; elbow bend=36; hand_l grip=0; tail bend=14'+step(.24),
         '+ hips fwd=.14', .5, up, W(20, 0, 0), stay=1.0, waves=['chest twist 13 1.5 .5', 'head lean 2 .12'])
    blow('ring', f'hips up=-.08; chest bend={n(14)}; head bend=4; arm swing=70 spread=-30; elbow bend=88; hand_r swing=-20; hand_l grip=0',
         f'hips up=.02; chest bend={n(-8)}; head bend=0; arm swing=84 spread=86; elbow bend=6; hand_r swing=-60; hand_l grip=0; tail bend=-6',
         '+ arm swing=60 spread=80', .5, W(-24, 34, 40), W(30, -14, -10), stay=.2)
    blow('charge', f'hips bend=14 up=-.14 fwd=-.16 twist=-16; chest bend={n(22)} twist=-18; head bend=-34 twist=30; arm swing=-26 spread=26; elbow bend=76; tail bend=-16'+('' if robe else '; foot_r by=-.3,.0,.02 pitch=30'),
         f'hips bend=24 up=-.12 fwd=.22 twist=-24; chest bend={n(18)} twist=-24; head bend=-40 twist=40; arm swing=-34 spread=30; elbow bend=70; tail bend=-20'+step(.4),
         '+ hips fwd=.26', .6, W(14, 50, 60), W(6, 60, 70), stay=.35, waves=['hips up .04 .26'])
    if A.get('chain'): blow('lash', f'hips twist=24 fwd=-.1 up=-.04; chest twist={n(30)} bend=-16; head twist=-30 bend=8; arm_r swing=170 spread=30; elbow_r bend=80; arm_l swing=60 spread=20; elbow_l bend=40; chain bend=-70; chain2 bend=-50',
         f'hips twist=-14 fwd=.2 up=-.12; chest twist={n(-22)} bend={n(24)}; head twist=20 bend=-14; arm_r swing=86 spread=2; elbow_r bend=4; arm_l swing=-10 spread=34; elbow_l bend=50; chain bend=70; chain2 bend=10'+step(.32, 'l'),
         f'+ arm_r swing=60; chain bend=30; chain2 bend=-10; hips up=-.14', .55, stay=.14, noise=.012)
    if any(k in m.parts for k in ('tail', 'tail_r')) or wings: blow('tail', f'hips twist=40 up=-.1; chest twist={n(20)} bend=16; head twist=-50; arm swing=20 spread=30; elbow bend=60; tail twist=40 bend=-10; tail2 twist=40',
         f'hips twist=-120 up=-.14 bend=6; chest twist={n(-20)} bend=20; head twist=30; arm swing=10 spread=50; elbow bend=50; tail twist=-36 bend=-24; tail2 twist=-44 bend=-14'+('' if robe else '; foot free=1; leg swing=14 spread=12; knee bend=30'),
         '+ hips twist=-200; tail twist=20; tail2 twist=34', .7, W(10, 50, 60), W(26, 10, 10), stay=.16)
    if wings: blow('buffet', f'hips up=.06 bend=-10 fwd=-.1; chest bend={n(-18)}; head bend=8; arm swing=-20 spread=50; elbow bend=50; tail bend=-10', f'hips up=-.14 bend=14 fwd=.14; chest bend={n(28)}; head bend=-34; arm swing=20 spread=60; elbow bend=40; tail bend=18'+step(.26),
         '+ hips up=-.1', .55, W(62, -30, -10), W(-14, 62, 50), stay=.26, waves=())
    if m.name == 'demon_cinderwick': blow('lunge', f'hips twist=26 fwd=-.16 up=-.1; chest twist={n(24)} bend=8; head twist=-40; arm_r swing=-30 spread=16; elbow_r bend=92; arm_l swing=70 spread=0; elbow_l bend=10; hand_l grip=0', f'hips twist=-22 fwd=.32 up=-.12 bend=10; chest twist={n(-28)} bend=14; head twist=36 bend=-14; arm_r swing=88 spread=-2; elbow_r bend=2; hand_r swing=-86; arm_l swing=-40 spread=30; elbow_l bend=30; hand_l grip=0'+step(.5), '+ hips fwd=.36', .5, stay=.1)
    # ------------------------------------------------------------------ the rest
    per, stride, lift, bob, sway = st['walk']; per *= A.get('slow', 1)*A.get('quick', 1); T = {}
    br = st['breath']; idle_len = round(3.0*w, 2)
    tail = [f'tail twist {6+a*3} {idle_len}', f'tail2 twist {9+a*4} {idle_len} -.14', f'tail2 bend 5 {idle_len/2} .2']
    wv = [x for k, nm in enumerate(wings) for s in 'rl' for x in (f'{nm}_{s} spread 5 {idle_len} {.1*k}', f'{nm}tip_{s} twist 6 {idle_len} {.15+.1*k}')]
    ext = ([f'eye side .015 {idle_len}', f'eye up .03 {idle_len} .3'] if A.get('eye') else [])+([f'chain bend 7 {idle_len} .1', f'chain2 bend 12 {idle_len} -.05'] if A.get('chain') else [])
    fl = [f'hips up .035 {idle_len}'] if robe else [f'hips up .012 {idle_len} .25', f'hips side .012 {idle_len}']
    T['idle'] = lambda r: bake(r, [(0, 'hips up='+('.05' if robe else '-.015'))], idle_len, loop=True, waves=[f'chest bend {br*.6} {idle_len} .1', f'head bend {-br*.5} {idle_len} .02', f'head twist 7 {idle_len} .4', f'arm_r spread {br*.7} {idle_len}', f'arm_l spread {br*.7} {idle_len}', f'elbow_r bend {br} {idle_len} -.1', f'elbow_l bend {br} {idle_len} -.1']+tail+wv+ext+fl)
    def walk(r, k, run=False):
        p = per*k; q = [f'hips up {bob*.5} {p/2} .1', f'hips lean {sway*.6} {p} .25', f'hips twist {sway*.8} {p} .1', f'chest twist {-sway*1.2} {p} .1', f'chest lean {-sway*.5} {p} .25', f'head twist {sway*.5} {p} .1',
             f'arm_l swing {-18*(1.5 if run else 1)} {p} .05', f'tail twist 9 {p} -.1', f'tail2 twist 14 {p} -.3', f'chain bend 16 {p}', f'chain2 bend 20 {p} -.2']+[f'{nm}_{s} spread 5 {p/2} .1' for nm in wings for s in 'rl']
        if not two: q.append(f'arm_r swing {12*(1.5 if run else 1)} {p} .05')
        lean = 'hips bend=14 up=-.05; chest bend=16; head bend=-24' if run else 'hips bend=4 up=-.03; chest bend=9; head bend=-10'
        if robe: return bake(r, [(0, lean.replace('up=-.05', 'up=.06').replace('up=-.03', 'up=.05'))], p, loop=True, waves=[f'hips up .03 {p}', f'hips lean 2 {p} .2', f'arm_l spread 5 {p}', f'tail twist 9 {p}']+[f'{nm}_{s} spread 7 {p}' for nm in wings for s in 'rl'], speed=1.6*r.size)
        return bake(r, [(0, lean)], p, loop=True, add=gait(p, dict(foot_r=0, foot_l=.5), stride*(1.3 if run else 1), lift*(1.3 if run else 1), .5 if run else .62, 24), waves=q)
    T['walk'] = lambda r: walk(r, 1); T['run'] = lambda r: walk(r, .68, True)
    def full(r, b):
        t0 = .42*w; t1 = t0+.09; t2 = t1+.1+b['stay']; end = t2+b['back']*w; ks = [(0, 'hips up=0'), (t0*.72, b['wind'], 'out'), (t0, b['wind']), (t1, b['hit'], 'snap'), (t2, b['follow']), (end, 'hips up=0', 'stop')]
        return bake(r, ks, end, hits=[t1], noise=[(t1, t1+.35, b['noise'])] if b['noise'] else ())
    def wind(r, b):       # there by .35 s, then the body goes on drawing back, trembling a little
        return bake(r, [(0, 'hips up=0'), (.34, b['wind'], 'out'), (1.15, '+ '+more(b['wind']), 'flow')], 1.15)
    def strike(r, b):
        t2 = HIT+.1+b['stay']; end = t2+b['back']*w
        return bake(r, [(0, b['wind']), (HIT, b['hit'], 'lin'), (t2, b['follow']), (end, 'hips up=0', 'stop')], end, hits=[HIT], noise=[(HIT, HIT+.35, b['noise'])] if b['noise'] else (), waves=[])
    def more(p):          # a tenth further in every angle
        out = []
        for x in p.split(';'):
            q = x.split(); k = [z.split('=') for z in q[1:]]
            out.append(' '.join([q[0]]+[f'{y}={float(v)*1.1:.2f}' for y, v in k if ',' not in v and y in ('bend', 'twist', 'lean', 'swing', 'spread')]))
        return '; '.join(x for x in out if ' ' in x)
    whole = ('swing_1', 'swing_2', 'swing_3', 'cast', 'cast_big', 'throw', 'slam', 'roar')      # the clips every fighting rig has by the contract
    boss = A['style'] in ('boss_troll', 'toad', 'boss', 'god_float', 'boss_dragon', 'wyrm', 'bird', 'god') or m.name in ('demon_ashwitch', 'demon_brimstone', 'demon_cinderwick', 'demon_magistrate', 'dragonkin_ossuun')
    soldier = any(x in m.name for x in ('_grunt', '_champion', '_elite'))
    for nm, b in B.items():
        if nm not in whole and not boss: continue
        halves = boss or nm.startswith('swing') or not soldier and nm != 'roar'
        if nm in ('slam', 'roar') or nm in whole and not halves: T[nm] = lambda r, b=b: full(r, b)
        if halves: T[nm+'_w'] = lambda r, b=b: wind(r, b); T[nm+'_s'] = lambda r, b=b: strike(r, b)
    def shoot(r, part):
        y = float(r.rest[r.ix['arm_r']][1])-.04; aim = f'hips twist=30 up=-.04; chest twist=24; head twist=-50; hand_l at=.62,{y},-.12; hand_l swing=-88 grip=0'; draw = aim+f'; hand_r at=.12,{y+.02},.1'; ready = aim+f'; hand_r at=.5,{y},-.04'
        rest = 'hips up=0; hand_l ik=0; hand_r ik=0'; lose = aim+f'; hand_r at=-.06,{y+.06},.34'
        if part == 'w': return bake(r, [(0, rest+f'; hand_l at=.3,{y-.4},-.25 ik=0; hand_r at=.2,{y-.4},.2 ik=0'), (.2, ready), (.42, draw, 'out'), (1.15, '+ hips up=-.05')], 1.15)
        if part == 's': return bake(r, [(0, draw), (HIT, lose, 'lin'), (.32, '+ hips up=-.02'), (.7*w, rest, 'stop')], .7*w, hits=[HIT])
    if A.get('archer'): T['shoot_w'] = lambda r: shoot(r, 'w'); T['shoot_s'] = lambda r: shoot(r, 's')
    guard = 'hips up=-.12 bend=4; chest bend=14; head bend=-14; '+('arm_l swing=70 spread=-10; elbow_l bend=66; arm_r swing=20 spread=30; elbow_r bend=60' if A.get('shield') else 'arm swing=66 spread=-14; elbow bend=94; hand_r swing=-10')+('; '+W(-4, 20, 70) if wings else '')
    T['block'] = lambda r: bake(r, [(0, 'hips up=0'), (.12, guard, 'out'), (.6, '+ hips up=-.13'), (1.2, '+ hips up=-.12')], 1.2)
    T['block_hit'] = lambda r: bake(r, [(0, guard), (.05, '+ hips fwd=-.1 up=-.16; chest bend=4', 'out'), (.28, guard)], .28)
    legs = '' if robe else '; foot_r by=-.12,.1,.02 pitch=20; foot_l by=.12,.08,.02 pitch=-10'
    T['dodge'] = lambda r: bake(r, [(0, 'hips up=0'), (.1, 'hips bend=26 up=-.2; chest bend=22; head bend=-30; arm swing=-30 spread=26; elbow bend=60; hand_l grip=0'+legs+('; '+W(10, 60, 60) if wings else ''), 'out'), (.3, '+ hips up=-.14'), (.5*w, 'hips up=0', 'stop')], .5*w)
    tuck = '' if robe else '; foot_r by=.1,.42,.04 pitch=20; foot_l by=-.16,.34,.04 pitch=34'
    T['leap'] = lambda r: bake(r, [(0, 'hips up=0'), (.16, 'hips up=-.24 bend=16; chest bend=26; head bend=-30; arm swing=-40 spread=24; elbow bend=40'+G, 'out'), (.34, 'hips up=.42 bend=-6; chest bend=-20; head bend=6; arm swing=168 spread=16; elbow bend=40'+tuck+G+('; '+up if wings else ''), 'out'), (.46, '+ hips up=.38'), (.55, B['slam']['hit'], 'snap'), (.8, B['slam']['follow']), (1.1*max(w, 1), 'hips up=0', 'stop')], 1.1*max(w, 1), hits=[.55], noise=[(.55, .9, .03)])
    # round once on the spot, the weapon (or the tail) out wide
    lg = '' if robe else '; foot free=1; leg swing=16 spread=10; knee bend=28'
    wide = 'arm_r swing=84 spread=36; elbow_r bend=8; hand_r swing=-78; arm_l swing=60 spread=60; elbow_l bend=16; hand_l grip=0; tail bend=-22; tail2 bend=-10'
    def spin(r, part):
        turn = lambda d, t, x='': (t, f'hips twist={d} up=-.1; chest bend=12 twist=-14; head bend=-10; {wide}{lg}'+('; '+W(16, 0, 0) if wings else '')+x, 'lin')
        coil = f'hips twist=46 up=-.12; chest twist=30 bend=10; head twist=-60; {wide}{lg}'
        if part == 'w': return bake(r, [(0, 'hips up=0'), (.34, coil, 'out'), (1.15, '+ hips twist=54 up=-.14; chest twist=36')], 1.15)
        t0 = 0 if part == 's' else .4*w; k = [] if part == 's' else [(0, 'hips up=0'), (t0*.8, coil, 'out')]
        return bake(r, k+[(t0, coil), turn(-20, t0+.07), turn(-130, t0+.17), turn(-240, t0+.28), turn(-330, t0+.42), (t0+.8, 'hips twist=-360 up=0'+('' if robe else '; foot free=0'), 'stop')], t0+.8, hits=[t0+.07])
    T['spin'] = lambda r: spin(r, '')
    if boss: T['spin_w'] = lambda r: spin(r, 'w'); T['spin_s'] = lambda r: spin(r, 's')
    T['hurt'] = lambda r: bake(r, [(0, 'hips up=0'), (.07, 'hips fwd=-.06 bend=-8 up=-.02; chest bend=-16 twist=12; head bend=-20 lean=10; arm swing=30 spread=40; elbow bend=40', 'out'), (.34, 'hips up=0', 'stop')], .34)
    T['stun'] = lambda r: bake(r, [(0, 'hips up=-.08 bend=6; chest bend=22; head bend=16; arm swing=14 spread=8; elbow bend=10; hand_l grip=0; hand_r swing=-30'+('; '+W(-34, 30, 50) if wings else ''))], 1.8, loop=True, waves=['hips lean 5 1.8', 'chest lean 8 1.8 .1', 'chest bend 6 1.8 .35', 'head lean 18 1.8 .15', 'head bend 12 1.8 .4', 'arm_r swing 8 1.8 .2', 'arm_l swing 8 1.8 .3', 'tail twist 6 1.8'])
    H = m.parts['hips'][1][1]; flat = -(H-.2 if not m.name.endswith('ulgrim') else .1)
    limp = 'arm swing=40 spread=78; elbow bend=24; hand_l grip=0; hand_r swing=-50; tail bend=-50; tail2 bend=-30'+('; '+W(-10, 10, 10) if wings else '')
    if robe:      # a robe sinks into itself, forward
        T['ko'] = lambda r: bake(r, [(0, 'hips up=0'), (.2, 'hips up=.06 bend=-12; chest bend=-22; head bend=-26; arm swing=60 spread=66', 'out'), (.7, f'hips up=-.3 bend=30; chest bend=26; head bend=30; {limp}', 'fall'), (1.05, f'hips up={flat+.08} bend=82 fwd=-.2; chest bend=6; head bend=8; {limp}; arm swing=150 spread=30', 'fall'), (1.35, '+ hips up='+str(flat+.06))], 1.35)
    elif 'ulgrim' in m.name:
        T['ko'] = lambda r: bake(r, [(0, 'hips up=0'), (.3, 'hips up=.08 bend=-10; chest bend=-14; head bend=-16; arm swing=60 spread=40', 'out'), (1.0, 'hips up=-.14 bend=14 lean=10; chest bend=22 lean=10; head bend=26 lean=12; arm swing=40 spread=70; elbow bend=20', 'fall'), (1.5, '+ hips up=-.16'), (2.2, '+ head bend=30; hips up=-.18')], 2.2, noise=[(1.0, 1.5, .03)])
    else:
        T['ko'] = lambda r: bake(r, [(0, 'hips up=0'), (.14, 'hips bend=-16 up=.02 fwd=-.05; chest bend=-22; head bend=-26 lean=14; arm swing=70 spread=60; elbow bend=30', 'out'), (.4*w, f'hips bend=-46 up=-.26 fwd=-.16; chest bend=-8; head bend=10; {limp}; foot free=1; leg swing=34; knee bend=46', 'fall'),
            (.62*w, f'hips bend=-86 up={flat} fwd=-.3; chest bend=2; head bend=14; {limp}; foot free=1; leg swing=8 spread=14; knee bend=16', 'fall'), (.74*w, f'+ hips bend=-80 up={flat+.05}; leg swing=16', 'out'), (.9*w, f'+ hips bend=-88 up={flat}; leg swing=2', 'fall')], 1.0*w, noise=[(.62*w, .62*w+.3, .02)])
    if boss: T['rise'] = lambda r: bake(r, [(0, f'hips bend=30 up=-.34; chest bend=40; head bend=30; arm swing=30 spread=20; elbow bend=30'+('; '+W(-30, 30, 50) if wings else '')), (.5, 'hips bend=16 up=-.2; chest bend=30; head bend=-10; arm swing=10 spread=40'), (1.0, 'hips up=.02; chest bend=-14; head bend=-12; arm swing=-10 spread=60; elbow bend=50'+('; '+up if wings else ''), 'out'), (1.4, 'hips up=0', 'stop')], 1.4)
    if wings and boss:     # in the air: the legs hang, the wings beat; up and away, and down again
        air = f'hips bend=22 up=.5; chest bend=10; head bend=-22; arm swing=-6 spread=24; elbow bend=40; tail bend=-26; tail2 bend=-16; foot free=1; leg swing=-16 spread=6; knee bend=34; '+W(8, 0, 0); p = 1.0*w
        beat = [x for k, nm in enumerate(wings) for s in 'rl' for x in (f'{nm}_{s} spread {38-9*k} {p} {.05*k}', f'{nm}tip_{s} spread 22 {p} {-.14+.05*k}')]+[f'hips up -.09 {p} .1', f'tail2 bend 8 {p} -.2']
        T['fly'] = lambda r: bake(r, [(0, air.replace('hips bend=22', 'hips bend=52').replace('head bend=-22', 'head bend=-46'))], p, loop=True, waves=beat)
        T['hover'] = lambda r: bake(r, [(0, air)], p, loop=True, waves=beat)
        T['takeoff'] = lambda r: bake(r, [(0, 'hips up=0'), (.4, 'hips up=-.28 bend=14; chest bend=26; head bend=-30; arm swing=-20 spread=30; '+up, 'out'), (.6, 'hips up=.2; chest bend=-8; '+down, 'snap'), (.85, air.replace('up=.5', 'up=1.0')+'; '+up), (1.1, air.replace('up=.5', 'up=2.2')+'; '+down), (1.4, air.replace('up=.5', 'up=3.4')+'; '+up)], 1.4)
        T['land'] = lambda r: bake(r, [(0, air.replace('up=.5', 'up=3')+'; '+up), (.24, air.replace('up=.5', 'up=1')+'; '+up, 'lin'), (.4, B['slam']['hit']+'; '+down, 'lin'), (.75, '+ hips up=-.32'), (1.4, 'hips up=0', 'stop')], 1.4, hits=[.4], noise=[(.4, .9, .04)])
        T['dive'] = lambda r: bake(r, [(0, air.replace('hips bend=22 up=.5', 'hips bend=80 up=.4').replace('head bend=-22', 'head bend=-60')+'; '+W(10, 60, 40))], .5, loop=True, waves=[f'{nm}_{s} spread 5 .25' for nm in wings for s in 'rl'])
    if A.get('bite'):
        for nm in ('swing_1', 'swing_1_w', 'swing_1_s'):
            w0 = 'hips up=-.1 fwd=-.08 bend=-6; chest bend=-8; head bend=-20; arm swing=-20 spread=40'; h0 = 'hips bend=20 fwd=.24 up=-.06; chest bend=20; head bend=6; arm swing=-50 spread=30; foot_r by=.2,0,.02'
            q = dict(B['swing_1'], wind=w0, hit=h0, follow='+ head bend=20'); T[nm] = lambda r, nm=nm, q=q: wind(r, q) if nm.endswith('_w') else strike(r, q) if nm.endswith('_s') else full(r, q)
    if m.name in ('collector', 'wyrmling'): T = {k: f for k, f in T.items() if k in ('idle', 'walk', 'run', 'hurt', 'stun', 'ko') or k.startswith('swing_1')}
    return dict(stance=hold, grip=A.get('grip'), lag=.012*w, tol=2.6 if soldier else 2.1), T
def props(A):
    """what stands in a fight only idles (and breaks: a model of its own is not worth it, it sinks away)"""
    T = {}; name = 'idle'
    if A.get('spark'): T[name] = lambda r: bake(r, [(0, 'spark twist=0'), (.7, 'spark twist=170', 'lin'), (1.4, 'spark twist=358', 'lin')], 1.4, loop=False) | dict(looping=True)
    elif A.get('cauldron'): T[name] = lambda r: bake(r, [(0, 'bubble up=0')], 2.0, loop=True, waves=['bubble up .06 .667', 'bubble twist 30 2', 'stirrer lean 12 2', 'stirrer bend 12 2 .25'])
    elif A.get('blob'): T[name] = lambda r: bake(r, [(0, 'bubble up=0')], 1.8, loop=True, waves=['bubble up .05 .9', 'bubble lean 5 1.8', 'bubble bend 4 1.8 .3', 'bubble twist 8 1.8 .1'])
    elif A.get('sway'): T[name] = lambda r: bake(r, [(0, 'quill bend=0')], 2.4, loop=True, waves=['quill bend 4 2.4', 'quill twist 5 2.4 .3'])
    elif A.get('egg'): T[name] = lambda r: bake(r, [(0, 'egg lean=0'), (1.6, 'egg lean=0'), (1.7, 'egg lean=6'), (1.8, 'egg lean=-6'), (1.9, 'egg lean=4'), (2.0, 'egg lean=0'), (2.8, 'egg lean=0')], 3.0, loop=True)
    return {}, T
def bake_all(m, rig):
    how, T = moves(m); r = Rig(rig, size=m.size, **how); return {k: f(r) for k, f in T.items()}
