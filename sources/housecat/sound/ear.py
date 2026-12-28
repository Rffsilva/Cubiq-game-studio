"""A listener that names what it hears, to check that a purr sounds like a purr:

    python3 ear.py PROJECT/assets/sounds [names]

It is YAMNet (Google, Apache 2.0), trained on half a million labelled clips. It needs
`pip install ai-edge-litert numpy` and two files in MODEL (a folder of your own, not committed):
  yamnet.tflite  https://storage.googleapis.com/download.tensorflow.org/models/tflite/task_library/audio_classification/android/lite-model_yamnet_classification_tflite_1.tflite
  classes.csv    https://raw.githubusercontent.com/tensorflow/models/master/research/audioset/yamnet/yamnet_class_map.csv
Steps and bites are played as a row, as one hears them in the game. It is a check, not a judge: a person's ear decides."""
import csv, glob, os, sys, wave
import numpy as np
from ai_edge_litert.interpreter import Interpreter

MODEL, RATE, WINDOW = os.environ.get('MODEL', 'model'), 16000, 15600
ROWS = dict(step_wood=0.42, step_stone=0.42, step_shoe=0.55, eat=0.6)
names = [r['display_name'] for r in csv.DictReader(open(MODEL + '/classes.csv'))]
net = Interpreter(MODEL + '/yamnet.tflite'); net.allocate_tensors()
into, out = net.get_input_details()[0], net.get_output_details()[0]


def load(file):
    w = wave.open(file); x = np.frombuffer(w.readframes(-1), np.int16).reshape(-1, w.getnchannels()).mean(1) / 32768
    n = int(len(x) * RATE / w.getframerate()); return np.fft.irfft(np.fft.rfft(x)[:n // 2 + 1], n) * n / len(x)


def hear(x, k=5):
    x = np.pad(x / max(abs(x).max(), 1e-6) * 0.5, (0, max(0, WINDOW - len(x)))); best = np.zeros(len(names))
    for a in range(0, len(x) - WINDOW + 1, WINDOW // 2):
        net.set_tensor(into['index'], x[a:a + WINDOW].astype(np.float32).reshape(into['shape'])); net.invoke()
        best = np.maximum(best, net.get_tensor(out['index']).ravel())
    return ', '.join(f'{names[i]} {best[i]:.2f}' for i in np.argsort(-best)[:k])


folder, only = sys.argv[1], sys.argv[2].split(',') if len(sys.argv) > 2 else None
for f in sorted(glob.glob(folder + '/*.wav')):
    n = os.path.basename(f)[:-4]
    if only and n not in only: continue
    if n in ROWS:
        takes = [load(g) for g in [f] + sorted(glob.glob(f'{folder}/{n}_?.wav'))]; gap = int(ROWS[n] * RATE)
        x = np.random.default_rng(1).normal(0, 0.0005, gap * len(takes) + RATE)
        for i, t in enumerate(takes): x[i * gap:i * gap + len(t)] += t
        print(f'{n + " (row)":18}', hear(x))
    else: print(f'{n:18}', hear(load(f)))
