"""Every movement of the goblins, skeletons and orcs. clips(fig, rig) bakes the whole set of one figure on its own bones.

A figure moves by how it holds its weapon (HOLD), what it stands on (legs, float, gown, heap, mount, cart) and its weight:
heavy ones wind up longer and lower and take a step into the blow. Numbers of a pose are for a body of 1.75 m."""
import re, math
from anim import Rig, bake, gait, halves, backwards
# When the blow lands, as a share of the clip. Clips with a blow leave as two halves, NAME_w and NAME_s, parted LEAD seconds before it (see look.luau).
LEAD = 4/60
DRUMMERS = ('goblin_warlord', 'goblin_fenwick', 'orc_urzha', 'orc_rukka_skullsplitter', 'war_drum')
HIT = dict(swing_1=.46, swing_2=.50, swing_3=.56, cast=.52, cast_big=.60, shoot=.60, throw=.52, block=.25, leap=.62, spin=.45, slam=.56, roar=.45, charge=.40, drum=.40)
# legs: how it stands on the ground; w: weight 0 (quick) .. 1.6 (a god)
S = lambda hold='one', legs='walk', w=0.0, **k: dict(hold=hold, legs=legs, w=w, **k)
STYLE = dict(
    goblin_grunt=S(), goblin_grunt_bow=S('bow'), goblin_champion=S(w=.2), goblin_elite=S('two', w=.45), goblin_nix_knifewhisper=S('two'), goblin_brindle_longshot=S('bow'), goblin_mizzle_sparkfinger=S('staff'), goblin_grubnok_pitbrawler=S(w=.3),
    goblin_warlord=S('two', w=1.0), goblin_hexmaster=S('staff', 'float', .2), hex_acolyte=S('staff', 'float'), goblin_bomb_king=S('two', w=1.0), goblin_fenwick=S('two', w=.3), goblin_mazka=S('staff', w=.2), goblin_snaggle=S('one', 'mount', .7), goblin_gutrot=S('one', 'cart', .8), goblin_skrabba=S('claws', 'heap', 1.6),
    skeleton_grunt=S(), skeleton_grunt_bow=S('bow'), skeleton_champion=S(w=.2), skeleton_elite=S('two', w=.45), skeleton_sir_vael_hollowheart=S(w=.35), skeleton_sister_mourn=S('staff', gown=1), skeleton_archivist_ossian=S('book', gown=1), skeleton_wen_dusthand=S('two'),
    skeleton_bone_king=S('two', w=1.0), skeleton_lich=S('staff', 'float', .3), skeleton_grave_knight=S('one', w=.9), skeleton_grave_knight_2=S('two', w=.7), lich_thrall=S('claws', 'float'), skeleton_choir=S('staff', w=.5, gown=1), skeleton_knell=S('two', w=.7, gown=1), skeleton_marrow=S('one', w=.1, thrust=1), skeleton_cartographer=S('staff', w=.4, gown=1), skeleton_morwen=S('staff', 'heap', 1.5, glide=1),
    orc_grunt=S(w=.1), orc_grunt_bow=S('bow', w=.1), orc_champion=S(w=.35), orc_elite=S('two', w=.6), orc_rukka_skullsplitter=S('two', w=.5), orc_dagmar_redsand=S(w=.3), orc_gorlag_barkspeaker=S('two', w=.2, thrust=1), orc_taz_ironfist=S('fists', w=.2),
    orc_warchief=S('two', w=1.0), orc_warchief_2=S('fists', w=.8), orc_bonecaller=S('staff', w=.5, gown=1), orc_siegebreaker=S('two', w=1.1), orc_brakka=S('two', w=.9, pole=1), orc_urzha=S('dual', w=.4), orc_gorrek=S('dual', w=.6), orc_twin=S('dual', w=.6), orc_hakka=S('dual', w=.7), orc_gorthak=S('two', w=1.6),
    orc_guard=S(w=.2), orc_escort=S(w=.3), orc_shieldbearer=S('one', w=.4, wall=1), orc_pikeman=S('two', w=.2, thrust=1, pole=1), orc_standard=S('one', w=.3, pole=1), orc_wolfrider=S('one', 'mount', .3, thrust=1))
RACE = dict(goblin='hips up=-.05 bend=8; chest bend=12 ; head bend=-20; foot by=.0,0,.03 yaw=12', skeleton='hips up=-.02; chest bend=2; head bend=-2; foot by=.0,0,.02 yaw=6', orc='hips up=-.05 bend=6; chest bend=10; head bend=-14; foot by=.0,0,.06 yaw=14')
LEAN = dict(goblin=20, skeleton=2, orc=16)
# how the arms rest, for each hold
REST = dict(one='arm_r swing=22 spread=16; elbow_r bend=66; hand_r swing=-34; arm_l swing=14 spread=18; elbow_l bend=52', two='arm_r swing=14 spread=20; elbow_r bend=62; hand_r swing=-36 twist=24; hand_l g=1; arm_l swing=30 spread=6; elbow_l bend=50',
    staff='arm_r swing=34 spread=20; elbow_r bend=56; hand_r swing=0; arm_l swing=16 spread=14; elbow_l bend=48', bow='arm_l swing=30 spread=14; elbow_l bend=34; hand_l swing=0; arm_r swing=6 spread=14; elbow_r bend=40', dual='arm swing=20 spread=22; elbow bend=62; hand swing=-34',
    fists='arm swing=30 spread=20; elbow bend=84', claws='arm swing=26 spread=34; elbow bend=62; hand swing=16', book='arm_l swing=40 spread=2; elbow_l bend=62; hand_l swing=-10; arm_r swing=20 spread=16; elbow_r bend=60')
def P(**k):
    """the arms of each phase of a blow, by hold: 'r' the weapon arm alone; the other arm balances it"""
    return k
ARMS = dict(
    one=P(high='arm_r swing=158 spread=18; elbow_r bend=46; hand_r swing=20; arm_l swing=48 spread=26; elbow_l bend=40', down='arm_r swing=74 spread=-4; elbow_r bend=8; hand_r swing=-58; arm_l swing=-22 spread=30; elbow_l bend=44', low='arm_r swing=52 spread=-8; elbow_r bend=6; hand_r swing=-60; arm_l swing=-28 spread=32; elbow_l bend=40',
          side='arm_r swing=70 spread=74; elbow_r bend=40; hand_r swing=-20; arm_l swing=44 spread=-4; elbow_l bend=60', across='arm_r swing=84 spread=8; elbow_r bend=6; hand_r swing=-72; arm_l swing=-10 spread=40; elbow_l bend=44', far='arm_r swing=76 spread=-46; elbow_r bend=22; hand_r swing=-70; arm_l swing=-26 spread=46; elbow_l bend=40',
          back='arm_r swing=-26 spread=22; elbow_r bend=112; hand_r swing=-88; arm_l swing=60 spread=8; elbow_l bend=26', thrust='arm_r swing=84 spread=0; elbow_r bend=2; hand_r swing=-80; arm_l swing=-26 spread=26; elbow_l bend=40'),
    two=P(high='arm_r swing=150 spread=4; elbow_r bend=54; hand_r swing=18 twist=10', down='arm_r swing=70 spread=-14; elbow_r bend=10; hand_r swing=-54', low='arm_r swing=48 spread=-16; elbow_r bend=8; hand_r swing=-56',
          side='arm_r swing=52 spread=58; elbow_r bend=52; hand_r swing=-22 twist=-30', across='arm_r swing=74 spread=0; elbow_r bend=14; hand_r swing=-66', far='arm_r swing=70 spread=-40; elbow_r bend=40; hand_r swing=-66 twist=30', back='arm_r swing=-20 spread=24; elbow_r bend=100; hand_r swing=-84', thrust='arm_r swing=70 spread=-6; elbow_r bend=16; hand_r swing=-76'),
    bow=P(high='arm_l swing=150 spread=10; elbow_l bend=20; arm_r swing=60 spread=20; elbow_r bend=60', down='arm_l swing=64; elbow_l bend=6; arm_r swing=-20 spread=20; elbow_r bend=40', low='arm_l swing=40; elbow_l bend=6; arm_r swing=-20 spread=20; elbow_r bend=40', side='arm_l swing=40 spread=70; elbow_l bend=40; arm_r swing=30 spread=20; elbow_r bend=60', across='arm_l swing=80 spread=0; elbow_l bend=6; arm_r swing=-10 spread=30; elbow_r bend=40', far='arm_l swing=70 spread=-40; elbow_l bend=20; arm_r swing=-20 spread=40; elbow_r bend=40', back='arm_l swing=20 spread=20; elbow_l bend=100; arm_r swing=10; elbow_r bend=60', thrust='arm_l swing=84; elbow_l bend=2; arm_r swing=-10; elbow_r bend=60'),
    dual=P(high='arm swing=156 spread=22; elbow bend=44; hand swing=18', down='arm swing=72 spread=2; elbow bend=8; hand swing=-56', low='arm swing=50 spread=4; elbow bend=8; hand swing=-58', side='arm_r swing=60 spread=76; elbow_r bend=40; hand_r swing=-24; arm_l swing=70 spread=-26; elbow_l bend=70; hand_l swing=-30', across='arm_r swing=84 spread=10; elbow_r bend=6; hand_r swing=-72; arm_l swing=70 spread=50; elbow_l bend=30; hand_l swing=-50',
          far='arm_r swing=74 spread=-44; elbow_r bend=24; hand_r swing=-70; arm_l swing=40 spread=84; elbow_l bend=14; hand_l swing=-50', back='arm_r swing=-26 spread=24; elbow_r bend=110; hand_r swing=-80; arm_l swing=60 spread=14; elbow_l bend=30; hand_l swing=-50', thrust='arm_r swing=84; elbow_r bend=2; hand_r swing=-76; arm_l swing=-10 spread=30; elbow_l bend=80; hand_l swing=-40'),
    fists=P(high='arm swing=164 spread=14; elbow bend=40', down='arm swing=66 spread=-4; elbow bend=14', low='arm swing=44 spread=-2; elbow bend=8', side='arm_r swing=40 spread=80; elbow_r bend=70; arm_l swing=60 spread=0; elbow_l bend=90', across='arm_r swing=86 spread=14; elbow_r bend=14; arm_l swing=30 spread=24; elbow_l bend=100', far='arm_r swing=76 spread=-44; elbow_r bend=40; arm_l swing=10 spread=30; elbow_l bend=90', back='arm_r swing=-34 spread=20; elbow_r bend=120; arm_l swing=70 spread=0; elbow_l bend=30', thrust='arm_r swing=90 spread=-4; elbow_r bend=2; arm_l swing=20 spread=18; elbow_l bend=110'))
ARMS['staff'] = dict(ARMS['one']); ARMS['book'] = dict(ARMS['one']); ARMS['claws'] = dict(ARMS['fists'], high='arm swing=150 spread=34; elbow bend=30; hand swing=-30', down='arm swing=72 spread=4; elbow bend=8; hand swing=30', side='arm_r swing=50 spread=84; elbow_r bend=30; hand_r swing=-20; arm_l swing=30 spread=30; elbow_l bend=60', across='arm_r swing=84 spread=16; elbow_r bend=8; hand_r swing=30; arm_l swing=20 spread=40; elbow_l bend=60', far='arm_r swing=70 spread=-40; elbow_r bend=20; hand_r swing=40; arm_l swing=20 spread=50; elbow_l bend=60')
SPECIAL = dict(     # both hands free or up: what a hand on the haft lets go for
    raise_='hand_l g=0; arm_r swing=150 spread=26; elbow_r bend=10; hand_r swing=-60; arm_l swing=144 spread=34; elbow_l bend=20', gather='hand_l g=0; arm_r swing=44 spread=26; elbow_r bend=84; hand_r swing=-20; arm_l swing=40 spread=26; elbow_l bend=100', push='hand_l g=0; arm_r swing=84 spread=10; elbow_r bend=10; hand_r swing=-50; arm_l swing=86 spread=4; elbow_l bend=6; hand_l swing=60',
    open_='hand_l g=0; arm_r swing=40 spread=88; elbow_r bend=16; hand_r swing=-30; arm_l swing=40 spread=88; elbow_l bend=16', shut='hand_l g=0; arm_r swing=52 spread=-6; elbow_r bend=110; hand_r swing=-20; arm_l swing=52 spread=-10; elbow_l bend=112', wait='hand_l g=0; arm_r swing=-10 spread=16; elbow_r bend=30; hand_r swing=-10; arm_l swing=-12 spread=22; elbow_l bend=30')
class Mover:
    def __init__(s, fig, rig):
        s.f, s.st = fig, STYLE.get(fig.name) or S('none', 'thing'); s.k = fig.k; s.legs = s.st['legs']; s.race = fig.race; names = {p['name'] for p in rig['parts']}; s.names = names
        if 'leg_r' not in names: names -= {'foot_r', 'foot_l'}       # a gown hides the thighs: what shows under it shuffles
        legs = {}; piv = {p['name']: p['pivot'] for p in rig['parts']}; s.gown = s.legs in ('float', 'heap') or s.st.get('gown')
        if 'fleg_r' in names:
            for sd in 'rl':
                for a, b, e in (('fleg', 'fknee', 'footf'), ('hleg', 'hknee', 'paw')): h = piv['mount'][1]+piv[f'{a}_{sd}'][1]+piv[f'{b}_{sd}'][1]; legs[f'{e}_{sd}'] = (f'{a}_{sd}', f'{b}_{sd}', None, (0, -h+.02*s.k, 0))
        s.hover = .34 if s.legs == 'float' else 0; hold = s.st['hold']; grip = None
        if hold == 'two': grip = [.30*s.k, -.05*s.k, 0]
        s.rest_ = (RACE[s.race]+'; '+REST[hold]) if hold in REST else ''
        if s.st.get('pole') and hold != 'two': s.rest_ = s.rest_.replace('hand_r swing=-34', 'hand_r swing=-6').replace('elbow_r bend=66', 'elbow_r bend=66')
        if s.st.get('pole') and hold == 'two': s.rest_ = s.rest_.replace('hand_r swing=-36', 'hand_r swing=-2')
        if s.st.get('wall') or fig.name == 'skeleton_grave_knight': s.rest_ = s.rest_.replace('arm_l swing=14 spread=18; elbow_l bend=52', 'arm_l swing=34 spread=30 twist=70; elbow_l bend=70')
        if s.legs in ('mount', 'cart', 'heap'): s.rest_ = re.sub(r'foot [^;]*;?', '', s.rest_)
        s.rig = Rig(rig, legs=legs, stance='', lag=.012+.012*min(1, s.st['w']), grip=grip); s.stance = s.t(''); s.rig.base = s.rig.read(s.stance, s.rig.base)
    # -- words to this body
    def t(s, text, rest=True):
        plus = text.startswith('+'); out = []
        for x in filter(None, (y.strip() for y in ((s.rest_+';' if rest and not plus else '')+text.lstrip('+')).split(';'))):
            w = x.split(); n = w[0]
            if s.legs in ('mount', 'cart') and n == 'hips':
                kv = dict(a.split('=') for a in w[1:]); g = lambda k, m: f'{k}={float(kv[k])*m:.3f} ' if k in kv else ''; r = g('bend', .7)+g('twist', .7)+g('lean', .7); m = g('up', .35)+g('fwd', .6)+g('bend', .15 if s.legs == 'cart' else .22)
                if r: out.append('hips '+r)
                if m: out.append('mount '+s.scale(m))
                continue
            if s.legs == 'heap' and n == 'hips':
                kv = dict(a.split('=') for a in w[1:]); m = .8 if s.st.get('glide') else 0
                if 'bend' in kv: out.append(f"chest2 bend={float(kv['bend'])*.6:.1f}")
                if 'twist' in kv: out.append(f"chest2 twist={float(kv['twist'])*.6:.1f}")
                if m and 'fwd' in kv: out.append(s.scale(f"hips fwd={float(kv['fwd'])*m:.3f}"))
                if 'up' in kv and float(kv['up']) > 0 and m: out.append(s.scale(f"hips up={float(kv['up'])*.4:.3f}"))
                continue
            if s.gown and n == 'hips':
                kv = dict(a.split('=') for a in w[1:]); keep = [f'{k}={v}' for k, v in kv.items() if k != 'bend']
                if 'bend' in kv: keep.append(f"bend={float(kv['bend'])*.3:.1f}"); out.append(f"chest2 bend={float(kv['bend'])*.55:.1f}")
                w = ['hips']+keep
                if len(w) == 1: continue
            if not (n in s.names or n+'_r' in s.names or n in s.rig_chains() or n+'_r' in s.rig_chains() or n == 'chest2'): continue
            out.append(s.scale(' '.join(w)))
        # what the hips could not do goes on top of the chest
        base = {}; res = []
        for x in out:
            w = x.split()
            if w[0] in ('hips', 'chest', 'chest2', 'mount'): base.setdefault(w[0], {}).update(dict(a.split('=') for a in w[1:]))
            else: res.append(x)
        c2 = base.pop('chest2', {}); c = base.setdefault('chest', {}) if c2 else base.get('chest', {})
        for k, v in c2.items(): c[k] = f'{float(c.get(k, 0))+float(v):.2f}'
        if s.hover and not (plus and 'up' not in base.get('hips', {})): h = base.setdefault('hips', {}); h['up'] = f"{float(h.get('up', 0))+s.hover*s.k*s._hv:.4f}"
        return ('+' if plus else '')+'; '.join([f"{n} "+' '.join(f'{k}={v}' for k, v in kv.items()) for n, kv in base.items() if kv]+res)
    _hv = 1.0
    def rig_chains(s): return s.rig.chains if hasattr(s, 'rig') else ('foot_r', 'foot_l') if 'foot_r' in s.names else ()
    def scale(s, x):
        x = re.sub(r'\b(up|fwd|side)=(-?[\d.]+)', lambda m: f'{m[1]}={float(m[2])*s.k:.4f}', x); return re.sub(r'\bby=([-\d.,]+)', lambda m: 'by='+','.join(f'{float(v)*s.k:.4f}' for v in m[1].split(',')), x)
    def clip(s, keys, T, hit=None, **k):
        """keys: (share of the time, pose, how it arrives)"""
        ks = [(q[0]*T, s.t(q[1]), *(q[2:] if len(q) > 2 else ())) for q in keys]; wv = [w for w in k.pop('waves', []) if s.has(w.split()[0])]
        n = [(a*T, b*T, c*s.k) for a, b, c in k.pop('noise', [])]
        if s.legs in ('mount', 'cart', 'heap'): n = []
        c = bake(s.rig, ks, T, hits=[hit*T] if hit else [], waves=wv, noise=n, **k); c.pop('_low', None); return c
    def has(s, n): return n in s.names or n+'_r' in s.names or n in s.rig.chains
    def loop(s, pose, T, waves=(), add=None, keys=None):
        w2 = []
        for w in waves:
            a = w.split()
            if a[0] == 'hips' and s.legs in ('mount', 'cart', 'heap'):
                if a[1] in ('up', 'side') : continue
            if not s.has(a[0]): continue
            if a[1] in ('up', 'side', 'fwd'): a[2] = f'{float(a[2])*s.k:.4f}'
            w2.append(' '.join(a))
        c = bake(s.rig, keys and [(a, s.t(b)) for a, b in keys] or s.t(pose), T, loop=True, waves=w2, add=add); c.pop('_low', None); return c
    # -- the whole set
    def all(s):
        if s.legs == 'thing': return THINGS.get(s.f.name, still)(s)
        w, h = s.st['w'], s.st['hold']; A = ARMS.get(h, ARMS['one']); X = SPECIAL; slow = 1+.45*w; d = .6+.4*w; L = s.f.d['leg']; out = {}; ln = LEAN[s.race]; k = s.k
        foot = lambda f, b=0: f'; foot_r by={f:.2f},0,.05 yaw=8; foot_l by={-b:.2f},.03,-.03 pitch=26 yaw=-14'       # a step into the blow
        # -- standing, walking
        T = 2.2*slow; fl = ['hips up .04 %.2f .1' % T] if s.legs == 'float' else ['hips up .010 %.2f .1' % T]
        rattle = ['head twist 3 .22', 'elbow_l bend 2 .22 .3'] if s.race == 'skeleton' and w < .5 else []
        out['idle'] = s.loop('', T, fl+[f'chest bend {2+2*w:.1f} {T:.2f}', f'head twist 5 {T:.2f} .3', f'arm spread 3 {T:.2f} .1', f'elbow bend 4 {T:.2f} .2', f'cape bend -3 {T:.2f}', f'mhead bend 4 {T:.2f} .4', f'tail twist 14 {T/2:.2f}', f'wing spread 3 {T:.2f}']+rattle)
        for nm, run in (('walk', False), ('run', True)):
            leg = s.f.d['leg']*k if 'leg' in s.f.d else .6*k; p = (.80 if not run else .54)*math.sqrt(leg/.6)*(1+.18*w)*(.85 if s.race == 'goblin' else 1); stride = leg*(.95 if not run else 1.45); lift = leg*(.17 if not run else .30)*(1.3 if s.race == 'orc' else 1); add, spd = None, None
            if s.legs == 'walk': add = gait(p, dict(foot_r=0, foot_l=.5), stride, lift, .60 if not run else .42, 24 if not run else 40)
            elif s.legs == 'mount':
                up = s.f.mount*k; p = (.9 if not run else .48)*math.sqrt(up/.7); add = gait(p, dict(footf_r=0, paw_l=.06, footf_l=.5, paw_r=.56) if not run else dict(footf_r=0, footf_l=.12, paw_r=.5, paw_l=.62), up*(.75 if not run else 1.5), up*(.2 if not run else .34), .6 if not run else .4, 0)
            elif s.legs == 'cart':
                r = .30*k; p = 1.0 if not run else .5; v = 2*math.pi*r/p; add = lambda t, p=p: {f'wheel{a}_{b}.z': -360*t/p for a in 'fb' for b in 'rl'}; add.speed = v
            else:
                p = 1.4*slow if not run else .9*slow; add = lambda t: {}; add.speed = 1.6 if not run else 3.4
            b = ('hips bend=%d up=-.02; chest bend=%d; head bend=%d' % (ln*.4+2, ln*.6+2, -ln-2) if not run else 'hips bend=%d up=-.05; chest bend=%d; head bend=%d' % (ln*.4+12, ln*.6+8, -ln-16))+('; cape bend=%d' % (-12 if not run else -34))
            if s.legs in ('float', 'heap'): b = 'hips bend=%d; chest bend=%d; head bend=%d' % ((12, ln*.6+4, -ln-10) if not run else (26, ln*.6+8, -ln-20))
            m = 1 if not run else 1.7; sw = (16 if h in ('two', 'bow', 'staff') else 24)*m*(.6 if s.legs != 'walk' else 1); hv = 1+w*.8
            wv = [f'hips up {.016*hv*m:.3f} {p/2:.4f} .1', f'hips lean {(3+3*w)*(1 if s.race != "skeleton" else .5):.1f} {p:.4f} .06', f'hips twist {6*m:.1f} {p:.4f} .25', f'chest twist {8*m:.1f} {p:.4f} .75', f'chest lean {-(3+2*w):.1f} {p:.4f} .1', f'arm_r swing {sw*.55:.1f} {p:.4f} .5', f'elbow_r bend {sw*.3:.1f} {p:.4f} .6', f'head bend 2 {p/2:.4f} .3', f'cape bend {-6*m:.0f} {p/2:.4f} .3', f'tail bend 14 {p:.4f}', f'mhead bend {4*m:.0f} {p/(1 if run else 2):.4f} .2', f'mount up {.03*m*k if s.legs == "mount" else .006*k:.4f} {p/(1 if run else 2):.4f} .1', f'mount bend {7 if run and s.legs == "mount" else 1} {p:.4f} .3', f'wing spread 4 {p:.4f}']
            if 'leg_r' not in s.names and 'knee_r' in s.names: wv += [f'knee_{x} {w_}' for x, o in (('r', 0), ('l', .5)) for w_ in (f'fwd {stride*.28/k:.3f} {p:.4f} {.25+o}', f'up {.05*m:.3f} {p:.4f} {o}')]
            if h != 'two': wv += [f'arm_l swing {sw:.1f} {p:.4f} 0', f'elbow_l bend {sw*.5:.1f} {p:.4f} .1']
            if s.legs == 'heap' and not s.st.get('glide'): wv += [f'hips lean 3 {p:.4f}', f'arm swing 16 {p:.4f}']
            wv = [x for x in wv if not (x.startswith('mount') and s.legs not in ('mount', 'cart'))]
            out[nm] = s.loop(b, p, wv, add)
        # -- the three blows
        th = s.st.get('thrust')
        T = .72*slow; H = HIT['swing_1']; a, z, e = ('back', 'thrust', 'thrust') if th or h == 'fists' else ('high', 'down', 'low')
        out['swing_1'] = s.clip([(0, ''), (.30, f"hips up={-.05*d:.3f} bend=-3 fwd=-.05 twist=22; chest twist=20 bend=-4; head twist=-34 bend=4; {A[a]}", 'out'), (.38, f"+hips twist=25; chest twist=23"),
            (H, f"hips up={-.09*d:.3f} bend={ln*.5+8:.0f} fwd=.16 twist=-14; chest twist=-20 bend={ln*.4+10:.0f}; head twist=26 bend={-ln-10:.0f}; {A[z]}{foot(.28,.05)}", 'snap'), (.60, f"+hips fwd=.18 up={-.10*d:.3f}; chest twist=-26"), (1, '', 'stop')], T, H)
        T = .95*slow; H = HIT['swing_2']
        out['swing_2'] = s.clip([(0, ''), (.32, f"hips up={-.10*d:.3f} twist=36 side=.05; chest twist=44 bend=6; head twist=-66; {A['side']}; foot_l by=.12,0,-.08 yaw=16; foot_r by=-.08,0,.08 yaw=30", 'out'), (.41, '+hips twist=40; chest twist=49'),
            (H, f"hips up={-.13*d:.3f} bend={ln*.3+8:.0f} fwd=.12 twist=-4; chest twist=-6 bend={ln*.4+8:.0f}; head twist=4 bend={-ln-6:.0f}; {A['across']}; foot_l by=.12,0,-.08 yaw=0; foot_r by=.10,0,.08", 'snap'), (.60, f"hips up={-.12*d:.3f} bend={ln*.3+6:.0f} fwd=.14 twist=-34; chest twist=-46 bend={ln*.4+6:.0f}; head twist=54 bend={-ln:.0f}; {A['far']}; foot_l by=.12,0,-.08 yaw=-20; foot_r by=.14,0,.08", 'out'), (.72, '+hips twist=-37; chest twist=-49'), (1, '', 'stop')], T, H)
        T = 1.3*slow; H = HIT['swing_3']
        out['swing_3'] = s.clip([(0, ''), (.16, f"hips up={-.13*d:.3f} bend={ln*.5+8:.0f} twist=10; chest bend={ln*.4+8:.0f}; head bend={-ln-12:.0f}; {A['side']}"), (.40, f"hips up={.03+.02*w:.3f} bend=-12 fwd=-.10 twist=8; chest bend=-18 twist=8; head bend=16; {A['high']}; foot_r by=-.05,0,.05; foot_l by=.02,0,-.03", 'stop'), (.48, f"+hips up={.05+.02*w:.3f} bend=-14; chest bend=-21"),
            (H, f"hips up={-.20*d:.3f} bend={ln*.5+22:.0f} fwd=.24; chest bend={ln*.4+24:.0f}; head bend={-ln-34:.0f}; {A['down']}{foot(.42,.08)}", 'snap'), (.62, f"+hips up={-.24*d:.3f}; chest bend={ln*.4+28:.0f}"), (.78, f"hips up={-.18*d:.3f} bend={ln*.5+18:.0f} fwd=.22; chest bend={ln*.4+18:.0f}; head bend={-ln-26:.0f}; {A['low']}{foot(.42,.08)}"), (1, '', 'stop')], T, H, noise=[(H, H+.16, .016*d)])
        # -- magic, bows and things thrown
        T = .85*slow; H = HIT['cast']
        out['cast'] = s.clip([(0, ''), (.34, f"hips up={-.06*d:.3f} bend=-4 twist=20; chest twist=22 bend=-6; head twist=-34 bend=4; hand_l g=0; arm_r swing=120 spread=26; elbow_r bend=50; hand_r swing=-4; arm_l swing=50 spread=20; elbow_l bend=70", 'out'), (.42, '+chest twist=25'), (H, f"hips up={-.08*d:.3f} bend={ln*.4+8:.0f} fwd=.10 twist=-10; chest twist=-18 bend={ln*.4+8:.0f}; head twist=22 bend={-ln-10:.0f}; hand_l g=0; arm_r swing=94 spread=0; elbow_r bend=8; hand_r swing=-50; arm_l swing=-10 spread=40; elbow_l bend=50{foot(.18,.04)}", 'snap'), (.72, '+hips fwd=.11'), (1, '', 'stop')], T, H)
        T = 1.35*slow; H = HIT['cast_big']; up = .12 if s.legs != 'float' else .3
        out['cast_big'] = s.clip([(0, ''), (.22, f"hips up={-.16*d:.3f} bend={ln*.4+12:.0f}; chest bend={ln*.4+18:.0f}; head bend={-ln-4:.0f}; {X['gather']}", 'out'), (.36, f'+hips up={-.18*d:.3f}; chest bend={ln*.4+22:.0f}'), (.52, f"hips up={up*.5:.3f} bend=-10; chest bend=-18; head bend=-10; {X['raise_']}", 'out'), (H, f"hips up=.03 bend=-12; chest bend=-22; head bend=-14; {X['raise_']}; arm spread=52", 'snap'), (.80, '+chest bend=-19; arm spread=48'), (1, '', 'stop')], T, H, waves=[f'hand_l twist 14 .2'] if h != 'dual' else [])
        T = .95*slow; H = HIT['shoot']
        if h == 'bow': out['shoot'] = s.clip([(0, ''), (.22, "hips twist=30 up=-.04; chest twist=30 bend=0; head twist=-56 bend=0; arm_l swing=80 spread=56; elbow_l bend=6; arm_r swing=80 spread=-20; elbow_r bend=40; foot_l by=.14,0,-.02; foot_r by=-.12,0,.06 yaw=40"), (.50, "+arm_l swing=88 spread=58; elbow_l bend=0; arm_r swing=84 spread=40; elbow_r bend=128; chest twist=34 bend=-4", 'out'), (.585, '+chest bend=-5'), (H+.02, "+arm_r swing=70 spread=74; elbow_r bend=70; chest bend=0", 'snap'), (.76, '+arm_l swing=84'), (1, '', 'stop')], T, H)
        else: out['shoot'] = s.clip([(0, ''), (.30, f"hips twist=16 up=-.05; chest twist=14; head twist=-26; {A['back']}", 'out'), (.52, '+chest twist=20; hips twist=20'), (H, f"hips twist=-10 fwd=.10 up=-.06 bend=8; chest twist=-16 bend=8; head twist=24 bend={-ln:.0f}; {A['thrust']}{foot(.2)}", 'snap'), (.74, '+hips fwd=.11'), (1, '', 'stop')], T, H)
        T = 1.05*slow; H = HIT['throw']; free = h in ('two', 'one', 'staff', 'book', 'bow'); sd, od = ('l', 'r') if free else ('r', 'l'); q = -1 if free else 1; keep = f'; {[x.strip() for x in REST[h].split(";") if x.strip().startswith("arm_r")][0]}; elbow_r bend=66; hand_r swing=-34' if free else ''
        out['throw'] = s.clip([(0, ''), (.34, f"hips up={-.08*d:.3f} bend=-8 fwd=-.10 twist={30*q}; chest twist={32*q} bend=-14; head twist={-50*q} bend=6; hand_l g=0{keep}; arm_{sd} swing=170 spread=30; elbow_{sd} bend=76; hand_{sd} swing=-20", 'out'), (.42, f'+chest twist={36*q} bend=-17'), (H, f"hips up={-.11*d:.3f} bend={ln*.4+12:.0f} fwd=.16 twist={-14*q}; chest twist={-24*q} bend={ln*.4+16:.0f}; head twist={30*q} bend={-ln-20:.0f}; hand_l g=0{keep}; arm_{sd} swing=88 spread=-4; elbow_{sd} bend=6; hand_{sd} swing=30; foot_{od} by=-.06,.03,0 pitch=24; foot_{sd} by=.32,0,.03", 'snap'), (.66, f'+arm_{sd} swing=40 spread=-20; chest twist={-30*q}', 'out'), (1, '', 'stop')], T, H)
        # -- keeping out of harm's way
        guard = dict(one='arm_r swing=6 spread=26; elbow_r bend=70; hand_r swing=-10; arm_l swing=72 spread=8 twist=80; elbow_l bend=66', two='arm_r swing=58 spread=30; elbow_r bend=72; hand_r swing=-30 twist=60', staff='arm_r swing=62 spread=10; elbow_r bend=66; hand_r swing=20; arm_l swing=70 spread=10; elbow_l bend=70', dual='arm swing=64 spread=-14; elbow bend=84; hand swing=10', fists='arm swing=80 spread=-6; elbow bend=112', claws='arm swing=84 spread=-8; elbow bend=90', bow='arm swing=66 spread=0; elbow bend=90', book='arm swing=70 spread=0; elbow bend=90')[h]
        T = .5; out['block'] = s.clip([(0, ''), (.20, f"hips up={-.14*d:.3f} bend={ln*.4+4:.0f} fwd=-.03; chest bend={ln*.4+8:.0f}; head bend={-ln-6:.0f}; {guard}; foot_l by=.16,0,-.04; foot_r by=-.14,0,.06 yaw=20", 'snap'), (.55, '+chest bend=%d' % (ln*.4+11), 'out'), (1, '+chest bend=%d' % (ln*.4+8))], T, HIT['block'])     # ends with the guard up
        out['dodge'] = s.clip([(0, ''), (.18, f"hips up=-.18 bend={ln*.4+20:.0f} fwd=-.04; chest bend={ln*.4+16:.0f}; head bend={-ln-24:.0f}; arm swing=-10 spread=20; elbow bend=60", 'out'), (.45, f"hips up={.06 if s.legs == 'walk' else 0:.2f} bend={ln*.4+34:.0f} fwd=.10; chest bend={ln*.4+20:.0f}; head bend={-ln-40:.0f}; arm swing=-50 spread=36; elbow bend=30; foot free=1; leg_r swing=70; knee_r bend=70; leg_l swing=-20; knee_l bend=60; cape bend=-50"), (.72, f"hips up=-.20 bend={ln*.4+24:.0f} fwd=.05; chest bend={ln*.4+16:.0f}; head bend={-ln-26:.0f}; arm swing=20 spread=30; elbow bend=50; foot_r by=.14,0,.04; foot_l by=-.16,.02,-.03 pitch=20", 'out'), (1, '', 'stop')], .5*(1+.25*w))
        # -- the big ones
        T = 1.25*slow; H = HIT['leap']; J = .75+.15*w if s.legs != 'heap' else .1
        out['leap'] = s.clip([(0, ''), (.22, f"hips up=-.26 bend={ln*.4+24:.0f}; chest bend={ln*.4+20:.0f}; head bend={-ln-28:.0f}; {A['back']}", 'out'), (.44, '+hips up=-.29'), (.52, f"hips up={J:.2f} bend=-6 fwd=.0; chest bend=-14; head bend=4; {A['high']}; foot free=1; leg_r swing=60; knee_r bend=80; leg_l swing=10; knee_l bend=80; footf by=.1,.5,0; paw by=-.1,.4,0; cape bend=-40", 'out'), (.56, f'+hips up={J*.86:.2f}; chest bend=-20'), (H, f"hips up={-.28*d:.3f} bend={ln*.4+30:.0f} fwd=.16; chest bend={ln*.4+26:.0f}; head bend={-ln-44:.0f}; {A['down']}; foot_r by=.30,0,.10 yaw=14; foot_l by=-.10,0,-.12 yaw=-20", 'fall'), (.70, f'+hips up={-.32*d:.3f}'), (.80, f"+hips up={-.24*d:.3f}; {A['low']}"), (1, '', 'stop')], T, H, noise=[(H, H+.2, .025*d)])
        T = 1.1*slow; H = HIT['spin']; spin = s.legs in ('walk', 'float'); n = 720
        ks = [(0, ''), (.20, f"hips up={-.14*d:.3f} twist=46; chest twist=30; head twist=-40; {A['side']}", 'out')]
        if spin:
            tw = 'hips' ; ks += [(.26, f"+hips twist=50")]+[(.26+.50*i/8, f"hips up={-.12*d:.3f} bend=6 twist={50-(n+50)*i/8:.0f}; chest twist=-10 bend=8; head twist=-14; {A['across']}; arm spread=66; hand_l g=0; foot free=1; leg_r swing=8 spread=16; leg_l swing=-10 spread=16; knee bend=24; cape bend=-30", 'lin') for i in range(1, 9)]+[(1, f'hips twist={-n}', 'stop')]
        else: ks += [(.45, f"hips twist=-20; chest twist=-40 bend=10; head twist=30; {A['across']}", 'snap'), (.6, f"hips twist=-50; chest twist=-66 bend=10; head twist=60; {A['far']}", 'out'), (1, '', 'stop')]
        out['spin'] = s.clip(ks, T, H)
        T = 1.4*slow; H = HIT['slam']
        fists = X['raise_'] if h in ('two', 'staff', 'one', 'book', 'bow') else A['high']; pound = 'hand_l g=0; arm swing=74 spread=4; elbow bend=10; hand_r swing=-40'
        if h == 'two': fists, pound = A['high'], A['down']
        out['slam'] = s.clip([(0, ''), (.18, f"hips up={-.16*d:.3f} bend={ln*.4+12:.0f}; chest bend={ln*.4+12:.0f}; head bend={-ln-14:.0f}; {X['wait'] if h != 'two' else A['side']}"), (.40, f"hips up=.05 bend=-12 fwd=-.08; chest bend=-24; head bend=14; {fists}; foot_r by=.16,{.30+.1*w:.2f},.06 pitch=-10", 'stop'), (.49, f"+hips up=.07; chest bend=-27; foot_r by=.18,{.36+.1*w:.2f},.06 pitch=-14"),
            (H, f"hips up={-.32*d:.3f} bend={ln*.4+30:.0f} fwd=.16; chest bend={ln*.4+32:.0f}; head bend={-ln-44:.0f}; {pound}; foot_r by=.30,0,.10 yaw=16; foot_l by=-.06,0,-.10 yaw=-20", 'snap'), (.63, f"+hips up={-.36*d:.3f}; chest bend={ln*.4+36:.0f}"), (.80, f"+hips up={-.28*d:.3f}; chest bend={ln*.4+26:.0f}"), (1, '', 'stop')], T, H, noise=[(H, H+.22, .03*d)])
        T = 1.5*slow; H = HIT['roar']
        out['roar'] = s.clip([(0, ''), (.24, f"hips up={-.12*d:.3f} bend={ln*.4+12:.0f}; chest bend={ln*.4+22:.0f}; head bend=10; {X['shut']}; foot_r by=.0,0,.10 yaw=20; foot_l by=0,0,-.10 yaw=-20", 'out'), (.32, '+chest bend=%d' % (ln*.4+25)), (H, f"hips up={-.04*d:.3f} bend=-8 fwd=.04; chest bend=-24; head bend=-26; {X['open_']}; foot_r by=.0,0,.10 yaw=20; foot_l by=0,0,-.10 yaw=-20; mhead bend=-24", 'snap'), (.76, '+chest bend=-21; arm spread=82'), (1, '', 'stop')], T, H, noise=[(H, .8, .012*d)], waves=['head twist 4 .12'])
        # -- more than the contract asks: a charge that holds its pose, a drummer's beat
        T = 1.0*slow; H = HIT['charge']; add = None
        out['charge'] = s.clip([(0, ''), (.28, f"hips up=-.16 bend={ln*.4+14:.0f} fwd=-.14; chest bend={ln*.4+10:.0f} twist=16; head bend={-ln-14:.0f} twist=-14; {A['back']}; foot_r by=-.22,0,.05 yaw=20; foot_l by=.14,0,-.04", 'out'), (H, f"hips up=-.14 bend={ln*.4+30:.0f} fwd=.20; chest bend={ln*.4+22:.0f} twist=-14; head bend={-ln-40:.0f} twist=12; {A['thrust']}; foot_r by=.40,0,.05; foot_l by=-.34,.10,-.04 pitch=46; cape bend=-50; mhead bend=16", 'snap'), (.58, '+hips up=-.16; foot_r by=-.30,.10,.05 pitch=46; foot_l by=.40,0,-.04'), (.76, '+hips up=-.13; foot_r by=.40,0,.05; foot_l by=-.30,.10,-.04 pitch=46'), (1, '', 'stop')], T, H)
        T = 1.0*slow; H = HIT['drum']; b = lambda r, l: f"hips up={-.05 if r else -.08:.2f} lean={5 if r else -5}; chest bend={ln*.4+8:.0f} twist={14 if r else -14}; head bend={-ln:.0f}; hand_l g=0; arm_r swing={110 if r else 46} spread=20; elbow_r bend={70 if r else 40}; hand_r swing={-10 if r else -50}; arm_l swing={110 if l else 46} spread=20; elbow_l bend={70 if l else 40}; hand_l swing={-10 if l else -50}"
        out['drum'] = s.clip([(0, ''), (.18, b(1, 1), 'out'), (.28, b(1, 0), 'snap'), (H, b(0, 1), 'snap'), (.52, b(1, 0), 'snap'), (.64, b(0, 1), 'snap'), (.78, b(0, 0), 'snap'), (1, '', 'stop')], T, H)
        # -- being hit
        out['hurt'] = s.clip([(0, ''), (.22, f"hips up=-.05 bend=-10 fwd=-.10 twist=-14; chest bend=-16 twist=-16; head bend=-14 lean=-14; arm swing=30 spread=40; elbow bend=40; foot_l by=-.12,.02,-.04 pitch=16", 'out'), (.5, f"hips up=-.10 bend={ln*.4+4:.0f} fwd=-.10; chest bend={ln*.4+14:.0f}; head bend=6; foot_l by=-.12,0,-.04"), (1, '', 'stop')], .42*(1+.3*w))
        out['stun'] = s.loop('', 1.6, [f'head lean 14 1.6', f'head bend 10 1.6 .25', f'chest lean 8 1.6 .1', f'hips side .05 1.6', f'arm swing 6 .8', 'mhead lean 12 1.6 .1', 'cape bend -4 1.6'], keys=[(0, f"hips up=-.12 bend={ln*.4+6:.0f}; chest bend={ln*.4+16:.0f}; head bend=12; hand_l g=0; arm swing=8 spread=12; elbow bend=16; hand_r swing=-50; foot_r by=.0,0,.07 yaw=20; foot_l by=.02,0,-.05 yaw=-24")])
        out['ko'] = s.ko(L, w); return out
    def ko(s, L, w):
        T = 1.25*(1+.3*w); go = L-.17
        if s.legs in ('mount', 'cart'):
            up = (s.f.mount if s.legs == 'mount' else .4); tip = f"footf free=1; paw free=1; fleg swing=30 spread=14; hleg swing=-20 spread=14; fknee bend=-20; hknee bend=-30; mhead bend=30"
            return s.clip([(0, ''), (.18, "hips bend=-14 up=.1; chest bend=-20; head bend=-20; arm swing=90 spread=60; mhead bend=-20", 'out')]+[(q, f"+hips bend={-10+30*u:.0f} lean={30*u:.0f}; chest bend={30*u:.0f} lean={24*u:.0f}; head bend=20 lean=20; arm swing=30 spread=40; elbow bend=20; hand_r swing=-60; "+(tip if u > .4 else ''), e) for q, u, e in ((.45, .5, 'fall'), (.62, 1, 'fall'), (1, 1.05, 'stop'))], T) if s.legs == 'cart' else s._fall(up, T, tip)
        if s.legs == 'heap':
            sink = '' if s.st.get('glide') else ''
            return s.clip([(0, ''), (.16, "hips bend=-14; chest bend=-22; head bend=-26; arm swing=110 spread=60; elbow bend=20", 'out'), (.5, "hips bend=30; chest bend=34; head bend=30 lean=14; arm swing=60 spread=30; elbow bend=20; hand swing=-10; wing spread=-30", 'fall'), (.6, "+chest bend=30"), (.8, "+chest bend=40 lean=10; head bend=40 lean=24; arm swing=40 spread=24", 'stop'), (1, '+chest bend=42')], T*1.3)
        if s.legs == 'float':
            out = s.clip([(0, ''), (.18, "hips bend=-20 up=.12; chest bend=-20; head bend=-26; arm swing=110 spread=70; elbow bend=20", 'out'), (.55, f"hips bend=40 up={-.34-.0*L:.2f}; chest bend=40; head bend=30; hand_r swing=-60; arm swing=50 spread=40", 'fall'), (.62, "+chest bend=36"), (1, "+hips bend=60 lean=16 up=-.40; chest bend=50; head bend=40 lean=20", 'stop')], T); return out
        if s.race == 'skeleton' and w < .6:     # bones let go of one another and fall straight down
            return s.clip([(0, ''), (.14, "hips up=.04 bend=-8; chest bend=-14; head bend=-20 lean=12; hand_l g=0; arm swing=40 spread=60; elbow bend=20", 'out'), (.42, f"hips up={-go*.8:.2f} bend=10 twist=20; chest bend=40 lean=16; head bend=30 lean=30; hand_l g=0; arm swing=10 spread=70; elbow bend=30; hand_r swing=-70; foot free=1; leg_r swing=80 spread=34; knee_r bend=140; leg_l swing=70 spread=40; knee_l bend=138", 'fall'), (.55, f"+hips up={-go*.95:.2f} bend=16; chest bend=70 lean=26; head bend=44 lean=40; arm swing=30 spread=80; elbow bend=10", 'fall'), (.62, f'+chest bend=64'), (.75, '+chest bend=74'), (1, '+head lean=46', 'stop')], T)
        return s.clip([(0, ''), (.14, "hips up=.02 bend=-14 fwd=-.06; chest bend=-22; head bend=-26 lean=14; hand_l g=0; arm swing=70 spread=60; elbow bend=30; foot_l by=-.14,.02,-.06", 'out'), (.30, f"hips up=-.20 bend=-26 fwd=-.20; chest bend=-14; head bend=10; hand_l g=0; arm swing=80 spread=56; elbow bend=30; hand_r swing=-40; foot free=.5; leg swing=30; knee bend=50"),
            (.52, f"hips up={-go:.2f} bend=-84 fwd=-.42; chest bend=-2; head bend=12; hand_l g=0; arm swing=20 spread=76; elbow bend=14; hand_r swing=-86; foot free=1; leg_r swing=14 spread=12; leg_l swing=6 spread=16; knee_r bend=24; knee_l bend=12; cape bend=8", 'fall'), (.60, f"+hips up={-go+.05:.2f}; knee bend=34; chest bend=8", 'out'), (.68, f"+hips up={-go:.2f}; knee bend=18; chest bend=-2", 'fall'), (1, '+head bend=8 lean=14', 'stop')], T, noise=[(.52, .8, .012+.012*w)])
    def _fall(s, up, T, tip):
        """beast and rider go over on their side together"""
        lie = -(up-.24); m = lambda l, u: f'mount lean={l} up={u*s.k:.3f}'
        ks = [(0, s.t('')), (.18*T, s.t('hips bend=-14; chest bend=-20; head bend=-20; arm swing=90 spread=60; mhead bend=-24')+'; '+m(-6, .06), 'out'), (.5*T, s.t('chest bend=10; head bend=10; arm swing=40 spread=50; '+tip)+'; '+m(64, lie*.8), 'fall'), (.62*T, '+'+m(84, lie), 'fall'), (.7*T, '+'+m(80, lie+.04), 'out'), (T, '+'+m(84, lie), 'stop')]
        c = bake(s.rig, ks, T); c.pop('_low', None); return c
# ------------------------------------------------------------------ things with a clip or two
def tb(s, keys, T, loop=False, **k): c = bake(s.rig, [(q[0], s.scale(q[1]), *(q[2:] if len(q) > 2 else ())) for q in keys], T, loop=loop, **k); c.pop('_low', None); return c
def beat(s, T=.3): return tb(s, [(0, ''), (.06, 'hips bend=-7 up=.02', 'out'), (.15, 'hips bend=4'), (T, '', 'stop')], T)
def still(s): return dict(idle=tb(s, [(0, '')], 1, True), hurt=beat(s), ko=tb(s, [(0, ''), (.5, 'hips up=-.5 lean=14', 'fall'), (.7, 'hips up=-.62 lean=18', 'stop')], .7))
def flame(s): o = still(s); k = f'{s.k:.2f}'; o['idle'] = tb(s, [(0, '')], .8, True, waves=['flame twist 30 .8', 'flame bend 7 .4', 'flame lean 6 .8 .2', 'flame up .03 .2']); o['ko'] = tb(s, [(0, ''), (.15, 'flame up=.1', 'out'), (.6, 'flame up=-1.1; hips lean=6', 'fall'), (.8, '+flame up=-1.2')], .8); o['cast'] = tb(s, [(0, ''), (.4, 'flame up=-.12; hips bend=-6', 'out'), (.55, 'flame up=.22; hips bend=6', 'snap'), (.9, '', 'stop')], .9, hits=[.55]); return o
def larva(s):
    crawl = ['tail bend 16 .5', 'head bend 12 .5 .3', 'hips up .04 .5 .1', 'hips bend 8 .5 .5']; c = dict(idle=tb(s, [(0, '')], 1.2, True, waves=['hips up .02 .6', 'head twist 14 1.2', 'tail bend 8 .6']), walk=tb(s, [(0, '')], .5, True, waves=crawl), run=tb(s, [(0, '')], .3, True, waves=[w.replace(' .5', ' .3', 1) for w in crawl]), hurt=beat(s))
    c['ko'] = tb(s, [(0, ''), (.3, 'hips up=.1; head bend=-30; tail bend=30', 'out'), (.5, 'hips up=-.1 lean=80; head bend=20; tail bend=-20', 'fall'), (.7, '+hips lean=84')], .7); c['walk']['speed'] = 1.0; c['run']['speed'] = 2.2; c['stun'] = c['idle']; return c
def beast(s):
    up = s.f.mount*s.k; g = lambda p, st, l, d: gait(p, dict(footf_r=0, paw_l=.06, footf_l=.5, paw_r=.56), up*st, up*l, d, 0)
    c = dict(idle=tb(s, [(0, '')], 1.6, True, waves=['mhead bend 6 .8', 'mhead twist 10 1.6 .2', 'mount up .006 .8']), walk=tb(s, [(0, '')], .44, True, add=g(.44, .8, .25, .6), waves=['mount up .014 .22', 'mhead bend 5 .22']), run=tb(s, [(0, '')], .26, True, add=g(.26, 1.4, .4, .45), waves=['mount up .03 .13', 'mount bend 6 .26', 'mhead bend 7 .26']))
    hit = tb(s, [(0, ''), (.16, 'mount fwd=-.08 bend=-8; mhead bend=-16', 'out'), (.28, 'mount fwd=.18 bend=10; mhead bend=22', 'snap'), (.5, '', 'stop')], .5, hits=[.28]); c.update(swing_1=hit, charge=hit, roar=tb(s, [(0, ''), (.3, 'mount bend=-10; mhead bend=-34', 'out'), (.7, '+mhead bend=-30'), (1, '', 'stop')], 1.0, hits=[.4]))
    lie = -(s.f.mount-.18); c['hurt'] = tb(s, [(0, ''), (.08, 'mount fwd=-.08 bend=-10; mhead bend=-20', 'out'), (.3, '', 'stop')], .3); c['stun'] = c['idle']; c['ko'] = tb(s, [(0, ''), (.12, 'mount up=.08 lean=10; mhead bend=-20', 'out'), (.4, f'mount up={lie} lean=88; footf free=1; paw free=1; fleg swing=20; hleg swing=-20; mhead bend=10', 'fall'), (.7, '+mhead bend=20', 'stop')], .7); return c
def wheels(s):
    r = .30*s.k; add = lambda t, p=1.0: {f'wheel{a}_{b}.z': -360*t/p for a in 'fb' for b in 'rl'}; add.speed = 2*math.pi*r; go = tb(s, [(0, '')], 1.0, True, add=add, waves=['mount up .008 .25', 'mount lean 1.5 .5'])
    c = dict(idle=tb(s, [(0, '')], 1, True), walk=go, run=go, hurt=tb(s, [(0, ''), (.07, 'mount lean=-6 up=.03', 'out'), (.16, 'mount lean=3'), (.3, '', 'stop')], .3), ko=tb(s, [(0, ''), (.15, 'mount up=.08 lean=-6', 'out'), (.4, 'mount up=-.22 lean=16; wheelf spread=40; wheelb spread=-20', 'fall'), (.48, '+mount up=-.19'), (.6, '+mount up=-.22')], .6)); c['stun'] = c['idle']
    if 'throw' in s.names: H = HIT['throw']*1.6; c['shoot'] = c['throw'] = c['swing_1'] = tb(s, [(0, ''), (.6, 'throw bend=8; mount bend=-1', 'stop'), (H, 'throw bend=78; mount bend=5 up=.05', 'snap'), (H+.1, '+throw bend=72; mount bend=-3 up=0'), (1.3, 'throw bend=30'), (1.6, '', 'stop')], 1.6, hits=[H])
    return c
def giant_hand(s):
    fold = lambda a, b=None: '; '.join(f'finger{i} bend={a+3*i}; tip{i} bend={b if b is not None else a}' for i in (1, 2, 3, 4)); H = HIT['slam']*1.5
    c = dict(idle=tb(s, [(0, fold(8)), (1.3, 'elbow lean=5; hand bend=6; '+fold(18))], 2.6, True, waves=['elbow twist 8 2.6']), hurt=tb(s, [(0, fold(8)), (.08, 'elbow bend=-14; '+fold(30), 'out'), (.32, fold(8), 'stop')], .32), stun=tb(s, [(0, 'elbow bend=12; hand bend=24; '+fold(30))], 1.2, True, waves=['elbow lean 8 1.2']),
        slam=tb(s, [(0, fold(8)), (.6, 'elbow bend=-26; hand bend=-20; '+fold(-10), 'stop'), (.74, '+elbow bend=-30'), (H, 'elbow bend=70; hand bend=24; '+fold(6), 'snap'), (1.1, '+elbow bend=66'), (1.5, fold(8), 'stop')], 1.5, hits=[H]), swing_2=tb(s, [(0, fold(8)), (.4, 'elbow twist=70 bend=20; '+fold(4), 'out'), (.6, 'elbow twist=-60 bend=34; '+fold(30), 'snap'), (1.1, fold(8), 'stop')], 1.1, hits=[.55]),
        ko=tb(s, [(0, fold(8)), (.2, 'elbow bend=-20; '+fold(-14), 'out'), (.8, 'elbow bend=30; hand bend=70; hips up=-.7; '+fold(60), 'fall'), (1.0, '+hips up=-1.2')], 1.0)); c['swing_1'] = c['swing_3'] = c['throw'] = c['slam']; return c
def grave(s): o = still(s); o['idle'] = tb(s, [(0, '')], 2, True, waves=['bell bend 6 2', 'climb up .06 1', 'climb bend 6 2']); o['roar'] = tb(s, [(0, '')], .5, True, waves=['bell bend 40 .5', 'climb up .12 .25']); o['ko'] = tb(s, [(0, ''), (.5, 'climb up=-.5; hips up=-.04', 'fall')], .5); return o
def skull_sings(s): o = still(s); o['idle'] = tb(s, [(0, '')], 2, True, waves=['head bend 3 2']); o['cast'] = tb(s, [(0, 'jaw bend=14; head bend=-10')], 1, True, waves=['jaw bend 12 .5', 'head twist 6 1']); o['ko'] = beat(s); return o
def drum(s): o = still(s); o['hurt'] = tb(s, [(0, ''), (.06, 'drum bend=-9', 'out'), (.14, 'drum bend=6'), (.3, '', 'stop')], .3); o['drum'] = tb(s, [(0, '')], .5, True, waves=['drum bend 5 .25']); o['ko'] = tb(s, [(0, ''), (.4, 'drum up=-.36 bend=40', 'fall'), (.6, '+drum bend=52 up=-.38')], .6); return o
def flag(s): o = still(s); o['idle'] = tb(s, [(0, 'cloth bend=-4')], 1.8, True, waves=['cloth bend 5 1.8', 'cloth twist 5 .9']); o['ko'] = tb(s, [(0, ''), (.7, 'hips bend=84', 'fall'), (.8, 'hips bend=80'), (.9, 'hips bend=84')], .9); return o
THINGS = dict(bomb_larva=larva, piglet=beast, ritual_fire=flame, spirit_totem=flame, offering_cart=wheels, orc_catapult=wheels, skrabba_hand=giant_hand, open_grave=grave, war_drum=drum, brakka_banner=flag, **{f'choir_skull_{k}{l}': skull_sings for k in ('melee', 'ranged', 'magic', 'holy') for l in ('', '_lit')})
def clips(fig, rig):
    c = Mover(fig, rig).all(); out = {}
    for n, x in c.items():
        hit = next((e['t'] for e in x['events'] if e['name'] == 'hit'), 0)
        if n in ('block', 'roar') or x['looping'] or hit <= LEAD: out[n] = x      # block and roar are also played whole, by name
        else: out[n+'_w'], out[n+'_s'] = halves(x, .44*x['length'] if n == 'leap' else hit-LEAD)       # a leap waits crouched and flies when the action moves
    if fig.name not in DRUMMERS: out = {n: x for n, x in out.items() if not n.startswith('drum_')}
    if fig.race == 'skeleton' and 'swing_1' in c: out['rise'] = backwards(c['ko'])
    return out
