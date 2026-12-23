"""Plays the lands: test/copy.sh lands, build world and lands into /tmp/kf/lands, then python3 test.py. Prints ok or FAILED for each rule."""
import os, re, shutil, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'test'))
from pt import Play
G = '/tmp/kf/lands'
class Lands(Play):
    told = ''; bad = 0
    def log(s, r):
        for l in (r.get('log') or [])+(r.get('errors') or []):
            l = str(l)
            if ' -> ' in l: s.told = l.split(' -> ')[-1]
            elif '] lands' in l: print('  ', l[:500])
            elif 'claim ' in l: s.claimed = l
    def use(s, n=10): s.step(3, controls={'use': True}); s.step(n, controls={'use': False})
    def check(s, what, pattern): s.say('?'); ok = re.search(pattern, s.told); s.bad += not ok; print('ok    ' if ok else 'FAILED', what, '' if ok else s.told, flush=True)
if __name__ == '__main__':
    shutil.copy(HERE+'/lands_test.luau', G+'/scripts/'); f = G+'/scripts/main.luau'; t = open(f).read()
    if 'lands_test' not in t: open(f, 'w').write(t.replace('"hud", "ui"}', '"hud", "ui", "lands_test"}'))
    p = Lands(G); p.step(60); p.say('new', 20); p.say('go scrapmoor', 60); p.say('gold 100'); p.say('safe'); p.check('the outpost', r'^scrapmoor L1 at 599')
    p.say('camp 1 18', 60); p.check('a camp fills and sleeps', r'1:cook!? st2 [6-9]'); p.say('camp 1 7', 90); p.check('it wakes', r'1:cook!? st2 awake')
    p.say('safe'); p.say('kill 14', 200); p.say('kill 14', 200); p.check('it is cleared', r'1:cook!? st3.* READY'); p.say('chest 1', 12); p.use(); p.check('its chest opens', r'1:cook!? st3 awake \d+ taken')
    p.say('safe'); p.say('sky 4 28', 60); p.say('sky 4 8', 60); p.check('a patrol sees you', r'p4 st2 awake'); p.say('kill 30', 200); p.check('it breaks', r'p4 st3')
    p.say('at mast 2.4', 14); p.use(); p.say('at board 1.2', 14); [p.say(f'claim {i}') for i in (1, 2, 3)]
    p.say('safe'); p.say('camp 10 12', 70); p.check('a field boss wakes', r'10:snaggle st2 awake|10:snaggle st2'); p.say('kill 30', 220); p.check('it falls', r'10:snaggle st3.*READY')
    p.say('tp 593.6 1202.6', 24); p.use(20); p.check('its flame carries you', r'at 5[23]\d'); p.say('die', 170); p.check('you wake at the outpost', r'at 599\.\d .* 1277'); p.check('the chest left behind is gone', r'10:snaggle st3 \w* ?1 taken')
    [p.say('flag '+b) for b in ('fenwick', 'gutrot', 'mazka')]; p.say('at god_gate 3.4', 30); p.use(150); p.check('four flames open the arena', r'^hoard_arena .*skrabba st2')
    p.say('die', 200); p.check('the god gives another try', r'^hoard_arena .*skrabba st2'); [p.say('die', 200) for _ in range(3)]; p.check('then it stands', r'skrabba st3 0'); p.use(160); p.check('and can be called again', r'skrabba st2')
    for _ in range(6): p.say('safe'); p.say('kill 90', 170)
    p.check('the god falls', r'skrabba st3.*READY'); p.say('chest 1', 12); p.use(20); p.check('its chest opens', 'taken'); p.say('tp 600 1519', 20); p.use(90); p.check('the way back', r'^scrapmoor'); p.say('at gate -1', 20); p.use(90); p.check('home', '^not out')
    p.close(); print(p.bad, 'failed'); sys.exit(p.bad > 0)
