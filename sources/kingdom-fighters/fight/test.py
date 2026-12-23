"""The fight's self test: python3 test.py [name ...] runs it in its own copy of the game (/tmp/kf/fight) without the other parts."""
import os, sys, subprocess, shutil
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE+'/../test')
P = subprocess.check_output([HERE+'/../test/copy.sh', 'fight'], text=True).strip()
shutil.copy(HERE+'/test_fight.luau', P+'/scripts/test_fight.luau')
main = open(HERE+'/../../../games/kingdom-fighters/scripts/main.luau').read()
i = main.index('local NAMES = {'); j = main.index('}', i)
open(P+'/scripts/main.luau', 'w').write(main[:i]+'local NAMES = {"look", "look_hero", "fight", "player", "test_fight"'+main[j:])
from pt import Play
bad, done, told = [], set(), set()
class T(Play):
    def log(s, r):
        for l in (r.get('log') or [])+(r.get('errors') or []):
            t = l if isinstance(l, str) else l.get('text') or l.get('message') or str(l)
            for w in ('PASS', 'FAIL', 'INFO', 'DONE'):
                if w+' ' in t: t = t[t.index(w+' '):]; break
            else: w = 'LOG '
            if w == 'DONE': done.add(t[5:].strip()); continue
            if w == 'LOG ' and ('look_hero' in t or 'not started in world' in t or 'joined' in t or 'script time is up' in t): continue
            if w == 'LOG ' and t in told: continue
            told.add(t)
            if w in ('FAIL', 'LOG '): bad.append(t)
            print(t[:400], flush=True)
    def run(s, name, most=9000):
        print('--', name, flush=True); done.clear(); s.say('t '+name)
        while name not in done and most > 0: s.step(30); most -= 30
        if name not in done: bad.append(name+' never ended'); print('FAIL', bad[-1])
if __name__ == '__main__':
    p = T(P); names = sys.argv[1:]
    try:
        p.step(10); p.run('setup')
        for n in names or ['combo', 'unique', 'dodge', 'rules', 'walls', 'more', 'shots', 'all', 'stress']:
            if n != 'keys': p.run(n)
        if not names or 'keys' in names:
            print('-- keys')
            for key in ('combo', 'unique', 'dodge', 'special1', 'special2', 'special3', 'super'):
                p.run('target'); p.run('watch'); p.step(3, controls={key: True}); p.step(40, controls={key: False}); p.run('tell')
            p.run('target'); p.step(20, move=[0, 1]); p.run('tell'); p.run('auto')
            p.run('target'); p.run('watch'); p.step(3, pointer=dict(phase='move', at=[200, 60, 204])); p.step(4, controls=dict(combo=True)); p.run('aimed')
    finally: p.close()
    print(len(bad), 'wrong'); sys.exit(1 if bad else 0)
