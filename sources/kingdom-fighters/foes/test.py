"""Every monster, boss and god in a fight, in a copy of the game: python3 test.py [units|bosses|gods|probe|load|FILTER ...] (default: all five).
A scripted hero (thousands of Health, the AI's brain) stands against each; bosses also lose Health steadily, so that every phase comes.
Prints for each: how long it lived, the moves it used, the mechanics that happened, and every script error."""
import json, os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE+'/../test', HERE+'/../lib']
from pt import Play
LUAU = open(HERE+'/test.luau').read()
def main(want):
    copy = subprocess.check_output([HERE+'/../test/copy.sh', 'foes'], text=True).strip(); open(copy+'/scripts/foes_test.luau', 'w').write(LUAU)
    p = Play(copy); bad = 0; report = {}
    def ask(cmd, limit):
        t, n = time.time(), 0; p.say('foes '+cmd)
        while n < limit:
            r = p.step(300); n += 300; out = [l for l in r.get('log') or [] if 'FOES' in json.dumps(l)]
            for l in out: report.setdefault(cmd, []).append(l)
            if any('FOES done' in json.dumps(l) for l in out): break
        else: print(cmd, 'never ended')
        print(f'== {cmd}: {n} ticks in {time.time()-t:.0f} s', flush=True)
    try:
        for cmd in want or ['units', 'bosses', 'gods', 'probe', 'load']: ask(cmd, dict(units=9000, load=1500).get(cmd, 30000))
    finally: p.close()
if __name__ == '__main__': main(sys.argv[1:])
