"""tests.py PROJECT WORK name..: these play tests one after another in the copy WORK (without the dev script, as players get it)"""
import sys,os,shutil,json; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))+'/../lib')
from mcp import Mcp
P,W=sys.argv[1:3]
for d in ('scripts','tests'): shutil.rmtree(f'{W}/{d}',ignore_errors=True); shutil.copytree(f'{P}/{d}',f'{W}/{d}')
if os.path.exists(f'{W}/scripts/dev.luau'): os.remove(f'{W}/scripts/dev.luau')
for r in os.listdir(f'{P}/assets/rigs'): shutil.copy(f'{P}/assets/rigs/{r}',f'{W}/assets/rigs/{r}')
m=Mcp(W)
for n in sys.argv[3:]:
    try: print(n,json.dumps(m.call('play_test_run',dict(names=[n])))[:900],flush=True)
    except Exception as e: print(n,'FAIL',str(e)[:900],flush=True)
m.close()
