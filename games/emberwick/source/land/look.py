"""Pictures of a world: python3 look.py PROJECT WORLD OUT.jpg [light] "x,y,z>x,y,z" ...   (camera place > what it looks at).
light: night (the start of the game), late, dawn, day (to check form). Default night."""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
from mcp import Mcp
from PIL import Image
LIGHT = dict(
 night=dict(time=0, sun_heading=215, sun_height=38, sun_strength=2.6, sun_colour='#a9c8ee', ambient=2.7, ambient_colour='#6f8fb8', sky_colour='#0b1830', horizon_colour='#27415c', ground_colour='#3a4650', contrast=1.05, bloom=.5, saturation=1.08, exposure=1.15, vignette=.28, fog_m=330, fog_height=30, fog_base=0, glow=2.8),
 late=dict(time=0, sun_heading=205, sun_height=30, sun_strength=2.8, sun_colour='#b7c4ee', ambient=3.0, ambient_colour='#7f8fc4', sky_colour='#18244a', horizon_colour='#5a5f86', ground_colour='#46505c', contrast=1.05, bloom=.5, saturation=1.08, exposure=1.15, vignette=.28, fog_m=380, fog_height=30, fog_base=0, glow=2.6),
 dawn=dict(time=0, sun_heading=20, sun_height=9, sun_strength=3.4, sun_colour='#ffb27a', ambient=3.0, ambient_colour='#9f98c8', sky_colour='#4a5f9a', horizon_colour='#f0a27a', ground_colour='#5a5560', contrast=1.05, bloom=.55, saturation=1.1, exposure=1.1, vignette=.2, fog_m=600, fog_height=30, fog_base=0, glow=2),
 day=dict(time=13))
def main(project, world, out, shots, light='night', w=800, h=450, m=None):
    mine = m is None; m = m or Mcp(os.path.abspath(project)); m.call('world_open', dict(name=world)); m.call('lighting_set', LIGHT[light]); ims = []
    for s in shots:
        p, l = (list(map(float, q.split(','))) for q in s.split('>')); f = f'/tmp/look-{os.getpid()}.jpg'
        m.picture('render_view', dict(camera=dict(position=p, look_at=l), width=w, height=h, annotate=False), f); ims.append(Image.open(f).copy())
    n = 2 if len(ims) > 1 else 1; o = Image.new('RGB', (w*n, h*((len(ims)+n-1)//n)))
    for i, x in enumerate(ims): o.paste(x, (w*(i % n), h*(i//n)))
    o.save(out, quality=88); print(out)
    if mine: m.close()
if __name__ == '__main__':
    a = sys.argv[1:]; L = a[3] in LIGHT; main(a[0], a[1], a[2], a[4:] if L else a[3:], a[3] if L else 'night')
