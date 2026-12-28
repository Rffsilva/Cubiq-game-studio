"""The fight into the project: its two bodies, their movements, its looks and what is painted behind it.
  python3 build.py PROJECT [clips,looks,flares,models]"""
import sys, os, json, glob; H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.environ.get('LIB', H+'/../lib'))
from mcp import Mcp
FLARES = dict(
 fight_ember='''flare fight_ember "the room is gone: a wall of fire behind the two of them, as long as it runs"
loop 1.2
drawn 12
color main #2a060d
color core #57101a
color edge #120208
color red #c81e12
color orange #ec7a14
color yellow #f6cf2c
color pale #fff3b8
at 0 backdrop of=burst life=1.2 rough=0.6 points=40 flow=1
at 0-1.2 star rate=8 life=0.24 size=6.4..7.2 points=19 width=0.62 rough=1 core=red color=red edge=red behind=2.6
at 0-1.2 star rate=8 life=0.24 size=4.6..5.3 points=17 width=0.6 rough=1 core=orange color=orange edge=orange behind=2.5
at 0-1.2 star rate=8 life=0.24 size=3..3.6 points=15 width=0.5 rough=1 core=yellow color=yellow edge=yellow behind=2.4
at 0-1.2 star rate=8 life=0.24 size=1.1..1.5 points=9 width=0.6 rough=1 core=pale color=pale edge=pale behind=2.3
at 0-1.2 spark rate=16 within=body area=4 dir=up speed=1..4 life=0.5..0.9 size=0.03..0.06 stretch=5 core=yellow color=yellow edge=yellow
''',
 fight_leap='''flare fight_leap "the cat is gone: a few drawn strokes where it stood"
color main #fff3b8
color core #fff3b8
color edge #f6cf2c
at 0 spark count=7 on=body area=0.9 pos=0.2,0.5,0 dir=up spread=25 speed=5..9 drag=6 life=0.12..0.25 size=0.03..0.06 stretch=14 eaten=0>1 follow=no
at 0 smoke count=4 points=4 on=body dir=out speed=1.5..3 drag=5 life=0.25..0.4 size=0.2..0.4 color=#c81e12 edge=#57101a core=#c81e12 eaten=0>1 follow=no
''',
 fight_ink='''flare fight_ink "ink: black strokes from the blow over white paper"
loop 2
color main #ffffff
color core #ffffff
color edge #0a0a10
at 0 backdrop of=burst life=2 rough=1 points=60
''',
 fight_ink_white='''flare fight_ink_white "ink turned over: white strokes over black"
loop 2
color main #0a0a10
color core #0a0a10
color edge #ffffff
at 0 backdrop of=burst life=2 rough=1 points=60
''',
 fight_sparks='''flare fight_sparks "splinters and sparks off a claw that lands"
color main #ffd34a
color core #ffffff
color edge #b32a12
at 0 gleam size=0.4>2.2 life=0.12 color=core
at 0 shard count=14 dir=ahead spread=70 speed=5..11 life=0.25..0.5 size=0.08..0.2 color=main edge=edge
at 0 spark count=14 dir=ahead spread=60 speed=10..20 life=0.12..0.28 size=0.09>0.02 stretch=12
''')
EMBER = dict(figure_light='toon', toon_tones=3, toon_shadow='#a8361c', outline_width=3, outline_colour='#1c0508', line_swell=1.5, rim_colour='#ffb52e', sun_strength=1.2, ambient=1.5, exposure=.85, bloom=.35, vignette=0, saturation=1.15, contrast=1.08, warmth=.1, fog_m=100000, contact_shadow=0)
LOOKS = dict(ember=EMBER, ink=dict(EMBER, ink='ink', ink_keep='#eb7a20', bloom=0), ink_white=dict(EMBER, ink='inverted', ink_keep='#e83a20', bloom=0))
if __name__ == '__main__':
    m = Mcp(os.path.abspath(sys.argv[1])); what = sys.argv[2].split(',') if len(sys.argv) > 2 else ['models', 'clips', 'looks', 'flares']
    if 'models' in what:
        for f in sorted(glob.glob(H+'/clay/*.clay')+glob.glob(H+'/../house/clay/*.clay')): print(str(m.call('model_write', dict(name=os.path.basename(f)[:-5], source=open(f).read(), overwrite=True)))[:120], flush=True)
    if 'clips' in what:
        for rig, cs in [*json.load(open(H+'/clips.json')).items(), *json.load(open(H+'/touch.json')).items()]:
            for n, c in cs.items(): m.call('clip_save', dict(rig=rig, name=n, clip=c))
            print('clips', rig, list(cs))
    if 'looks' in what:
        for n, l in LOOKS.items(): print(str(m.call('look_save', dict(name=n, look=l)))[:200])
    if 'flares' in what:
        for n, t in FLARES.items(): print(str(m.call('flare_write', dict(name=n, source=t, overwrite=True)))[:300])
    m.close()
