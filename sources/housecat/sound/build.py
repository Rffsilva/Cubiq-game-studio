"""Renders every sound of the game from its Hum text:  python3 build.py PROJECT [names] [-v]"""
import sys, os, glob, re, wave; H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H+'/../lib')
import numpy as np
from mcp import Mcp

# How loud each sound is: dB of its loudest 50 ms. Peaks stay under PEAK, so nothing is squashed.
LOUD = dict(meow=-14, purr=-14, hiss=-14, step_wood=-21, step_stone=-21, step_shoe=-17, jump=-20, land=-16, swipe=-17, whoosh=-14,
            eat=-15, catch=-16, fly_buzz=-19, wasp_buzz=-16, squeak=-20, birds=-20, crickets=-23, pour=-16, smash=-13,
            door_creak=-18, knock=-15, ui_click=-19, crate_hum=-18, him_talk=-16, focus_in=-13, focus_out=-16,
            focus_loop=-13, done_chime=-18, odd_chord=-16, music_day=-14, music_night=-14,
            roar=-9, wasp_roar=-10, claw=-13, blow=-8, blast=-9, charge=-13, music_fight=-11)
PEAK = 0.88


def heard(file):
    w = wave.open(file); x = np.frombuffer(w.readframes(-1), np.int16) / 32768
    x = x.reshape(-1, w.getnchannels()).mean(1); k = w.getframerate() // 20
    return 10 * np.log10(np.convolve(x ** 2, np.ones(k) / k, 'same').max() + 1e-12), abs(x).max()


project = os.path.abspath(sys.argv[1]); words = [a for a in sys.argv[2:] if a != '-v']
only = words[0].split(',') if words else None; m = Mcp(project)
for f in sorted(glob.glob(H+'/hum/*.hum')):
    n = os.path.basename(f)[:-4]; family = re.sub(r'_\d+$', '', n)
    if only and n not in only and family not in only: continue
    text = open(f).read(); gain = 0.0
    if not re.search(r'^gain', text, re.M): text = text.replace('\nlength', '\ngain 0\nlength', 1)
    for go in range(3):
        text = re.sub(r'^gain .*$', f'gain {gain:.1f}', text, count=1, flags=re.M)
        r = m.call('sound_write', dict(name=n, source=text, overwrite=True), fail=True); v = str(r.get('verdict') or r)
        loud, peak = heard(f'{project}/assets/sounds/{n}.wav')
        more = min(LOUD[family] - loud, 20 * np.log10(PEAK / peak))
        if abs(more) < 0.3: break
        gain = min(12.0, gain + more)
    open(f, 'w').write(text)
    print(f'{n:14} {loud:6.1f} dB  peak {peak:.2f}  ' + (v[:420] if '-v' in sys.argv else ''), flush=True)
m.close()
