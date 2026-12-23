"""A small layout kit for the game's screens: ink and gold (art/style/kingdom.tres), places in pixels of a 1920 x 1080 screen."""
import os
INK, VOID, STONE_D, STONE, STONE_L = '#1A1418', '#120F16', '#221D27', '#29232E', '#38303F'
HEAD = '#BC9850'                           # section names: a gold that reads on ink
GOLD, GOLD_D, PALE, BONE, MUTED = '#E8B84A', '#8C6A2C', '#F6E3A8', '#ECDFC4', '#B3A894'
HEALTH, MANA, STAMINA = '#B8323A', '#4A7FD0', '#6F9A4A'
SMALL, BODY = 20, 22                       # nothing smaller than 20: 13 pixels on a 720 high screen
ANCHOR = {'top_left': (0, 0), 'top': (.5, 0), 'top_right': (1, 0), 'left': (0, .5), 'center': (.5, .5), 'right': (1, .5), 'bottom_left': (0, 1), 'bottom': (.5, 1), 'bottom_right': (1, 1)}
class Screen:
    """Elements are placed by their top left corner inside a frame (w x h) that hangs at an anchor of the screen, moved by (dx, dy)."""
    def __init__(s, name, about): s.name = name; s.about = about; s.el = []; s.frame('center', 1920, 1080)
    def frame(s, anchor, w, h, dx=0, dy=0): s.f = (anchor, w, h, dx, dy); return s
    def add(s, id, kind, x, y, w, h, **k):
        a, W, H, dx, dy = s.f; fx, fy = ANCHOR[a]
        e = dict(id=id, kind=kind, anchor=a, offset=[round(x+dx+fx*w-fx*W, 1), round(y+dy+fy*h-fy*H, 1)], size=[w, h])
        e.update({q: v for q, v in k.items() if v is not None}); s.el.append(e); return e
    def panel(s, id, x, y, w, h, bg, show=None, catch=None): s.add(id, 'panel', x, y, w, h, background=bg, show_if=show, catch_clicks=catch)
    def text(s, id, x, y, w, h, text, size=BODY, color=BONE, align='left', show=None, bg=None): s.add(id, 'text', x, y, w, h, text=text, font=size, color=color, align=None if align == 'center' else align, show_if=show, background=bg)
    def button(s, id, x, y, w, h, text='', size=BODY, color=BONE, bg=STONE, show=None): s.add(id, 'button', x, y, w, h, text=text, font=size, color=color, background=bg, show_if=show)
    def slot(s, id, x, y, w, h=None, value=None, bg=STONE, size=SMALL, click=True, show=None, text=None, color=PALE): s.add(id, 'slot', x, y, w, h or w, value=value or id, background=bg, font=size, click=click or None, show_if=show, text=text, color=color)
    def icon(s, id, x, y, w, name, show=None): s.add(id, 'icon', x, y, w, w, text=name, show_if=show)
    def bar(s, id, x, y, w, h, value, max='100', color=GOLD, bg='#0D0A10D0', text=None, size=SMALL, show=None): s.add(id, 'bar', x, y, w, h, value=value, max=max, color=color, background=bg, text=text, font=size, show_if=show)
    def toml(s):
        def v(x):
            if isinstance(x, bool): return 'true' if x else 'false'
            if isinstance(x, str): return '"'+x.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n')+'"'
            if isinstance(x, list): return '['+', '.join(repr(float(q)) for q in x)+']'
            return repr(float(x))
        assert len(s.el) <= 400, f'{s.name}: {len(s.el)} elements'
        ids = [e['id'] for e in s.el]; assert len(set(ids)) == len(ids), f'{s.name}: ids twice {[i for i in ids if ids.count(i) > 1][:5]}'
        return f'description = {v(s.about)}\n\n'+'\n'.join('[[elements]]\n'+''.join(f'{k} = {v(x)}\n' for k, x in e.items()) for e in s.el)
    def save(s, folder): open(f'{folder}/{s.name}.toml', 'w').write(s.toml())
