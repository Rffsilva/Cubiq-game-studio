"""python3 look.py PROJECT OUT names... : pictures of drafts, nothing saved (one front view each)."""
import sys, os; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..', 'lib')]
from mcp import Mcp
import goblins, skeletons, orcs, json, io, base64, time
from PIL import Image
if __name__ == '__main__':
    m = Mcp(sys.argv[1]); ims = []; every = [f() for g in (goblins, skeletons, orcs) for f in g.FIGS]
    for f in every:
        if sys.argv[3:] and not any(f.name.startswith(x) for x in sys.argv[3:]): continue
        t = time.time()
        try: r = m.raw('model_look', dict(source=f.text(), yaw=[25], pitch=30, letters=False, parts=False))
        except Exception as e: print(f.name, e); continue
        im = [c for c in r['content'] if c['type'] == 'image']
        if not im: print(f.name, r['content'][0]['text'][:500]); continue
        ims.append(Image.open(io.BytesIO(base64.b64decode(im[0]['data']))).convert('RGB').resize((380, 380))); rep = (r.get('structuredContent') or {}).get('report', ''); print(f.name, round(time.time()-t, 1), [l for l in rep.split('\n') if any(w in l for w in ('WRONG', 'floating', 'unknown', 'size'))][:4])
    c = min(4, len(ims)); o = Image.new('RGB', (380*c, 380*(-(-len(ims)//c))))
    for i, x in enumerate(ims): o.paste(x, (i % c*380, i//c*380))
    o.save(sys.argv[2], quality=85); m.close()
