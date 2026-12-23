"""The workbench of the goblins, skeletons and orcs: colours, bodies, armour and weapons, written as Clay text.

A figure is a Fig: a body of one of the three races drawn about 1.75 m tall, and made its real size by one scale on
the hips. on(part, text) adds shapes. Colours are names of PAL and stay plain, so that all models share the b1_ materials.
Things in a hand point forward from the fist and cut downward: with the elbow bent they stand up."""
import re
PAL = dict(
    # goblins
    gskin='#5f9a3a', gskin2='#477a2b', gskin3='#35601f', gpale='#8fae3f', gdeep='#3f6a2e', gear='#b06a5a',
    rag='#6f6a34', rag2='#4f4b24', hide='#7a4a28', hide2='#56331c', hide3='#3a2214', copper='#c0602a', copper2='#8a4019',
    # iron and gold
    iron='#5a5f68', iron2='#3c4048', iron3='#262930', steel='#9aa2ae', steel2='#6c7482', edge='#d5dbe2', rust='#8a5230', scrap='#7c7a72',
    gold='#dca832', gold2='#96701c', brass='#c08a3a', wood='#6b452a', wood2='#472c1a', rope='#b89a66', black='#1b1a20',
    # bone and cloth
    bone='#e8dfc4', bone2='#bfb08a', bone3='#8a7c5c', tusk='#f3ead0', dark='#17161b', red='#b0242a', red2='#6e151b', cream='#ddd2ae', cream2='#a89c78',
    violet='#6d3fa8', violet2='#47276f', navy='#2c2c48', navy2='#1c1c30', blue='#4a78ac', blue2='#2e4e78', white='#f2f0ea', grey='#8c8884', grey2='#5a5652',
    slate='#50666c', slate2='#34464c', coat='#5e4630', coat2='#3e2d1e', pink='#e0a096', pink2='#b0746c', plum='#8a4a78', plum2='#5a2e50', porcelain='#f4ead8',
    mud='#5b4430', mud2='#3a2a1c', teal='#2f8f86', soil='#4a3a2a', grass='#6a7a34', skinred='#c0392b',
    # orcs
    oskin='#7d8f4e', oskin2='#5f7038', oskin3='#465428', odark='#8a6a3a', fur='#6a5238', fur2='#8e7250', olive='#6e7462', olive2='#4c5144', drum='#d8c49a', drum2='#a88c5e',
    maroon='#743430', maroon2='#4a1f1e', mane='#241f28', mane2='#3a333f', warred='#c04a34', warred2='#82281f', royal='#2f5a9c')
GLOW = dict(eye='#ffd83a', eyered='#ff4a2e', ghost='#7fe6ff', soul='#5dffa0', hex='#b26bff', fire='#ff8a2a', spark='#ffd070', hollow='#cfeeff', goggle='#8ff0e0', maw='#ff3a26')
def colours(): return [f'color {k} {v} rough=0.75' for k, v in PAL.items()]+[f'color {k} {v} glow=1 rough=0.5' for k, v in GLOW.items()]
def materials(m):
    have = {x['name'] for x in m.call('material_list').get('materials', [])}
    for k, v in PAL.items():
        if 'b1_'+k not in have: m.call('material_define', dict(name='b1_'+k, color=v, roughness=.75, variation=.05, surface=dict(round=1)))
    for k, v in GLOW.items():
        if 'b1_'+k not in have: m.call('material_define', dict(name='b1_'+k, color=v, roughness=.5, emission=.8, variation=.05, surface=dict(round=1)))
SIZE = dict(goblin=.80, skeleton=1.0, orc=1.10)
# leg = height of the hip joint, th/sh = thigh and shin, hw = half the hips, sy/sw = shoulder up and out from the chest, hf/hy = head's joint on the chest, a1/a2 arm
DIM = dict(goblin=dict(leg=.52, th=.24, sh=.22, hw=.14, cy=.07, sy=.34, sw=.26, hf=.06, hy=.38, a1=.25, a2=.26),
           orc=dict(leg=.68, th=.31, sh=.29, hw=.18, cy=.11, sy=.47, sw=.41, hf=.13, hy=.50, a1=.32, a2=.31),
           skeleton=dict(leg=.80, th=.38, sh=.35, hw=.11, cy=.17, sy=.33, sw=.245, hf=.03, hy=.42, a1=.30, a2=.30))
class Fig:
    def __init__(s, name, race, size, body=True, **dims):
        s.name, s.race, s.size = name, race, size; s.k = SIZE.get(race, 1)*size/100; s.d = dict(DIM.get(race, DIM['orc']), **dims); s.parts = {}; s.extra = []; s.meant = ''
        if body: s.frame()
    def part(s, name, on=None, at=(0, 0, 0), pair=False, more='', text=''):
        s.parts[name] = dict(on=on, at=at, pair=pair, more=more, lines=[]); return s.on(name, text) if text else s
    def on(s, name, text):
        ls = [x.strip() for x in text.strip().split('\n') if x.strip()]
        if name in s.parts: s.parts[name]['lines'] += ls
        else: s.extra.append((name, ls))         # one side of a pair
        return s
    def bare(s, *names):
        for n in names: s.parts[n]['lines'] = []
        return s
    def drop(s, *names):
        for n in names: s.parts.pop(n)
        return s
    def frame(s):
        d = s.d; s.part('hips', None, (0, d['leg'], 0)); s.part('chest', 'hips', (0, d['cy'], 0)); s.part('head', 'chest', (d['hf'], d['hy'], 0))
        s.part('arm', 'chest', (0, d['sy'], d['sw']), True); s.part('elbow', 'arm', (0, -d['a1'], 0)); s.part('hand', 'elbow', (0, -d['a2'], 0))
        s.part('leg', 'hips', (0, -.02, d['hw']), True); s.part('knee', 'leg', (0, -d['th'], 0)); s.part('foot', 'knee', (0, -d['sh'], 0))
    def text(s):
        t = [f'model {s.name}', 'style plain shade=0 light=0 edges=0 grain=0', 'output voxels']+[c for c in colours() if s.uses(c.split()[1])]
        for n, p in s.parts.items():
            k = s.k if p['on'] is None else 1; at = ','.join(f'{x*k:.4f}'.rstrip('0').rstrip('.') for x in p['at'])
            t.append(f'part {n}'+(f" on {p['on']}" if p['on'] else '')+f' at={at}'+(' pair' if p['pair'] else '')+(f' scale={k:.4f}' if p['on'] is None else '')+(' '+p['more'] if p['more'] else '')); t += ['  '+x for x in p['lines']]
        for n, ls in s.extra: t += [f'to {n}']+['  '+x for x in ls]
        return '\n'.join(t)+'\n'
    def uses(s, c):
        if not hasattr(s, '_u'): s._u = set(re.findall(r'color=(\w+)', ' '.join(x for p in s.parts.values() for x in p['lines'])+' '+' '.join(x for _, ls in s.extra for x in ls)))
        return c in s._u
def f3(*v): return ','.join(f'{x:.3f}' for x in v)
# ------------------------------------------------------------------ bodies
def goblin(name, size, skin='gskin', shade='gskin2', cloth='rag', cloth2='rag2', fat=0, eye='eye', head=1.0, ears=1.0, **dims):
    f = Fig(name, 'goblin', size, **dims); d = f.d; f.skin, f.shade = skin, shade; h = head
    f.on('hips', f'ball at=0,0,0 size={.27+.1*fat:.3f},.22,{.34+.1*fat:.3f} sides=7 color={cloth2}')
    f.on('chest', f'''cyl at=.01,.17,0 r={.15+.06*fat:.3f},{.19+.02*fat:.3f} height=.36 sides=7 round=.03 color={cloth}
      ball at={.05+.05*fat:.3f},{.10-.02*fat:.3f},0 size={.30+.28*fat:.3f},{.26+.12*fat:.3f},{.32+.22*fat:.3f} sides=8 color={cloth}
      box at=.0,.02,0 size={.33+.2*fat:.3f},.05,{.36+.2*fat:.3f} round=.02 color=hide3''')
    f.on('chest', f'cyl 0,.28,0 .05,.50,0 r=.10,.08 sides=6 color={shade}')
    # a flat wide skull, long ears, a hook of a nose, two tusks
    f.on('head', f'''ball at={.02*h:.3f},{.19*h:.3f},0 size={.40*h:.3f},{.36*h:.3f},{.46*h:.3f} sides=8 color={skin}
      ball at={.08*h:.3f},{.08*h:.3f},0 size={.32*h:.3f},{.19*h:.3f},{.34*h:.3f} sides=7 color={shade}
      hull {f3(-.02*h,.13*h,.17*h)} {f3(-.02*h,.27*h,.18*h)} {f3(.06*h,.20*h,.18*h)} {f3(-.10*h,.20*h,.17*h)} {f3(-.13*h,.33*h,(.18+.33*ears)*h)} pair color={skin}
      hull {f3(.035*h,.17*h,.21*h)} {f3(.0,.25*h,.21*h)} {f3(.06*h,.205*h,.20*h)} {f3(-.07*h,.30*h,(.18+.22*ears)*h)} pair color=gear
      hull {f3(.20*h,.22*h,-.035*h)} {f3(.20*h,.22*h,.035*h)} {f3(.20*h,.10*h,-.05*h)} {f3(.20*h,.10*h,.05*h)} {f3(.33*h,.12*h,0)} {f3(.29*h,.05*h,0)} color={shade}
      box at={f3(.195*h,.215*h,.09*h)} size=.06,{.07*h:.3f},{.10*h:.3f} turn=0,-14,0 round=.02 pair color={eye}
      box at={f3(.21*h,.27*h,.09*h)} size=.07,.035,{.15*h:.3f} turn=0,-20,0 pair color={shade}
      box at={f3(.215*h,.045*h,0)} size=.06,.03,{.22*h:.3f} color=dark
      cyl {f3(.23*h,.04*h,.08*h)} {f3(.26*h,.13*h,.09*h)} r=.022,.004 sides=5 pair color=tusk''')
    f.on('arm', f'tube 0,.02,0 0,{-d["a1"]},0 r=.062,.05 sides=6 color={skin}')
    f.on('elbow', f'tube 0,0,0 0,{-d["a2"]+.02:.3f},0 r=.052,.062 sides=6 color={shade}')
    f.on('hand', f'''ball at=.01,-.05,0 size=.14,.13,.12 sides=6 color={skin}''')
    f.on('leg', f'tube 0,.03,0 0,{-d["th"]},0 r=.085,.065 sides=6 color={cloth2}')
    f.on('knee', f'tube 0,0,0 0,{-d["sh"]},0 r=.06,.045 sides=6 color={shade}')
    f.on('foot', f'''hull -.07,-.06,-.05 -.07,-.06,.05 -.05,.05,-.04 -.05,.05,.04 .17,-.06,-.09 .17,-.06,.09 .14,-.01,-.06 .14,-.01,.06 color={skin}
      cyl .15,-.03,{{0}} .22,-.05,{{0}} r=.022,.004 sides=4 color=tusk'''.replace('{0}', '-.06+.06*i')+' copies=3')
    return f
def orc(name, size, skin='oskin', shade='oskin2', cloth='fur', cloth2='hide2', bulk=1.0, eye='eyered', head=1.0, tusk=1.0, hair=None, **dims):
    f = Fig(name, 'orc', size, **dims); d = f.d; f.skin, f.shade = skin, shade; b, h = bulk, head
    f.on('hips', f'''ball at=0,0,0 size={.36*b:.3f},.27,{.46*b:.3f} sides=8 color={cloth2}''')
    f.on('chest', f'''hull {f3(-.13*b,-.04,-.17*b)} {f3(-.13*b,-.04,.17*b)} {f3(.16*b,-.04,-.16*b)} {f3(.16*b,-.04,.16*b)} {f3(-.22*b,.34,-.32*b)} {f3(-.22*b,.34,.32*b)} {f3(.22*b,.30,-.31*b)} {f3(.22*b,.30,.31*b)} {f3(-.16*b,.54,-.20*b)} {f3(-.16*b,.54,.20*b)} {f3(.08*b,.50,-.24*b)} {f3(.08*b,.50,.24*b)} round=.02 color={skin}
      hull {f3(.14*b,.18,.02)} {f3(.14*b,.18,.28*b)} {f3(.13*b,.42,.02)} {f3(.10*b,.42,.28*b)} {f3(.26*b,.24,.05)} {f3(.25*b,.24,.22*b)} {f3(.24*b,.34,.04)} pair color={shade}
      box at=0,-.02,0 size={.37*b:.3f},.08,{.40*b:.3f} round=.02 color=hide3''')
    f.on('chest', f'cyl .02,.42,0 {f3(d["hf"],d["hy"]+.12,0)} r=.14,.11 sides=7 color={shade}')
    # a small head set low and forward, a jaw like a shovel
    f.on('head', f'''ball at={f3(0,.20*h,0)} size={f3(.32*h,.34*h,.30*h)} sides=8 color={skin}
      hull {f3(-.02*h,.03*h,-.13*h)} {f3(-.02*h,.03*h,.13*h)} {f3(.19*h,.0,-.12*h)} {f3(.19*h,.0,.12*h)} {f3(-.02*h,.15*h,-.15*h)} {f3(-.02*h,.15*h,.15*h)} {f3(.21*h,.11*h,-.12*h)} {f3(.21*h,.11*h,.12*h)} color={shade}
      box at={f3(.145*h,.215*h,.075*h)} size=.05,{.035*h:.3f},{.07*h:.3f} pair color={eye}
      box at={f3(.15*h,.265*h,0)} size=.09,{.05*h:.3f},{.27*h:.3f} round=.01 color={shade}
      box at={f3(.17*h,.165*h,0)} size=.06,{.06*h:.3f},{.08*h:.3f} color={skin}
      box at={f3(.205*h,.105*h,0)} size=.03,.025,{.17*h:.3f} color=dark
      cyl {f3(.21*h,.07*h,.09*h)} {f3(.25*h,(.12+.12*tusk)*h,.11*h)} r=.032,.006 sides=5 pair color=tusk
      hull {f3(-.02,.16*h,.13*h)} {f3(-.02,.24*h,.13*h)} {f3(.04,.20*h,.14*h)} {f3(-.06,.27*h,.25*h)} pair color={shade}''')
    if hair: f.on('head', f'hull {f3(.08*h,.35*h,-.02)} {f3(.08*h,.35*h,.02)} {f3(.03*h,.52*h,0)} {f3(-.17*h,.44*h,0)} {f3(-.20*h,.16*h,-.03)} {f3(-.20*h,.16*h,.03)} color={hair}')
    f.on('arm', f'''ball at=0,0,.01 size={.26*b:.3f},.28,{.24*b:.3f} sides=7 color={skin}
      tube 0,0,0 0,{-d["a1"]},0 r={.105*b:.3f},.08 sides=7 color={skin}''')
    f.on('elbow', f'tube 0,.02,0 0,-.13,0 0,{-d["a2"]},0 r=.08,{.10*b:.3f},.075 sides=7 color={shade}')
    f.on('hand', f'ball at=.01,-.06,0 size=.19,.18,.16 sides=6 color={skin}')
    f.on('leg', f'tube 0,.04,0 0,{-d["th"]},0 r=.13,.095 sides=7 color={cloth2}')
    f.on('knee', f'tube 0,.02,0 0,{-d["sh"]},0 r=.09,.10 sides=7 color={cloth}')
    f.on('foot', f'hull -.10,-.08,-.08 -.10,-.08,.08 -.09,.06,-.08 -.09,.06,.08 .19,-.08,-.10 .19,-.08,.10 .15,.0,-.08 .15,.0,.08 color=hide3')
    return f
def skeleton(name, size, bone='bone', shade='bone2', eye='ghost', head=1.0, ribs=True, bare=True, **dims):
    f = Fig(name, 'skeleton', size, **dims); d = f.d; f.skin, f.shade = bone, shade; h = head
    f.on('hips', f'''hull -.07,.06,-.14 -.07,.06,.14 .07,.05,-.15 .07,.05,.15 0,-.10,-.05 0,-.10,.05 color={bone}
      tube 0,0,0 -.02,.20,0 r=.045 sides=6 color={shade}''')
    if ribs: f.on('chest', f'''ball at=-.01,.19,0 size=.20,.30,.26 sides=7 color=dark
      ring at=.0,.09+.075*i,0 r=.128-.006*i thick=.036 turn=10,0,0 copies=4 color={bone}
      box at=.125,.21,0 size=.04,.26,.05 color={bone}
      tube -.10,0,0 -.12,.20,0 -.05,.40,0 r=.035 sides=5 color={shade}
      tube 0,.34,-.23 .04,.35,0 0,.34,.23 r=.032 sides=5 color={bone}''')
    f.on('chest', f'cyl -.05,.36,0 {f3(d["hf"]-.03,d["hy"]+.10,0)} r=.035 sides=6 color={shade}')
    f.on('head', f'''ball at={f3(-.01,.22*h,0)} size={f3(.36*h,.34*h,.33*h)} sides=9 color={bone}
      box at={f3(.10*h,.06*h,0)} size={f3(.17*h,.12*h,.20*h)} top=1,1.15 round=.015 color={bone}
      ball at={f3(.145*h,.20*h,.075*h)} size={f3(.09*h,.12*h,.115*h)} sides=7 pair color=dark
      ball at={f3(.175*h,.195*h,.075*h)} size={f3(.045*h,.055*h,.055*h)} sides=6 pair color={eye}
      box at={f3(.175*h,.125*h,0)} size=.03,{.05*h:.3f},{.045*h:.3f} color=dark
      box at={f3(.185*h,.055*h,-.075*h)} size=.02,{.07*h:.3f},.012 copies=5 step=0,0,{.0375*h:.4f} color=dark''')
    f.on('arm', f'''ball size=.11 sides=6 color={bone}
      tube 0,0,0 0,{-d["a1"]},0 r=.034,.03 sides=6 color={bone}''')
    f.on('elbow', f'''ball size=.085 sides=6 color={shade}
      tube 0,0,0 0,{-d["a2"]},0 r=.03,.028 sides=6 color={bone}''')
    f.on('hand', f'box at=.01,-.06,0 size=.12,.12,.10 round=.02 color={bone}')
    f.on('leg', f'''ball size=.12 sides=6 color={shade}
      tube 0,0,0 0,{-d["th"]},0 r=.042,.034 sides=6 color={bone}''')
    f.on('knee', f'''ball size=.10 sides=6 color={shade}
      tube 0,0,0 0,{-d["sh"]},0 r=.036,.03 sides=6 color={bone}''')
    f.on('foot', f'hull -.06,-.07,-.04 -.06,-.07,.04 -.04,.04,-.035 -.04,.04,.035 .17,-.07,-.065 .17,-.07,.065 .10,-.01,-.04 .10,-.01,.04 color={bone}')
    return f
# ------------------------------------------------------------------ armour, sized by where the race keeps its head and shoulders
HEAD = dict(goblin=(.0, .23, .46, .50), orc=(-.01, .23, .37, .37), skeleton=(-.015, .25, .41, .38))      # forward, up, depth, width of a cap
def cap(f, col, rim=None, h=1.0, up=0, wide=1.0, tall=.62):
    a, u, dp, w = HEAD[f.race]; dp, w = dp*h*wide, w*h*wide; u = u*h+up
    r, t = dp/2, dp*tall
    f.on('head', f'''cyl at={f3(a,u+t*.25,0)} r={r:.3f},{r*.9:.3f} height={t*.5:.3f} sides=8 color={col}
      cyl at={f3(a,u+t*.75,0)} r={r*.9:.3f},{r*.35:.3f} height={t*.5:.3f} sides=8 color={col}''')
    if rim: f.on('head', f'ring r={dp/2:.3f} thick=.05,.06 at={f3(a,u+.01,0)} color={rim}')
    f.top = u+dp*tall; f.capd, f.capa, f.capu = dp, a, u; return f
def spikes(f, part, pts, r=.035, col='edge', pair=False):
    """pts: (from f,u,r, to f,u,r)"""
    for a, b in pts: f.on(part, f'cyl {f3(*a)} {f3(*b)} r={r},{r*.12:.3f} sides=5'+(' pair' if pair else '')+f' color={col}')
    return f
def horns(f, col='tusk', size=.3, out=.6, at=None, part='head', r=.045, curl=.3, pair=True, band=None):
    a = at or (f.capa, f.capu+.05, f.capd*.42); s = size
    f.on(part, f'tube {f3(*a)} {f3(a[0]+.02,a[1]+s*.18,a[2]+s*out*.7)} {f3(a[0]+.05+s*curl*.3,a[1]+s*.6,a[2]+s*out)} {f3(a[0]+.05+s*curl,a[1]+s,a[2]+s*out*.75)} r={r},{r*.9:.3f},{r*.55:.3f},.006 sides=6'+(' pair' if pair else '')+f' color={col}')
    if band: f.on(part, f'ball at={f3(*a)} size={r*2.7:.3f} sides=7'+(' pair' if pair else '')+f' color={band}')
    return f
def pads(f, col, trim=None, size=1.0, spike=0, scol='edge', flat=.8, side=''):
    """shoulder plates"""
    s = dict(goblin=.24, orc=.36, skeleton=.25)[f.race]*size; p = 'arm'+side
    f.on(p, f'ball at=0,{s*.18:.3f},{s*.10:.3f} size={s*1.05:.3f},{s*flat:.3f},{s:.3f} sides=7 color={col}')
    if trim: f.on(p, f'cyl at=0,{-s*.02:.3f},{s*.10:.3f} r={s*.56:.3f},{s*.53:.3f} height={s*.16:.3f} sides=7 color={trim}')
    if spike: spikes(f, p, [((0, s*.4, s*.2), (0, s*.4+spike, s*.2+spike*.45)), ((-s*.25, s*.35, s*.12), (-s*.4, s*.35+spike*.7, s*.1+spike*.3)), ((s*.25, s*.35, s*.12), (s*.4, s*.35+spike*.7, s*.1+spike*.3))][:3 if spike > .1 else 1], r=.04 if spike > .1 else .03, col=scol)
    return f
def plate(f, col, trim=None, w=1.0, belt='hide3', tall=1.0):
    """a breastplate over the race's trunk"""
    if f.race == 'goblin': f.on('chest', f'hull -.16,.02,-.15 -.16,.02,.15 .19,.04,-.14 .19,.04,.14 -.18,.30,-.21 -.18,.30,.21 .21,.26,-.19 .21,.26,.19 -.12,.40,-.15 -.12,.40,.15 .10,.38,-.15 .10,.38,.15 round=.015 color={col}')
    elif f.race == 'orc': f.on('chest', f'hull -.17,-.02,-.21 -.17,-.02,.21 .21,.0,-.20 .21,.0,.20 -.26,.32,-.35 -.26,.32,.35 .29,.27,-.33 .29,.27,.33 -.20,.53,-.22 -.20,.53,.22 .13,.49,-.26 .13,.49,.26 round=.015 color={col}')
    else: f.on('chest', f'hull -.13,.0,-.12 -.13,.0,.12 .14,.0,-.12 .14,.0,.12 -.17,.24,-.20 -.17,.24,.20 .19,.22,-.18 .19,.22,.18 -.10,.38,-.15 -.10,.38,.15 .08,.36,-.15 .08,.36,.15 round=.015 color={col}')
    x, y, z = dict(goblin=(.20, .16, .15), orc=(.27, .18, .22), skeleton=(.17, .14, .14))[f.race]
    if trim: f.on('chest', f'''box at={x:.3f},{y:.3f},0 size=.05,{y*1.7:.3f},.07 color={trim}
      box at={f3(x*.45,.02,0)} size={x*1.3:.3f},.06,{z*2.15:.3f} round=.015 color={trim}''')
    return f
def greaves(f, col, trim=None):
    d = f.d; r = dict(goblin=.075, orc=.125, skeleton=.068)[f.race]
    f.on('knee', f'cyl 0,.0,0 0,{-d["sh"]*.86:.3f},0 r={r},{r*.95:.3f} sides=6 color={col}')
    if trim: f.on('knee', f'ball at={r*.5:.3f},.02,0 size={r*1.9:.3f} sides=6 color={trim}')
    return f
def bracers(f, col, trim=None):
    d = f.d; r = dict(goblin=.078, orc=.122, skeleton=.066)[f.race]
    f.on('elbow', f'cyl 0,-.04,0 0,{-d["a2"]*.92:.3f},0 r={r*.9:.3f},{r*1.12:.3f} sides=6 color={col}')
    if trim: f.on('elbow', f'cyl 0,{-d["a2"]*.78:.3f},0 0,{-d["a2"]*.92:.3f},0 r={r*1.2:.3f} sides=6 color={trim}')
    return f
def skirt(f, col, r=.24, r2=.34, long=.45, up=.08, hem=None, flat=.9, sides=9):
    """a gown or robe from the waist down; what walks under it stays hidden"""
    f.on('hips', f'cyl 0,{up},0 0,{up-long},0 r={r},{r2} sides={sides} color={col}')
    if hem: f.on('hips', f'cyl 0,{up-long+.07:.3f},0 0,{up-long-.005:.3f},0 r={r2*.985:.3f},{r2*1.02:.3f} sides={sides} color={hem}')
    return f
def loin(f, col, w=.2, long=.3, back=True, x=.17):
    f.on('hips', f'plate {-w/2:.3f},.04 {w/2:.3f},.04 {w*.42:.3f},{-long:.3f} 0,{-long-.06:.3f} {-w*.42:.3f},{-long:.3f} plane=front thick=.03 at={x},0,0 color={col}')
    if back: f.on('hips', f'plate {-w/2:.3f},.04 {w/2:.3f},.04 {w*.42:.3f},{-long:.3f} 0,{-long-.06:.3f} {-w*.42:.3f},{-long:.3f} plane=front thick=.03 at={-x},0,0 color={col}')
    return f
def cape(f, col, w=.5, long=.75, col2=None, at=None):
    """hangs behind on a joint of its own"""
    a = at or (dict(goblin=-.20, orc=-.27, skeleton=-.19)[f.race], f.d['sy']+.02, 0)
    f.part('cape', 'chest', a, text=f'''hull 0,0,{-w*.36:.3f} 0,0,{w*.36:.3f} -.05,0,{-w*.36:.3f} -.05,0,{w*.36:.3f} -.06,{-long*.8:.3f},{-w/2:.3f} -.06,{-long*.8:.3f},{w/2:.3f} -.11,{-long*.8:.3f},{-w/2:.3f} -.11,{-long*.8:.3f},{w/2:.3f} color={col}
      hull -.06,{-long*.79:.3f},{-w*.5:.3f} -.11,{-long*.79:.3f},{-w*.5:.3f} -.06,{-long*.79:.3f},{-w*.18:.3f} -.11,{-long*.79:.3f},{-w*.18:.3f} -.09,{-long:.3f},{-w*.36:.3f} copies=3 step=0,0,{w*.34:.3f} color={col2 or col}'''); return f
def skull(f, part, at, s=.1, eye='dark', pair=False, turn=None):
    p = ' pair' if pair else ''; x, y, z = at
    f.on(part, f'''ball at={f3(x,y+s*.15,z)} size={s:.3f} sides=7{p} color=bone
      box at={f3(x+s*.28,y-s*.38,z)} size={s*.5:.3f},{s*.42:.3f},{s*.55:.3f}{p} color=bone
      ball at={f3(x+s*.42,y+s*.08,z-s*.22)} size={s*.3:.3f} sides=5{p} color={eye}
      ball at={f3(x+s*.42,y+s*.08,z+s*.22)} size={s*.3:.3f} sides=5{p} color={eye}'''); return f
# ------------------------------------------------------------------ things in the hand, from the fist (0, -hy) forward
HY = dict(goblin=-.05, orc=-.06, skeleton=-.06)
def haft(f, front, back=.12, r=.024, col='wood', hand='hand_r', wrap='hide3'):
    y = HY[f.race]; f.on(hand, f'cyl {f3(-back,y,0)} {f3(front,y,0)} r={r} sides=6 color={col}\ncyl {f3(-.09,y,0)} {f3(.09,y,0)} r={r*1.35:.3f} sides=6 color={wrap}'); return f
def blade(f, x0, pts, thick=.035, col='steel2', edge=None, hand='hand_r'):
    """an outline forward,up from x0 on the haft; edge: the points of the bright rim"""
    y = HY[f.race]; o = lambda q: ' '.join(f'{x0+a:.3f},{y+b:.3f}' for a, b in q)
    f.on(hand, f'plate {o(pts)} plane=side thick={thick} color={col}')
    if edge: f.on(hand, f'plate {o(edge)} plane=side thick={thick*.55:.3f} color=edge')
    return f
def cleaver(f, l=.42, w=.17, col='scrap', hand='hand_r', nails=0, hf=.12):
    haft(f, hf+.05, .1, hand=hand); blade(f, hf, [(0, .045), (l*.92, .05), (l, -.03), (l*.93, -w), (.06, -w*.85), (0, -.05)], .04, col, [(l*.95, -w*.93), (l*.93, -w-.035), (.06, -w*.85-.03), (.05, -w*.8)], hand)
    y = HY[f.race]
    for i in range(nails): spikes(f, hand, [((hf+l*(.2+.6*i/max(1, nails-1)), y+.04, 0), (hf+l*(.2+.6*i/max(1, nails-1))-.03, y+.14, 0))], .025, 'tusk')
    return f
def sword(f, l=.6, w=.09, col='steel2', guard='bone', hand='hand_r', tip=.12):
    y = HY[f.race]; haft(f, .1, .12, .022, 'hide2', hand); f.on(hand, f'box at={f3(.1,y,0)} size=.045,{w*2.4:.3f},.06 color={guard}\nball at={f3(-.13,y,0)} size=.06 sides=6 color={guard}')
    return blade(f, .12, [(0, w/2), (l-tip, w/2*.85), (l, 0), (l-tip, -w/2*.85), (0, -w/2)], .034, col, [(.02, -w*.3), (l-tip, -w*.25), (l-.02, 0), (l-tip, -w*.6), (.02, -w*.68)], hand)
def axe(f, l=.55, w=.24, col='steel2', double=False, hand='hand_r', r=.026, wood='wood', spike=None, rim='edge'):
    haft(f, l+.06, .14, r, wood, hand); h = w*.9
    for sgn in ((-1, 1) if double else (-1,)):
        blade(f, l-h*.35, [(0, sgn*.02), (h*.7, sgn*.02), (h*.95, sgn*w), (h*.35, sgn*w*1.12), (-h*.25, sgn*w)], .045, col, None, hand)
        blade(f, l-h*.35, [(h*.93, sgn*w*.93), (h*.98, sgn*w*1.02), (h*.35, sgn*w*1.2), (-h*.28, sgn*w*1.02), (-h*.23, sgn*w*.93), (h*.35, sgn*w*1.06)], .026, rim, None, hand)
    if spike: y = HY[f.race]; spikes(f, hand, [((l+.05, y, 0), (l+.05+spike, y, 0))], .03, 'edge')
    return f
def staff(f, l=.95, back=.5, r=.026, col='wood2', hand='hand_r'): return haft(f, l, back, r, col, hand)
def bow(f, l=.42, col='wood', col2='hide', r=.028, hand='hand_l', tips=None):
    y = HY[f.race]; f.on(hand, f'tube {f3(-l,y+.12,0)} {f3(-l*.55,y-.05,0)} {f3(0,y-.02,0)} {f3(l*.55,y-.05,0)} {f3(l,y+.12,0)} r={r*.6:.3f},{r},{r*1.1:.3f},{r},{r*.6:.3f} sides=6 color={col}\ncyl {f3(-l,y+.12,0)} {f3(l,y+.12,0)} r=.009 sides=4 color=cream\ncyl {f3(-.07,y-.01,0)} {f3(.07,y-.01,0)} r={r*1.5:.3f} sides=6 color={col2}')
    if tips: spikes(f, hand, [((l, y+.10, 0), (l+.08, y+.2, 0)), ((-l, y+.10, 0), (-l-.08, y+.2, 0))], .03, tips)
    return f
def quiver(f, col='hide'):
    x = dict(goblin=-.22, orc=-.31, skeleton=-.2)[f.race]
    f.on('chest', f'cyl {f3(x,.05,-.12)} {f3(x-.02,.42,.14)} r=.06,.07 sides=6 color={col}\ncyl {f3(x-.02,.40,.12)} {f3(x-.03,.54,.22)} r=.05 sides=5 color=cream2'); return f
def shield(f, w=.34, h=.4, col='wood', rim='iron', boss='steel', hand='elbow_l', round_=True):
    z = .13 if f.race != 'orc' else .17; y = -f.d['a2']*.6
    if round_: f.on(hand, f'cyl 0,{y:.3f},{z-.03:.3f} 0,{y:.3f},{z+.02:.3f} r={w} sides=10 color={rim}\ncyl 0,{y:.3f},{z:.3f} 0,{y:.3f},{z+.045:.3f} r={w*.84:.3f} sides=10 color={col}\nball at=0,{y:.3f},{z+.05:.3f} size={w*.6:.3f},{w*.6:.3f},.1 sides=8 color={boss}')
    return f
# ------------------------------------------------------------------ more bits
def ringof(f, part, n, r, up, lng, at=(0, 0), lean=.25, col='tusk', thick=.035, tall=None, start=0, arc=360, r0=None):
    """a crown: n spikes round a centre, leaning out"""
    import math
    for i in range(n):
        a = math.radians(start+arc*i/(n if arc == 360 else n-1)); c, s = math.cos(a), math.sin(a); q = lng*(tall[i % len(tall)] if tall else 1)
        f.on(part, f'cyl {f3(at[0]+r*c,up,at[1]+r*s)} {f3(at[0]+(r+q*lean)*c,up+q,at[1]+(r+q*lean)*s)} r={thick},{thick*.12:.3f} sides=5 color={col}')
    return f
def band(f, part, at, r, tall, col, r2=None, sides=10):
    a, b, c = at; f.on(part, f'cyl at={f3(a,b,c)} r={r:.3f},{r2 or r:.3f} height={tall} sides={sides} color={col}'); return f
def wheel(f, part, at, r, col='wood', hub='iron2', rim='iron2', thick=.07, spokes=6):
    a, b, c = at; f.on(part, f"""ring r={r*.88:.3f} thick={r*.2:.3f},{thick} at={f3(a,b,c)} aim=right color={rim}
      ring r={r*.74:.3f} thick={r*.16:.3f},{thick*.9:.3f} at={f3(a,b,c)} aim=right color={col}
      ball at={f3(a,b,c)} size={r*.4:.3f},{r*.4:.3f},{thick*1.7:.3f} sides=7 color={hub}"""+"\n"+"\n".join(f"box at={f3(a,b,c)} size={r*.13:.3f},{r*1.6:.3f},{thick*.6:.3f} turn={180/(spokes//2)*i:.0f},0,0 color={col}" for i in range(spokes//2))); return f
def bomb(f, part, at, s=.12, lit=True, col='black'):
    a, b, c = at; f.on(part, f'ball at={f3(a,b,c)} size={s} sides=8 color={col}\ncyl {f3(a,b+s*.4,c)} {f3(a+s*.1,b+s*.75,c+s*.1)} r={s*.12:.3f} sides=5 color=rope'); 
    if lit: f.on(part, f'ball at={f3(a+s*.12,b+s*.85,c+s*.12)} size={s*.38:.3f} sides=6 color=spark')
    return f
def banner(f, part, x, y, w=.5, long=.7, col='red', col2='red2', pole=None, at=0, thick=.03):
    """cloth hung from a crossbar, facing forward"""
    f.on(part, f"""cyl {f3(x,y,at-w*.56)} {f3(x,y,at+w*.56)} r=.022 sides=5 color=wood
      hull {f3(x-thick,y,at-w/2)} {f3(x+thick,y,at-w/2)} {f3(x-thick,y,at+w/2)} {f3(x+thick,y,at+w/2)} {f3(x-thick,y-long*.8,at-w*.46)} {f3(x+thick,y-long*.8,at-w*.46)} {f3(x-thick,y-long*.8,at+w*.46)} {f3(x+thick,y-long*.8,at+w*.46)} color={col}
      hull {f3(x-thick*.8,y-long*.75,at-w*.44)} {f3(x+thick*.8,y-long*.75,at-w*.44)} {f3(x-thick*.8,y-long*.75,at-w*.02)} {f3(x+thick*.8,y-long*.75,at-w*.02)} {f3(x,y-long,at-w*.36)} color={col2}
      hull {f3(x-thick*.8,y-long*.75,at+w*.44)} {f3(x+thick*.8,y-long*.75,at+w*.44)} {f3(x-thick*.8,y-long*.75,at+w*.02)} {f3(x+thick*.8,y-long*.75,at+w*.02)} {f3(x,y-long,at+w*.36)} color={col2}"""); return f
def quadruped(f, race, col, col2, up=.62, long=.62, w=.34, head='boar'):
    """the beast under a rider: mount (the root), mhead, four legs of two pieces"""
    f.part('mount', None, (0, up, 0)); f.on('mount', f"""ball at={long*.30:.3f},.02,0 size={long*.95:.3f},{w*1.5:.3f},{w*1.25:.3f} sides=9 color={col}
      ball at={-long*.42:.3f},-.01,0 size={long*.85:.3f},{w*1.25:.3f},{w*1.1:.3f} sides=9 color={col}
      hull {long*.62:.3f},.20,-.02 {long*.62:.3f},.20,.02 {long*.3:.3f},.36,0 {-long*.3:.3f},.24,0 {-long*.7:.3f},.12,0 {long*.3:.3f},.1,-.05 {long*.3:.3f},.1,.05 color={col2}""")
    for n, x, h in (('fleg', long*.55, .0), ('hleg', -long*.62, .0)):
        l = up*.5; f.part(n, 'mount', (x, -.05, w*.42), True, text=f'tube 0,.05,0 {-.02 if n == "fleg" else .03},{-l:.3f},0 r={w*.26:.3f},{w*.16:.3f} sides=6 color={col}')
        f.part(n[0]+'knee', n, (-.02 if n == 'fleg' else .03, -l, 0), text=f'tube 0,.02,0 0,{-(up-.05-l)+.04:.3f},0 r={w*.15:.3f},{w*.11:.3f} sides=6 color={col2}\nball at=.02,{-(up-.05-l)+.045:.3f},0 size=.13,.09,.11 sides=6 color=black')
    if head == 'boar': f.part('mhead', 'mount', (long*.78, .06, 0), text=f"""ball at=.08,0,0 size=.42,.36,.34 sides=8 color={col}
      cyl .18,-.03,0 .42,-.09,0 r=.12,.095 sides=7 color={col}
      cyl .41,-.087,0 .45,-.097,0 r=.10 sides=7 color=pink
      cyl .30,-.10,.09 .40,.10,.17 r=.035,.006 sides=6 pair color=tusk
      ball at=.20,.09,.11 size=.06 sides=6 pair color=eyered
      hull -.02,.12,.07 .06,.14,.10 .0,.12,.16 -.02,.30,.17 pair color={col2}
      cyl .43,-.13,-.05 .43,-.13,.05 r=.018 sides=5 color=gold""")
    else: f.part('mhead', 'mount', (long*.75, .16, 0), text=f"""ball at=.06,.0,0 size=.36,.30,.28 sides=8 color={col}
      cyl .16,-.02,0 .42,-.07,0 r=.105,.07 sides=7 color={col}
      hull .15,-.09,-.06 .15,-.09,.06 .38,-.14,-.04 .38,-.14,.04 .15,-.14,0 .36,-.17,0 color={col2}
      ball at=.43,-.05,0 size=.07 sides=6 color=black
      cyl .34,-.10,.05 .35,-.18,.055 r=.018,.003 sides=4 pair color=tusk
      ball at=.19,.07,.09 size=.055 sides=6 pair color=eyered
      hull -.06,.10,.04 .04,.10,.05 -.02,.10,.13 -.04,.30,.11 pair color={col2}""")
    if head == 'wolf': f.part('tail', 'mount', (-long*.95, .10, 0), text=f'tube 0,0,0 -.18,.0,0 -.36,-.12,0 r=.05,.09,.01 sides=6 color={col2}')
    f.mount = up; return f
def ride(f, up, legs=True, x=0):
    """puts the rider's hips on the mount; his legs hang at its sides and stay there"""
    f.parts['hips']['on'] = 'mount'; f.parts['hips']['at'] = (x, up, 0); d = f.d
    for p in ('leg', 'knee', 'foot'): f.parts.pop(p)
    if legs: f.on('hips', f"""tube 0,0,.10 .16,-.06,.26 .12,-.26,.30 r=.09,.075,.055 sides=6 pair color={f.shade}
      hull .06,-.24,.26 .06,-.24,.34 .06,-.32,.26 .06,-.32,.34 .26,-.27,.26 .26,-.27,.34 .24,-.32,.30 pair color={f.skin}""")
    order = {'mount': f.parts.pop('mount')}; order.update({k: v for k, v in f.parts.items() if v['on'] == 'mount' and k != 'hips'}); order.update({k: v for k, v in f.parts.items() if k in ('fknee', 'hknee')}); order.update({k: v for k, v in f.parts.items() if k not in order}); f.parts = order; return f
def thing(name, size=100, race='orc', on='main'):
    """a thing of a fight: parts of its own, no body"""
    return Fig(name, race, size, body=False)
