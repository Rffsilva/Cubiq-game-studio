"""Every sound of the game from its Hum text:  python3 build.py PROJECT [names]"""
import sys, os, glob; H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H+'/../lib')
from mcp import Mcp
m = Mcp(os.path.abspath(sys.argv[1])); only = sys.argv[2].split(',') if len(sys.argv) > 2 else None
for f in sorted(glob.glob(H+'/hum/*.hum')):
    n = os.path.basename(f)[:-4]
    if only and n not in only: continue
    r = m.call('sound_write', dict(name=n, source=open(f).read(), overwrite=True), fail=True); v = str(r.get('verdict') or r)
    if '-v' in sys.argv or only or 'bad' in v.lower()[:40]: print(n, v[:420])
m.close()
