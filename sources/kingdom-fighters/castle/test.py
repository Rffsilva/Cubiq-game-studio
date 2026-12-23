"""The castle's self test in a copy of the game (/tmp/kf/castle, made with ../test/copy.sh castle and painted with build.py).
  python3 test.py [part ...]    parts: rules save pages stops ways opens work reload pictures"""
import os, sys, subprocess, shutil
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE+'/../test')
P = subprocess.check_output(['sh', HERE+'/../test/copy.sh', 'castle'], text=True).strip(); GAME = HERE+'/../../../games/kingdom-fighters'
shutil.copy(HERE+'/test_castle.luau', P+'/scripts/test_castle.luau')
main = open(GAME+'/scripts/main.luau').read(); open(P+'/scripts/main.luau', 'w').write(main.replace('"castle", "dungeon"', '"castle", "test_castle", "dungeon"'))
if not os.path.exists(P+'/assets/prefabs/cs_keep_0.toml'): subprocess.check_call([sys.executable, HERE+'/build.py', P])
from pt import Play
bad, done, told = [], set(), set()
class T(Play):
    def log(s, r):
        for l in (r.get('log') or [])+(r.get('errors') or []):
            t = l if isinstance(l, str) else l.get('text') or l.get('message') or str(l)
            w = next((w for w in ('PASS', 'FAIL', 'INFO', 'DONE') if w+' ' in t), 'LOG')
            if w != 'LOG': t = t[t.index(w+' '):]
            if w == 'DONE': done.add(t[5:].strip()); continue
            if t in told and w == 'LOG': continue
            told.add(t); print(t[:300], flush=True)
            if w == 'FAIL': bad.append(t)
    def run(s, name, *a, most=3000):
        done.clear(); s.say(' '.join(['t', name, *map(str, a)]))
        while name not in done and most > 0: s.step(30); most -= 30
        if name not in done: bad.append(name+' never ended'); print('FAIL', bad[-1])
if __name__ == '__main__':
    parts = sys.argv[1:] or ['rules', 'save', 'pages', 'stops', 'ways', 'opens', 'work', 'reload']; p = T(P)
    try:
        p.step(60); p.run('home'); p.step(40); p.run('at')
        for n in parts:
            print('--', n, flush=True)
            if n == 'work':                                                     # press in the bright part of three strokes, then walk away
                p.run('spot', 'work_farm'); p.step(20); p.run('at'); p.step(2, controls=dict(use=True)); p.step(1, controls=dict(use=False))
                for _ in range(3): p.step(43); p.step(2, controls=dict(use=True)); p.step(15, controls=dict(use=False))
                p.view('/tmp/kf_work.jpg', 640, 360); st = p.state(); print('INFO', {k: st[k] for k in st if 'ms' in k or 'script' in k or 'perf' in k}); p.step(20, move=[0, 1]); p.step(30); p.run('xp')
            elif n == 'reload':                                                 # quit and start again: the Kingdom and the trades are still there
                p.run('rich'); p.step(400); p.run('xp'); p.log(p.m.call('play_restart', {})); p.step(60); p.run('home'); p.step(30); p.run('xp'); p.run('kept')
            elif n == 'pictures':
                p.run('rich'); p.step(150)
                for i, a in enumerate(('0 13', '0 -20', '-31 -20', '-20 9', '30 9', '38 -14', '0 30', '-75 3')): p.run('go', *a.split()); p.step(25); p.view(None, 640, 360)
                p.sheet('/tmp/kf_play.jpg', 2)
            else: p.run(n)
    finally: p.close()
    print(len(bad), 'wrong'); sys.exit(1 if bad else 0)
