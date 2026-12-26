"""home.py PROJECT: the voxel bowls and bin out of the world (they are models now), and the storybook light"""
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))+'/../lib')
from mcp import Mcp
m=Mcp(sys.argv[1])
def T(n,a):
    try: print(n,str(m.call(n,a))[:300])
    except Exception as e: print(n,'FAIL',str(e)[:600])
T('edit',dict(ops=[dict(op='carve',shape=dict(kind='box',min=[45.9,.02,18.05],max=[52.4,3.2,20.9]))],label='bowls and bin are models'))
T('lighting_set',dict(sun_height=44,sun_heading=0,fog_m=100000,vignette=0,room_light=1,wind=0,fog_sun=0,sun_strength=1.1,ambient=2.2,exposure=1.55,bloom=.35,saturation=1,contrast=.95,warmth=.12,figure_light='toon',contact_shadow=.5))
T('rig_clip_write' if 0 else 'world_save',{})
m.close()
