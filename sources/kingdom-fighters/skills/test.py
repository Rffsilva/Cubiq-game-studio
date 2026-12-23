"""Casts every Skill of every class at dummies in your own copy of the game and says what does nothing.
python3 test.py [class, all or gear] [part of a Skill's path] ; MORE=trace=true shows every blow, MORE=close=true stands all together with a dying enemy; needs a copy made by ../test/copy.sh (default /tmp/kf/skills)."""
import json, os, re, shutil, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE+'/../lib')
from mcp import Mcp
P = os.environ.get('KF_COPY', '/tmp/kf/skills')
def run(test, only='{}', most=20000, project=P):
    """Plays a copy whose only script is `test` until it says ALL DONE; gives its log lines."""
    assert os.path.realpath(project).startswith('/tmp/'), 'a copy, never the game itself'
    for f in os.listdir(HERE):
        if f.endswith('.luau'): shutil.copy(f'{HERE}/{f}', f'{project}/scripts/{f}')
    open(project+'/scripts/test_only.luau', 'w').write('return '+only+'\n')
    open(project+'/scripts/main.luau', 'w').write(f'local T = require("{test}")\ngame.on("tick", function(dt) T.tick(dt) end)\n')
    m, out, seen = Mcp(project), [], set()
    try:
        r = m.call('play_start', dict(bots=['ana']))
        for _ in range(most//100):
            for k in ('log', 'errors'):
                for l in r.get(k) or []:
                    t = l if isinstance(l, str) else l.get('text') or l.get('message') or json.dumps(l)
                    out.append(t)
            if any('ALL DONE' in t for t in out[-60:]): break
            r = m.call('play_step', dict(ticks=100))
    finally: m.close()
    return out
if __name__ == '__main__':
    only = ['gear=true'] if sys.argv[1:2] == ['gear'] else [f'class="{sys.argv[1]}"'] if len(sys.argv) > 1 and sys.argv[1] != 'all' else []
    if len(sys.argv) > 2: only.append(f'skill="{sys.argv[2]}"')
    if os.environ.get('MORE'): only.append(os.environ['MORE'])
    for t in run('test_cast', '{'+','.join(only)+'}'): print(t[:1500])
