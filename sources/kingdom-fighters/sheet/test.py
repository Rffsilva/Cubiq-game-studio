"""Self test of sheet, gear, loot, skillbook and quests on a copy of the game: test.py [NAME...] runs the named parts of test.luau (all when none)."""
import json, os, re, sys, subprocess, shutil
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'test'))
from pt import Play
from mcp import Mcp
import build, golden
KF = os.environ.get('KF', os.path.join(HERE, '../../../../kingdomfighters'))
ALL = 'classes levels golden chests odds smith wear book quests ground save pages'.split()
class Quiet(Play):
    """Prints only what the test says and what went wrong."""
    def log(s, r):
        for k in ('log', 'errors'):
            for l in (r.get(k) or []):
                l = str(l).replace('[sheet_test] ', '')
                if l.startswith('T '): print('  ', l[2:], flush=True)
                elif re.search(r'\b(sheet|gear|loot|skillbook|quests)(_\w+)?[.:]|/(sheet|gear|loot|skillbook|quests)\w*\.luau', l): print('  ', k, l[:900], flush=True)
def main(names):
    names = names or ALL
    copy = subprocess.check_output(['sh', os.path.join(HERE, '..', 'test', 'copy.sh'), 'sheet'], text=True).strip(); scripts = os.path.join(copy, 'scripts')
    shutil.copy(os.path.join(HERE, 'test.luau'), os.path.join(scripts, 'sheet_test.luau')); have = os.path.isdir(KF)
    calls = golden.write(KF, scripts) if have and 'golden' in names else 0; rolls = golden.write_chests(KF, scripts) if have and 'chests' in names else 0
    m = Mcp(copy); build.build(m); m.close(); t = Quiet(copy); t.step(60); MANY = dict(golden=range(1, calls+1, 40), chests=range(1, rolls+1, 50), odds=range(0, 2000, 125), smith=[4, 5, 7, 8, 10, 11, ''])
    for n in names:
        print('==', n, flush=True)
        for i in MANY.get(n, ['']): t.say(f'!{n} {i}'.strip(), 2 if n in MANY else 6)
        if n == 'save': t.step(200); t.say('!saved'); t.log(t.m.call('play_restart')); t.step(10); t.say('!saved')
        if n == 'pages': print(json.dumps(t.m.call('play_profile', dict(ticks=60)))[:3000])
        if n == 'ground': t.step(150)
    t.close()
if __name__ == '__main__': main(sys.argv[1:])
