"""python3 look.py PROJECT OUT.jpg rig[:clip[:side]] ... : rows of pictures of rigs (zoom=.. part=.. frames=.. as words)"""
import os, sys, io, base64; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
from mcp import Mcp
from PIL import Image
m = Mcp(sys.argv[1]); ims = []; k = {}
for a in sys.argv[3:]:
    if '=' in a: x, y = a.split('='); k[x] = y if x in ('part', 'view') else float(y) if x == 'zoom' else int(y); continue
    q = a.split(':'); g = dict(dict(name=q[0], frames=4, tile_width=300, tile_height=300), **k)
    if len(q) > 1 and q[1]: g['clip'] = q[1]
    if len(q) > 2: g['side'] = q[2]
    r = m.raw('rig_preview', g); p = [c for c in r['content'] if c['type'] == 'image']
    if not p: print(a, r['content'][0]['text'][:1500]); continue
    ims.append(Image.open(io.BytesIO(base64.b64decode(p[0]['data']))).convert('RGB'))
if ims:
    o = Image.new('RGB', (max(i.width for i in ims), sum(i.height for i in ims))); y = 0
    for i in ims: o.paste(i, (0, y)); y += i.height
    o.save(sys.argv[2], quality=88); print(o.size)
m.close()
