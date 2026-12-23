"""The game's sounds, made from the original's own audio: python3 build.py [folder of the game]   (or build(m) from the lead's build.py)

The engine plays only WAV files while a game runs (no Ogg), at most 500 of them, and brings every file that is not 48 kHz to 48 kHz on the
drawing thread: 1 second of waiting for 28 seconds of music. So:
  effects   48 kHz, 8 bit with shaped noise: ready at once, half the size of 16 bit at the original's 32 kHz range
  music, beds, stings   22.05 kHz, 8 bit, made ready while the screen is dark (Snd.ready); one good loop cut out of each track
Everything is brought to full scale in the file; sound_data.luau holds how loud it really is."""
import json, os, shutil, subprocess, sys, tempfile
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy import signal
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import audio as A
KF = os.environ.get('KF', '/home/user/kingdomfighters'); GAME = os.path.abspath(HERE+'/../../../games/kingdom-fighters'); LOW = 22050
AREAS = 'title courtyard hall siege battle training arena boss crypt graveyard warcamp troll_caverns ember_forge dragons_roost scrapmoor'.split()
RACES = 'goblin skeleton orc troll demon dragonkin'.split()
AREA_S, BOSS_S, BED_S = 34, 19, 16
MUSIC_LUFS = -15.0
CEIL = 0.9
# The engine varies a placed sound's pitch by itself: a third take is not worth its place among 500.
SKIP = {f'hit_{k}_{w}_3' for k in ('blunt', 'slash', 'pierce') for w in 'lm'} | {'ui_move_3', 'ui_move_4'}
# No pitch while playing: the few cues that must sound at several pitches are made at them. name: (from, semitones)
PITCHED = {f'gold_pickup_up{n}': ('gold_pickup', n) for n in (2, 4, 7, 9, 12)}
PITCHED |= {f'parry_tone_n{n}': ('parry_tone', n-6) for n in range(12)}
PITCHED |= {'area_roar_low': ('area_roar', -6)}
PITCHED |= {f'death_{r}_big': (f'death_{r}', -5) for r in RACES}


def bend(x, semis):
    """Higher or lower and shorter or longer with it, as a tape does (the original's pitch_scale)."""
    return signal.resample(np.pad(x, (0, 64)), int((len(x)+64)/2**(semis/12)))


def effect(job):
    out, names, sounds, rate = job; ups = []
    for x in sounds:
        x = signal.resample(np.pad(x, (32, 256)), (len(x)+288)*A.ENGINE//rate); loud = np.nonzero(np.abs(x) > 10**(-62/20)*np.abs(x).max())[0]; x = x[max(0, loud[0]-48):loud[-1]+240].copy()
        n = min(240, len(x)); x[-n:] *= np.linspace(1, 0, n); ups.append(x)
    peak = max(np.abs(x).max() for x in ups)
    for name, x in zip(names, ups): A.write8(f'{out}/{name}.wav', x*CEIL/peak, A.ENGINE)
    return names[0], round(float(peak/CEIL), 3), round(max(A.loudness(x, A.ENGINE) for x in ups), 1)


def music(job):
    out, name, meta, want = job; rate = 32000; x = A.read_ogg(f'{KF}/audio/music/{name}.ogg', rate); bpm, bars, steps = meta; bar = steps/16*240/bpm
    if abs(len(x)/rate-bars*bar) > 0.02: raise ValueError(f'{name}: {len(x)/rate} s is not {bars} bars of {bar} s')
    y, first, n = A.cut_loop(x, rate, bar, bars, want); full = 10**((MUSIC_LUFS-A.loudness(y, rate))/20); stem = f'{KF}/audio/music/{name}_fight.ogg'; length = None; k = 0
    info = dict(name=name, bars=n, first=first, s=round(len(y)/rate, 1))
    if os.path.exists(stem):
        # The fight's drums: the few bars that stand best for all of them, and go exactly k times into the loop, so both stay in step.
        d = A.read_ogg(stem, rate); dd = np.concatenate([d, d]); a = int(round(first*bar*rate)); d = dd[a:a+len(y)]; k = next((k for k in (8, 6, 5, 4, 3, 2) if n % k == 0 and n//k >= 2 and n//k*bar >= 4.5), 1); piece = len(y)//k
        parts = [d[i*piece:(i+1)*piece] for i in range(k)]; bands = [A._bands(p, rate) for p in parts]
        cost = [sum(np.abs(b[0]-o[0]).mean()/3+4*(1-b[1]@o[1]) for o in bands) for b in bands]; best = int(np.argmin(cost)); body = parts[best].copy(); f = int(rate*0.05); t = np.linspace(0, 1, f)
        before = np.concatenate([d, d])[len(d)+best*piece-f:len(d)+best*piece]; body[-f:] = body[-f:]*(1-t)+before*t
        length = next(l for l in range(int(len(y)*LOW/rate), int(len(y)*LOW/rate)+4000) if ((l+1)*A.ENGINE//LOW-1) % k == 0); m = ((length+1)*A.ENGINE//LOW-1)//k
        info.update(stem_s=round(piece/rate, 1), stem_k=k, stem_like=round(float(np.mean([bands[best][1]@o[1] for o in bands])), 2))
    y = A.limit(y*full, rate, CEIL, True); before_roll = signal.resample(y, length or int(round(len(y)*LOW/rate))); r = int(LOW*0.2); pad = np.concatenate([before_roll[-r-20:], before_roll[:20]])**2
    back = r-int(np.argmin(np.convolve(pad, np.ones(33), 'same')[20:20+r])); y = np.roll(before_roll, back); A.write8(f'{out}/mus_{name}.wav', A.close_ends(np.append(y, y[0]), LOW), LOW)
    if k:
        b = signal.resample(body*full, m); b = np.roll(b, int(round(back*A.ENGINE/LOW))); b = np.append(b, b[0]); p = max(1, np.abs(b).max()/CEIL); A.write8(f'{out}/mus_{name}_fight.wav', b/p, A.ENGINE); info['stem_gain'] = round(float(p), 3)
    return info


def bed(job):
    out, name = job; rate = 32000; x = A.read_ogg(f'{KF}/audio/ambience/{name}.ogg', rate); n = BED_S*rate; f = 2*rate; t = np.linspace(0, np.pi/2, f)
    y = x[f:f+n].copy(); y[-f:] = y[-f:]*np.cos(t)+x[:f]*np.sin(t); l = A.loudness(y, rate); y = A.limit(y*10**((-20-l)/20), rate, CEIL, True); y = A.loop_to(y, rate, LOW); A.write8(f'{out}/amb_{name}.wav', A.close_ends(np.append(y, y[0]), LOW), LOW)
    return dict(name=name, was=round(l, 1))


def tune(job):
    """Stings and the tunes people play."""
    out, name, seconds, loop = job; rate = 32000; x = A.read_ogg(f'{KF}/audio/theme/{name}.ogg', rate)
    if len(x) > seconds*rate: x = x[:int(seconds*rate)].copy(); n = int(rate*(0.5 if loop else 2.5)); x[-n:] *= np.linspace(1, 0, n)**1.5
    x = A.limit(x*10**((-16-A.loudness(x, rate))/20), rate, CEIL); y = signal.resample(np.pad(x, (0, rate//5)), int((len(x)+rate//5)*LOW/rate)); y[0] = y[-1] = 0; A.write8(f'{out}/mus_{name}.wav', y, LOW)
    return dict(name=name, s=round(len(y)/LOW, 1))


def make(game):
    # Made aside and moved in when all is well: a build that fails leaves the old sounds.
    home = game+'/assets/sounds'; os.makedirs(home, exist_ok=True); out = tempfile.mkdtemp()
    if not os.path.isdir(KF): print('the original is not here (KF): the sounds stay as they are'); return
    bank, rate = A.read_bank(KF+'/audio/sfx.bank'); jobs = []
    for name in sorted(bank):
        stem, _, last = name.rpartition('_')
        if last.isdigit() and stem in bank: continue
        takes = [name]+[f'{name}_{i}' for i in range(2, 10) if f'{name}_{i}' in bank and f'{name}_{i}' not in SKIP]
        jobs.append((out, [f'sfx_{name}']+[f'sfx_{name}_{i}' for i in range(1, len(takes))], [bank[t] for t in takes], rate))
    for name, (base, semis) in PITCHED.items(): jobs.append((out, ['sfx_'+name], [bend(bank[base], semis)], rate))
    # A Super's start ends in a hard cut on its first blow: the short one is its last moment, for quick Supers.
    for name in ('super_start', 'ultimate_start'):
        x = bank[name][-int(rate*0.22):].copy(); n = int(rate*0.06); x[:n] *= np.linspace(0, 1, n); jobs.append((out, [f'sfx_{name}_short'], [x], rate))
    meta = json.load(open(HERE+'/tracks.json')); tracks = [(out, n, meta[n], AREA_S if n in AREAS else BOSS_S) for n in meta]
    tunes = [(out, f'fall_{r}', 14, False) for r in RACES]+[(out, f'fall_god_{r}', 17, False) for r in RACES]+[(out, f'camp_{r}', 17, True) for r in RACES]+[(out, 'lullaby', 32, True)]
    beds = [(out, f[:-4]) for f in sorted(os.listdir(KF+'/audio/ambience')) if f.endswith('.ogg')]
    with ProcessPoolExecutor(3) as pool: e = list(pool.map(effect, jobs, chunksize=8)); t = list(pool.map(music, tracks)); b = list(pool.map(bed, beds)); q = list(pool.map(tune, tunes))
    score = json.load(open(KF+'/data/audio/score.json'))['tracks']; lua = ['-- world: none', '-- Made by sources/kingdom-fighters/sound/build.py. Do not edit.', 'return {', '-- how loud each effect is in the original\'s bank (files are full scale)', 'gain = {'+', '.join(f'{n[4:]} = {g}' for n, g, _ in e)+'},',
        '-- s: seconds of the loop; fight: how loud its fight drums are, if it has any; tonic and scale: its key; land: whose music it is', 'tracks = {']
    for i in sorted(t, key=lambda i: i['name']):
        k = score.get(i['name'], {}); lua.append(f"{i['name']} = {{s = {i['s']}"+(f", fight = {i['stem_gain']}" if 'stem_gain' in i else '')+(f", tonic = {k['tonic']}, scale = {{{', '.join(map(str, k['scale']))}}}" if k else '')+(f", land = \"{k['land']}\"" if k.get('land') else '')+'},')
    lua += ['},', 'beds = {'+', '.join(f"{i['name']} = true" for i in b)+'},', 'tunes = {'+', '.join(f"{i['name']} = {i['s']}" for i in q)+'}}']
    open(game+'/scripts/sound_data.luau', 'w').write('\n'.join(lua)+'\n')
    for f in os.listdir(home):
        if f.startswith(('sfx_', 'mus_', 'amb_')): os.remove(f'{home}/{f}')
    for f in os.listdir(out): shutil.copyfile(f'{out}/{f}', f'{home}/{f}')
    shutil.rmtree(out); out = home
    size = sum(os.path.getsize(f'{out}/{f}') for f in os.listdir(out)); print(len(os.listdir(out)), 'files', round(size/1e6, 1), 'MB'); return e, t, b, q


def looks(game):
    """What each action is made of and shaped like (art/style/effects.tres), only the parts that choose a sound."""
    import re
    if not os.path.isdir(KF): return
    s = open(KF+'/art/style/effects.tres').read(); lua = ['-- world: none', '-- Made by sources/kingdom-fighters/sound/build.py from the original\'s effect looks. Do not edit.', 'return {']
    for key in ('elements', 'projectile_shapes', 'area_shapes', 'melee_shapes', 'defense_shapes'):
        m = re.search(r'^'+key+r' = \{(.*?)\}', s, re.S | re.M); lua.append(key+' = {'+', '.join(f'{a} = "{b}"' for a, b in re.findall(r'&"([^"]+)": &"([^"]+)"', m.group(1)))+'},')
    open(game+'/scripts/sound_looks.luau', 'w').write('\n'.join(lua)+'\n}\n')


def build(m):
    """The files are not made by the engine: the project the open engine holds gets them."""
    subprocess.run([sys.executable, HERE+'/build.py', m.call('project_info')['root']], check=True)


if __name__ == '__main__':
    game = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else GAME; looks(game); r = make(game)
    if r: json.dump(r, open('/tmp/kf/sound_build.json', 'w'))
