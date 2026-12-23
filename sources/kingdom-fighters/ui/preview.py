"""Draws a screen as the game's window does (voxel-app/src/editor/screens.rs): its real font, line breaks and pictures; and says what does not fit.
picture(name, values, out, size) -> list of problems. Needs the fonts of egui (EGUI_FONTS) from a cargo checkout."""
import functools, glob, os, tomllib
from PIL import Image, ImageDraw, ImageFont
import icons
from kit import ANCHOR
HERE = os.path.dirname(os.path.abspath(__file__)); UI = HERE+'/../../../games/kingdom-fighters/assets/ui/'
FONTS = os.environ.get('EGUI_FONTS') or glob.glob(os.path.expanduser('~/.cargo/registry/src/*/epaint_default_fonts*/fonts'))[0]
KF = os.environ.get('KF', '')
def col(c):
    if not c or c[0] != '#': return None
    return tuple(int(c[i:i+2], 16) for i in range(1, len(c), 2))+((255,) if len(c) == 7 else ())
@functools.cache
def faces(px): return [ImageFont.truetype(f'{FONTS}/{f}.ttf', px) for f in ('Ubuntu-Light', 'NotoEmoji-Regular', 'emoji-icon-font')]
@functools.cache
def has(ch, k):                            # a letter the font lacks draws like one no font has
    f = faces(24)[k]; return ch == ' ' or bytes(f.getmask(ch)) != bytes(f.getmask('\uffff'))
def face(ch, px): return next((faces(px)[k] for k in range(3) if has(ch, k)), None)
def width(t, px): return sum((face(c, px) or faces(px)[0]).getlength(c) for c in t)
def wrap(t, px, w):
    out = []
    for line in t.split('\n'):
        cur = ''
        for word in line.split(' '):
            nxt = word if not cur else cur+' '+word
            if cur and width(nxt, px) > w: out.append(cur); cur = word
            else: cur = nxt
        out.append(cur)
    return out
@functools.cache
def pics():
    d = '/tmp/kf-icon-png'
    if not os.path.isdir(d):
        os.makedirs(d)
        for n, im in icons.wanted(KF).items(): im.crop(im.getchannel('A').getbbox() or (0, 0, 1, 1)).save(f'{d}/i_{n}.png')
    return d
@functools.cache
def pic(n, px):
    f = f'{pics()}/{n}.png'
    if not os.path.exists(f): return None
    im = Image.open(f); k = px*.94/max(im.size); im = im.resize((max(1, int(im.width*k)), max(1, int(im.height*k)))); o = Image.new('RGBA', (px, px)); o.paste(im, ((px-im.width)//2, (px-im.height)//2)); return o
def fill(t, v):
    import re
    def f(m):
        x = v.get(m[1]); return '' if x is None else (str(int(x)) if isinstance(x, float) and x == int(x) else f'{x:.2f}'.rstrip('0').rstrip('.') if isinstance(x, float) else str(x))
    return re.sub(r'\{([^{}]*)\}', f, t)
def num(s, v):
    try: return float(s)
    except ValueError: x = v.get(s); return float(x) if isinstance(x, (int, float)) else None
def picture(name, v, out=None, size=(1920, 1080), back=(70, 84, 62)):
    lay = tomllib.load(open(f'{UI}{name}.toml', 'rb')); W, H = size; k = H/1080; im = back.convert('RGB').resize(size) if isinstance(back, Image.Image) else Image.new('RGB', size, back); bad = []; clicks = []
    def rect(r, c, rad=0):
        if not c or c[3] == 0: return
        o = Image.new('RGBA', (max(1, round(r[2])), max(1, round(r[3]))), (0, 0, 0, 0)); ImageDraw.Draw(o).rounded_rectangle([0, 0, o.width-1, o.height-1], rad, fill=c); im.paste(o, (round(r[0]), round(r[1])), o)
    for e in lay['elements']:
        s = v.get(e.get('show_if', '')) if e.get('show_if') else True
        if s in (None, 0, '', False, 'false'): continue
        fx, fy = ANCHOR[e['anchor']]; w, h = e['size'][0]*k, e['size'][1]*k; r = (fx*W+e['offset'][0]*k-fx*w, fy*H+e['offset'][1]*k-fy*h, w, h)
        cv = lambda c: col(fill(c, v)) if c and c[0] == '{' else col(c)
        bg = cv(e.get('background')); fg = cv(e.get('color', '#FFFFFF')) or (255,)*4; kind = e['kind']; t = fill(e.get('text', ''), v); rd = lambda q: min(10, h*q)
        if e['id'] not in ('shade', 'fade') and (r[0] < -1 or r[1] < -1 or r[0]+w > W+1 or r[1]+h > H+1): bad.append(f"{e['id']} leaves the screen")
        if kind == 'panel': rect(r, bg, rd(.04)); continue
        if kind == 'bar':
            rect(r, bg or (0, 0, 0, 150), rd(.2)); m = num(e.get('max', '100'), v) or 100; f = max(0, min(1, (num(e['value'], v) or 0)/m)); f*w > .5 and rect((r[0], r[1], w*f, h), fg, rd(.2)); fg = (255,)*4
        if kind == 'button': rect(r, bg or (43, 93, 140, 230), rd(.2)); ImageDraw.Draw(im).rounded_rectangle([r[0], r[1], r[0]+w-1, r[1]+h-1], rd(.2), outline=(150, 145, 150)); clicks.append((e['id'], r))
        if kind == 'text': rect(r, bg, rd(.1))
        if kind in ('slot', 'icon'):
            it = v.get(e['value']) if kind == 'slot' else dict(icon=t); it = dict(icon=it) if isinstance(it, str) else it or {}
            if kind == 'slot': rect(r, bg)
            if e.get('click'): clicks.append((e['id'], r))
            q = it.get('icon'); px = int(min(w, h)*(.8 if kind == 'slot' else 1))
            if q:
                p = pic(q, px)
                if p is None:
                    if not q.startswith(('w_', 'hero', 'ld_map')): bad.append(f"{e['id']}: no picture {q}")
                else:
                    if it.get('dim'): p = p.copy(); p.putalpha(p.getchannel('A').point(lambda a: a*80//255))
                    im.paste(p, (round(r[0]+(w-px)/2), round(r[1]+(h-px)/2)), p)
            c = it.get('count')
            if c and c > 1: d = ImageDraw.Draw(im); d.text((r[0]+w*.93, r[1]+h*.99), str(int(c)), (255,)*3, font=faces(max(6, int(e['font']*k)))[0], anchor='rd')
            if q or kind == 'icon': continue
        if t:
            px = e.get('font', 32)*k; f = max(5, round(px)); ls = wrap(t, f, w-4); lh = px*1.17; y = r[1]+h/2-lh*len(ls)/2; al = e.get('align', 'center'); d = ImageDraw.Draw(im)
            if lh*len(ls) > h+4*k: bad.append(f"{e['id']}: {len(ls)} lines are too high: {t[:60]!r}")
            for l in ls:
                lw = width(l, f)
                if lw > w: bad.append(f"{e['id']}: too wide: {l[:60]!r}")
                x = r[0]+2 if al == 'left' else r[0]+w-2-lw if al == 'right' else r[0]+(w-lw)/2
                for ch in l:
                    fc = face(ch, f)
                    if not fc: bad.append(f"{e['id']}: no letter {ch!r}"); continue
                    d.text((x+1, y+1), ch, (0, 0, 0), font=fc); d.text((x, y), ch, fg[:3], font=fc); x += fc.getlength(ch)
                y += lh
    for i, (a, p) in enumerate(clicks):
        for b, q in clicks[i+1:]:
            if p[0] < q[0]+q[2] and q[0] < p[0]+p[2] and p[1] < q[1]+q[3] and q[1] < p[1]+p[3] and not b.startswith(a): bad.append(f'{a} and {b} overlap')
    if out: im.save(out, quality=88)
    return bad
