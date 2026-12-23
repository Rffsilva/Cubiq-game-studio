"""Tempo, bars and steps of every track, from the original's own music_lib.py: python3 tracks.py KF -> tracks.json (kept here)."""
import json, os, sys
sys.path.insert(0, os.path.join(sys.argv[1], 'tools/audio')); sys.dont_write_bytecode = True
import music_lib as m
out = {}
def add(t): out[t.name] = [t.bpm, t.bars, getattr(t, 'steps', 16)]
for name, fn in m.TRACKS.items(): add(fn() if callable(fn) else fn)
json.dump(out, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'tracks.json'), 'w'), sort_keys=True)
print(len(out))
