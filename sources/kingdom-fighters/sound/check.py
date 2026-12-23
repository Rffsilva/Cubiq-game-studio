"""Measures the sounds of a game folder: python3 check.py [folder]. Turns of the loops as the engine plays them, loudness, noise of the 8 bit files."""
import glob, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audio as A
from concurrent.futures import ProcessPoolExecutor
def one(f):
    x, r = A.read8(f); y = A.engine_samples(x, r); n = os.path.basename(f)[:-4]; edge = int(0.1*len(y)) if len(y) < 960000 else 48000
    level = lambda z: 20*np.log10(np.sqrt((z*z).mean())+1e-9)
    return n, A.seam(y), A.loudness(y, 48000), level(y[:2400])-level(y[-2400:]), len(y)/48000
if __name__ == '__main__':
    d = (sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))+'/../../../games/kingdom-fighters')+'/assets/sounds'
    loops = [f for f in sorted(glob.glob(d+'/mus_*.wav')+glob.glob(d+'/amb_*.wav')) if '/mus_fall_' not in f and '/mus_camp_' not in f and 'lullaby' not in f]
    with ProcessPoolExecutor(3) as p: rows = list(p.map(one, loops))
    bad = [r for r in rows if r[1] > 1]; full = [r for r in rows if not r[0].endswith('_fight') and r[0].startswith('mus_')]
    print(len(rows), 'loops; turn against the 99.9th percentile step inside the loop: median', round(np.median([r[1] for r in rows]), 2), 'worst', *[f'{r[0]} {r[1]:.2f}' for r in sorted(rows, key=lambda r: -r[1])[:6]])
    print('over 1:', len(bad)); l = [r[2] for r in full]; print('music loudness', round(min(l), 1), 'to', round(max(l), 1), 'LUFS')
    jump = sorted(rows, key=lambda r: -abs(r[3]))[:6]; print('level just after the turn against just before, dB, largest:', *[f'{r[0]} {r[3]:.1f}' for r in jump])
    print('sizes', len(os.listdir(d)), 'files', round(sum(os.path.getsize(f) for f in glob.glob(d+'/*'))/1e6, 1), 'MB')
