"""The goblins: small, hunched, big heads and ears, everything patched."""
from kit import *
def hand_print(f, col, part='hips', at=(.17, -.02, .10), s=1.0):
    """Skrabba's hand, the mark every goblin wears at the belt"""
    a, b, c = at; f.on(part, f'box at={f3(a,b,c)} size=.03,{.08*s:.3f},{.08*s:.3f} color={col}\ncyl {f3(a,b+.04*s,c-.032*s)} {f3(a,b+.10*s,c-.045*s)} r={.012*s:.3f} sides=4 copies=4 step=0,0,{.022*s:.4f} color={col}')
def rags(f, a='rag', b='rag2'):
    cap(f, a, b, tall=.55); f.on('chest', f'hull .17,.05,-.10 .20,.05,.02 .17,.20,-.12 .21,.19,.0 .16,.12,-.17 color={b}\nbox at=.0,.36,0 size=.30,.07,.34 round=.02 color={b}')
def grunt(name='goblin_grunt', archer=False):
    f = goblin(name, 85); rags(f); hand_print(f, 'cream2')
    if archer: bow(f, .40, 'wood', 'cream2'); quiver(f); f.on('head', 'cyl -.06,.42,.14 -.14,.68,.2 r=.05,.006 sides=4 color=red')
    else: cleaver(f, .30, .16, 'scrap')
    return f
def champion():
    f = goblin('goblin_champion', 115, sw=.27); cap(f, 'copper', 'iron2'); spikes(f, 'head', [((0, f.top-.02, 0), (-.02, f.top+.15, 0))], .05, 'iron'); plate(f, 'iron', 'copper'); pads(f, 'steel2', 'copper', 1.0, side='_r'); pads(f, 'copper2', None, .8, side='_l')
    bracers(f, 'copper2', 'iron2'); greaves(f, 'iron2'); hand_print(f, 'steel', s=1.4); cleaver(f, .46, .20, 'scrap', nails=2); shield(f, .2, col='wood', rim='iron2', boss='copper'); return f
def elite():
    f = goblin('goblin_elite', 130, sw=.29, hy=.43); cap(f, 'hide', 'iron3', 1.04); spikes(f, 'head', [((-.02, f.top-.04, 0), (-.03, f.top+.20, 0)), ((.10, f.top-.08, 0), (.13, f.top+.13, 0)), ((-.14, f.top-.08, 0), (-.20, f.top+.13, 0))], .045, 'tusk')
    plate(f, 'hide', 'iron3', belt='iron3'); pads(f, 'hide2', 'iron3', 1.35, .17, 'tusk'); bracers(f, 'hide2', 'iron3'); greaves(f, 'iron3', 'hide'); cape(f, 'red', .5, .72, 'red2'); hand_print(f, 'gold', at=(.21, -.03, .02), s=2.0)
    haft(f, .30, .42, .028); blade(f, .26, [(0, .06), (.55, .10), (.66, .0), (.62, -.22), (.1, -.20), (0, -.06)], .05, 'steel2', [(.62, -.20), (.60, -.26), (.1, -.24), (.09, -.18)]); spikes(f, 'hand_r', [((.36+.13*i, .03, 0), (.34+.13*i, .17, 0)) for i in range(4)], .03, 'tusk'); return f
FIGS = [grunt, lambda: grunt('goblin_grunt_bow', True), champion, elite]
# ------------------------------------------------------------------ the four Race Fighters
def nix():
    f = goblin('goblin_nix_knifewhisper', 100, cloth='black', cloth2='iron3'); cap(f, 'iron3', 'black', 1.06, tall=.7); f.on('head', 'hull -.20,.2,-.2 -.20,.2,.2 -.16,.42,0 -.36,.24,0 -.20,.0,-.12 -.20,.0,.12 color=iron3\nbox at=.14,.06,0 size=.2,.10,.38 round=.02 color=black'); f.on('chest', 'box at=.04,.36,0 size=.34,.12,.42 round=.03 color=iron3\ntube -.16,.36,.05 -.34,.30,.10 -.50,.16,.06 r=.05,.045,.02 sides=5 color=red')
    f.on('hips', 'tube -.12,-.02,.12 -.18,-.16,.18 -.1,-.26,.2 r=.02,.03,.008 sides=5 color=grey'); sword(f, .72, .075, 'steel', 'violet'); f.on('hand_r', 'cyl .2,-.05,0 .78,-.05,0 r=.012 sides=4 color=ghost'); f.eye2 = 1; return f
def brindle():
    f = goblin('goblin_brindle_longshot', 100, skin='gpale', shade='gskin3', cloth='gdeep', cloth2='hide2'); cap(f, 'gskin3', 'hide3', 1.04, tall=.75); f.on('head', 'hull -.18,.25,-.2 -.18,.25,.2 -.2,.46,0 -.42,.34,0 -.16,.1,0 color=gskin3\ncyl .0,.40,.19 -.16,.74,.27 r=.05,.006 sides=4 color=cream\ncyl -.06,.40,.19 -.26,.64,.31 r=.05,.006 sides=4 color=red'); cape(f, 'gdeep', .5, .6, 'gskin3'); quiver(f); bow(f, .62, 'wood', 'gold', .032, tips='tusk'); bracers(f, 'hide', 'hide3'); return f
def mizzle():
    f = goblin('goblin_mizzle_sparkfinger', 100, skin='gpale', shade='gskin', cloth='hide', cloth2='hide2', eye='fire'); f.on('head', 'hull .12,.32,-.12 .12,.32,.12 -.18,.22,-.2 -.18,.22,.2 -.1,.42,-.14 -.1,.42,.14 color=copper'); ringof(f, 'head', 7, .10, .34, .34, (-.05, 0), .45, 'copper', .07, (1, .7, 1.15))
    f.on('head', 'cyl .17,.32,.09 .24,.33,.09 r=.075 sides=8 pair color=brass\ncyl .22,.33,.09 .25,.335,.09 r=.055 sides=8 pair color=goggle'); skirt(f, 'copper2', .2, .28, .34, .06, 'spark'); f.on('chest', 'hull .16,.05,-.18 .2,.2,-.16 -.14,.38,.12 .12,.36,.18 .20,.24,.10 .16,.05,-.10 color=copper')
    for i in range(3): bomb(f, 'chest', (.21-.02*i, .10+.10*i, -.12+.10*i), .08, False)
    staff(f, .62, .4); f.on('hand_r', 'ball at=.68,-.05,0 size=.17 sides=7 color=fire\nring r=.10 thick=.03 at=.66,-.05,0 aim=right color=brass'); return f
def grubnok():
    f = goblin('goblin_grubnok_pitbrawler', 100, skin='gdeep', shade='gskin3', cloth='gdeep', cloth2='red2', fat=.35, sw=.31, head=.98); f.on('head', 'hull .12,.36,-.03 .12,.36,.03 -.2,.3,-.03 -.2,.3,.03 -.02,.56,0 -.2,.48,0 color=black'); pads(f, 'iron2', 'hide3', 1.3, .14, 'steel', side='_l'); bracers(f, 'hide', 'iron2'); loin(f, 'red', .24, .24)
    for i in range(6): f.on('chest', f'cyl {f3(.22-.012*abs(i-2.5),.32-.03*(2.5-abs(i-2.5)),-.15+.06*i)} {f3(.24-.012*abs(i-2.5),.22-.03*(2.5-abs(i-2.5)),-.15+.06*i)} r=.026,.005 sides=4 color=tusk')
    axe(f, .62, .24, 'steel2', True); shield(f, .2, col='red2', rim='iron2', boss='gold'); return f
# ------------------------------------------------------------------ the Crypt
def warlord():
    """Gruk: black iron from head to foot, a ring of nails, a cleaver as long as a man"""
    f = goblin('goblin_warlord', 200, sw=.38, hy=.44, a1=.28, a2=.28, hw=.17, fat=.45, cloth='iron3', cloth2='iron3'); band(f, 'head', (.0, .31, 0), .27, .09, 'iron2'); ringof(f, 'head', 11, .25, .33, .30, (0, 0), .28, 'steel2', .036, (1, .7, 1.25, .8)); f.on('head', 'box at=.24,.30,0 size=.05,.10,.10 color=red')
    f.on('chest', 'hull -.22,.0,-.24 -.22,.0,.24 .30,.02,-.20 .30,.02,.20 -.26,.32,-.32 -.26,.32,.32 .28,.30,-.28 .28,.30,.28 -.16,.46,-.2 -.16,.46,.2 .14,.42,-.2 .14,.42,.2 color=iron3\nbox at=.295,.17,-.12 size=.05,.26,.035 turn=0,18,0 copies=4 step=0,0,.075 color=red\nbox at=.02,.02,0 size=.6,.08,.52 round=.02 color=iron\nbox at=.30,.02,0 size=.06,.13,.16 color=steel2')
    pads(f, 'iron2', 'iron3', 1.55, .26, 'steel'); bracers(f, 'iron2', 'iron3'); greaves(f, 'iron2', 'iron3'); spikes(f, 'elbow', [((0, -.12, .06), (0, -.08, .22))], .035, 'steel'); f.on('hips', 'hull .10,.04,.10 .10,.04,.26 -.12,.04,.28 .14,-.24,.14 .14,-.24,.30 -.10,-.24,.32 .06,.04,.12 pair color=iron2'); cape(f, 'red', .62, .8, 'red2')
    f.on('chest', 'cyl -.34,.10,0 -.36,1.10,0 r=.025 sides=5 color=wood2'); banner(f, 'chest', -.36, 1.08, .42, .5)
    haft(f, .40, .40, .036, 'wood2', wrap='red2'); blade(f, .34, [(0, .07), (.70, .16), (.98, .05), (.98, -.20), (.70, -.36), (.10, -.32), (0, -.07)], .07, 'iron2', [(.96, -.18), (1.01, -.22), (.72, -.42), (.10, -.38), (.09, -.30), (.70, -.34)])
    f.on('hand_r', 'box at=.60,-.16,0 size=.05,.34,.09 turn=-20,0,0 copies=3 step=.13,0,0 color=red'); spikes(f, 'hand_r', [((.44+.15*i, .06, 0), (.42+.15*i, .24, 0)) for i in range(4)], .035, 'steel'); return f
def hexhat(f, col='violet', brim='violet2', tall=1.0, part='head'):
    f.on(part, f'cyl 0,.28,0 -.02,.34,0 r=.34,.30 sides=9 color={brim}\ntube 0,.32,0 -.03,{.32+.34*tall:.3f},.0 -.12,{.32+.62*tall:.3f},.03 -.30,{.32+.66*tall:.3f},.10 r=.25,.17,.09,.02 sides=7 color={col}')
def hexmaster():
    """Zhog: a purple cone that floats, a hat as tall as he is, a claw of bone round his orb"""
    f = goblin('goblin_hexmaster', 110, cloth='violet', cloth2='violet2', head=.92); f.drop('leg', 'knee', 'foot'); hexhat(f, tall=1.15); skull(f, 'head', (.24, .46, .0), .17); horns(f, 'bone', .22, .5, at=(.22, .50, .06), r=.03); skirt(f, 'violet', .20, .36, .52, .10, 'violet2'); f.on('hips', 'hull 0,-.40,-.2 0,-.40,.2 .2,-.40,0 -.2,-.40,0 -.1,-.72,0 color=violet2')
    f.on('head', 'cyl -.10,.34,.20 -.30,.72,.42 r=.03,.006 sides=5 color=bone\ncyl -.14,.34,.14 -.46,.66,.26 r=.03,.006 sides=5 color=red\ncyl -.10,.34,-.20 -.30,.72,-.42 r=.03,.006 sides=5 color=red'); f.on('chest', 'box at=.0,.36,0 size=.36,.10,.48 round=.03 color=violet2'); 
    for i in range(5): f.on('chest', f'ball at={f3(.17-.02*abs(i-2),.24-.05*(2-abs(i-2)),-.16+.08*i)} size=.055 sides=5 color={("bone", "teal", "red")[i % 3]}')
    f.on('elbow', 'cyl 0,-.05,0 0,-.24,0 r=.07,.12 sides=6 color=violet'); staff(f, .70, .45); f.on('hand_r', 'ball at=.84,-.05,0 size=.20 sides=8 color=hex\ncyl .68,-.05,0 .78,-.05,0 r=.05,.10 sides=6 color=bone'); ringclaw(f, .78); return f
def ringclaw(f, x, col='bone', y=-.05, r=.12, n=4, long=.2):
    import math
    for i in range(n): a = 2*math.pi*(i+.5)/n; c, s = math.cos(a), math.sin(a); f.on('hand_r', f'tube {f3(x,y+.07*c,.07*s)} {f3(x+long*.5,y+r*c,r*s)} {f3(x+long,y+r*.5*c,r*.5*s)} r=.026,.024,.005 sides=5 color={col}')
def acolyte():
    f = goblin('hex_acolyte', 85, cloth='violet2', cloth2='violet2'); f.drop('leg', 'knee', 'foot'); f.on('head', 'cyl 0,.24,0 -.10,.74,0 r=.29,.02 sides=7 color=violet\nring r=.28 thick=.05,.06 at=0,.25,0 color=violet2'); skirt(f, 'violet', .19, .31, .44, .08, 'violet2'); f.on('elbow', 'cyl 0,-.05,0 0,-.24,0 r=.07,.11 sides=6 color=violet'); staff(f, .5, .35); f.on('hand_r', 'ball at=.58,-.05,0 size=.15 sides=7 color=hex'); return f
def bomb_king():
    """Boom: a barrel of a goblin with a vat of bombs on his back"""
    f = goblin('goblin_bomb_king', 170, fat=1.0, sw=.36, hy=.44, hw=.18, cloth='gskin', cloth2='hide2', head=.96); band(f, 'head', (0, .33, 0), .25, .08, 'gold'); ringof(f, 'head', 7, .24, .36, .16, (0, 0), .2, 'gold', .045)
    for i, (x, z) in enumerate(((.2, 0), (0, .22), (-.2, 0), (0, -.22))): bomb(f, 'head', (x, .44, z), .12, i % 2 == 0)
    f.on('head', 'cyl .18,.215,.10 .27,.215,.11 r=.095 sides=8 pair color=brass\ncyl .25,.215,.105 .285,.215,.11 r=.07 sides=8 pair color=goggle')
    f.on('chest', 'cyl -.42,-.02,0 -.40,.52,0 r=.27,.31 sides=10 color=wood\nring r=.30 thick=.05,.07 at=-.42,.10,0 color=iron2\nring r=.32 thick=.05,.07 at=-.41,.38,0 color=iron2\ncyl -.40,.50,0 -.40,.53,0 r=.27 sides=10 color=black')
    for x, z, y in ((-.28, .1, .58), (-.50, .12, .60), (-.42, -.12, .62), (-.24, -.12, .57), (-.40, .0, .72)): bomb(f, 'chest', (x, y, z), .2, z > 0)
    f.on('chest', 'hull .20,.36,-.24 .10,.44,-.20 .30,.02,.16 .22,-.04,.24 .33,.16,.0 .28,.24,-.10 color=hide3\nbox at=.02,.0,0 size=.68,.08,.66 round=.03 color=hide3\nbox at=.34,.0,0 size=.06,.14,.16 color=gold')
    for i in range(4): bomb(f, 'chest', (.33-.03*abs(i-2), .30-.09*i, -.17+.11*i), .11, i == 0)
    pads(f, 'hide', 'hide3', 1.3); bracers(f, 'hide2', 'brass'); f.on('hips', 'cyl 0,.02,0 0,-.22,0 r=.27,.31 sides=8 color=hide2')
    haft(f, .62, .3, .034); f.on('hand_r', 'cyl .72,-.05,-.30 .72,-.05,.30 r=.18 sides=9 color=iron2\ncyl .72,-.05,-.22 .72,-.05,-.14 r=.20 sides=9 color=steel2\ncyl .72,-.05,.14 .72,-.05,.22 r=.20 sides=9 color=steel2'); f.on('hand_r', '\n'.join(f'cyl {f3(.72+.17*c,-.05+.17*s,z)} {f3(.72+.27*c,-.05+.27*s,z)} r=.035,.006 sides=4 color=edge' for z in (-.24, 0, .24) for c, s in ((1, 0), (0, 1), (-1, 0), (0, -1)))); return f
# ------------------------------------------------------------------ the Scrapmoor
def fenwick():
    """Old Fenwick: goggles, a rack of springs and plates on his back, a wrench taller than he is"""
    f = goblin('goblin_fenwick', 120, cloth='hide', cloth2='blue2', head=.98, skin='gpale', shade='gskin2'); cap(f, 'hide', 'hide3', 1.02, tall=.6); f.on('head', 'cyl .18,.33,.10 .27,.35,.10 r=.085 sides=8 pair color=brass\ncyl .25,.345,.10 .285,.353,.10 r=.062 sides=8 pair color=goggle\nhull .20,.07,-.10 .20,.07,.10 .22,-.12,0 .12,.04,-.12 .12,.04,.12 color=white')
    f.on('chest', 'box at=-.30,.20,0 size=.18,.46,.44 round=.02 color=wood\nbox at=-.40,.20,0 size=.03,.40,.10 color=iron2\nring r=.055 thick=.025 at=-.30,.48+.045*i,.13 copies=6 color=brass\nring r=.05 thick=.025 at=-.30,.48+.045*i,-.12 copies=4 color=steel'); f.on('chest', 'cyl -.42,.10,-.26 -.46,.10,-.30 r=.22 sides=9 color=iron2\nbox at=.17,.20,0 size=.05,.26,.24 round=.01 color=blue2\nbox at=.19,.14,.05 size=.05,.08,.10 color=hide3'); spikes(f, 'chest', [((-.42, .10+.17*c, -.28+.17*s), (-.50, .10+.25*c, -.32+.25*s)) for c, s in ((1, 0), (0, 1), (-1, 0), (0, -1), (.7, .7), (-.7, -.7))], .035, 'steel')
    bracers(f, 'hide3', 'brass'); haft(f, .78, .5, .034, 'steel2', wrap='red2'); f.on('hand_r', 'cyl .72,-.05,0 .86,-.05,0 r=.10,.13 sides=6 color=steel2\nhull .84,.04,-.045 .84,.04,.045 .84,.16,-.045 .84,.16,.045 1.12,.06,-.04 1.12,.06,.04 1.08,.15,-.04 1.08,.15,.04 color=steel\nhull .84,-.12,-.045 .84,-.12,.045 .84,-.24,-.045 .84,-.24,.045 1.06,-.15,-.04 1.06,-.15,.04 1.02,-.24,-.04 1.02,-.24,.04 color=steel\nball at=.78,-.05,.10 size=.10 sides=6 color=goggle'); return f
def mazka():
    """Mazka: black feathers, three burning candles, soot and embers"""
    f = goblin('goblin_mazka', 110, skin='gskin', cloth='grey2', cloth2='black'); band(f, 'head', (0, .32, 0), .25, .07, 'black'); ringof(f, 'head', 9, .22, .32, .34, (-.02, 0), .55, 'black', .055, (1, .8), 70, 220)
    for i, z in enumerate((-.13, 0, .13)): f.on('head', f'cyl .06,.34,{z} .06,{.52+.08*(i == 1):.2f},{z} r=.045 sides=6 color=cream\nball at=.06,{.60+.08*(i == 1):.2f},{z} size=.08,.14,.08 sides=6 color=fire')
    skirt(f, 'grey2', .2, .36, .46, .08, 'black'); f.on('hips', 'box at=.30,-.30,0 size=.03,.10,.10 ring=6 color=fire'); f.on('chest', 'box at=0,.35,0 size=.40,.14,.52 round=.04 color=black\nbox at=.195,.18,0 size=.04,.20,.04 turn=0,30,0 color=fire\nbox at=.195,.18,0 size=.04,.20,.04 turn=0,-30,0 color=fire'); ringof(f, 'chest', 9, .20, .36, .26, (0, 0), .9, 'black', .06); f.on('elbow', 'cyl 0,-.06,0 0,-.26,0 r=.07,.12 sides=6 color=grey2'); f.on('hand', 'ring r=.075 thick=.025 at=0,.0,0 color=fire')
    staff(f, .72, .5); f.on('hand_r', 'ball at=.86,-.05,0 size=.24,.17,.17 sides=7 color=fire\ncyl .70,-.05,0 .78,-.05,0 r=.05,.10 sides=6 color=iron2'); ringclaw(f, .76, 'iron2', long=.24); return f
def snaggle():
    """the Pit Queen on her boar, a ladle like a boulder on a pole"""
    f = goblin('goblin_snaggle', 150, cloth='hide', cloth2='hide2', head=1.0, fat=.25, sw=.29); quadruped(f, 'goblin', 'mud', 'mud2', .56, .56, .36, 'boar'); ride(f, .34)
    band(f, 'head', (0, .33, 0), .25, .08, 'scrap'); horns(f, 'tusk', .26, .9, at=(.0, .34, .23), r=.05); f.on('head', 'ring r=.035 thick=.02 at=.30,.06,0 aim=right color=gold'); spikes(f, 'head', [((.22, .36, 0), (.24, .50, 0))], .04, 'gold')
    f.on('chest', 'ball at=-.05,.32,0 size=.50,.26,.62 sides=8 color=hide2\nbox at=.02,.02,0 size=.44,.06,.44 round=.02 color=gold2'); 
    for i in range(5): f.on('chest', f'cyl {f3(.22-.02*abs(i-2),.27-.03*(2-abs(i-2)),-.16+.08*i)} {f3(.25-.02*abs(i-2),.16-.03*(2-abs(i-2)),-.16+.08*i)} r=.028,.005 sides=4 color=tusk')
    bracers(f, 'pink', 'gold'); f.on('mount', 'box at=-.02,.26,0 size=.44,.06,.42 round=.03 color=red2\nbox at=-.02,.06,0 size=.10,.44,.50 round=.03 color=hide3\nball at=.1,.10,.22 size=.2,.16,.04 sides=6 pair color=mud2')
    haft(f, .86, .34, .032); f.on('hand_r', 'ball at=.98,-.05,0 size=.30,.26,.40 sides=8 color=scrap\nball at=.98,.02,0 size=.24,.16,.34 sides=8 color=olive2'); spikes(f, 'hand_r', [((.72, -.05, .02), (.60, -.05, .20)), ((.72, -.05, -.02), (.60, -.05, -.20))], .035, 'tusk'); return f
def gutrot():
    """the Cart Baron: a fat noble on a wheeled throne"""
    f = goblin('goblin_gutrot', 170, fat=1.1, cloth='gskin', cloth2='hide3', sw=.34, hy=.42, head=.9); f.part('mount', None, (0, .40, 0), text='''box at=.08,.0,0 size=1.10,.14,.72 round=.02 color=wood
      box at=.08,.02,0 size=1.14,.06,.76 color=iron2
      box at=-.36,.44,0 size=.12,.86,.66 round=.02 color=wood
      box at=-.36,.86,0 size=.16,.10,.76 round=.02 color=gold
      box at=-.06,.26,.33 size=.56,.10,.10 round=.02 pair color=hide3
      box at=-.06,.12,.33 size=.48,.22,.06 pair color=wood2
      box at=-.28,.44,0 size=.05,.66,.48 round=.02 color=red
      hull .60,.05,-.34 .60,.05,.34 .60,-.10,-.34 .60,-.10,.34 .92,-.06,0 .80,-.08,-.1 .80,-.08,.1 color=iron
      cyl .64,.02,.22 .92,.06,.26 r=.05,.008 sides=5 pair color=edge'''); skull(f, 'mount', (.80, .06, 0), .24)
    for n, x in (('wheelf', .38), ('wheelb', -.34)): f.part(n, 'mount', (x, -.10, .42), True); wheel(f, n, (0, 0, .0), .30 if n == 'wheelf' else .30, thick=.09)
    ride(f, .16, x=-.04); f.on('hips', 'ball at=0,.06,0 size=.62,.30,.60 sides=8 color=hide3'); cap(f, 'steel2', 'iron2', 1.12, tall=.55); wheel(f, 'head', (0, .60, 0), .17, 'wood', 'iron2', 'wood2', .06)
    f.on('chest', 'hull .30,.06,-.22 .30,.06,.22 .32,.30,-.24 .32,.30,.24 .24,.06,-.24 .24,.06,.24 .22,.36,-.24 .22,.36,.24 color=wood\nbox at=.33,.12,0 size=.03,.02,.44 copies=3 step=0,.09,0 color=wood2\ntube .0,.42,-.26 .30,.30,-.10 .36,.22,0 .30,.30,.10 .0,.42,.26 r=.035 sides=5 color=gold\nball at=.37,.18,0 size=.13 sides=6 color=gold'); pads(f, 'steel2', 'iron2', 1.3); bracers(f, 'iron3', 'gold')
    haft(f, .60, .4, .032); wheel(f, 'hand_r', (.78, -.05, 0), .24, 'gold', 'gold2', 'gold', .08); return f
def skrabba(name='goblin_skrabba'):
    """the Hoard Mother: a hill of everything thrown away, a face of porcelain and gold, hands like gates"""
    import random; rnd = random.Random(7); f = goblin(name, 320, cloth='plum', cloth2='plum2', skin='plum', shade='plum2', sw=.46, hy=.44, a1=.36, a2=.36, leg=.56); f.drop('leg', 'knee', 'foot'); f.bare('head', 'hips', 'arm', 'elbow', 'hand')
    f.on('hips', 'cyl 0,.12,0 0,-.22,0 r=.30,.50 sides=9 color=plum2\ncyl 0,-.20,0 0,-.42,0 r=.52,.70 sides=10 color=mud\ncyl 0,-.36,0 0,-.56,0 r=.72,.84 sides=11 color=mud2')
    import math
    for i in range(26):
        a = rnd.uniform(0, 6.28); u = rnd.uniform(-.50, .02); r = .34+(.02-u)*.88; x, z = r*math.cos(a), r*math.sin(a); k = i % 6; s = rnd.uniform(.12, .22); t = f'turn={rnd.randint(-40,40)},{rnd.randint(-40,40)},{rnd.randint(0,180)}'
        f.on('hips', (f'ball at={f3(x,u,z)} size={s:.3f},{s*.7:.3f},{s:.3f} sides=7 color=gold', f'box at={f3(x,u,z)} size={s*1.3:.3f},.05,{s:.3f} {t} color=steel2', f'box at={f3(x,u,z)} size={s:.3f},{s:.3f},{s:.3f} {t} color=wood', f'cyl at={f3(x,u,z)} r={s*.6:.3f} height={s:.3f} sides=7 {t} color=rust', f'ball at={f3(x,u,z)} size={s*.8:.3f} sides=8 color=gold2', f'box at={f3(x,u,z)} size=.05,{s*1.8:.3f},.07 {t} color=edge')[k])
    wheel(f, 'hips', (.30, -.34, .62), .20); wheel(f, 'hips', (-.55, -.30, -.48), .22)
    for z in (-.30, .30): f.on('hips', f'ball at=.56,-.32,{z} size=.12,.14,.24 sides=8 color=maw\nbox at=.62,-.27,{z} size=.04,.05,.20 color=tusk\nbox at=.62,-.38,{z} size=.04,.04,.18 color=tusk')
    f.on('chest', 'ball at=.0,.22,0 size=.50,.50,.80 sides=9 color=plum\nball at=.10,.05,0 size=.50,.30,.56 sides=8 color=plum2\ntube -.02,.44,-.34 .24,.28,-.22 .32,.16,0 .24,.28,.22 -.02,.44,.34 r=.05 sides=6 color=gold')
    for i in range(5): f.on('chest', f'cyl {f3(.30-.03*abs(i-2),.20-.03*(2-abs(i-2)),-.24+.12*i)} {f3(.33-.03*abs(i-2),.07-.03*(2-abs(i-2)),-.24+.12*i)} r=.055,.04 sides=6 color={("gold", "steel2")[i % 2]}')
    # the face: a mask, smooth and smiling, a crack of gold through it
    f.on('head', '''ball at=.0,.24,0 size=.40,.50,.44 sides=10 color=porcelain
      hull .06,.36,.18 .06,.46,.20 -.02,.40,.20 -.04,.62,.52 pair color=porcelain
      ball at=.175,.27,.09 size=.05,.05,.11 pair color=dark
      ball at=.19,.268,.09 size=.045,.035,.05 pair color=spark
      box at=.18,.33,.10 size=.05,.02,.13 turn=0,-12,0 pair color=gold2
      hull .19,.27,-.02 .19,.27,.02 .19,.17,-.035 .19,.17,.035 .24,.18,0 color=porcelain
      tube .165,.13,-.10 .195,.10,0 .165,.13,.10 r=.018 sides=5 color=red
      ball at=.17,.17,.13 size=.03,.06,.07 pair color=pink
      tube .13,.46,-.05 .19,.36,-.07 .18,.28,-.15 .17,.18,-.12 .12,.08,-.14 r=.014 sides=4 color=gold'''); band(f, 'head', (-.01, .46, 0), .20, .09, 'gold', .22); ringof(f, 'head', 8, .20, .48, .22, (-.01, 0), .25, 'gold', .045, (1, .7)); f.on('head', 'ball at=.0,.72,0 size=.05 sides=5 color=red'); f.on('head', 'ball at=-.12,.20,0 size=.34,.50,.52 sides=8 color=plum2')
    f.on('arm', 'ball at=0,.02,.02 size=.40,.36,.38 sides=8 color=rust\nball at=0,.12,.10 size=.36,.24,.34 sides=7 color=steel2\ntube 0,0,0 0,-.36,0 r=.13,.11 sides=7 color=plum2'); f.on('elbow', 'ball size=.26 sides=7 color=wood2\ntube 0,0,0 0,-.36,0 r=.11,.15 sides=7 color=rust\nring r=.15 thick=.05 at=0,-.28,0 color=gold')
    f.on('hand', 'hull -.10,.04,-.16 -.10,.04,.16 .08,.04,-.16 .08,.04,.16 -.12,-.20,-.22 -.12,-.20,.22 .06,-.20,-.20 .06,-.20,.20 color=gold2\nball at=.07,-.10,0 size=.10,.12,.16 sides=6 color=red\ntube -.03,-.17,{z} .05,-.36,{z} .16,-.50,{z} r=.065,.055,.012 sides=6 copies=4 color=gold\ntube .0,-.04,-.18 .16,-.10,-.26 .26,-.22,-.22 r=.06,.05,.012 sides=6 color=gold'.replace('{z}', '-.18+.12*i')); return f
# ------------------------------------------------------------------ small things
def bomb_larva():
    f = thing('bomb_larva', 70, 'goblin'); f.part('hips', None, (0, .28, 0), text='ball size=.52,.50,.50 sides=9 color=pink\nring r=.23 thick=.05 at=.05,0,0 aim=front color=pink2\nball at=-.02,.12,0 size=.30 sides=7 color=fire\ncyl .0,.22,0 -.04,.44,0 r=.025 sides=5 color=rope\nball at=-.04,.48,0 size=.12 sides=6 color=spark\ncyl .10,-.20,.16 .12,-.28,.18 r=.05 sides=5 pair color=pink2')
    f.part('head', 'hips', (.22, .02, 0), text='ball at=.08,0,0 size=.36,.36,.38 sides=8 color=pink\nball at=.22,.06,.09 size=.09 sides=6 pair color=black\nball at=.24,-.07,0 size=.10,.12,.20 sides=7 color=dark\ncyl .26,-.02,.05 .28,-.09,.05 r=.022,.004 sides=4 pair color=tusk'); f.part('tail', 'hips', (-.22, -.03, 0), text='ball at=-.10,-.03,0 size=.38,.36,.36 sides=8 color=pink2\nball at=-.26,-.08,0 size=.24,.22,.22 sides=7 color=pink'); return f
def piglet():
    f = thing('piglet', 60, 'goblin'); quadruped(f, 'goblin', 'pink', 'pink2', .42, .46, .30, 'boar'); f.on('mhead', 'ball at=.20,.09,.11 size=.07 sides=6 pair color=black'); f.on('mount', 'tube -.40,.08,0 -.48,.14,.05 -.52,.08,0 r=.03,.025,.01 sides=5 color=pink2\nball at=.05,.12,.12 size=.24,.18,.18 sides=6 color=mud'); return f
def skrabba_hand():
    """a hand of rust and cart wheel that comes up out of the heap"""
    f = thing('skrabba_hand', 160, 'goblin'); f.part('hips', None, (0, .16, 0), text='cyl 0,-.16,0 0,.02,0 r=.62,.42 sides=9 color=mud2\nball at=.3,-.08,.3 size=.24 sides=6 color=gold2\nbox at=-.3,-.06,.34 size=.3,.06,.2 turn=20,10,40 color=steel2\nbox at=.2,-.06,-.4 size=.2 turn=20,10,40 color=wood')
    f.part('elbow', 'hips', (0, 0, 0), text='tube 0,-.1,0 .0,.5,0 r=.20,.15 sides=7 color=rust\nring r=.19 thick=.06 at=0,.30,0 color=gold2\nring r=.20 thick=.05 at=0,.12,0 color=iron2'); f.part('hand', 'elbow', (0, .52, 0), text='hull -.10,-.06,-.16 -.10,-.06,.16 .10,-.06,-.16 .10,-.06,.16 -.10,.34,-.28 -.10,.34,.28 .08,.34,-.28 .08,.34,.28 color=rust'); wheel(f, 'hand', (.0, .16, 0), .01); f.on('hand', 'ring r=.17 thick=.05 at=.10,.16,0 aim=front color=wood\nbox at=.10,.16,0 size=.05,.30,.05 color=wood\nbox at=.10,.16,0 size=.05,.05,.30 color=wood\nball at=.12,.16,0 size=.14 sides=6 color=gold')
    for i in range(4): z = -.21+.14*i; f.part(f'finger{i+1}', 'hand', (0, .34, z), text=f'tube 0,-.04,0 0,.22,0 r=.075,.06 sides=6 color={("steel2","rust","gold2","steel2")[i]}\nball at=0,.22,0 size=.13 sides=6 color=iron2'); f.part(f'tip{i+1}', f'finger{i+1}', (0, .22, 0), text='tube 0,0,0 .05,.14,0 .15,.24,0 r=.058,.045,.01 sides=6 color=edge')
    f.part('thumb', 'hand', (.02, .04, -.20), text='tube 0,0,0 .04,.12,-.16 .14,.26,-.20 r=.075,.06,.012 sides=6 color=rust'); return f
def ritual_fire():
    f = thing('ritual_fire', 100, 'goblin'); f.part('hips', None, (0, 0, 0), text='''cyl 0,0,0 0,.16,0 r=.44,.36 sides=9 color=grey2
      ball at=.38,.08,0 size=.22,.18,.22 sides=6 ring=7 color=grey
      cyl 0,.12,0 0,.40,0 r=.14,.32 sides=8 color=iron3
      ring r=.31 thick=.05 at=0,.40,0 color=iron
      cyl .26,.38,0 .36,.60,0 r=.04,.008 sides=5 ring=5 color=black'''); f.part('flame', 'hips', (0, .40, 0), text='ball at=0,.12,0 size=.46,.36,.46 sides=8 color=fire\ncyl .05,.15,.05 -.02,.68,0 r=.18,.01 sides=7 color=fire\ncyl -.10,.10,-.08 -.18,.50,-.12 r=.12,.01 sides=6 color=fire\ncyl .04,.22,-.02 .02,.52,-.02 r=.13,.02 sides=6 color=spark'); return f
def offering_cart():
    f = thing('offering_cart', 100, 'goblin'); f.part('mount', None, (0, .42, 0), text='''box at=0,.06,0 size=1.2,.10,.80 round=.02 color=wood
      box at=0,.20,.38 size=1.2,.24,.06 pair color=wood2
      box at=-.58,.20,0 size=.06,.24,.76 color=wood2
      box at=.58,.16,0 size=.06,.16,.76 color=wood2
      ball at=0,.22,0 size=1.0,.50,.64 sides=9 color=gold2
      ball at=.18,.40,.10 size=.30,.24,.30 sides=7 color=gold
      ball at=-.2,.42,-.08 size=.32,.24,.32 sides=7 color=gold
      cyl -.05,.40,.2 .0,.70,.24 r=.07,.09 sides=7 color=gold
      box at=.30,.42,-.18 size=.2,.16,.24 turn=10,10,30 color=red
      cyl .02,.44,-.2 .20,.86,-.26 r=.03,.02 sides=5 color=edge
      ball at=.38,.34,.2 size=.14 sides=6 color=ghost
      cyl .60,.02,.24 1.05,-.02,.20 r=.035 sides=5 pair color=wood''')
    for n, x in (('wheelf', .36), ('wheelb', -.36)): f.part(n, 'mount', (x, -.12, .46), True); wheel(f, n, (0, 0, 0), .30)
    return f
def gold_plate():
    f = thing('gold_plate', 100, 'goblin'); f.part('hips', None, (0, 0, 0), text='cyl 0,0,0 0,.10,0 r=.40,.34 sides=9 color=mud2'); f.part('chest', 'hips', (0, .08, 0), text='hull -.08,0,-.34 -.08,0,.34 .02,0,-.36 .02,0,.36 -.10,.80,-.44 -.10,.80,.44 .0,.80,-.46 .0,.80,.46 -.06,1.06,0 .04,1.06,0 color=gold\nhull .0,.20,-.22 .0,.20,.22 .05,.22,-.2 .05,.22,.2 .0,.72,-.30 .0,.72,.30 .05,.70,-.28 .05,.70,.28 color=gold2\nball at=.05,.48,0 size=.10,.24,.24 sides=8 color=spark'); return f
FIGS += [nix, brindle, mizzle, grubnok, warlord, hexmaster, acolyte, bomb_king, fenwick, mazka, snaggle, gutrot, skrabba, bomb_larva, piglet, skrabba_hand, ritual_fire, offering_cart, gold_plate]
