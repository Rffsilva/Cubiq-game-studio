"""Colours and pieces of the castle: laid stone, timber houses, tiled roofs, trees, furniture, signs. Everything paints into a World `w`."""
import math, os, random, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
from canvas import *
_T = '''grass_a #64813c|grass_b #6f8c44|grass_c #59753a|grass_d #7c984d|flower_red #c8452f|flower_gold #e8b83c|flower_white #efe8d8|flower_blue #5f7fce
flag_a #a89e8a|flag_b #9a907d|flag_c #b5ab97|flag_gap #746b5c|cobble_a #8d8577|cobble_b #7f776a|cobble_c #9b9384|cobble_gap #5f574b|earth_a #8f7250|earth_b #816547|earth_c #9d805b
sand_a #cdb582|sand_b #c2a976|sand_c #d8c291|straw #d3b25c|wheat #dcb84e|wall_a #a99f8f|wall_b #9a9081|wall_c #b7ad9d|wall_d #8c8375|wall_gap #61594d|trim #cfc4ac|marble_a #d9d2c4|marble_b #6f7480
wood_a #7d5737|wood_b #69482d|wood_c #8f6743|wood_dark #402c1d|plaster_a #e4d6b6|plaster_b #d6c6a3|tile_red_a #ab4630|tile_red_b #983b2b|tile_red_c #bc573c|slate_a #46627f|slate_b #3c546f|slate_c #557391
thatch_a #c29c54|thatch_b #ae8a46|plum_a #5f4c7c|plum_b #6f5b92|plum_c #503f6a|dark_a #42454c|dark_b #4f535b|copper_a #4f8c76|copper_b #5d9d85|rock_a #6f6a63|rock_b #625d57|rock_c #7d7870|black #17151c
red #b22c2b|blue #2f57a3|yellow #e3b341|cream #ece3cf|carpet #8f1f2b|carpet_b #a42c35|bone #e6ddc6|fish #8fb2c2|leaf_a #4f7a35|leaf_b #5f8d3d|leaf_c #41692e|leaf_gold #d39a38|bark_a #5b4433|bark_b #6b5140|rope #bda77e|bread #c98a48'''
for _l in _T.replace('\n', '|').split('|'):
    _n, _c = _l.split(); globals()[_n] = mat('cs_'+_n, _c, .6 if _n.startswith(('slate', 'marble', 'copper')) else .9)
gold = mat('cs_gold', '#dcab3c', .3, metal=True); iron = mat('cs_iron', '#4a4e55', .5, metal=True); steel = mat('cs_steel', '#aab4bf', .35, metal=True)
lamp = mat('cs_lamp', '#ffd08a', .8, glow=.9, var=.04); fire = mat('cs_fire', '#ff8b33', .8, glow=.95, var=.2); window = mat('cs_window', '#ffc474', .8, glow=.5, var=.06)
rune = mat('cs_rune', '#72d2ff', .5, glow=.7, var=.08); violet = mat('cs_violet', '#a273ff', .5, glow=.75, var=.1); tree_glow = mat('cs_tree_glow', '#ffd766', .8, glow=.6, var=.2)
water = mat('water', '#2b5d74', .1, liquid=True)
GRASS = [grass_a, grass_b, grass_c, grass_d]; FLAG = [flag_a, flag_b, flag_c]; COBBLE = [cobble_a, cobble_b, cobble_c]; EARTH = [earth_a, earth_b, earth_c]; SAND = [sand_a, sand_b, sand_c]
WALL = [wall_a, wall_b, wall_c, wall_d]; WOOD = [wood_a, wood_b, wood_c]; PLASTER = [plaster_a, plaster_b]; RED = [tile_red_a, tile_red_b, tile_red_c]; SLATE = [slate_a, slate_b, slate_c]; THATCH = [thatch_a, thatch_b]
PLUM = [plum_a, plum_b, plum_c]; DARK = [dark_a, dark_b]; COPPER = [copper_a, copper_b]; ROCK = [rock_a, rock_b, rock_c]; LEAF = [leaf_a, leaf_b, leaf_c]; BARK = [bark_a, bark_b]

def laid(u, y, course, seed, ids, wide=1.6):
    """Laid stone on a face: material by (along, up); a dark joint every course."""
    r = y/course; row = np.floor(r); wd = course*wide*(.8+.5*hash2(row, row*0+1, seed)); q = u/wd+hash2(row, row*0+7, seed)*9; k = np.floor(q)
    u, row, k = np.broadcast_arrays(u, row, k); n = hash2(row, k, seed); m = pal(n, ids); j = np.minimum((r-row)*course, np.minimum(q-k, k+1-q)*wd)
    return np.where(j < .05, wall_gap, m).astype(np.uint8)
def stone(w, x0, z0, x1, z1, y0, y1, seed=1, ids=None, course=.42, batter=0, cap=None):
    B = Brush((x0-batter, y0, z0-batter), (x1+batter, y1, z1+batter)); v = (B.Y-y0)/(y1-y0); e = batter*np.clip(1-v, 0, None)**1.5; cx, cz = (x0+x1)/2, (z0+z1)/2
    dx = (x1-x0)/2+e-np.abs(B.X-cx); dz = (z1-z0)/2+e-np.abs(B.Z-cz); face = np.where(dx < dz, B.Z, B.X+31.7); m = laid(face, B.Y-y0, course, seed, ids or WALL)
    B.paint((dx > 0) & (dz > 0), m)
    if cap: B.paint((dx > 0) & (dz > 0) & (B.Y > y1-.19), cap)
    w.put(B.o, B.a)
def crenels(w, x0, z0, x1, z1, y, h=.8, t=.45, step=1.0, seed=3):
    """Battlements round the top of a block."""
    B = Brush((x0, y, z0), (x1, y+h, z1)); dx = np.minimum(B.X-x0, x1-B.X); dz = np.minimum(B.Z-z0, z1-B.Z); u = np.where(dx < dz, B.Z-z0, B.X-x0); L = np.where(dx < dz, z1-z0, x1-x0)
    n = np.maximum(np.round(L/step/2), 1); ph = (u/L*(n*2+1)) % 2 < 1; edge = np.minimum(dx, dz) < t
    B.paint(edge & ((B.Y < y+h*.4) | ph), laid(u+50, B.Y-y+.2, .42, seed, WALL)); B.paint(edge & ph & (B.Y > y+h-.13), trim); w.put(B.o, B.a)
def round_tower(w, x, z, r, y0, y1, seed=1, ids=None, crown=True):
    R = r+.45; B = Brush((x-R, y0, z-R), (x+R, y1+(1 if crown else 0), z+R)); d = np.hypot(B.X-x, B.Z-z); u = np.arctan2(B.Z-z, B.X-x)*r+40
    rr = r+.35*np.clip(1-(B.Y-y0)/2, 0, 1)**2; m = laid(u, B.Y-y0, .42, seed, ids or WALL); B.paint((d < rr) & (B.Y < y1), m)
    if crown:
        B.paint((d < R) & (B.Y > y1-.55) & (B.Y < y1), m); n = round(r*2.6); ph = (np.arctan2(B.Z-z, B.X-x)/6.2832*n) % 1 < .55
        B.paint((d < R) & (d > R-.5) & (B.Y > y1) & ((B.Y < y1+.35) | ph), m); B.paint((d < R) & (d > R-.5) & ph & (B.Y > y1+.87), trim)
    w.put(B.o, B.a)
def cone(w, x, z, r, y, h, ids, seed=1, ball=True):
    B = Brush((x-r-.1, y, z-r-.1), (x+r+.1, y+h+.6, z+r+.1)); d = np.hypot(B.X-x, B.Z-z); v = (B.Y-y)/h; row = np.floor((B.Y-y)/.3); k = np.floor(np.arctan2(B.Z-z, B.X-x)*r/.35+hash2(row, row*0, seed))
    B.paint((d < r*np.clip(1-v, 0, None)**1.12+.05*(1-((B.Y-y)/.3-row))) & (v < 1), pal(hash2(*np.broadcast_arrays(row, k), seed), ids))
    if ball: B.ball((x, y+h+.1, z), .22, gold)
    w.put(B.o, B.a)
def roof(w, x0, z0, x1, z1, y, rise, ids, ridge='x', over=.4, seed=0, thick=.28, gable=None):
    """A pitched roof on walls that end at y. gable: material(s) closing the two ends."""
    cx, cz, hx, hz = (x0+x1)/2, (z0+z1)/2, (x1-x0)/2, (z1-z0)/2; ho = (hz if ridge == 'x' else hx)+over; ha = (hx if ridge == 'x' else hz); sl = rise/(ho-over)
    B = Brush((cx-hx-over, y-over*sl-.4, cz-hz-over), (cx+hx+over, y+rise+.35, cz+hz+over)); a, b = (B.X-cx, B.Z-cz) if ridge == 'x' else (B.Z-cz, B.X-cx)
    if gable is not None: B.paint((np.abs(a) < ha) & (np.abs(a) > ha-.25) & (B.Y > y) & (B.Y < y+rise-np.abs(b)*sl), gable)
    h = y+rise-np.abs(b)*sl; row = np.floor(np.abs(b)/.3); off = hash2(row, row*0, seed); k = np.floor(a/.34+off); n = hash2(*np.broadcast_arrays(row+np.sign(b)*50, k), seed+1); h = h+.08*(np.abs(b)/.3-row)+.05*(n > .75)
    m = (B.Y < h) & (B.Y > h-thick-.1) & (np.abs(b) < ho) & (np.abs(a) < ha+over); B.paint(m, pal(n, ids)); B.paint(m & (B.Y < h-thick+.02), wood_dark)
    B.paint((np.abs(b) < .17) & (B.Y > y+rise-.1) & (B.Y < y+rise+.2) & (np.abs(a) < ha+over), ids[1]); B.paint(m & (ha+over-np.abs(a) < .13), wood_b); w.put(B.o, B.a)
def panel(w, x, z, y0, wd, h, kind='window'):
    """A door or window in a south face at z."""
    B = Brush((x-wd/2-.2, y0-.15, z-.25), (x+wd/2+.2, y0+h+.45, z+.2)); dx = np.abs(B.X-x); top = y0+h-np.where(kind == 'window', 0, (dx/(wd/2))**2*.25)
    ins = (dx < wd/2) & (B.Y > y0) & (B.Y < top); fr = (dx < wd/2+.16) & (B.Y > y0-(.12 if kind == 'window' else 0)) & (B.Y < top+.17)
    B.paint(fr & (B.Z < z+.13), trim if kind != 'door' else wood_dark); B.paint(ins, AIR); 
    if kind == 'window': B.paint(ins & (B.Z < z), window); B.paint(ins & (B.Z < z+.06) & ((dx < .05) | (np.abs(B.Y-y0-h/2) < .04)), wood_dark)
    elif kind == 'door': B.paint(ins & (B.Z < z), pal(hash2(np.floor(B.X/.22), np.floor(B.X*0), 3), WOOD)); B.paint(ins & (B.Z < z+.03) & ((np.abs(B.Y-y0-h*.25) < .05) | (np.abs(B.Y-y0-h*.7) < .05)), iron); B.ball((x+wd*.3, y0+h*.45, z+.02), .08, gold)
    else: B.paint(ins & (B.Z < z), black)
    w.put(B.o, B.a)
def house(w, x0, z0, x1, z1, h, rise, ids, base=1.1, walls='timber', ridge='x', seed=1, door=None, windows=(), over=.4):
    """A solid house whose south face is z1: stone foot, timbered plaster (or all stone) above, a pitched roof."""
    stone(w, x0, z0, x1, z1, 0, base if walls == 'timber' else h, seed)
    if walls == 'timber':
        B = Brush((x0, base, z0), (x1, h, z1)); dx = np.minimum(B.X-x0, x1-B.X); dz = np.minimum(B.Z-z0, z1-B.Z); u = np.where(dx < dz, B.Z-z0, B.X-x0); L = np.where(dx < dz, z1-z0, x1-x0); n = np.maximum(np.round(L/1.5), 1); f = (u/L*n) % 1*L/n
        B.paint(True, pal(noise2(B.X+B.Z, B.Y, .7, seed), PLASTER)); d = np.abs(f-(B.Y-base)*(L/n)/(h-base)); beam = (f < .1) | (f > L/n-.1) | (B.Y < base+.18) | (B.Y > h-.2) | ((np.floor(u/L*n) % 2 == 0) & (d < .12)); B.paint(beam & (np.minimum(dx, dz) < .3), wood_b); w.put(B.o, B.a)
    roof(w, x0, z0, x1, z1, h, rise, ids, ridge, over, seed, gable=plaster_b if walls == 'timber' else wall_b)
    if door is not None: panel(w, door, z1, 0, 1.2, 2.1, 'door')
    for x, y in windows: panel(w, x, z1, y, .8, .9)
def bar(w, a, b, r=.07, m=None): capsule(w, a, b, r, r, m or wood_a)
def box(w, x0, y0, z0, x1, y1, z1, m): B = Brush((x0, y0, z0), (x1, y1, z1)); B.paint(True, m); w.put(B.o, B.a)
def planks(w, x0, y0, z0, x1, y1, z1, seed=1, along='x'):
    B = Brush((x0, y0, z0), (x1, y1, z1)); c = np.floor((B.Z if along == 'x' else B.X)/.25)+np.floor(B.Y/.25)*7; u = np.floor((B.X if along == 'x' else B.Z)/2.2); B.paint(True, pal(hash2(*np.broadcast_arrays(c, u), seed), WOOD)); w.put(B.o, B.a)
def barrel(w, x, z, s=1, y=0, top=None):
    B = Brush((x-.42*s, y, z-.42*s), (x+.42*s, y+.95*s, z+.42*s)); v = (B.Y-y)/(.92*s); R = s*(.3+.08*np.sin(np.clip(v, 0, 1)*3.14)); d = np.hypot(B.X-x, B.Z-z); an = np.floor((np.arctan2(B.Z-z, B.X-x)+4)*3)
    B.paint((d < R) & (v < 1), pal(hash2(an, an*0, 5), WOOD)); B.paint((d < R+.04) & (d > R-.08) & ((np.abs(v-.22) < .06) | (np.abs(v-.78) < .06)), iron); B.paint((d < R-.08) & (v > .9), top or wood_dark); w.put(B.o, B.a)
def crate(w, x, z, s=.8, y=0, seed=0):
    B = Brush((x-s/2, y, z-s/2), (x+s/2, y+s, z+s/2)); q = np.sort(np.stack(np.broadcast_arrays(np.abs(B.X-x), np.abs(B.Y-y-s/2), np.abs(B.Z-z))), 0); B.paint(True, pal(hash2(*np.broadcast_arrays(np.floor(B.Y/.2), np.floor((B.X+B.Z)/.9)), seed), [wood_c, wood_a])); B.paint(q[1] > s/2-.1, wood_b); w.put(B.o, B.a)
def sack(w, x, z, y=0, s=.42, m=None): B = Brush((x-s, y, z-s), (x+s, y+s*2.1, z+s)); B.ball((x, y+s*.75, z), s*.95, m or rope, (1, .85, .9)); B.cyl(x, z, y+s*1.4, y+s*1.9, s*.28, m or rope, s*.45); B.cyl(x, z, y+s*1.42, y+s*1.55, s*.33, wood_b); w.put(B.o, B.a)
def hay(w, x, z, y=0, s=.8): B = Brush((x-s*.7, y, z-s*.45), (x+s*.7, y+s*.8, z+s*.45)); B.paint(True, pal(hash2(np.floor(B.X/V/3), np.floor(B.Y/V)+np.floor(B.Z/V)*3, 2), [straw, wheat])); B.paint(np.abs(np.abs(B.X-x)-s*.35) < .05, wood_b); w.put(B.o, B.a)
def lamp_post(w, x, z, h=2.7):
    B = Brush((x-.45, 0, z-.45), (x+.45, h+.6, z+.45)); B.box((x-.28, 0, z-.28), (x+.28, .35, z+.28), wall_a); B.cyl(x, z, .3, h-.35, .085, iron); B.box((x-.24, h-.35, z-.24), (x+.24, h-.27, z+.24), iron); B.box((x-.17, h-.27, z-.17), (x+.17, h+.12, z+.17), lamp); B.cyl(x, z, h+.12, h+.5, .32, iron, .03); w.put(B.o, B.a)
def brazier(w, x, z, h=1.0, r=.42):
    B = Brush((x-r-.1, 0, z-r-.1), (x+r+.1, h+.85, z+r+.1)); B.cyl(x, z, 0, .2, r*.8, iron); B.cyl(x, z, .2, h-.3, .1, iron); B.cyl(x, z, h-.3, h, r*.4, iron, r); d = np.hypot(B.X-x, B.Z-z); B.paint((d < (r-.06)*(1-np.clip((B.Y-h)/.8, 0, 1))**.8*(.75+.5*hash2(np.floor(B.X/V/2), np.floor(B.Z/V/2)))) & (B.Y > h-.05), fire); w.put(B.o, B.a)
SIGNS = dict(sword='......#.|.....##.|....##..|.#.##...|..##....|.#.#....|#.......|........', coin='..####..|.#++++#.|#+#+++#.|#+#+++#.|#+#+++#.|#++++#..|.####...|........', mug='........|.#####..|.#+++##.|.#+++#.#|.#+++#.#|.#+++##.|.#####..|........', anvil='........|#######.|.######.|...##...|...##...|..####..|.######.|........',
    book='........|###.###.|#+###+#.|#+###+#.|#+###+#.|#+###+#.|###.###.|........', horn='......#.|.....##.|#...###.|##.####.|.######.|..####..|........|........', clock='..####..|.#++++#.|#++#++#.|#++##+#.|#+++++#.|.#+++#..|..###...|........', skull='.#####..|#######.|#..#..#.|###.###.|.#####..|.#.#.#..|........|........',
    shield='#######.|#++#++#.|#++#++#.|#######.|.#+#+#..|..###...|...#....|........', crown='........|#..#..#.|##.#.##.|#######.|#######.|#######.|........|........', helm='..###...|.#####..|.#####..|.##.##..|.##.##..|.##.##..|........|........', target='..###...|.#+++#..|#+###+#.|#+###+#.|#+###+#.|.#+++#..|..###...|........')
def sign(w, x, y, z, what, ground=blue, ink=yellow, ink2=cream, px=2):
    """A painted board with a picture, facing south; px voxels a dot."""
    rows = SIGNS[what].split('|'); s = px*V; B = Brush((x-4.5*s, y-.5*s, z-.05), (x+4.5*s, y+8.5*s, z+.2)); B.paint(B.Z < z+.1, ground); e = (np.abs(B.X-x) > 4*s) | (B.Y < y) | (B.Y > y+8*s); B.paint(e & (B.Z < z+.13), wood_dark)
    for j, rw in enumerate(rows):
        for i, ch in enumerate(rw):
            if ch != '.': B.box((x-3.5*s+i*s, y+(7-j)*s, z+.05), (x-3.5*s+(i+1)*s, y+(8-j)*s, z+.18), ink if ch == '#' else ink2)
    w.put(B.o, B.a)
def banner(w, x, z, y0, y1, wd=.9, m=None, m2=None, face='s'):
    """A long cloth hanging on a south face, a swallow tail and a gold bar."""
    m = m or red; m2 = m2 or yellow; B = Brush((x-wd/2-.15, y0, z), (x+wd/2+.15, y1+.12, z+.2)); dx = np.abs(B.X-x); B.paint((dx < wd/2) & (B.Z < z+.1+.05*np.sin(B.Y*3)) & (B.Y > y0+.45*(1-dx/(wd/2))) & (B.Y < y1), m); B.paint((dx < wd/2) & (dx > wd/2-.13) & (B.a == m), m2); cy = y0+(y1-y0)*.62
    B.paint((dx+np.abs(B.Y-cy) < wd*.28) & (B.a == m), m2); B.paint((B.Y > y1-.02) & (B.Z < z+.14), gold); w.put(B.o, B.a)
def flag(w, x, z, y, h=2.2, m=None, m2=None):
    B = Brush((x-.12, y, z-.3), (x+1.6, y+h+.2, z+.3)); B.cyl(x, z, y, y+h, .06, wood_b); B.ball((x, y+h+.05, z), .11, gold); u = (B.X-x)/1.5; B.paint((u > .03) & (u < 1) & (np.abs(B.Z-z-.12*np.sin(u*6)) < .05) & (np.abs(B.Y-(y+h-.5)) < .42*(1-.55*u)), m or red); B.paint((u > .03) & (u < .9) & (np.abs(B.Y-(y+h-.5)) < .1) & (B.a == (m or red)), m2 or yellow); w.put(B.o, B.a)
def leaves(w, c, s, seed, ids=None, flat=.75):
    ids = ids or LEAF; B = Brush((c[0]-s, c[1]-s*flat, c[2]-s), (c[0]+s, c[1]+s*flat, c[2]+s)); q = np.sqrt((B.X-c[0])**2+((B.Y-c[1])/flat)**2+(B.Z-c[2])**2)/s; n = noise3(B.X, B.Y, B.Z, .4, seed); f = hash2(np.floor(B.X/V/2)+np.floor(B.Y/V/2)*31, np.floor(B.Z/V/2), seed)
    B.paint(q < .62+.55*n*(.7+.6*f), pal(np.clip((B.Y-c[1])/(s*flat)*.4+.5+(f-.5)*.6, 0, .999), [ids[-1], ids[0], ids[1 % len(ids)]])); w.put(B.o, B.a, only_empty=True)
def tree(w, x, z, h=6, seed=0, ids=None, bark=None):
    r = random.Random(seed); bk = lambda: bark or r.choice(BARK); capsule(w, (x, -.3, z), (x+r.gauss(0, .2), h*.5, z+r.gauss(0, .2)), h*.05, h*.035, bk())
    for k in range(6):
        a = k*1.05+r.random()*.6; q = r.uniform(.14, .24)*h; e = (x+math.cos(a)*q, h*r.uniform(.58, .8), z+math.sin(a)*q); capsule(w, (x, h*r.uniform(.35, .5), z), e, h*.024, .05, bk()); leaves(w, e, h*r.uniform(.17, .23), seed*13+k, ids)
    leaves(w, (x, h*.88, z), h*.22, seed*13+9, ids)
    for k in range(4): a = k*1.57+r.random(); bar(w, (x, .3, z), (x+math.cos(a)*h*.1, -.15, z+math.sin(a)*h*.1), h*.028, bk())
def pine(w, x, z, h=8, seed=0):
    bar(w, (x, -.3, z), (x, h*.95, z), h*.02+.05, BARK[seed % 2]); n = max(5, int(h*.9))
    for k in range(n):
        q = k/(n-1); cy = h*(.2+.78*q); R = (1-q)**.75*h*.24+.28; B = Brush((x-R, cy-R*.75, z-R), (x+R, cy+.5, z+R)); d = np.hypot(B.X-x, B.Z-z); an = np.arctan2(B.Z-z, B.X-x); rag = .75+.25*np.sin(an*(5+k % 3)+k*1.7+seed)
        B.paint((d < R*rag) & (B.Y < cy+.3-d*.42) & (B.Y > cy-.14-d*.62), pal(hash2(np.floor(B.X/V/2), np.floor(B.Z/V/2)+np.floor(B.Y/V)*3, seed), [leaf_c, leaf_a, leaf_c])); w.put(B.o, B.a, only_empty=True)
def bush(w, x, z, s=.7, seed=0, ids=None, dots=None):
    leaves(w, (x, s*.55, z), s, seed, ids)
    if dots:
        r = random.Random(seed)
        for _ in range(int(9*s)): a, e = r.uniform(0, 6.28), r.uniform(.2, 1.2); q = s*.82; p = (x+math.cos(a)*math.cos(e)*q, s*.55+math.sin(e)*q*.75, z+math.sin(a)*math.cos(e)*q); B = Brush(np.array(p)-.1, np.array(p)+.1); B.ball(p, .1, dots); w.put(B.o, B.a)
def boulder(w, x, z, s=1, seed=0, y=0, ids=None):
    r = random.Random(seed); B = Brush((x-s*1.4, y-s*.4, z-s*1.4), (x+s*1.4, y+s*1.2, z+s*1.4)); X, Y, Z = B.X-x, (B.Y-y)/.8, B.Z-z; d = np.full(B.a.shape, -9., np.float32)
    for k in range(11): u = r.gauss(0, 1), r.gauss(.15, .8), r.gauss(0, 1); n = math.sqrt(sum(a*a for a in u)); d = np.maximum(d, X*u[0]/n+Y*u[1]/n+Z*u[2]/n-s*r.uniform(.72, 1.05))
    B.paint(d < 0, pal(noise3(B.X, B.Y, B.Z, .5, seed), ids or ROCK)); w.put(B.o, B.a)
def fence(w, pts, h=1.0, step=1.7, rope_top=False, posts=None):
    for (ax, az), (bx, bz) in zip(pts, pts[1:]):
        n = max(1, round(math.hypot(bx-ax, bz-az)/step)); P = [(ax+(bx-ax)*k/n, az+(bz-az)*k/n) for k in range(n+1)]
        for x, z in P: B = Brush((x-.12, 0, z-.12), (x+.12, h+.12, z+.12)); B.paint(True, posts or wood_b); B.paint(B.Y > h, trim if rope_top else wood_c); w.put(B.o, B.a)
        for p, q in zip(P, P[1:]):
            for f in ((.5, .9) if rope_top else (.4, .8)): bar(w, (p[0], h*f, p[1]), (q[0], h*f, q[1]), .05, (red if f > .6 else rope) if rope_top else WOOD[int(p[0]*7) % 3])
def dummy(w, x, z): bar(w, (x, 0, z), (x, 1.9, z), .08); bar(w, (x-.7, 1.35, z), (x+.7, 1.35, z), .07); B = Brush((x-.4, .6, z-.4), (x+.4, 2.2, z+.4)); B.ball((x, 1.12, z), .36, straw, (1, 1.45, .8)); B.ball((x, 1.9, z), .24, rope); B.paint((np.abs(B.Y-1.1) < .05) & (B.a > 0), red); w.put(B.o, B.a)
def rack(w, x, z, wd=2.2, what='sword', n=6):
    """A wooden rack with weapons, facing south."""
    for s in (-1, 1): bar(w, (x+s*wd/2, 0, z), (x+s*wd/2, 1.3, z-.1), .07, wood_b)
    for y in (.45, 1.15): bar(w, (x-wd/2, y, z), (x+wd/2, y, z), .06, wood_b)
    for k in range(n):
        q = x-wd/2+wd*(k+.5)/n
        if what == 'shield' or (what == 'mix' and k % 3 == 2): B = Brush((q-.3, .3, z), (q+.3, 1.1, z+.25)); B.cyl(q, z, 0, 9, 9, 0); d = np.hypot(B.X-q, B.Y-.7); B.paint((d < .3) & (B.Z < z+.18), [red, blue, yellow][k % 3]); B.paint((d < .3) & (d > .22) & (B.Z < z+.2), steel); B.paint((d < .08), gold); w.put(B.o, B.a)
        else: bar(w, (q, .15, z+.12), (q, 1.75, z+.02), .045, steel if what != 'spear' else wood_c); bar(w, (q-.14, 1.3 if what != 'spear' else 1.8, z+.05), (q+.14, 1.3 if what != 'spear' else 1.8, z+.05), .05, gold); 
        if what == 'spear': bar(w, (q, 1.8, z+.02), (q, 2.25, z), .055, steel)
def table(w, x0, z0, x1, z1, h=.85, cloth=None):
    planks(w, x0, h-.13, z0, x1, h, z1)
    for x in (x0+.15, x1-.15):
        for z in (z0+.15, z1-.15): bar(w, (x, 0, z), (x, h-.1, z), .07, wood_b)
    if cloth: B = Brush((x0+.2, h-.35, z0-.06), (x1-.2, h+.06, z1+.06)); B.paint((B.Y > h-.02) | (B.Z < z0) | (B.Z > z1), cloth); w.put(B.o, B.a)
def awning(w, x0, z0, x1, z1, y0, y1, a=None, b=None):
    """A striped cloth from the low south edge (y0) up to the north edge (y1), on four posts."""
    a, b = a or red, b or cream
    for x in (x0+.1, x1-.1): bar(w, (x, 0, z1-.1), (x, y0, z1-.1), .07, wood_b); bar(w, (x, 0, z0+.1), (x, y1, z0+.1), .07, wood_b)
    B = Brush((x0, y0-.35, z0), (x1, y1+.15, z1)); h = y0+(y1-y0)*(z1-B.Z)/(z1-z0); st = np.floor((B.X-x0)/.45) % 2; B.paint((np.abs(B.Y-h) < .07) | ((B.Z > z1-.09) & (B.Y > y0-.22-.08*np.sin(B.X*14)) & (B.Y < y0)), np.where(st > 0, a, b)); w.put(B.o, B.a)
