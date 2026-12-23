"""The original's own icons (art/icons, Ricardo's) as flat prefabs the screens can draw, all in one shared palette.
make(kf, project) writes the .vox files; names(kf) says which prefab each thing of the data has (scripts/menu_icons.luau)."""
import functools, glob, os, struct, sys
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
SIZE, COLOURS, PART = 64, 112, 60          # voxels a side, materials, icons a file
ELEMENT = dict(blunt=(0xc8873a, 0xf2d29a), slash=(0xd9dde4, 0xffffff), pierce=(0xe8d9b8, 0xffffff), arcane=(0x9b5cff, 0xeadcff), holy=(0xf2c14e, 0xfff6d8), fire=(0xff6a2b, 0xffd27a),
    nature=(0x7fb83a, 0xe2f5b0), ice=(0x7fd8e8, 0xf0fdff), sacred=(0xe88aa8, 0xfff0f5), lightning=(0x6fa8ff, 0xf4f9ff), ki=(0x3ec9a7, 0xe6fff8), rage=(0xb8323a, 0xf6a48a))
MOTION = [m.split(':') for m in ('kick:kick knee:knee somersault:kick headbutt:crash charge:dash dash:dash throw:throw knife:throw bow:volley shot:volley aim:volley barrage:volley sweep:sweep spin:spin '
    'thrust:thrust lunge:thrust stab:thrust jab:thrust smite:smash smash:smash slam:smash crush:smash knock:smash bash:smash club:smash mace:smash hammer:smash maul:smash star_:smash punch:fist haymaker:fist '
    'uppercut:fist straight:fist palm:palm slap:fist grab:fist clap:clap slash:slash cut:slash chop:slash hack:slash cleave:slash reap:slash whip:slash hook:slash brand:slash kris:thrust').split()]
STATUS = dict(burning='fire', chilled='ice', slowed='ice', rooted='nature', poisoned='nature', bleeding='rage', stunned='holy', staggered='blunt', challenged='rage', judged='holy', judgment_mark='holy', interrupted='lightning')

def original(kf):
    """The .tres reader of data/convert.py and what it needs."""
    argv = sys.argv; sys.argv = ['convert', kf, '/tmp']; src = open(HERE+'/../data/convert.py', encoding='utf8').read().rsplit('\nmain()', 1)[0]
    env = {'__name__': 'convert'}; exec(compile(src, 'convert.py', 'exec'), env); sys.argv = argv; return env
def looks(kf):
    env = original(kf); g = env['parse']; env['classes']()
    return g(kf+'/art/style/effects.tres')[1], g(kf+'/art/human/rig.tres')[1], env
def recolour(im, pair):
    """The grey glyph in its element's colours: dark, glow, core."""
    a = np.asarray(im).astype(float); rgb = lambda c: np.array([c >> 16 & 255, c >> 8 & 255, c & 255], float); glow, core = map(rgb, pair)
    l = np.clip((a[..., :3]@[.299, .587, .114])/255/.7, 0, 1)[..., None]
    a[..., :3] = np.where(l < .5, glow*.2+(glow-glow*.2)*l/.5, glow+(core-glow)*(l-.5)/.5); return Image.fromarray(a.astype(np.uint8), 'RGBA')

@functools.cache
def skills(kf):
    """Every action that a button can hold -> (glyph, element, status), by the original's rule (next/src/client/icons.ts)."""
    lk, rig, env = looks(kf); acts = {}
    for d in ('specials', 'supers'):
        for f in glob.glob(f'{kf}/data/{d}/**/*.tres', recursive=True):
            c, r = env['parse'](f)
            if c == 'ActionData': acts['res://'+os.path.relpath(f, kf)] = r
            elif c == 'ProjectileData': acts['res://'+os.path.relpath(f, kf)] = r
    ref = lambda v: acts.get(str(v)) if isinstance(v, str) else v
    def buff(v):
        if isinstance(v, dict): return v.get('id')
        return os.path.basename(str(v))[:-5] if v else None
    out = {}
    for a in acts.values():
        if a['_class'] != 'ActionData' or not a.get('id'): continue
        chain = []; s = a
        while s and len(chain) < 6: chain.append(s); s = ref(s.get('next_action'))
        el = next((lk['elements'][s['id']] for s in chain if s.get('id') in lk['elements']), None) or lk['buff_types'].get(buff(a.get('self_buff'))) or 'blunt'
        p = ref(a.get('projectile')) or {}; gl = None
        if a.get('heal', 0) > 0 and a.get('no_hitbox'): gl = 'heal_wave' if a.get('heal_radius', 0) > 0 else 'heal'
        elif p.get('familiar') and p.get('familiar_look'): gl = 'familiar_'+p['familiar_look']
        elif a.get('pass_through'): gl = 'dash'
        for s in chain if not gl else []:
            i = s.get('id'); q = ref(s.get('projectile'))
            if s.get('projectile'): gl = lk['projectile_shapes'].get(i) or ('orb' if (q or {}).get('speed', 1) > 0 else 'pillar')
            elif s.get('area_radius', 0) > 0: gl = lk['area_shapes'].get(i, 'shockwave')
            elif i in lk['melee_shapes']: gl = lk['melee_shapes'][i]
            if gl: break
        if not gl:
            m = rig['attack_motions'].get(a['id'], ''); gl = next((g for w, g in MOTION if w in m), None) or ['fist', 'slash', 'magic', 'holy', 'volley'][int(a.get('required_class', 0)) % 5]
        if not os.path.exists(f'{kf}/art/icons/skills/{gl}.png'): gl = 'orb'
        out[a['id']] = (gl, el if el in ELEMENT else 'blunt', buff(a.get('hit_status')))
    return out

@functools.cache
def wanted(kf):
    """prefab name (without i_) -> picture."""
    P = {}; ic = kf+'/art/icons/'; load = lambda f: Image.open(f).convert('RGBA')
    for d, short in dict(menu='m', castle='c', bosses='b', nodes='n', loot='l', cards='k', weapons='w', armor='a', moves='v', slots='o', archetypes='h').items():
        for f in sorted(glob.glob(f'{ic}{d}/*.png')):
            n = os.path.basename(f)[:-4]
            if d == 'armor' and n.startswith('npc_'): continue
            im = load(f)
            if d == 'slots': a = np.asarray(im).copy(); a[..., :3] = (0x6a, 0x5c, 0x4a); im = Image.fromarray(a)
            P[f'{short}_{n}'] = im
    for f in glob.glob(ic+'status/*.png'):
        n = os.path.basename(f)[:-4]; P['t_'+n] = recolour(load(f), ELEMENT[STATUS.get(n, 'arcane')])
    for n, el in dict(stat_str='fire', stat_int='lightning', stat_pre='nature', stat_spi='arcane', stat_dex='ki').items(): P['s_'+n] = recolour(load(f'{ic}skills/marks/{n}.png'), ELEMENT[el])
    for gl, el, _ in set(skills(kf).values()): P[f's_{gl}_{el}'] = recolour(load(f'{ic}skills/{gl}.png'), ELEMENT[el])
    return P

def vox(path, items, pal):
    s = lambda t: struct.pack('<i', len(t))+t.encode(); d = lambda **k: struct.pack('<i', len(k))+b''.join(s(a)+s(b) for a, b in k.items())
    ch = lambda i, b: i+struct.pack('<ii', len(b), 0)+b; body = b''; tree = b''
    for k, (n, a) in enumerate(items):
        ys, xs = np.nonzero(a); h, w = a.shape
        pts = np.stack([xs, 0*xs, h-1-ys, a[ys, xs]], 1).astype(np.uint8)
        body += ch(b'SIZE', struct.pack('<iii', w, 1, h))+ch(b'XYZI', struct.pack('<i', len(pts))+pts.tobytes())
        t, q = 2+2*k, 3+2*k
        tree += ch(b'nTRN', struct.pack('<i', t)+d(_name=n)+struct.pack('<iiii', q, -1, 0, 1)+d(_t=f'{k*70} 0 32'))+ch(b'nSHP', struct.pack('<i', q)+d()+struct.pack('<ii', 1, k)+d())
    top = ch(b'nTRN', struct.pack('<i', 0)+d()+struct.pack('<iiii', 1, -1, 0, 1)+d())+ch(b'nGRP', struct.pack('<i', 1)+d()+struct.pack('<i', len(items))+b''.join(struct.pack('<i', 2+2*k) for k in range(len(items))))
    rgba = b''.join(bytes([*c, 255]) for c in pal); rgba += b'\0\0\0\xff'*(256-len(pal))
    body += top+tree+ch(b'RGBA', rgba); open(path, 'wb').write(b'VOX '+struct.pack('<i', 200)+b'MAIN'+struct.pack('<ii', 0, len(body))+body)

def make(kf, folder):
    """Writes the .vox files into folder; answers their names."""
    P = wanted(kf); os.makedirs(folder, exist_ok=True); small = {}
    for n, im in P.items():
        im = im.crop(im.getchannel('A').point(lambda v: 255*(v > 40)).getbbox() or (0, 0, 1, 1)); w, h = im.size; k = SIZE/max(w, h)
        a = im.convert('RGBa').resize((max(1, round(w*k)), max(1, round(h*k))), Image.LANCZOS).convert('RGBA')
        small[n] = np.asarray(a)
    # one palette for all; a sample of each icon so that a big one does not take it all
    rng = np.random.default_rng(1); take = []
    for a in small.values(): c = a[a[..., 3] > 110][:, :3]; take.append(c[rng.integers(0, len(c), 300)])
    s = np.concatenate(take); s = s[:len(s)//600*600].reshape(-1, 600, 3)
    q = Image.fromarray(s).quantize(COLOURS, Image.MEDIANCUT, kmeans=4); pal = np.array(q.getpalette()[:COLOURS*3]).reshape(-1, 3); pal = np.unique(pal, axis=0)
    items = []
    for n, a in small.items():
        c = a[..., :3].reshape(-1, 1, 3).astype(int); w = np.array([.3, .59, .11])
        near = np.concatenate([(((c[i:i+4096]-pal[None])**2)*w).sum(2).argmin(1) for i in range(0, len(c), 4096)]).reshape(a.shape[:2])
        items.append((n, np.where(a[..., 3] > 110, near+1, 0).astype(np.uint8)))
    sw = np.arange(1, len(pal)+1, dtype=np.uint8); items.insert(0, ('all_colours', sw.reshape(1, -1)))   # first, so that every colour has its material at once
    files = []
    for k in range(0, len(items), PART): f = f'{folder}/icons_{k//PART}.vox'; vox(f, items[k:k+PART], [tuple(int(v) for v in c) for c in pal]); files.append(f)
    return files, [n for n, _ in items]

def table(kf, script):
    """scripts/menu_icons.luau: a Skill's picture, its element's colour and the names there are."""
    sk = skills(kf); have = sorted(n for n in wanted(kf) if n[0] in 'wahbvnkc' and n[1] == '_')
    glow = {k: '#%06X' % v[0] for k, v in ELEMENT.items()}
    out = ['-- world: none', '-- Made by sources/kingdom-fighters/ui/icons.py. Do not edit.', 'local I = {glow = {'+','.join(f'{k}="{v}"' for k, v in glow.items())+'},', 'skill = {']
    out += [f'["{i}"]={{"{g}","{e}"{chr(44)+chr(34)+s+chr(34) if s else ""}}},' for i, (g, e, s) in sorted(sk.items())]
    out += ['},', 'have = {}}', 'for n in string.gmatch([['+' '.join(have)+']], "%S+") do I.have[n] = true end', 'return I']
    open(script, 'w').write('\n'.join(out)+'\n')
if __name__ == '__main__':
    kf = os.environ.get('KF', '/home/user/kingdomfighters'); f, n = make(kf, '/tmp/kf-icons'); print(len(f), 'files', len(n), 'icons', sum(os.path.getsize(x) for x in f)>>20, 'MB')
    table(kf, HERE+'/../../../games/kingdom-fighters/scripts/menu_icons.luau')
