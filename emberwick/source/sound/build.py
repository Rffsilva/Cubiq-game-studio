"""Writes every Emberwick sound (sound/*.hum) into a project.

    from build import build; build(m)          # m = Mcp('/path/to/project')
    python3 build.py /path/to/project          # the same, on its own

Saves, next to this file:
  lengths.json  name -> seconds. For an effect: how long it is. For a loop: the exact loop length.
                For music: the time from the start of a part to the start of the next part. A music file is 1 to 2 s
                longer than that: the last notes ring on over the first ones of the next part, so there is no seam.
  music.json    piece -> its parts in order, e.g. "m_night": ["m_night_a", "m_night_b", "m_night_c"].
                Play them in this order and start again. Every part may also follow itself or any other part of its piece.
  report.json   what the engine's ears said: score, file length, loudness."""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))


def names(): return sorted(f[:-4] for f in os.listdir(HERE) if f.endswith('.hum'))


def build(m, only=None, quiet=False):
    lengths, report, music = {}, {}, {}
    for n in names():
        text = open(f'{HERE}/{n}.hum').read()
        q = re.match(r'(m_[a-z]+)_([a-z])$', n)
        if q: music.setdefault(q[1], []).append(n)
        if only and n not in only: continue
        r = m.call('sound_write', {'name': n, 'source': text, 'overwrite': True})
        h = r.get('listening', r); f, s = h['facts'], h['scores']
        nx = re.search(r'^// next: ([\d.]+)', text, re.M)
        lengths[n] = float(nx[1]) if nx else round(f['seconds'], 4)
        report[n] = dict(score=round(s['overall'], 1), file_s=round(f['seconds'], 3), loudness=round(f['loudness_lufs'], 1), loudest=round(f['loudest_lufs'], 1),
                         problems=[f"{p['severity']} {p['kind']}" for p in h['problems'] if p['severity'] != 'note'])
        if not quiet: print(f"{n:16} {report[n]['score']:5} {lengths[n]:8.3f} s  {report[n]['loudest']:6} LUFS  {' '.join(report[n]['problems'])}", flush=True)
    for name, new in (('lengths', lengths), ('report', report)):
        p = f'{HERE}/{name}.json'
        if only and os.path.exists(p): new = {**json.load(open(p)), **new}
        json.dump(new, open(p, 'w'), indent=1, sort_keys=True)
    json.dump(music, open(f'{HERE}/music.json', 'w'), indent=1, sort_keys=True)
    return lengths


if __name__ == '__main__':
    sys.path.insert(0, os.path.join(HERE, '..', 'lib'))
    from mcp import Mcp
    m = Mcp(sys.argv[1], slots=5)
    try: build(m, sys.argv[2:] or None)
    finally: m.close()
