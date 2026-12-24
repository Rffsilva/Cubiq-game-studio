"""The cast into the project: every Clay model, then every Kata clip.  python3 build.py PROJECT [names,comma]"""
import sys, os, glob; H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H+'/../lib')
from mcp import Mcp
m = Mcp(os.path.abspath(sys.argv[1])); only = sys.argv[2].split(',') if len(sys.argv) > 2 else None
for f in sorted(glob.glob(H+'/clay/*.clay')):
    n = os.path.basename(f)[:-5]
    if not only or n in only: m.call('model_write', dict(name=n, source=open(f).read(), overwrite=True)); print('model', n, flush=True)
for f in sorted(glob.glob(H+'/moves/*/*.kata')):
    rig, n = os.path.basename(os.path.dirname(f)), os.path.basename(f)[:-5]
    if not only or rig in only or f'{rig}/{n}' in only: m.call('motion_write', dict(name=n, rig=rig, source=open(f).read(), overwrite=True)); print('clip', rig, n, flush=True)
if not only or 'fly' in only:                                                                 # Kata knows no wings: two keys do
    beat = lambda s: [dict(t=0, rot=[s*40, 0, 0], ease='linear'), dict(t=.06, rot=[-s*28, 0, 0], ease='linear'), dict(t=.12, rot=[s*40, 0, 0])]
    m.call('clip_save', dict(rig='fly', name='fly', clip=dict(length=.12, looping=True, tracks=dict(wing_l=beat(1), wing_r=beat(-1))))); print('clip fly fly')
m.close()
