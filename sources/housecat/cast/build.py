"""The cast into the project: every Clay model, then every Kata clip.  python3 build.py PROJECT [names,comma]"""
import sys, os, glob, tomllib; H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H+'/../lib')
from mcp import Mcp
m = Mcp(os.path.abspath(sys.argv[1])); only = sys.argv[2].split(',') if len(sys.argv) > 2 else None
if not only: m.call('project_look', dict(look='smooth'))   # one skin that bends at the joints, instead of voxel parts
for f in sorted(glob.glob(H+'/clay/*.clay')):
    n = os.path.basename(f)[:-5]
    if not only or n in only: m.call('model_write', dict(name=n, source=open(f).read(), overwrite=True)); print('model', n, flush=True)
for f in sorted(glob.glob(H+'/moves/*/*.kata')):
    rig, n = os.path.basename(os.path.dirname(f)), os.path.basename(f)[:-5]
    if not only or rig in only or f'{rig}/{n}' in only: m.call('motion_write', dict(name=n, rig=rig, source=open(f).read(), overwrite=True)); print('clip', rig, n, flush=True)
beat = lambda a, n: [dict(t=0, rot=[a*40, 0, 0], ease='linear'), dict(t=n/2, rot=[-a*28, 0, 0], ease='linear'), dict(t=n, rot=[a*40, 0, 0])]
for rig in ('fly', 'wasp'):                                                                   # Kata knows no wings: two keys do
    for n, name in ((.12, 'fly'), (.48, 'fly_slow')):                                         # _slow: how it looks to a cat that focuses
        if not only or rig in only: m.call('clip_save', dict(rig=rig, name=name, clip=dict(length=n, looping=True, tracks=dict(wing_l=beat(1, n), wing_r=beat(-1, n))))); print('clip', rig, name)
import lie
for n, c in lie.CLIPS.items():
    if not only or 'cat' in only or f'cat/{n}' in only: m.call('clip_save', dict(rig='cat', name=n, clip=c)); print('clip cat', n)
if not only or 'him' in only or 'him/walk' in only:
    c = tomllib.load(open(os.path.join(sys.argv[1], 'assets/rigs/him.toml'), 'rb'))['clips']['walk']; c['length'] *= 4
    for keys in c['tracks'].values():
        for k in keys: k['t'] *= 4
    m.call('clip_save', dict(rig='him', name='walk_slow', clip=dict(length=c['length'], looping=True, tracks=c['tracks']))); print('clip him walk_slow')
m.close()
import shrink; shrink.run(sys.argv[1], only and [n.split('/')[0] for n in only])
