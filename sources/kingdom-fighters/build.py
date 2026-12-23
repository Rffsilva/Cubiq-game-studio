"""Builds every part into a project, one after the other: python3 build.py PROJECT [part ...]
Each part's build.py has build(m); m is an open engine (lib/mcp.py)."""
import importlib.util, os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE+'/lib')
from mcp import Mcp
ORDER = 'world heroes beasts1 beasts2 effects castle lands dungeon foes sheet modes ui sound'.split()
def main(project, parts):
    for p in parts or ORDER:
        f = f'{HERE}/{p}/build.py'
        if not os.path.exists(f): print(p, 'has nothing to build'); continue
        t = time.time(); sys.path.insert(0, os.path.dirname(f)); spec = importlib.util.spec_from_file_location('build_'+p, f); mod = importlib.util.module_from_spec(spec); sys.modules['build_'+p] = mod; spec.loader.exec_module(mod)
        m = Mcp(project)
        try: mod.build(m)
        finally: m.close(); sys.path.pop(0)
        print(f'{p}: done in {time.time()-t:.0f} s', flush=True)
if __name__ == '__main__':
    # a process for each part: several have modules of the same name
    project, parts = os.path.abspath(sys.argv[1]), sys.argv[2:] or ORDER
    if len(parts) == 1: main(project, parts)
    else:
        for p in parts: subprocess.run([sys.executable, os.path.abspath(__file__), project, p], check=True)
    if not sys.argv[2:] or {'heroes', 'beasts1', 'beasts2', 'foes', 'effects', 'modes'} & set(parts): import slim; slim.main(project)
