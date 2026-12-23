"""Play test helper: start, act, look."""
import os, sys, json, io, base64, math; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
from mcp import Mcp
from PIL import Image
class Play:
    def __init__(s, project, bot='ana', world='kingdom', quiet=False):
        s.m = Mcp(project); s.bot = bot; s.ims = []; s.quiet = quiet; s.pos = [0, 0, 0]; s.m.call('world_open', name=world); r = s.m.call('play_start', dict(bots=[bot])); s.log(r)
    def log(s, r):
        for k in ('log', 'errors'):
            for l in (r.get(k) or []): print('  ', k, json.dumps(l)[:600], flush=True)
    def step(s, n, until=None, **inp):
        a = dict(ticks=n, inputs=[dict(bot=s.bot, **inp)] if inp else [])
        if until: a['until'] = until
        r = s.m.call('play_step', a); s.log(r); s.r = r; b = (r.get('bots') or [{}])[0]; s.pos = b.get('pos') or s.pos; return r
    def say(s, t, n=2): return s.step(n, chat=t)
    def state(s): return s.m.call('play_state')
    def view(s, out=None, w=960, h=540, cam=None, marks=False):
        a = dict(width=w, height=h, mark_entities=marks); a.update(dict(camera=cam) if cam else dict(bot=s.bot)); r = s.m.raw('play_view', a); im = [c for c in r['content'] if c['type'] == 'image']
        if not im: print('view:', r['content'][0].get('text', '')[:400]); return
        i = Image.open(io.BytesIO(base64.b64decode(im[0]['data']))).convert('RGB')
        if out: i.save(out, quality=88)
        else: s.ims.append(i)
        return i
    def sheet(s, out, cols=3):
        w, h = s.ims[0].size; o = Image.new('RGB', (w*cols, h*math.ceil(len(s.ims)/cols)))
        for i, x in enumerate(s.ims): o.paste(x, (w*(i % cols), h*(i//cols)))
        o.save(out, quality=85); s.ims = []
    def close(s): s.m.close()
