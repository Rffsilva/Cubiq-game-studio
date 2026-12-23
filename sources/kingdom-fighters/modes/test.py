"""Every mode from start to finish at speed, in a copy of the game: python3 test.py [survivor|battle|duel|training|tutorial ...] (default: all).
A bot that never dies picks the first card, fights what is near and answers the result; test.luau says every five seconds how it goes
and what the scripts cost. Pictures go to /tmp/kf/modes_<mode>.jpg; add "build" to paint the fields into the copy first."""
import json, os, re, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE+'/../test', HERE+'/../lib', HERE]
from pt import Play
class T(Play):
    def log(s, r):
        for k in ('log', 'errors'):
            for l in r.get(k) or []:
                t = l if isinstance(l, str) else json.dumps(l); s.all.append(t); print('  ', t[:420], flush=True)
    def do(s, text, n=3): s.all = []; s.say('modes '+text); return s.step(n)
    # Steps until a line of the test says `want`; False when it never does.
    def till(s, want, limit, each=150):
        for _ in range(0, limit, each):
            s.all = []; s.step(each)
            if any(re.search(want, l) for l in s.all): return True
        print('NEVER:', want); return False
def survivor(p):
    p.do('bot'); p.do('survivor 1'); p.step(450); p.view('/tmp/kf/modes_survivor_1.jpg', 640, 360)
    p.do('home', 60); p.do('strong 3000'); p.do('survivor 1 960'); p.step(900); p.view('/tmp/kf/modes_survivor_2.jpg', 640, 360)      # act 5, the full horde
    p.do('home', 60); p.do('survivor 20'); p.do('strong 3000'); p.till(r't 2[0-9]:', 9000); ok = any(p.do('slay', 900) and any('over won' in l for l in p.all) for _ in range(4)); p.step(120); p.view('/tmp/kf/modes_survivor_3.jpg', 640, 360); p.do('answer leave', 60); return ok
def battle(p):
    ok = True; p.do('bot')
    for i, (mode, threat) in enumerate((('defend', 1), ('attack', 2), ('outpost', 3))):
        p.do(f'battle 1 {mode} {threat}'); p.step(300 if mode == 'attack' else 1000); p.do('order 1'); p.view(f'/tmp/kf/modes_battle_{i+1}.jpg', 640, 360); p.do('home', 60)
        p.do(f'battle 6 {mode} {threat}'); p.step(40); p.do('strong 3000'); p.do('order 1'); ok = p.till(r'over (won|lost)', 15000) and ok; p.step(120); p.do('answer leave', 60)
    return ok
def duel(p):
    p.do('bot'); p.do('duel 2 10'); p.step(150); p.view('/tmp/kf/modes_duel.jpg', 640, 360); ok = p.till(r'\| done round', 9000); p.step(60); p.do('answer again'); ok = p.till(r'\| done round', 9000) and ok; p.do('answer leave', 60); return ok
def training(p):
    p.do('bot'); p.do('training'); p.step(200); p.view('/tmp/kf/modes_training.jpg', 640, 360)
    for key, n in (('unit', 1), ('unit', 1), ('race', 1), ('behaves', 2), ('level', 9), ('unit', 3), ('gauge', 2), ('fighter_own', 3)): p.do(f'tset {key} {n}', 150)
    p.view('/tmp/kf/modes_training_2.jpg', 640, 360); p.do('home', 60); return True
def tutorial(p):
    p.do('bot off'); p.do('demos 1'); p.step(60); p.view('/tmp/kf/modes_tutorial.jpg', 640, 360); ok = p.till(r'demos \d+ of \d+', 30000); p.do('home', 60); return ok
MODES = dict(survivor=survivor, battle=battle, duel=duel, training=training, tutorial=tutorial)
def main(want):
    copy = subprocess.check_output([HERE+'/../test/copy.sh', 'modes'], text=True).strip(); open(copy+'/scripts/modes_test.luau', 'w').write(open(HERE+'/test.luau').read())
    if 'build' in want: want.remove('build'); subprocess.check_call([sys.executable, HERE+'/build.py', copy])
    T.all = []; p = T(copy); told = {}
    try:
        for name in want or list(MODES): t = time.time(); told[name] = MODES[name](p); print(f'== {name}: {"ok" if told[name] else "FAILED"} in {time.time()-t:.0f} s', flush=True)
    finally: p.close()
    print(told); sys.exit(0 if all(told.values()) else 1)
if __name__ == '__main__': main(sys.argv[1:])
