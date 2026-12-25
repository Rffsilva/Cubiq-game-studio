"""The game's screens, hud and menu, as assets/ui/*.toml:  python3 build.py PROJECT"""
import sys, os, json
OUT = sys.argv[1]+'/assets/ui'; os.makedirs(OUT, exist_ok=True)
INK, CREAM, GOLD, SOFT, RED = '#2B2030E0', '#F4E9D0', '#FFC27A', '#CDBFAE', '#E8895A'
def save(name, what, els, preview):
    q = lambda v: json.dumps(v, ensure_ascii=False)
    t = f'description = {q(what)}\n'
    for e in els: t += '\n[[elements]]\n'+''.join(f'{k} = {q(v)}\n' for k, v in e.items() if v is not None)
    t += '\n[preview]\n'+''.join(f'{k} = {q(v)}\n' for k, v in preview.items()); open(f'{OUT}/{name}.toml', 'w').write(t)
def el(id, kind, anchor, x, y, w, h, **k): return dict(id=id, kind=kind, anchor=anchor, offset=[float(x), float(y)], size=[float(w), float(h)], **k)
text = lambda id, a, x, y, w, h, t, font=24., **k: el(id, 'text', a, x, y, w, h, text=t, font=float(font), color=k.pop('color', CREAM), **k)
hud = [
    el('list', 'panel', 'top_left', 28, 28, 470, 176, background='#2B2030B8', show_if='list_on', catch_clicks=False),
    text('day_t', 'top_left', 48, 40, 180, 30, '{day}', 26, color=GOLD, align='left', show_if='list_on'),
    text('clock_t', 'top_left', 376, 40, 104, 30, '{clock}', 24, color=SOFT, align='right', show_if='list_on')]
for i in (1, 2, 3): hud += [text(f'list{i}', 'top_left', 72, 46+i*36, 410, 30, '{t%d}' % i, 26, color='{t%dc}' % i, align='left', show_if='list_on'),
                            el(f'dot{i}', 'panel', 'top_left', 50, 54+i*36, 12, 12, background='{t%dc}' % i, show_if='list_on', catch_clicks=False)]
hud += [
    el('bars', 'panel', 'bottom_left', 28, -28, 440, 122, background='#2B2030B8', show_if='hud_on', catch_clicks=False),
    text('health_t', 'bottom_left', 48, -112, 100, 28, 'Health', 26, color=CREAM, align='left', show_if='hud_on'),
    el('health_b', 'bar', 'bottom_left', 148, -112, 300, 24, color='{health_c}', background='#120C12C0', value='health', max='100', show_if='hud_on'),
    text('food_t', 'bottom_left', 48, -76, 100, 28, 'Food', 26, color=CREAM, align='left', show_if='hud_on'),
    el('food_b', 'bar', 'bottom_left', 148, -76, 300, 24, color='{food_c}', background='#120C12C0', value='food', max='100', show_if='hud_on'),
    text('state_t', 'bottom_left', 48, -38, 400, 28, '{state}', 26, color=GOLD, align='left', show_if='state'),
    el('prompt_p', 'panel', 'bottom', 0, -64, 470, 50, background='#2B2030B8', show_if='prompt', catch_clicks=False),
    el('prompt_k', 'panel', 'bottom', -204, -70, 38, 38, background=GOLD, show_if='prompt', catch_clicks=False),
    text('prompt_e', 'bottom', -204, -72, 38, 34, 'E', 26, color='#2B2030', show_if='prompt'),
    text('prompt_t', 'bottom', 22, -72, 400, 34, '{prompt}', 26, show_if='prompt'),
    el('note_p', 'panel', 'bottom', 0, -148, 1100, 54, background='#2B2030B8', show_if='note', catch_clicks=False),
    text('note_t', 'bottom', 0, -156, 1080, 36, '{note}', 26, color=CREAM, show_if='note'),
    el('cue_p', 'panel', 'bottom', 0, -218, 560, 84, background='#120610D8', show_if='cue', catch_clicks=False),
    text('cue_t', 'bottom', 0, -232, 540, 60, '{cue}', 44, color='#FFD34A', show_if='cue'),
    el('dark_p', 'panel', 'center', 0, 0, 4000, 1200, background='{dark}', show_if='dark', catch_clicks=False),
    text('dark_t', 'center', 0, 0, 900, 80, '{asleep}', 60, color=GOLD, show_if='asleep')]
save('hud', 'Housecat: today, health and food, what E does, notes', hud, dict(hud_on='1', list_on='1', day='Day 1', clock='08:20', t1='Eat from your bowl', t2='Settle in a patch of sun', t3='Catch flies  1/3', t1c='#A9D18E', t2c=CREAM, t3c=CREAM,
     health=82, food=48, health_c='#E0574F', food_c='#F2A93B', prompt='Settle in the sun', note='He is up, and there is the sound of a bowl in the kitchen, past the hall.', state='Warm in the sun'))
m = [el('shade', 'panel', 'center', 0, 0, 4000, 1080, background='#1A101880'), el('edge', 'panel', 'center', 0, 0, 1210, 660, background='#FFC27A66'), el('panel', 'panel', 'center', 0, 0, 1200, 650, background='#2B2030F6'),
     text('title', 'center', 0, -262, 1000, 60, 'HOUSECAT', 48, color=GOLD)]
for i, (id, t, bg) in enumerate((('close', 'Back to being a cat', '#8A5A3CE6'), ('music', '{m_music}', '#4B4560E6'), ('quit', 'Save and quit', '#5A2A34E6'))):
    m += [el(id, 'button', 'center', -400, -170+i*78, 330, 62, text=t, font=26., color=CREAM, background=bg)]
for i, k in enumerate(('m_days', 'm_hunt', 'm_gift', 'm_broke', 'm_spots')): m += [text(k, 'center', -400, 86+i*38, 340, 32, '{%s}' % k, 25, color=SOFT)]
KEYS = [('W A S D', 'Walk, Shift runs, Space jumps'), ('Right mouse', 'Hold it to creep: mice hear a cat that runs'), ('Left mouse', 'Pounce, or push what stands on an edge'), ('F', 'Focus: everything slows down. Uses food'), ('C', 'Zoomies: a dash that sweeps all away. Uses food'), ('E', 'Eat, drink, rub, climb on a lap, sleep'),
        ('R', 'Settle down anywhere. Walk to get up'), ('Q', 'Meow. He knows what it means'), ('Esc', 'This page')]
for i, (a, b) in enumerate(KEYS): m += [text(f'ka{i}', 'center', -125, -200+i*48, 170, 32, a, 26, color=GOLD, align='left'), text(f'kb{i}', 'center', 275, -200+i*48, 610, 32, b, 26, align='left')]
m += [text('tip', 'center', 180, 262, 720, 32, 'Rest heals. Naps make the day go faster. At night, curl up to sleep.', 25, color=SOFT)]
save('menu', 'Housecat: the menu on Esc', m, dict(m_music='Music: on', m_days='Day 3   Good days: 2', m_hunt='Flies: 7   Mice: 2', m_gift='Presents for him: 1', m_broke='Fell all by itself: 4', m_spots='Favourite spots: 5 of 18'))
