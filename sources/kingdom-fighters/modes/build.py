"""Fields of the modes: Survivor's open ground, the siege field, Training Room, Tutorial floors and the duel ring.
python3 ../build.py PROJECT modes. The floors of Survivor's six acts and the seven castles of a siege are prefabs the game
stamps while playing (md_floor_<theme>, md_fort_<who>); the world itself starts with the first of each."""
import os, sys, shutil, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
from canvas import *
G = .25                                # a floor is this deep, its top is the ground (y = 0)
SURV, SIEGE, TRAIN, RING = (400, 0), (-500, 0), (0, 385), (0, 460)
TUT = [(-27, 415), (0, 415), (27, 415)]
THEMES = dict(                         # four tones of ground, a crack or path, something small that shines or stands out
    crypt=(('#4c5340', '#565d45', '#616547', '#474b3c'), '#33362c', '#8b8a5e', 0),
    graveyard=(('#4a4f57', '#555a61', '#60656a', '#434750'), '#2f333b', '#c9c5b2', 0),
    warcamp=(('#6d4a35', '#7a553b', '#855f42', '#60402f'), '#452d22', '#a33a2a', 0),
    troll_caverns=(('#3c4f48', '#455a50', '#4f665a', '#354640'), '#26342f', '#5fc7a6', .5),
    ember_forge=(('#3a3032', '#453739', '#503f3f', '#32292c'), '#d8571f', '#ffb04a', .9),
    dragons_roost=(('#6b6357', '#786f61', '#847a69', '#5e574d'), '#453f38', '#e0b04a', .25))
FORTS = dict(                          # wall, wall light, dark, trim, glow, shape
    kingdom=('#77746f', '#8b8780', '#4d4a48', '#8a1f2d', '#e2b44c', 'stone'),
    goblin=('#6b5236', '#86683f', '#40301f', '#7a7f82', '#9fbf4a', 'planks'),
    skeleton=('#64686b', '#7c8081', '#3f4447', '#d9d3bd', '#4fd0c0', 'slabs'),
    orc=('#5d4029', '#744f31', '#38261a', '#8f2c22', '#e07a34', 'logs'),
    troll=('#56625a', '#6c7a6d', '#39423c', '#4d7a45', '#69d6b4', 'boulders'),
    demon=('#2e272b', '#40353a', '#1c181b', '#5a4a50', '#ff6a24', 'columns'),
    dragonkin=('#7d6f58', '#968668', '#51483b', '#d8a53c', '#ffcf66', 'scales'))
def M(n, c, **k): return mat('md_'+n, c, **k)

def hexes():
    for t, (tones, crack, bit, glow) in THEMES.items():
        for i, c in enumerate(tones): M(f'{t}_{i}', c, rough=.95)
        M(t+'_crack', crack, rough=.9, glow=.6 if t == 'ember_forge' else 0); M(t+'_bit', bit, glow=glow)
    for f, (a, b, c, d, e, _) in FORTS.items():
        M(f+'_wall', a, rough=.95); M(f+'_light', b, rough=.92); M(f+'_dark', c, rough=.95); M(f+'_trim', d, rough=.7); M(f+'_glow', e, glow=.8)
    for n, c in dict(mud='#54422f', mud_dark='#43341f', mud_light='#665138', turf='#5c6740', turf_dark='#4c5636', turf_light='#6d7748', pave='#7a766e', pave_dark='#5f5b55',
        flag='#58555a', flag_light='#69656a', flag_dark='#464349', plat='#767079', sand='#a88b5f', sand_dark='#93784f', sand_light='#ba9e72', wood='#5f432b', wood_light='#7b5938',
        iron='#4a4d52', tent='#7a3428', tent_dark='#592419', cloth='#8f1f2d').items(): M(n, c, rough=.93)
    M('gold', '#d2a344', rough=.4, metal=True); M('rune', '#e6c15e', glow=.55); M('fire', '#ff9a3a', glow=1.); M('fire_core', '#ffe08a', glow=1.)

def tones(*n): return [MATS['md_'+x]['id'] for x in n]
def wrap(x, z, scale, n, seed):
    """Noise that meets itself at the tile's edge (tile = n steps of `scale`)."""
    x = x/scale; z = z/scale; i = np.floor(x).astype(int); j = np.floor(z).astype(int); f = x-i; g = z-j; f = f*f*(3-2*f); g = g*g*(3-2*g)
    h = lambda a, b: hash2((i+a) % n, (j+b) % n, seed)
    return (h(0, 0)*(1-f)+h(1, 0)*f)*(1-g)+(h(0, 1)*(1-f)+h(1, 1)*f)*g
def floor_tile(t):
    """16 x 16 m of an act's ground, as material numbers of this module."""
    q = (np.arange(256)+.5)*V; X, Z = q[:, None], q[None, :]
    n = .6*wrap(X, Z, 4, 4, 1)+.3*wrap(X, Z, 1, 16, 2)+.1*wrap(X, Z, .25, 64, 3)
    ids = tones(*[f'{t}_{i}' for i in range(4)]); a = pal(np.clip((n-.2)/.6, 0, .999), ids)
    k = np.abs(wrap(X, Z, 2, 8, 7)*.7+wrap(X, Z, .5, 32, 8)*.3-.5); a[k < (.016 if t == 'ember_forge' else .012)] = tones(t+'_crack')[0]
    if t in ('crypt', 'graveyard'):                       # old flagstones show through the soil
        i, j = np.floor(X), np.floor(Z); r = np.maximum(np.abs(X-i-.5), np.abs(Z-j-.5)); on = (hash2(i, j, 5) < .28)
        a = np.where(on & (r < .45), pal(hash2(i, j, 6)*np.ones_like(X*Z), ids[1:3]), np.where(on, tones(t+'_crack')[0], a))
    c = hash2(np.floor(X*4), np.floor(Z*4), 9); a[c < .006] = tones(t+'_bit')[0]
    return np.repeat(a.astype(np.uint8)[:, None, :], 4, 1)

def fort(who):
    """A castle's front, 40 x 9 x 5 m: wall, two towers by the gate, two at the ends; the gate's opening is 5 m wide. South (+z) is the attacker's."""
    shape = FORTS[who][5]; B = Brush((-20, 0, 0), (20, 9, 5)); W, L, D, T, GL = tones(*[f'{who}_{p}' for p in ('wall', 'light', 'dark', 'trim', 'glow')])
    X, Y, Z = B.X, B.Y, B.Z; r = lambda s, sc: noise3(X, Y, Z, sc, s)
    top = 4.6; face = 3.6
    if shape == 'stone':
        i = np.floor((X+np.floor(Y/.5)*.45)/.9); j = np.floor(Y/.5); skin = pal(hash2(i, j, 1)*np.ones_like(Z), [W, L, W, D, W]); joint = (np.abs((X+j*.45)/.9-i-.5) > .46) | (np.abs(Y/.5-j-.5) > .43); skin = np.where(joint, D, skin); top = 4.6+.7*((np.floor(X/.8) % 2) == 0)
    elif shape == 'planks':
        i = np.floor(X/.45); skin = pal(hash2(i, np.floor(Y/1.7+hash2(i, 0, 3)*2), 2)*np.ones_like(Z), [W, L, D, W, T]); skin = np.where(np.abs(X/.45-i-.5) > .44, D, skin); top = 3.7+1.6*hash2(i, 0, 4)
    elif shape == 'logs':
        i = np.floor(X/.62); u = np.abs(X/.62-i-.5)*2; skin = np.where(u > .8, D, np.where(u < .35, L, W)); skin = np.where((np.abs(Y-1.2) < .12) | (np.abs(Y-3.2) < .12), T, skin); top = 5.2+.5*hash2(i, 0, 4)-u*.9; face = 3.6-.25*u*u
    elif shape == 'slabs':
        i = np.floor(X/1.5); skin = pal(r(3, .6), [D, W, W, L]); skin = np.where(np.abs(X/1.5-i-.5) > .45, D, skin); top = 3.9+1.8*hash2(i, 0, 4); skin = np.where((hash2(i, 0, 8) < .4) & (np.abs(X/1.5-i-.5) < .05) & (np.abs(Y-2.3) < .8), GL, skin)
    elif shape == 'boulders':
        n = noise3(X, Y, Z, 1.3, 5); skin = np.where(n > .72, T, pal(noise3(X, Y, Z, .5, 6), [D, W, L, W])); top = 4.4+1.1*noise2(X, 0*Z, 1.6, 7); face = 3.3+.7*noise3(X, Y, 0*Z, 1.2, 9)
    elif shape == 'columns':
        i = np.floor(X/.8); u = np.abs(X/.8-i-.5)*2; skin = np.where(u > .86, D, pal(noise3(X, Y, Z, .7, 5), [W, D, W, L])); skin = np.where(np.abs(noise3(X, Y, Z, .9, 11)-.5) < .02, GL, skin); top = 4+2.*hash2(i, 0, 4); face = 3.4+.4*hash2(i, 0, 5)
    else:
        j = np.floor(Y/.4); i = np.floor(X/.6+.5*(j % 2)); u = np.hypot((X/.6+.5*(j % 2)-i-.5), (Y/.4-j-.9)*.8); skin = np.where(u > .62, D, pal(hash2(i, j, 1)*np.ones_like(Z), [W, L, W])); skin = np.where(np.abs(Y-4.3) < .16, T, skin); top = 4.6+.9*(np.abs((X/1.6) % 1-.5) < .16)
    B.paint((Z > 1) & (Z < face) & (Y < top), skin)
    # towers: at the ends and beside the gate
    for x, rad, h in ((-18, 1.9, 7.2), (18, 1.9, 7.2), (-4.4, 1.7, 7.9), (4.4, 1.7, 7.9)):
        q = np.hypot(X-x, Z-2.6); crown = h+.6*((np.floor(np.arctan2(Z-2.6, X-x)/math.pi*6) % 2) == 0) if shape in ('stone', 'scales') else h+(rad-q)*(.9 if shape in ('columns', 'slabs', 'logs') else .3)
        B.paint((q < rad+.25*(np.abs(Y-h+.7) < .25)) & (Y < crown), np.broadcast_to(skin, B.a.shape)); B.paint((q < rad+.3) & (q > rad-.35) & (np.abs(Y-h+.7) < .14), T)
        B.paint((q < rad+.05) & (q > rad-.3) & (Z > 2.6) & (np.abs(X-x) < .16) & (np.abs(Y-4.6) < .5), GL)
    # gatehouse: lintel over a 5 m opening, trim, motif
    B.paint((np.abs(X) < 3.2) & (Y > 4.2) & (Y < 6.4) & (Z > 1) & (Z < 3.9), skin); B.paint((np.abs(X) < 2.7) & (Y < 4.2-.35*(np.abs(X) > 2)-.3*(np.abs(X) > 2.35)), 0)
    B.paint((np.abs(X) < 3.2) & (np.abs(Y-6.3) < .14) & (Z > .9) & (Z < 4), T); B.paint((np.abs(X)+np.abs(Y-5.3) < .62) & (Z > 3.8) & (Z < 4), GL); B.paint((np.abs(X)+np.abs(Y-5.3) < .8) & (np.abs(X)+np.abs(Y-5.3) > .62) & (Z > 3.8) & (Z < 4.05), T)
    # banners on the wall
    for x in (-14.4, -10.8, -7.6, 7.6, 10.8, 14.4): B.paint((np.abs(X-x) < .5) & (Y < 4.1) & (Y > 1.5+.5*np.abs(X-x)) & (Z > face) & (Z < face+.13), T); B.paint((np.abs(X-x)+np.abs(Y-3.1) < .3) & (Z > face) & (Z < face+.19), GL)
    return B.a

def gate(stage):
    """The leaf, 5.4 x 4.3 m, by its damage: 0 whole, 1 cracked, 2 breached, 3 torn away."""
    B = Brush((-2.75, 0, -.35), (2.75, 4.3, .35)); X, Y, Z = B.X, B.Y, B.Z; wd, wl, ir, go, dk = tones('wood', 'wood_light', 'iron', 'gold', 'mud_dark')
    i = np.floor(X/.42); sk = np.where(np.abs(X/.42-i-.5) > .44, dk, pal(hash2(i, 0, 3)*np.ones_like(Y*Z), [wd, wl, wd]))
    B.paint(np.abs(Z) < .2, sk)
    for y in (.6, 2.1, 3.5): B.paint((np.abs(Z) < .28) & (np.abs(Y-y) < .14), ir); B.paint((np.abs(Z) < .34) & (np.abs(Y-y) < .06) & (np.abs((X/.6) % 1-.5) < .11), go)
    B.paint((np.abs(X) < .05) & (np.abs(Z) < .3), dk); B.paint((np.abs(np.hypot(np.abs(X)-.55, Y-1.8)-.22) < .05) & (np.abs(Z) < .34), go)
    n = noise3(X, Y, Z, .55, 21)
    if stage >= 1: B.paint(np.abs(n-.5) < .045, dk)
    if stage >= 2: B.paint((np.hypot(X-.7, Y-1.5) < .85+.6*n) | (np.hypot(X+1.5, Y-3.2) < .3+.6*n), 0)
    if stage >= 3: B.paint((Y > .3+2.2*np.abs(X/2.7)**3+.9*n), 0)
    return B.a

def shard():
    q = (np.arange(24)+.5)/24*2-1; X, Y, Z = q[:, None, None], q[None, :, None], q[None, None, :]; r = np.abs(X)*1.7+np.abs(Y)+np.abs(Z)*1.7
    a = np.zeros((24, 24, 24), np.uint8); a[np.broadcast_to(r < 1, a.shape)] = 1; a[np.broadcast_to(r < .62, a.shape)] = 2; return a
def marker():
    """The glowing ring under a tutorial's marker."""
    q = (np.arange(48)+.5)/48*2-1; r = np.hypot(q[:, None], q[None, :]); on = ((r < 1) & (r > .8)) | (r < .3)
    return np.repeat(on[:, None, :], 2, 1).astype(np.uint8)

def survivor(w):
    cx, cz = SURV; tile = floor_tile('crypt')
    for i in range(8):
        for k in range(8): w.put(np.array([(cx-64+16*i)*16, -4, (cz-64+16*k)*16]).astype(int), tile)
    # the rim: a broken old wall, low on the south side, so nobody walks out and nothing hides a fighter
    W, L, D = tones('graveyard_1', 'graveyard_2', 'graveyard_crack')
    for side in range(4):
        lo, hi = {0: ((-63, 0, -63), (63, 4, -60.2)), 1: ((-63, 0, 60.2), (63, 1.2, 63)), 2: ((-63, 0, -63), (-60.2, 3, 63)), 3: ((60.2, 0, -63), (63, 3, 63))}[side]
        B = Brush((cx+lo[0], lo[1], cz+lo[2]), (cx+hi[0], hi[1], cz+hi[2])); u = B.X if side < 2 else B.Z; h = noise2(u, 0*u, 5, side)*.7+noise2(u, 0*u, 1.1, side+9)*.3
        i = np.floor(u/1.1+.5*(np.floor(B.Y/.55) % 2)); sk = pal(hash2(i, np.floor(B.Y/.55), side)*np.ones_like(B.X*B.Z), [W, L, W, D]); B.paint(B.Y < np.maximum((hi[1])*(.55+.6*h), 1.1), sk); B.to(w)

def siege(w):
    cx, cz = SIEGE; B = Brush((cx-34, -G, cz-46), (cx+34, 0, cz+50)); X, Z = B.X-cx, B.Z-cz; n = fbm(B.X, B.Z, 5, 3); g = noise2(B.X, B.Z, .35, 5)
    B.paint(np.ones_like(X*Z, bool), pal(np.clip(n*.8+g*.2, 0, .999), tones('turf_dark', 'turf', 'turf_light', 'turf', 'turf_dark')))
    for lane in (-9.5, 0, 9.5):
        bend = lane*np.clip((Z+31.25-1)/10, .1, 1); d = np.abs(X-bend-1.2*(noise2(Z*1., 0*X+lane, 7, 4)-.5)); wide = 2.7+.9*noise2(B.X, B.Z, 1.4, 6)
        B.paint((d < wide) & (Z > -31) & (Z < 36), pal(np.clip(noise2(B.X, B.Z, .8, 8)*.6+g*.4, 0, .999), tones('mud_dark', 'mud', 'mud_light', 'mud'))); B.paint((np.abs(np.abs(d)-.8) < .13) & (Z > -29) & (Z < 34) & (g > .3), tones('mud_dark')[0])
    i, j = np.floor(X/.9), np.floor(Z/.9); r = np.maximum(np.abs(X/.9-i-.5), np.abs(Z/.9-j-.5)); fore = (Z < -25.5+1.2*n) & (np.abs(X) < 12+3*n); B.paint(fore, np.where(r > .45, tones('pave_dark')[0], pal(hash2(i, j, 4)*np.ones_like(B.Y), tones('pave', 'pave', 'pave_dark'))))
    B.to(w)
    a = fort('kingdom'); w.put(np.array([(cx-20)*16, 0, (cz-34)*16]).astype(int), a)
    # the sides: earth banks with stakes, the south bank low
    for s in (-1, 1):
        B = Brush((cx+s*22-3.5, 0, cz-34), (cx+s*22+3.5, 3.4, cz+44)); d = s*(B.X-cx)-19.4; h = np.clip(d*.9, 0, 1.6)+1.2*fbm(B.X, B.Z, 4, 9)*np.clip(d, 0, 1); B.paint((B.Y < h) & (d > 0), pal(fbm(B.X, B.Z, 2, 7), tones('turf_dark', 'mud', 'turf', 'turf_light'))); B.to(w)
        for k in range(24): z = cz-29+3*k; capsule(w, (cx+s*20.4, .2, z), (cx+s*(19.6), 1.7, z+.3*math.sin(k)), .12, .05, tones('wood_light')[0])
    B = Brush((cx-22, 0, cz+42.4), (cx+22, 1.1, cz+44)); B.paint(B.Y < .7+.4*noise2(B.X, B.Z, .9, 3), pal(noise2(B.X, B.Y*3, .5, 4), tones('mud', 'wood', 'mud_dark'))); B.to(w)
    # the attackers' camp: tents, a fire, war banners (flat enough to see over)
    te, td, wd, fi, fc, cl = tones('tent', 'tent_dark', 'wood', 'fire', 'fire_core', 'cloth')
    for x, z in ((-15.5, 38.5), (-6, 40), (6, 40), (15.5, 38.5)):
        B = Brush((cx+x-1.9, 0, cz+z-1.9), (cx+x+1.9, 2.6, cz+z+1.9)); q = np.hypot(B.X-cx-x, B.Z-cz-z); a = np.arctan2(B.Z-cz-z, B.X-cx-x); B.paint(q < 1.8*(1-B.Y/2.6), np.where(np.floor(a/math.pi*6) % 2 == 0, te, td)); B.box((cx+x-.35, 0, cz+z-1.9), (cx+x+.35, 1.1, cz+z-.6), td); B.to(w)
    for x in (-11, 11): B = Brush((cx+x-1, 0, cz+36), (cx+x+1, 1.3, cz+38)); B.cyl(cx+x, cz+37, 0, .25, .8, wd); B.cyl(cx+x, cz+37, .2, 1.2, .5, fi, .05); B.cyl(cx+x, cz+37, .2, .8, .25, fc, .05); B.to(w)
    for x in (-19, 19): capsule(w, (cx+x, 0, cz+35), (cx+x, 4.2, cz+35), .1, .08, wd); B = Brush((cx+x-.1, 2, cz+35), (cx+x+.1, 4.1, cz+36.3)); B.paint(B.Y > 2.2+.4*(B.Z-cz-35), cl); B.to(w)
    # braziers before the gate
    for x in (-6.4, 6.4): B = Brush((cx+x-.6, 0, cz-28.6), (cx+x+.6, 1.9, cz-27.4)); c = (cx+x, cz-28); B.cyl(*c, 0, 1, .16, tones('iron')[0]); B.cyl(*c, .9, 1.2, .3, tones('iron')[0], .5); B.cyl(*c, 1.15, 1.8, .36, fi, .05); B.cyl(*c, 1.15, 1.5, .18, fc, .05); B.to(w)

def hall(w, c, hx, hz, pillars=True):
    """A flagstone room with a raised-looking lane and a ring of runes; the south wall is a kerb."""
    cx, cz = c; B = Brush((cx-hx-1, -G, cz-hz-1), (cx+hx+1, 0, cz+hz+1)); X, Z = B.X-cx, B.Z-cz; i, j = np.floor(X/2), np.floor(Z/2); r = np.maximum(np.abs(X/2-i-.5), np.abs(Z/2-j-.5))
    f = pal(np.clip(.6*hash2(i, j, 3)+.4*noise2(B.X, B.Z, .3, 4), 0, .999)*np.ones_like(B.Y), tones('flag_dark', 'flag', 'flag', 'flag_light')); lane = (np.abs(Z) < 4) & (np.abs(X) < hx-3); edge = lane & ((np.abs(Z) > 3.75) | (np.abs(X) > hx-3.25))
    B.paint(np.ones_like(X*Z, bool), np.where(r > .475, tones('flag_dark')[0], f)); B.paint(lane & (r < .475), pal(np.clip(.5*hash2(i, j, 8)+.5*noise2(B.X, B.Z, .3, 5), 0, .999)*np.ones_like(B.Y), tones('flag_light', 'plat', 'plat'))); B.paint(edge, tones('gold')[0])
    q = np.hypot(X, Z); a = np.arctan2(Z, X); ru = tones('rune')[0]; B.paint((np.abs(q-3.5) < .07) | (np.abs(q-3) < .05) | ((q > 3.05) & (q < 3.45) & (np.abs((a/math.pi*10) % 1-.5) < .06)), ru)
    p = [(3*math.cos(-math.pi/2+2*math.pi*(k*2 % 5)/5), 3*math.sin(-math.pi/2+2*math.pi*(k*2 % 5)/5)) for k in range(6)]; d, _ = seg_dist(X, Z, p); B.paint(d < .045, ru); B.to(w)
    wa, wl, wd = tones('kingdom_wall', 'kingdom_light', 'kingdom_dark')
    for lo, hi in (((-hx-1, 0, -hz-1), (hx+1, 4, -hz)), ((-hx-1, 0, hz), (hx+1, .9, hz+1)), ((-hx-1, 0, -hz-1), (-hx, 2.2, hz+1)), ((hx, 0, -hz-1), (hx+1, 2.2, hz+1))):
        B = Brush((cx+lo[0], lo[1], cz+lo[2]), (cx+hi[0], hi[1], cz+hi[2])); u = B.X+B.Z; v = np.floor(B.Y/.5); i = np.floor(u/1+.5*(v % 2)); B.paint(np.ones(B.a.shape, bool), np.where((np.abs(B.Y/.5-v-.5) > .43), wd, pal(hash2(i, v, 2)*np.ones_like(u), [wa, wl, wa]))); B.to(w)
    if not pillars: return
    ir, fi, fc = tones('iron', 'fire', 'fire_core')
    for x, z, br in ((-hx+1.2, -hz+1.2, 0), (hx-1.2, -hz+1.2, 0), (-hx/3, -hz+1.2, 1), (hx/3, -hz+1.2, 1), (-hx+1.2, 0, 1), (hx-1.2, 0, 1)):
        B = Brush((cx+x-.8, 0, cz+z-.8), (cx+x+.8, 4.4, cz+z+.8)); c2 = (cx+x, cz+z)
        if br: B.cyl(*c2, 0, .9, .18, ir); B.cyl(*c2, .8, 1.15, .28, ir, .5); B.cyl(*c2, 1.1, 1.8, .36, fi, .05); B.cyl(*c2, 1.1, 1.45, .18, fc, .05)
        else: B.box((c2[0]-.65, 0, c2[1]-.65), (c2[0]+.65, .4, c2[1]+.65), wl); B.cyl(*c2, .4, 3.8, .48, wa); B.box((c2[0]-.65, 3.7, c2[1]-.65), (c2[0]+.65, 4.1, c2[1]+.65), wl)
        B.to(w)
def ring(w):
    cx, cz = RING; B = Brush((cx-17, -G, cz-14), (cx+17, 0, cz+14)); X, Z = B.X-cx, B.Z-cz; e = (X/14)**2+(Z/10)**2; n = fbm(B.X, B.Z, 2, 12)
    B.paint(e < 1.35, pal(noise2(B.X, B.Z, .6, 3), tones('pave', 'pave_dark', 'pave'))); B.paint(e < 1, pal(np.clip(n, 0, .999), tones('sand_dark', 'sand', 'sand_light', 'sand'))); B.paint((e < 1) & (e > .955), tones('gold')[0])
    q = np.hypot(X, Z); B.paint((np.abs(q-2.2) < .07) | ((np.abs(X) < .05) & (np.abs(Z) < 9.6)), tones('sand_light')[0])
    for x in (-3, 3): B.paint(np.abs(np.hypot(X-x, Z)-.55) < .06, tones('cloth')[0])
    B.to(w); wd, wl, cl, go = tones('wood', 'wood_light', 'cloth', 'gold'); n = 40; P = [(cx+15.4*math.cos(2*math.pi*k/n), cz+11.4*math.sin(2*math.pi*k/n)) for k in range(n)]
    for k in range(n):
        (x, z), (x2, z2) = P[k], P[(k+1) % n]; capsule(w, (x, 0, z), (x, 1.15, z), .11, .09, wd)
        for y in (.5, 1): capsule(w, (x, y, z), (x2, y, z2), .06, .06, wl)
        if k % 5 == 0 and z < cz+2: capsule(w, (x, 0, z), (x, 3.4, z), .08, .07, wd); B = Brush((x, 2, z-.1), (x+.9, 3.3, z+.1)); B.paint(np.abs(B.Y-2.65) < .62-.45*(B.X-x), cl); B.to(w)

def paint():
    hexes(); w = World(); survivor(w); siege(w); hall(w, TRAIN, 14, 10)
    for c in TUT: hall(w, c, 12, 9)
    ring(w); return w

def build(m):
    w = paint(); root = PROJECT(m); os.makedirs(root+'/assets/import', exist_ok=True); f = root+'/assets/import/md.npy'
    names = ['keep']+[None]*len(MATS)
    for n, v in MATS.items():
        names[v['id']] = n; m.call('material_define', dict(name=n, color=v['color'], roughness=v['roughness'], emission=v['emission'], variation=v['variation'], metal=v['metal'], liquid=v['liquid']))
    prefab = lambda a, name, detail=1, nm=None: (np.save(f, a), m.call('voxels_import', dict(path='assets/import/md.npy', materials=nm or ['air']+names[1:], prefab=name, detail=detail, overwrite=True)))
    for t in THEMES: prefab(floor_tile(t), 'md_floor_'+t)
    for t in FORTS: prefab(fort(t), 'md_fort_'+t)
    for s in range(4): prefab(gate(s), f'md_gate_{s}')
    m.call('material_define', dict(name='md_soul', color='#6fb8ff', emission=.9, roughness=.4, variation=0)); m.call('material_define', dict(name='md_soul_core', color='#e4f4ff', emission=1., roughness=.4, variation=0))
    prefab(shard(), 'md_shard', 4, ['air', 'md_soul', 'md_soul_core']); prefab(marker(), 'md_marker', 2, ['air', 'md_rune'])
    m.call('world_open', name='kingdom')
    cols = {}
    for (i, j, k), c in w.c.items():
        if c.any(): cols.setdefault((i, k), {})[j] = c
    for n, ((i, k), col) in enumerate(sorted(cols.items())):
        lo, hi = min(col), max(col); z = np.zeros((CX, CY, CZ), np.uint8); np.save(f, np.concatenate([col.get(j, z) for j in range(lo, hi+1)], axis=1))
        m.call('voxels_import', dict(path='assets/import/md.npy', materials=names, at=[i*16, lo*8, k*16], label=f'modes {i},{k}'))
    os.remove(f)
    if not os.listdir(root+'/assets/import'): os.rmdir(root+'/assets/import')
    print('modes:', len(cols), 'columns,', len(MATS)+2, 'materials')
def PROJECT(m):
    a = m.p.args; return a[a.index('--project')+1]
if __name__ == '__main__':
    from mcp import Mcp
    m = Mcp(os.path.abspath(sys.argv[1])); build(m); m.close()
