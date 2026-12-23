"""The ground itself, chunk by chunk: grass, earth, rock faces, sand, paths, sea bed, tufts and flowers."""
from terrain import *
from mats import *
flower_w = mat('flower_white', '#dfe3d6', .9); flower_v = mat('flower_violet', '#8f7fc4', .9); reed = mat('reed', '#7c8a55', .9)
BOT = -16.0
def columns(i, k):
    X = ((np.arange(CX)+i*CX+.5)*V)[:, None]; Z = ((np.arange(CZ)+k*CZ+.5)*V)[None, :]; return X, Z
def chunk(i, j, k):
    """Material ids of the untouched ground in chunk (i, j, k), or None when it holds nothing but sea or air."""
    X, Z = columns(i, k); H = ground(X, Z)
    y0 = j*CY*V; y1 = y0+CY*V
    if y1 <= BOT or H.max()+.5 < y0 or H.max() < -6.5: return None
    e = .55; gx = (ground(X+e, Z)-ground(X-e, Z))/(2*e); gz = (ground(X, Z+e)-ground(X, Z-e))/(2*e); slope = np.hypot(gx, gz)
    n1 = noise2(X, Z, 2.6, 1); n2 = noise2(X, Z, .5, 2); n3 = hash2(np.floor(X/V), np.floor(Z/V), 3); n4 = fbm(X, Z, 11, 4, 3); mix = n1*.45+n2*.3+n3*.25
    H = H+(n2-.5)*.10+(n3 > .8)*V*.6*(H > .3)
    grass = pal(np.clip(n4*1.3-.15+(mix-.5)*.5, 0, .999), [grass_c, grass_a, grass_b, grass_d]); 
    bald = (n1*.6+n2*.4) > .73; grass = np.where(bald, pal(n3, DIRT), grass)
    sand = pal(mix, SAND); shore = H < .75+.6*(n1-.4); top = np.where(shore, sand, grass)
    bed = pal(mix, [sand_b, dirt_a, rock_moss]); top = np.where(H < -.5, bed, top)
    r = road(X, Z)+(n2-.5)*.7+(n1-.5)*.6; paved = (r < ROAD_W)&(H > .2); stone = hash2(np.floor(X/.42+n2*.3), np.floor(Z/.42+n1*.3), 9) > .8
    top = np.where(paved, np.where(stone, pal(n3, [stone_b, path_b]), pal(mix, PATH)), top); top = np.where((r >= ROAD_W)&(r < ROAD_W+.45)&(H > .2)&(n3 > .45), dirt_b, top)
    Y = ((np.arange(CY)+j*CY+.5)*V)[None, :, None]; a = np.zeros((CX, CY, CZ), np.uint8)
    h = H[:, None, :]; d = h-Y; solid = (d > 0)&(Y > BOT)
    strata = np.floor((Y+(n1[:, None, :]-.5)*1.2+(X[:, None, :]+Z[:, None, :])*.06)/.55); cr = hash2(strata, np.floor((X-Z)[:, None, :]/1.3+strata*.37), 12)
    rock = pal(np.clip(cr*.75+n3[:, None, :]*.25, 0, .999), [rock_d, rock_b, rock_a, rock_c]).astype(np.uint8)
    face = (slope > 1.25)[:, None, :]
    rock = np.where(face&(np.broadcast_to(n2[:, None, :], rock.shape) > .7)&(cr > .55), rock_moss, rock)
    a[solid] = rock[solid]
    soil = solid&(d < .8)&~face; a[soil] = np.broadcast_to(pal(n3, DIRT)[:, None, :], a.shape)[soil]
    skin = solid&(d < .2)&~face; a[skin] = np.broadcast_to(top[:, None, :], a.shape)[skin]
    cap = solid&(d < .2)&face&(np.broadcast_to((slope < 2.2)[:, None, :], a.shape)); m = cap&(np.broadcast_to(n1[:, None, :], a.shape) > .5); a[m] = np.broadcast_to(grass[:, None, :], a.shape)[m]
    # tufts of grass, flowers, reeds at the water
    g = (~shore)&(~bald)&(~paved)&(r > ROAD_W+.3)&(slope < .9)&(H > .8); tuft = hash2(np.floor(X/V), np.floor(Z/V), 77); dens = .05+.16*(noise2(X, Z, 3.1, 78) > .55)+.12*(n4 > .55)
    t = g&(tuft < dens); th = (.09+.26*hash2(np.floor(X/V), np.floor(Z/V), 79)*noise2(X, Z, 1.7, 80)*1.7)
    m = t[:, None, :]&(d <= 0)&(-d < th[:, None, :]); a[m] = np.broadcast_to(pal(tuft/np.maximum(dens, .01)*.999, [grass_d, grass_b, grass_d, grass_a])[:, None, :], a.shape)[m]
    fl = g&(tuft > .9965)&(noise2(X, Z, 5, 81) > .5); m = fl[:, None, :]&(d <= 0)&(-d < .3); a[m] = grass_b; m = fl[:, None, :]&(-d >= .22)&(-d < .34); a[m] = np.broadcast_to(np.where(noise2(X, Z, 9, 82) > .5, flower_w, flower_v)[:, None, :], a.shape)[m]
    rd = (H > -.5)&(H < .45)&(tuft < .10)&(noise2(X, Z, 4, 83) > .62); m = rd[:, None, :]&(d <= 0)&(Y < (.5+1.1*n3)[:, None, :]); a[m] = reed
    # the sea stands at 0 over the bed
    w = (a == 0)&(Y < 0)&(Y > h); a[w] = water
    return a
