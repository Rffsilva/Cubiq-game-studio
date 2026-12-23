"""The ui part: icons into the project. The screens (screens.py) and the icon table are written straight into the game."""
import os, shutil, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import icons
def build(m, kf=os.environ.get('KF', '/home/user/kingdomfighters')):
    root = m.call('project_info')['root']
    tmp = os.path.join(root, 'imports_ui'); files, names = icons.make(kf, tmp)
    try:
        for f in files: r = m.call('prefab_import_vox', name='i', path=f, description='menu icon', separate=True, overwrite=True); print(os.path.basename(f), len(r.get('more', []))+1, r.get('notes'), flush=True)
    finally: shutil.rmtree(tmp)
if __name__ == '__main__':
    sys.path.insert(0, HERE+'/../lib'); from mcp import Mcp
    m = Mcp(sys.argv[1]); build(m); m.close()
