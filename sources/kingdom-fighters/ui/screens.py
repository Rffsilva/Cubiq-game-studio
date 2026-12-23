"""Every screen of the game: python3 screens.py writes assets/ui/*.toml. What fills them: scripts/ui.luau (one painter a screen)."""
import os, sys
from kit import *
import land_maps
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE+'/../../../games/kingdom-fighters/assets/ui'
W, H = 1400, 900

def over(s, toast_y=14):
    """What lies over every screen: messages and the dark between two places."""
    s.frame('top', 900, 200, 0, toast_y)
    for i in range(1, 4): s.text(f'toast{i}', 20, (i-1)*40, 860, 36, f'{{toast{i}}}', 20, f'{{toast{i}c}}', 'center', f'toast{i}', '#120F16E8')
    s.frame('center', 1920, 1080); s.panel('fade', -1040, 0, 4000, 1080, '#08060AFF', 'fade')
def window(s, w=W, h=H, tabs=True, crumbs=True, strip=True):
    s.frame('center', 1920, 1080); s.panel('shade', -1040, 0, 4000, 1080, '#08060AB8')
    s.frame('center', w, h, 0, 30)
    s.panel('edge', -3, -3, w+6, h+6, GOLD_D); s.panel('ink', 0, 0, w, h, '#1B1620FF'); s.panel('head', 0, 0, w, 92, '#241E2AFF'); s.panel('line', 0, 92, w, 2, GOLD_D)
    if crumbs: s.text('crumb', 30, 8, 560, 26, '{crumb}', SMALL, HEAD)
    s.text('title', 30, 32, 560, 50, '{title}', 38, PALE)
    if strip:
        s.text('h_name', 620, 14, 380, 32, '{h_name}', 24, BONE, show='h_name'); s.bar('h_xp', 620, 54, 380, 18, 'h_xp', '1', GOLD, show='h_name')
        s.icon('h_coin', 1030, 24, 44, 'i_l_gold_coin', 'h_name'); s.text('h_gold', 1082, 26, 220, 40, '{h_gold}', 28, GOLD, show='h_name')
    s.button('close', w-66, 22, 46, 46, 'X', 26, PALE, STONE)
    if tabs:
        n = 7; tw = (w-60)//n
        for i in range(1, n+1): s.button(f'tab{i}', 30+(i-1)*tw, 106, tw-8, 44, f'{{tab{i}}}', BODY, f'{{tab{i}f}}', f'{{tab{i}b}}', f'tab{i}')
    s.panel('foot', 0, h-52, w, 52, '#241E2AFF'); s.text('hint', 30, h-46, 860, 40, '{hint}', SMALL, MUTED)
    s.button('prev', w-330, h-46, 90, 40, '<', 26, PALE, STONE, 'pages'); s.text('pages', w-234, h-46, 104, 40, '{pages}', BODY, BONE, 'center', 'pages'); s.button('next', w-124, h-46, 90, 40, '>', 26, PALE, STONE, 'pages')
    s.text('say', 30, h-100, w-60, 40, '{say}', BODY, '{say_c}', 'center', 'say', '#0E0B12F0')
def tile(s, id, x, y, w, label=True):
    """A picture tile: its rarity rim, the picture, a mark in the corner, a word at the foot."""
    s.panel(id+'r', x-3, y-3, w+6, w+6, f'{{{id}r}}', id+'on'); s.slot(id, x, y, w, bg=f'{{{id}b}}', show=id+'on', text=f'{{{id}w}}')
    if label: s.text(id+'t', x+2, y+w-26, w-4, 24, f'{{{id}t}}', SMALL, PALE, 'center', id+'t', '#0E0B12C8')
    s.text(id+'m', x+w-26, y-6, 32, 28, f'{{{id}m}}', 20, '#10130F', 'center', id+'m', f'{{{id}mc}}')
def card(s, x, y, w, h=630):
    """The card of the focused thing: picture, name, words, numbers now -> then, needs, one state line, up to four buttons."""
    s.panel('c_e', x-2, y-2, w+4, h+4, GOLD_D, 'c_name'); s.panel('c_p', x, y, w, h, STONE, 'c_name')
    s.panel('c_r', x+14, y+14, 90, 90, '{c_rim}', 'c_pic'); s.slot('c_pic', x+17, y+17, 84, bg=STONE_D, click=False, show='c_pic')
    s.text('c_name', x+116, y+12, w-130, 58, '{c_name}', 25, '{c_col}', show='c_name'); s.text('c_sub', x+116, y+72, w-130, 30, '{c_sub}', SMALL, MUTED, show='c_sub')
    s.text('c_text', x+16, y+112, w-32, 104, '{c_text}', SMALL, BONE, show='c_text')
    s.text('c_long', x+16, y+112, w-32, 350, '{c_long}', SMALL, BONE, show='c_long')
    for i in range(1, 9):
        q = y+220+(i-1)*30; r = f'c_k{i}'
        s.panel(f'c_l{i}', x+16, q+28, w-32, 1, '#FFFFFF14', r); s.text(r, x+16, q, w-236, 28, f'{{{r}}}', SMALL, MUTED, show=r)
        s.text(f'c_o{i}', x+w-222, q, 90, 28, f'{{c_o{i}}}', SMALL, MUTED, 'right', f'c_o{i}'); s.text(f'c_n{i}', x+w-130, q, 114, 28, f'{{c_n{i}}}', SMALL, f'{{c_nc{i}}}', 'right', f'c_n{i}')
    cw = (w-32-12)//3
    for i in range(1, 4): s.text(f'c_h{i}', x+16+(i-1)*(cw+6), y+466, cw, 32, f'{{c_h{i}}}', SMALL, f'{{c_hc{i}}}', 'center', f'c_h{i}', '#120F16')
    s.text('c_state', x+16, y+504, w-32, 32, '{c_state}', SMALL, '{c_statec}', 'center', 'c_state', '#120F16C0')
    bw = (w-32-10)//2
    for i in range(1, 5): s.button(f'c_b{i}', x+16+((i-1) % 2)*(bw+10), y+542+((i-1)//2)*44, bw, 40, f'{{c_b{i}}}', 21, f'{{c_bc{i}}}', f'{{c_bb{i}}}', f'c_b{i}')

def grid(name, side):
    s = Screen(name, 'pictures to choose from and the card of the chosen one'); window(s)
    x0 = 190 if side else 30; cols = 6 if side else 8
    if side:
        s.text('a_title', 30, 164, 140, 28, '{a_title}', SMALL, HEAD)
        for i in range(1, 6): tile(s, f'a{i}', 36, 200+(i-1)*118, 92, False); s.text(f'a{i}n', 16, 294+(i-1)*118, 132, 22, f'{{a{i}n}}', SMALL, MUTED, 'center', f'a{i}n')
    s.text('g_title', x0, 164, 104*cols, 28, '{g_title}', SMALL, HEAD)
    for i in range(1, cols*5+1): tile(s, f't{i}', x0+4+((i-1) % cols)*104, 200+((i-1)//cols)*104, 92)
    s.text('g_info', x0, 720, 104*cols-10, 74, '{g_info}', SMALL, MUTED); s.text('g_empty', x0, 330, 104*cols-10, 120, '{g_empty}', BODY, MUTED, 'center', 'g_empty')
    x = x0+104*cols+16; card(s, x, 164, W-30-x); return s
def rows():
    s = Screen('rows', 'a list: a picture, words, a bar and buttons a row'); window(s)
    s.text('g_title', 30, 158, 1340, 28, '{g_title}', SMALL, HEAD); s.text('g_empty', 30, 330, 1340, 120, '{g_empty}', BODY, MUTED, 'center', 'g_empty')
    for i in range(1, 9):
        y = 190+(i-1)*75; r = f'r{i}'
        s.panel(r+'e', 28, y-2, 1344, 72, f'{{{r}e}}', r+'on'); s.button(r, 30, y, 1340, 68, '', BODY, BONE, f'{{{r}b}}', r+'on')
        s.icon(r+'i', 38, y+6, 56, f'{{{r}i}}', r+'i'); s.text(r+'t', 108, y+4, 640, 32, f'{{{r}t}}', 23, f'{{{r}tc}}', show=r+'t'); s.text(r+'s', 108, y+35, 640, 28, f'{{{r}s}}', SMALL, MUTED, show=r+'s'); s.text(r+'w', 108, y+35, 850, 28, f'{{{r}w}}', SMALL, MUTED, show=r+'w')
        s.bar(r+'v', 760, y+26, 200, 16, r+'v', '1', f'{{{r}vc}}', show=r+'v'); s.text(r+'n', 970, y+8, 180, 52, f'{{{r}n}}', BODY, PALE, 'right', r+'n')
        s.button(r+'x', 1160, y+10, 98, 48, f'{{{r}x}}', SMALL, PALE, STONE_L, r+'x'); s.button(r+'y', 1264, y+10, 98, 48, f'{{{r}y}}', SMALL, PALE, STONE_L, r+'y')
    return s
def cards():
    s = Screen('cards', 'up to six doors, each a picture with its bosses'); window(s)
    s.text('g_title', 30, 158, 1340, 28, '{g_title}', SMALL, HEAD)
    for i in range(1, 7):
        x = 32+((i-1) % 3)*450; y = 194+((i-1)//3)*304; k = f'k{i}'
        s.panel(k+'e', x-2, y-2, 440, 296, f'{{{k}e}}', k+'on'); s.button(k, x, y, 436, 292, '', BODY, BONE, f'{{{k}b}}', k+'on')
        s.icon(k+'i', x+12, y+12, 104, f'{{{k}i}}', k+'i'); s.text(k+'t', x+126, y+14, 300, 62, f'{{{k}t}}', 26, PALE, show=k+'t'); s.text(k+'s', x+126, y+78, 300, 30, f'{{{k}s}}', SMALL, MUTED, show=k+'s')
        for j in range(1, 6): m = f'{k}p{j}'; s.slot(m, x+12+(j-1)*84, y+128, 76, bg=STONE_D, click=False, show=m); s.icon(m+'z', x+12+(j-1)*84+50, y+176, 30, f'{{{m}z}}', m+'z')
        s.text(k+'x', x+12, y+212, 412, 72, f'{{{k}x}}', SMALL, BONE, show=k+'x')
        s.text(k+'l', x+12, y+122, 412, 162, f'{{{k}l}}', BODY, BONE, show=k+'l')
    return s
def picks():
    """The Survivor's cards: the fight stands still, three or four to pick from."""
    s = Screen('picks', 'pick a card'); s.panel('shade', -1040, 0, 4000, 1080, '#08060A90'); s.frame('center', 1400, 640)
    s.text('title', 0, 0, 1400, 56, '{title}', 44, PALE, 'center'); s.text('g_title', 0, 58, 1400, 32, '{g_title}', BODY, BONE, 'center')
    for k, x in [(f'k{i}', 185+(i-1)*350) for i in (1, 2, 3)]+[(f'q{i}', 10+(i-1)*350) for i in (1, 2, 3, 4)]:      # up to three stand in the middle, four fill the width
        s.panel(k+'e', x-3, 107, 336, 436, f'{{{k}e}}', k+'on'); s.button(k, x, 110, 330, 430, '', BODY, BONE, '#241E2AFF', k+'on')
        s.icon(k+'i', x+105, 126, 120, f'{{{k}i}}', k+'i'); s.text(k+'t', x+10, 252, 310, 64, f'{{{k}t}}', 27, PALE, 'center', k+'t'); s.text(k+'s', x+10, 316, 310, 30, f'{{{k}s}}', SMALL, GOLD, 'center', k+'s')
        s.text(k+'x', x+16, 350, 298, 178, f'{{{k}x}}', SMALL, BONE, 'center', k+'x')
    for i in range(1, 4): s.button(f'p_b{i}', 260+(i-1)*300, 570, 280, 50, f'{{p_b{i}}}', BODY, PALE, STONE_L, f'p_b{i}')
    return s
def tree():
    s = Screen('tree', "a Skill's tree"); window(s)
    s.text('g_title', 30, 164, 800, 28, '{g_title}', SMALL, HEAD); s.bar('tr_pts', 30, 200, 820, 26, 'tr_pts', '1', GOLD, text='{tr_ptst}')
    s.text('tr_n', 30, 240, 400, 28, 'Nodes', SMALL, HEAD); s.text('tr_c', 30, 540, 500, 28, 'Capstone, pick one', SMALL, HEAD)
    for i in range(1, 4):                  # three chains of two: root above, the node that hangs from it below
        x = 60+(i-1)*280; s.panel(f'ln{i}', x+47, 366, 6, 50, f'{{ln{i}}}', f'ln{i}')
        for j, y in ((0, 274), (1, 414)): t = f't{i+3*j}'; tile(s, t, x, y, 96); s.text(t+'n', x+106, y+4, 168, 90, f'{{{t}n}}', SMALL, BONE, show=t+'n')
        t = f't{6+i}'; tile(s, t, x, 580, 110); s.text(t+'n', x+120, 584, 156, 110, f'{{{t}n}}', SMALL, BONE, show=t+'n')
    card(s, 890, 164, 480); return s
def great():
    s = Screen('great', "the Kingdom's Great Tree"); window(s)
    s.text('g_title', 30, 160, 830, 28, '{g_title}', SMALL, HEAD)
    for b in range(1, 6):
        y = 196+(b-1)*120; s.text(f'gb{b}', 30, y+8, 150, 34, f'{{gb{b}}}', 24, f'{{gbc{b}}}', show=f'gb{b}'); s.text(f'gm{b}', 30, y+40, 150, 56, f'{{gm{b}}}', SMALL, MUTED, show=f'gb{b}')
        for i in range(1, 7):
            k = (b-1)*6+i; x = 192+(i-1)*112
            if i > 1: s.panel(f'ln{k}', x-20, y+40, 20, 6, f'{{ln{k}}}', f't{k}on')
            tile(s, f't{k}', x, y, 88)
    card(s, 890, 164, 480); return s
LANDS = 'scrapmoor barrowfields warcamp deepmoss ember_marches cinderspine'.split()
SPOTS = [(330,149),(460,233),(410,368),(250,368),(200,233),(330,270),(842,155),(936,270),(842,385),(690,341),(690,199),(800,270),(1270,149),(1400,233),(1350,368),(1190,368),(1140,233),(1270,270),
         (372,525),(466,640),(372,755),(220,711),(220,569),(330,640),(800,519),(930,603),(880,738),(720,738),(670,603),(800,640),(1312,525),(1406,640),(1312,755),(1160,711),(1160,569),(1270,640)]
def realm():
    s = Screen('realm', 'the map table: six lands of six territories'); window(s)
    s.text('g_title', 30, 158, 860, 28, '{g_title}', SMALL, HEAD)
    for i, l in enumerate(LANDS):
        x = 30+(i % 3)*290; y = 190+(i//3)*306; s.panel(f'land{i+1}', x, y, 282, 298, f'{{land{i+1}b}}'); s.text(f'land{i+1}t', x+6, y+4, 270, 28, f'{{land{i+1}t}}', SMALL, PALE, 'center')
    for k, (px, py) in enumerate(SPOTS):
        i = k//6; q = SPOTS[i*6:i*6+6]; lx = min(a for a, _ in q); hx = max(a for a, _ in q); ly = min(b for _, b in q); hy = max(b for _, b in q); big = k % 6 == 5; w = 66 if big else 54
        x = 30+(i % 3)*290+36+(px-lx)/(hx-lx)*210-w/2+0; y = 190+(i//3)*306+66+(py-ly)/(hy-ly)*196-w/2
        tile(s, f't{k+1}', round(x), round(y), w, False)
    card(s, 920, 164, 450); return s
def person():
    s = Screen('person', "a fighter's page"); window(s)
    for i in range(1, 6):
        y = 170+(i-1)*88; tile(s, f'a{i}', 36, y, 76, False); s.text(f'a{i}n', 124, y, 300, 44, f'{{a{i}n}}', BODY, f'{{a{i}c}}', show=f'a{i}n'); s.text(f'a{i}s', 124, y+44, 300, 30, f'{{a{i}s}}', SMALL, MUTED, show=f'a{i}n')
    for i in range(1, 5): tile(s, f'b{i}', 36+(i-1)*98, 616, 84); s.text(f'b{i}n', 24+(i-1)*98, 704, 108, 48, f'{{b{i}n}}', SMALL, MUTED, 'center', f'b{i}n')
    for i in range(1, 5):
        x = 450+((i-1) % 2)*465; y = 164+((i-1)//2)*316; g = f'q{i}'
        s.panel(g+'p', x, y, 455, 306, STONE_D, g); s.text(g, x+16, y+8, 420, 32, f'{{{g}}}', 24, PALE, show=g); s.text(g+'k', x+16, y+42, 260, 256, f'{{{g}k}}', SMALL, MUTED, show=g); s.text(g+'v', x+276, y+42, 163, 256, f'{{{g}v}}', SMALL, BONE, 'right', g)
    return s
def book():
    s = Screen('book', 'a list to read from'); window(s)
    for i in range(1, 15): s.button(f'l{i}', 30, 166+(i-1)*44, 430, 40, f'{{l{i}}}', SMALL, f'{{l{i}c}}', f'{{l{i}b}}', f'l{i}')
    s.panel('b_p', 480, 164, 890, 624, STONE); s.icon('b_i', 500, 180, 90, '{b_i}', 'b_i'); s.text('b_t', 610, 186, 740, 44, '{b_t}', 32, PALE); s.text('b_s', 610, 232, 740, 30, '{b_s}', SMALL, MUTED)
    for i in range(1, 5): s.text(f'b_x{i}', 506, 276+(i-1)*114, 840, 110, f'{{b_x{i}}}', 22, BONE, show=f'b_x{i}')
    s.button('b_more', 1130, 734, 220, 44, '{b_more}', BODY, PALE, STONE_L, 'b_more')
    return s
def creator():
    """The left of the screen; the fighter itself stands in the world on the right."""
    s = Screen('creator', 'a new fighter'); s.frame('left', 1060, 1000, 40, 20); s.panel('edge', -3, -3, 1066, 1006, GOLD_D); s.panel('ink', 0, 0, 1060, 1000, '#1B1620F6'); s.panel('head', 0, 0, 1060, 84, '#241E2AFF')
    s.text('title', 30, 18, 700, 50, '{title}', 38, PALE); s.button('close', 994, 20, 46, 46, 'X', 26, PALE, STONE, 'can_close')
    for i in range(1, 7): s.button(f'tab{i}', 30+(i-1)*167, 98, 160, 44, f'{{tab{i}}}', BODY, f'{{tab{i}f}}', f'{{tab{i}b}}', f'tab{i}')
    for i in range(1, 13):                 # the pictures: classes, weapons
        x = 34+((i-1) % 5)*200; y = 166+((i-1)//5)*176; tile(s, f't{i}', x+34, y, 124, False); s.text(f't{i}n', x, y+127, 192, 48, f'{{t{i}n}}', SMALL, f'{{t{i}c}}', 'center', f't{i}n')
    s.panel('d_p', 30, 540, 1000, 300, STONE, 'd_name'); s.text('d_name', 50, 552, 960, 40, '{d_name}', 30, PALE, show='d_name'); s.text('d_text', 50, 594, 960, 62, '{d_text}', BODY, BONE, show='d_name'); s.text('d_sub', 50, 658, 960, 32, '{d_sub}', SMALL, MUTED, show='d_name')
    for i in range(1, 5): s.slot(f'd{i}', 50+(i-1)*240, 700, 84, bg=STONE_D, show=f'd{i}'); s.text(f'd{i}n', 140+(i-1)*240, 700, 140, 84, f'{{d{i}n}}', SMALL, BONE, show=f'd{i}')
    for q in range(1, 5):                  # four rows of choices: words or colours
        y = 160+(q-1)*170; s.text(f'o{q}', 30, y, 800, 30, f'{{o{q}}}', BODY, GOLD, show=f'o{q}')
        for i in range(1, 13):
            k = f'o{q}_{i}'; x = 30+((i-1) % 6)*168; yy = y+34+((i-1)//6)*62
            s.panel(k+'e', x-3, yy-3, 166, 58, f'{{{k}e}}', k+'on'); s.button(k, x, yy, 160, 52, f'{{{k}}}', SMALL, f'{{{k}f}}', f'{{{k}b}}', k+'on')
    s.text('n_name', 130, 190, 800, 80, '{n_name}', 48, PALE, 'center', 'n_on', '#120F16'); s.text('n_help', 130, 280, 800, 34, '{n_help}', SMALL, MUTED, 'center', 'n_on')
    for i, c in enumerate('ABCDEFGHIJKLMNOPQRSTUVWXYZ'): s.button(f'key_{c}', 130+(i % 9)*90, 340+(i//9)*70, 82, 62, c, 26, BONE, STONE, 'n_on')
    s.button('key_back', 130+8*90, 480, 82, 62, '<', 26, BONE, STONE_L, 'n_on'); s.button('key_space', 130, 560, 262, 62, 'Space', BODY, BONE, STONE_L, 'n_on'); s.button('key_dice', 400, 560, 262, 62, 'Another name', BODY, BONE, STONE_L, 'n_on'); s.button('key_clear', 670, 560, 262, 62, 'Clear', BODY, BONE, STONE_L, 'n_on')
    s.text('say', 30, 866, 1000, 36, '{say}', BODY, '{say_c}', 'center', 'say', '#0E0B12F0'); s.button('back', 30, 920, 240, 56, 'Back', 24, BONE, STONE, 'has_back'); s.button('go', 730, 920, 300, 56, '{go}', 26, '#FFF4D0', '#7A5A22')
    s.frame('bottom_right', 660, 90, 30, -40); s.button('turn_l', 60, 10, 160, 60, '<', 30, PALE, STONE_D); s.text('turn', 230, 10, 200, 60, 'Turn', BODY, BONE, 'center', bg='#120F16C0'); s.button('turn_r', 440, 10, 160, 60, '>', 30, PALE, STONE_D)
    return s
def title():
    s = Screen('title', 'the front door'); s.panel('shade', -1040, 0, 4000, 1080, '#08060A66'); s.frame('left', 700, 1080, 110)
    s.text('big1', 0, 176, 760, 130, 'KINGDOM', 104, PALE); s.text('big2', 0, 282, 760, 130, 'FIGHTERS', 104, GOLD); s.text('tag', 4, 410, 700, 40, 'An online kingdom you build with your friends', 26, BONE)
    for i in range(1, 7): s.button(f'm{i}', 0, 490+(i-1)*76, 460, 64, f'{{m{i}}}', 28, f'{{m{i}f}}', f'{{m{i}b}}', f'm{i}')
    return s
def menu():
    s = Screen('menu', 'the menu: Esc'); window(s, 1000, 700, tabs=False, strip=False)
    names = [('back', 'Back to the castle', 'm_back'), ('character', 'Character', None), ('quests', 'Quest log', None), ('party', 'Party', None), ('settings', 'Settings', None), ('glossary', 'Glossary', None), ('title', 'Fighters', 'm_home'), ('quit', 'Save and quit', None)]
    s.button('resume', 40, 116, 400, 56, 'Resume', 26, '#FFF4D0', '#7A5A22')
    for i, (k, t, show) in enumerate(names): s.button('m_'+k, 40, 182+i*56, 400, 48, t, 24, BONE, '#5A2126' if k == 'quit' else STONE, show)
    s.text('keys', 490, 112, 470, 34, 'Keys', 26, GOLD); s.text('keys_k', 490, 152, 190, 470, '{keys_k}', SMALL, PALE); s.text('keys_v', 690, 152, 280, 470, '{keys_v}', SMALL, BONE); return s
def ask():
    s = Screen('ask', 'one question'); window(s, 860, 460, tabs=False, crumbs=False, strip=False); s.text('a_text', 40, 110, 780, 160, '{a_text}', 25, BONE, 'center')
    for i in range(1, 5): s.button(f'a_b{i}', 40+((i-1) % 2)*395, 284+((i-1)//2)*62, 385, 54, f'{{a_b{i}}}', 24, f'{{a_bc{i}}}', f'{{a_bb{i}}}', f'a_b{i}')
    return s
def read():
    s = Screen('read', 'a question with a long text, a box a paragraph'); window(s, 860, 700, tabs=False, crumbs=False, strip=False)
    for i in range(1, 9): s.text(f'a_l{i}', 40, 100+(i-1)*57, 780, 54, f'{{a_l{i}}}', 20, BONE, show=f'a_l{i}')
    for i in range(1, 5): s.button(f'a_b{i}', 40+((i-1) % 2)*395, 566+((i-1)//2)*62, 385, 54, f'{{a_b{i}}}', 24, f'{{a_bc{i}}}', f'{{a_bb{i}}}', f'a_b{i}')
    return s
def over_():
    s = Screen('summary', 'how it went'); s.panel('shade', -1040, 0, 4000, 1080, '#08060AA8'); s.frame('center', 1100, 820); s.panel('edge', -3, -3, 1106, 826, '{edge}'); s.panel('ink', 0, 0, 1100, 820, '#1B1620FF')
    s.text('title', 30, 24, 1040, 70, '{title}', 54, '{title_c}', 'center'); s.text('sub', 30, 96, 1040, 36, '{sub}', 24, BONE, 'center')
    for i in range(1, 7): x = 50+((i-1) % 3)*340; y = 150+((i-1)//3)*92; s.panel(f'n{i}p', x, y, 320, 82, STONE, f'n{i}'); s.text(f'n{i}k', x+10, y+6, 300, 28, f'{{n{i}k}}', SMALL, MUTED, 'center', f'n{i}'); s.text(f'n{i}', x+10, y+34, 300, 42, f'{{n{i}}}', 32, PALE, 'center', f'n{i}')
    s.text('g_title', 50, 346, 1000, 30, '{g_title}', BODY, GOLD, 'center')
    for i in range(1, 17): tile(s, f't{i}', 72+((i-1) % 8)*122, 390+((i-1)//8)*122, 104)
    s.text('g_info', 50, 630, 1000, 92, '{g_info}', BODY, BONE, 'center')
    for k, i, x in [('a_b', 1, 245), ('a_b', 2, 555)]+[('c_b', i, 90+(i-1)*310) for i in (1, 2, 3)]: s.button(f'{k}{i}', x, 730, 300, 60, f'{{{k}{i}}}', 26, f'{{{k}c{i}}}', f'{{{k}b{i}}}', f'{k}{i}')
    return s
def hud():
    s = Screen('hud', 'the fight and the walk'); D = '#120F16D0'
    s.frame('top_left', 520, 420, 20, 20)
    s.panel('pl_p', 0, 0, 430, 74, D); s.text('pl_n', 12, 4, 300, 34, '{pl_n}', 24, PALE); s.text('pl_g', 300, 4, 88, 34, '{pl_g}', 24, GOLD, 'right'); s.icon('pl_c', 392, 6, 30, 'i_l_gold_coin'); s.text('pl_x', 12, 38, 90, 28, '{pl_x}', SMALL, BONE); s.bar('pl_xp', 100, 46, 318, 12, 'pl_xp', '1', GOLD)
    for i in range(1, 4):
        y = 86+(i-1)*62; m = f'pm{i}'; s.panel(m+'p', 0, y, 270, 54, D, m); s.text(m, 10, y+2, 250, 26, f'{{{m}}}', SMALL, '{'+m+'c}', show=m); s.bar(m+'h', 10, y+30, 250, 10, m+'h', '1', HEALTH, show=m); s.bar(m+'m', 10, y+43, 250, 5, m+'m', '1', MANA, show=m)
    s.frame('top_right', 420, 700, -20, 20)
    s.text('where', 0, 0, 420, 40, '{where}', 24, PALE, 'center', 'where', D)
    for y in range(9):
        for x in range(14): k = f'mm{y*14+x+1}'; s.panel(k, 28+x*26, 48+y*26, 24, 24, f'{{{k}}}', 'mm')
    s.text('mm_l', 0, 286, 420, 28, '{mm_l}', SMALL, MUTED, 'center', 'mm_l', D)
    s.panel('q_p', 40, 324, 380, 96, D, 'q_t'); s.text('q_t', 52, 328, 356, 30, '{q_t}', BODY, GOLD, show='q_t'); s.text('q_s', 52, 358, 356, 56, '{q_s}', SMALL, BONE, show='q_t')
    for i in range(1, 5): s.text(f'side{i}', 120, 430+(i-1)*36, 300, 32, f'{{side{i}}}', SMALL, f'{{side{i}c}}', 'right', f'side{i}', D)
    s.frame('top', 900, 200, 0, 16)       # the boss
    s.panel('bo_p', 0, 0, 900, 84, D, 'bo'); s.text('bo', 20, 2, 620, 36, '{bo}', 26, PALE, show='bo'); s.text('bo_r', 640, 2, 240, 36, '{bo_r}', BODY, '{bo_c}', 'right', 'bo'); s.bar('bo_h', 16, 40, 868, 22, 'bo_h', '1', HEALTH, show='bo'); s.bar('bo_s', 16, 65, 868, 8, 'bo_s', '1', '#C9D2DC', show='bo')
    for i in range(1, 5): s.panel(f'bo_m{i}', 16+868*i/5-2, 40, 4, 22, '#ECDFC4', f'bo_m{i}')
    s.frame('top', 900, 300, 0, 100)
    s.text('goal', 10, 0, 880, 36, '{goal}', SMALL, PALE, 'center', 'goal', D)
    s.frame('center', 1200, 400, 0, -190); s.text('note', 0, 100, 1200, 90, '{note}', 66, '{note_c}', 'center', 'note'); s.text('note_s', 100, 186, 1000, 44, '{note_s}', 28, BONE, 'center', 'note_s')
    s.frame('right', 260, 160, -60, 150); s.text('combo', 0, 0, 260, 80, '{combo}', 64, GOLD, 'right', 'combo'); s.text('combo_s', 0, 78, 260, 36, '{combo_s}', 24, BONE, 'right', 'combo')
    s.frame('bottom', 1180, 330, 0, -18)
    s.text('say', 40, 0, 1100, 40, '{say}', 22, PALE, 'center', 'say', D)                      # X: Talk
    s.text('guide', 40, 46, 1100, 36, '{guide}', 20, GOLD, 'center', 'guide', D)
    s.bar('cast', 440, 90, 300, 24, 'cast', '1', '#9B5CFF', text='{cast_t}', show='cast_t')
    s.panel('v_p', 0, 176, 330, 154, D, 'fight'); s.bar('v_h', 12, 186, 306, 34, 'v_h', '1', '{v_hc}', text='{v_ht}', size=BODY, show='fight'); s.bar('v_b', 12, 220, 306, 8, 'v_b', '1', '#B9A6F2', '#00000000', show='v_b')
    s.bar('v_m', 12, 236, 306, 26, 'v_m', '1', MANA, text='{v_mt}', show='fight'); s.bar('v_s', 12, 268, 306, 22, 'v_s', '1', STAMINA, text='{v_st}', show='fight')
    for i in range(1, 4): s.bar(f'v_g{i}', 12+(i-1)*103, 298, 100, 22, f'v_g{i}', '1', f'{{v_gc{i}}}', show='fight')
    s.text('v_gt', 12, 296, 306, 26, '{v_gt}', SMALL, '#FFFFFF', 'center', 'fight')
    keys = ['J', 'K', 'Q', 'E', 'F', 'R']
    s.panel('k_p', 350, 206, 616, 124, D, 'fight')
    for i, c in enumerate(keys, 1):
        x = 360+(i-1)*101; s.panel(f'k{i}r', x-3, 213, 98, 98, f'{{k{i}r}}', 'fight'); s.slot(f'k{i}', x, 216, 92, bg=STONE_D, click=False, show='fight'); s.text(f'k{i}k', x-2, 212, 28, 28, c, SMALL, PALE, 'center', 'fight', '#120F16E8'); s.text(f'k{i}c', x+4, 284, 88, 26, f'{{k{i}c}}', SMALL, f'{{k{i}cc}}', 'right', f'k{i}c')
    s.panel('p_p', 986, 206, 194, 124, D, 'fight')
    for i, (n, ic) in enumerate((('health', 'i_l_potion_health'), ('mana', 'i_l_potion_mana')), 1): s.slot(f'po{i}', 996+(i-1)*92, 216, 84, bg=STONE_D, click=False, show='fight'); s.text(f'po{i}k', 996+(i-1)*92, 300, 84, 26, f'{{po{i}k}}', SMALL, MUTED, 'center', 'fight')
    for i in range(1, 11): s.slot(f'bu{i}', 350+(i-1)*62, 146, 54, bg=f'{{bu{i}b}}', click=False, show=f'bu{i}')
    return s
ALL = [lambda: grid('grid', False), lambda: grid('worn', True), rows, cards, picks, tree, great, realm, person, book, creator, title, menu, ask, read, over_, hud]
def build():
    out = []
    for s in [f() for f in ALL]+land_maps.screens(window): over(s, 142 if s.name == 'hud' else 4); out.append(s)
    return out
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for s in build(): s.save(OUT); print(s.name, len(s.el), end='; ')
    print()
