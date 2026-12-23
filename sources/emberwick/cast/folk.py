"""The people of Emberwick as smooth, dressed humans (assets/people/NAME.json): body words, clothes, and stiff things
cut out of the Clay texts of the old models. python3 folk.py PROJECT [names] writes them; wear(PROJECT) names them in the rigs."""
import json, os, re, shutil, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'lib')]
import people
S = .235      # chin to crown of these heads, metres
def cut(name, part, at=(0, 0, 0), size=1.0, s=S, more='', drop=(), turn=None):
    """One part of an old text as a thing of its own; `at` moves it, `size` (or three numbers) scales it, `s` is the head it was made for."""
    t = people.clay(name); head = '\n'.join(l for l in t.split('\n') if re.match(r'(color)\b', l)); defs = '\n'.join(re.findall(r'^def .*?^end', t, re.M | re.S))
    body = [x for k, b, x in people.blocks(name)[1] if b == part and k == 'part'][0].split('\n'); first, rest = body[0], [l for l in body[1:] if l.strip() and not any(d in l for d in drop)]
    turn = turn and [turn] or re.search(r'(turn|aim)=\S+', first); pair = ' pair' if first.rstrip().endswith('pair') else ''
    if pair: rest = [l if ' pair' in l or l.strip().startswith(('let', '//')) else re.sub(r'( color=)', r' pair\1', l, count=1) for l in rest]
    return f'model {part} "{part}"\nstyle painted shade=0.3 edges=0 light=0.2 grain=0 round=0\n{head}\n{defs}\nlet head_size = {s}\nlet s = {s}\nlet body_unit = 1.75\nlet shoulder = 0.19\n'+'\n'.join(l.strip() if not l.startswith('    ') else l for l in rest)+'\n'+more, at, size, turn
def thing(on, c, cells=160):
    t, at, size, turn = c; size = ','.join(map(str, size)) if isinstance(size, tuple) else size
    # moved by hand: every thing hangs from one part that stands where it should
    head, body = t.split('let shoulder = 0.19\n'); body = '\n'.join('  '+l for l in body.split('\n') if l.strip())
    return dict(on=on, cells=cells, clay=f'{head}let shoulder = 0.19\npart it at={at[0]},{at[1]},{at[2]}'+(f' {turn[0]}' if turn else '')+f' scale={size}\n{body}\n' if size != 1 else f'{head}let shoulder = 0.19\npart it at={at[0]},{at[1]},{at[2]}'+(f' {turn[0]}' if turn else '')+f'\n{body}\n')
def skirt(c, up, length, top, hem, arc=None, pleats=0, depth=.008, joints=None, **k):
    h = dict(up=up, length=length, top=list(top), hem=list(hem), pleats=pleats, pleat_depth=depth, joints=joints or []); arc and h.update(arc=list(arc)); return dict(kind='skirt', colour=c, hang=h, **k)
def boots(c, sole, legs=.32): return dict(kind='shoes', colour=c, stuff='leather', trim=sole, legs=legs, loose=.006)
def clay(body, *colours):
    """A thing written here, not cut from an old text: colours as name=#hex."""
    head = '\n'.join(f'color {c.replace("=", " ")}' for c in colours)
    return f'model it "it"\nstyle painted shade=0.3 edges=0 light=0.2 grain=0 round=0\n{head}\nlet head_size = {S}\nlet body_unit = 1.75\nlet shoulder = 0.19\n'+body+'\n', (0, 0, 0), 1.0, None
def cape(c, trim, front=.05, low=0.0, wide=1.0):
    """A short cape over the shoulders, open in front, its edge lighter and gently waved."""
    rows = [(.262, .066, .072), (.238, .092, .125), (.195, .118, .192), (.12, .142, .222), (low, .16, .245)]
    out = ' '.join(f'{-.012-.012*i/4:.3f},{y},0' for i, (y, _, _) in enumerate(rows)); r = lambda d: ','.join(f'{a*wide-d:.3f}x{b*wide-d:.3f}' for _, a, b in rows)
    return clay(f"""tube {out} r={r(0)} wide=front flat color=cape
cut tube {out} -0.024,{low-.05},0 r={r(.012)},{(.16*wide-.01):.3f}x{(.245*wide-.01):.3f} wide=front flat color=lining
cut hull 0.4,0.32,-{front*.6:.3f} 0.4,0.32,{front*.6:.3f} 0.02,0.32,-0.03 0.02,0.32,0.03 0.4,{low-.1},-{front*2.2:.3f} 0.4,{low-.1},{front*2.2:.3f} 0.05,{low-.1},-{front*1.6:.3f} 0.05,{low-.1},{front*1.6:.3f} color=lining
paint tube -0.024,{low-.03},0 -0.024,{low+.018},0 r=0.4 flat color=trim""", 'cape='+c, 'trim='+trim, 'lining=#4c3a24')
def folk():
    P = {}
    P['wick'] = dict(body='man young slim age=20 height=1.70 weight=0.4 muscle=0.4 eye_size=0.3 nose_width=-0.1 european=0.7 african=0.15 asian=0.15', skin='#d6a07c', eyes='#3f6f6a', hair_colour='#7a3518', brows=.6, freckles=.5, hair='swept',
        wear=[boots('#4d3324', '#2a1f1a', .42), dict(kind='trousers', colour='#39455a', legs=.62, loose=.012, creases=.6), dict(kind='top', colour='#d8c8a6', neck='high', arms=.3, loose=.004),
              dict(kind='top', colour='#9c7434', neck='vee', arms=.92, loose=.024, low=.06, trim='#ddb970', creases=.7),
              skirt('#957036', .10, .56, (.152, .178), (.30, .31), arc=(14, 346), joints=['coat', 'hem_coat']), dict(kind='belt', colour='#4a2f20', low=.10, stuff='leather', loose=.04)],
        things=[thing('mantle', cape('#957036', '#cfae70', wide=1.17), 240), thing('scarf', cut('wick', 'scarf')), thing('tail', cut('wick', 'tail')), thing('tail2', cut('wick', 'tail2')), thing('tail3', cut('wick', 'tail3')),
                thing('pole_r', cut('wick', 'pole'), 240), thing('lantern_r', cut('wick', 'lantern', turn='aim=1,-0.18,0'))])
    # Old heads turned about the chin, real ones about the base of the skull: `h` moves a hat or a beard there and makes it a real head's size.
    h = lambda n, part, dy=-.045, dx=.012, z=.9, sc=1.0, **k: cut(n, part, at=(dx, dy, 0), size=(sc, sc, z*sc), s=.225, **k)
    P['bram'] = dict(body='man old heavy age=68 height=1.66 weight=0.75 muscle=0.4 european=1 nose_width=0.4', skin='#c98a69', eyes='#4e86a3', hair_colour='#d8d2c6', brows=1.0, freckles=.3, hair='crop',
        wear=[boots('#4a3f2d', '#26201a', .5), dict(kind='top', colour='#2d4a63', neck='high', arms=.95, loose=.016, low=.05, trim='#5d7f97', creases=.4), dict(kind='trousers', colour='#5f5138', legs=.98, loose=.03, creases=.8, stuff='leather')],
        things=[thing('beard', h('bram', 'beard')), thing('pipe', h('bram', 'pipe', dy=-.055, dx=-.01)), thing('hat', h('bram', 'hat', dy=-.08), 200), thing('rollneck', cut('bram', 'rollneck')), thing('braces', cut('bram', 'braces')), thing('bib', cut('bram', 'bib', size=(1.12, 1, 1.07)), 200)])
    P['etta'] = dict(body='woman heavy age=34 height=1.60 weight=0.85 muscle=0.15 european=1 lips=0.5 eye_size=0.35 nose_width=-0.3 nose_length=-0.2 chin_width=-0.5 cheeks=0.4 face_width=-0.1', skin='#d0967a', eyes='#6b4a2a', hair_colour='#8a4a24', lips='#b0524c', brows=.6, hair='crop',
        wear=[boots('#573a2a', '#2b201a', .2), dict(kind='top', colour='#8f4a3c', neck='round', arms=.5, loose=.014, low=.06, trim='#efe3c8', creases=.5), skirt('#8f4a3c', .10, .78, (.18, .2), (.36, .36), pleats=14, depth=.012, joints=['skirt', 'hem_skirt'])],
        things=[thing('kerchief', h('etta', 'kerchief'), 200), thing('apronb', cut('etta', 'apronb'), 200), thing('waist', cut('etta', 'waist')), thing('apronf', cut('etta', 'apronf'))])
    P['hob'] = dict(body='man strong heavy age=45 height=1.85 weight=0.7 muscle=0.95 european=1', skin='#c48662', eyes='#5a6a3a', hair_colour='#7a3a1a', brows=1.0, hair='none',
        wear=[boots('#38291f', '#1f1814', .42), dict(kind='trousers', colour='#3a3f45', legs=.62, loose=.02, creases=.7), dict(kind='top', colour='#7d7a68', neck='vee', arms=.5, loose=.016, low=.08, trim='#a09c84', creases=.6)],
        things=[thing('beard', h('hob', 'beard'), 200), thing('bib', cut('hob', 'bib'), 200), thing('belt', cut('hob', 'belt')), thing('apronf', cut('hob', 'apronf'), 200), thing('hammer_r', cut('hob', 'hammer'))])
    P['oda'] = dict(body='woman slim age=50 height=1.78 weight=0.25 european=1', skin='#d0a088', eyes='#6a5c86', hair_colour='#4a3a34', brows=.5, hair='none',
        wear=[boots('#2a2228', '#151015', .2), dict(kind='top', colour='#473a5c', neck='high', arms=.8, loose=.014, low=.06, trim='#a795c4', creases=.5), skirt('#473a5c', .12, .98, (.118, .145), (.25, .27), pleats=16, depth=.014, joints=['skirt', 'hem_skirt']),
              dict(kind='belt', colour='#c8b182', low=.05, loose=.02)],
        things=[thing('coif', h('oda', 'coif'), 200), thing('veil', h('oda', 'veil', dx=-.03), 200), thing('gorget', cut('oda', 'gorget')), thing('cord', cut('oda', 'cord')), thing('candle_r', cut('oda', 'candle'))])
    P['tam'] = dict(body='man athletic age=30 height=1.70 weight=0.45 muscle=0.65 european=0.6 african=0.2 asian=0.2', skin='#b9835f', eyes='#7a5a34', hair_colour='#3a2a22', brows=.9, stubble=.7, hair='crop',
        wear=[boots('#3b2c22', '#201813', .3), dict(kind='top', colour='#b9a37a', neck='vee', arms=.55, loose=.014, low=.05, trim='#d0bd94', creases=.8), dict(kind='trousers', colour='#4a4f58', legs=.72, loose=.018, creases=.8)],
        things=[thing('helmet', h('tam', 'helmet', dy=-.07), 200), thing('kerchief', cut('tam', 'kerchief')), thing('vest', cut('tam', 'vest', drop=('color=strap',), size=(1.24, 1.02, 1.14)), 200), thing('pick', cut('tam', 'pick')), thing('belt', cut('tam', 'belt'))])
    P['maren'] = dict(body='woman old slim age=70 height=1.68 weight=0.4 european=1', skin='#c69278', eyes='#4d7fa0', hair_colour='#d9d8d4', brows=.5, hair='bun',
        wear=[boots('#3a2a24', '#211915', .3), dict(kind='trousers', colour='#54424e', legs=.8, loose=.004), skirt('#54424e', .08, .72, (.11, .14), (.20, .22), pleats=12, depth=.01, joints=['coat', 'hem_coat']), dict(kind='top', colour='#2f4664', neck='high', arms=.95, loose=.014, low=.06, trim='#c9a04a', creases=.5),
              skirt('#2f4664', .095, .59, (.128, .158), (.24, .27), arc=(12, 348), joints=['coat', 'hem_coat'])],
        things=[thing('braid', cut('maren', 'braid')), thing('braid2', cut('maren', 'braid2')), thing('braid3', cut('maren', 'braid3')), thing('shawl', cut('maren', 'shawl', size=(1.24, 1.09, 1.2)), 240), thing('belt', cut('maren', 'belt'))])
    return P
def write(proj, names=None):
    os.makedirs(proj+'/assets/people', exist_ok=True); P = folk()
    for n, p in P.items():
        if not names or n in names: json.dump(p, open(f'{proj}/assets/people/{n}.json', 'w'), indent=1)
    return list(P)
def wear(proj, rig, smooth):
    """`smooth = ...` in a rig, and the lower rows of coats and skirts under names of their own (hem_...)."""
    f = f'{proj}/assets/rigs/{rig}.toml'; t = open(f).read()
    t = re.sub(r'^smooth = .*\n', '', t, flags=re.M); t = re.sub(r'\b(coat|skirt)([bsf])_hem_([lr])\b', r'hem_\1\2_\3', t)
    i = t.index('[[parts]]'); open(f, 'w').write(t[:i]+f'smooth = "{smooth}"\n\n'+t[i:])
BEASTS = 'gloomling husk spitter bellringer cinder vane mothking soot pip'.split()
def beasts(proj):
    """The smooth skins skins.py made (kept in cast/smooth), each named in its rig."""
    os.makedirs(proj+'/assets/clay', exist_ok=True)
    for n in BEASTS:
        for e in ('glb', 'clay'): shutil.copy(f'{HERE}/smooth/{n}.{e}', f'{proj}/assets/clay/{n}.{e}')
        wear(proj, n, 'clay/'+n)
if __name__ == '__main__':
    if not sys.argv[2:]: beasts(sys.argv[1])
    for n in write(sys.argv[1], sys.argv[2:]): 
        if not sys.argv[2:] or n in sys.argv[2:]: wear(sys.argv[1], n, n)
