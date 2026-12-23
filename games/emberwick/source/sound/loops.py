"""Join the parts of each tune into one WAV that loops without a seam:
python3 loops.py SOUNDS_DIR. Tails that ring past the end wrap to the start."""
import json, sys, os, numpy as np
from scipy.io import wavfile
here = os.path.dirname(os.path.abspath(__file__)); out_dir = sys.argv[1]
tunes, lengths = json.load(open(here + '/music.json')), json.load(open(here + '/lengths.json'))
SR = 48000
for tune, parts in tunes.items():
    n = round(sum(lengths[p] for p in parts) * SR)
    out, t = np.zeros(n), 0.0
    for p in parts:
        sr, x = wavfile.read(f'{out_dir}/{p}.wav')
        assert sr == SR, (p, sr)
        x = x.astype(np.float64) / (32768 if x.dtype == np.int16 else 1)
        if x.ndim > 1: x = x.mean(1)
        np.add.at(out, (round(t * SR) + np.arange(len(x))) % n, x)
        t += lengths[p]
    peak = abs(out).max()
    if peak > 0.97: out *= 0.97 / peak
    wavfile.write(f'{out_dir}/{tune}.wav', SR, (out * 32767).astype(np.int16))
    print(tune, round(n / SR, 1), 's peak', round(peak, 2))
