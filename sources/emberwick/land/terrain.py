"""The island's ground: one formula for the height anywhere, used by every part of the map."""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'lib'))
from canvas import *
# ---- the map (metres; x east, z south, the sea is y = 0)
VILLAGE = (0, 92)          # Wickhaven, ground about 4 m; harbour at z 125-140
CROSS = (0, 18)            # the crossroads
GATE = (0, -76)            # the keepers' gate in the cliff under the lighthouse
TOWER = (0, -122); HEAD_Y = 22.0
LAGOON = (-102, 8)         # the drowned village Low Wick
MINE = (108, 20)           # Rootdeep hill; the way in faces west at (78, 22)
SPIRES = (102, -98)        # Windspire cliffs
PASS = (46, -54)           # the rockfall that closes the way to the cliffs
FORD = (52, 40)            # the broken bridge: cross on ice
CHANNEL = [(58, 165), (50, 95), (52, 40), (56, 0), (84, -30), (120, -34), (175, -30)]
RIDGE = [(16, -70), (30, -56), (62, -53), (100, -52), (175, -62)]
ROADS = {
    'main': [(0, 80), (3, 60), (-2, 38), (0, 18), (3, -10), (-3, -40), (0, -66)],
    'west': [(0, 18), (-20, 14), (-42, 18), (-60, 12)],
    'east': [(0, 18), (18, 26), (36, 38), (46, 40)],
    'mine': [(58, 40), (68, 34), (76, 23)],
    'cliffs': [(1, -26), (18, -34), (36, -42), (46, -54), (52, -68), (72, -84), (84, -92)],
    'beach': [(-6, 104), (-22, 116), (-36, 124)],
}
ROAD_W = 1.7

def height(x, z):
    """Ground height in metres at x, z (numbers or numpy arrays that broadcast)."""
    x = np.asarray(x, np.float32); z = np.asarray(z, np.float32)
    ang = np.arctan2(z, x)
    r = np.hypot(x, z*1.02) + 16*(fbm(x+500, z+500, 60, 3, 3)-.5) + 6*np.sin(ang*3+1)
    land = smooth(154, 120, r)                          # 1 inland, 0 at sea
    h = 2.2 + 5.5*smooth(120, 20, r) + 7*(fbm(x, z, 46, 11, 4)-.42)*smooth(130, 80, r)
    h = h*land - 7*(1-land)
    # quiet ground for the village and its harbour
    v = smooth(46, 26, np.hypot((x-VILLAGE[0])/1.25, z-VILLAGE[1])); h = h*(1-v)+(3.4+.012*(VILLAGE[1]-z)*4)*v
    hb = smooth(34, 22, np.hypot(x-4, (z-150)*1.15)); h = h*(1-hb)-5.5*hb
    # the drowned village's lagoon
    d = np.hypot((x-LAGOON[0]), (z-LAGOON[1])*1.05)+5*(noise2(x, z, 14, 21)-.5); l = smooth(50, 42, d); h = np.where(d < 58, np.maximum(h, 1.4*smooth(58, 50, d)+h*smooth(50, 58, d)), h); h = h*(1-l)-2.6*l
    # the mine hill
    d = np.hypot(x-MINE[0], (z-MINE[1])*.92)+7*(fbm(x, z, 18, 31, 3)-.5); hill = 27*smooth(46, 14, d)
    h = np.where(d < 60, np.maximum(h, 4*smooth(60, 48, d)), h)+hill
    # the windy cliffs: a high shelf broken into steps
    d = np.hypot((x-SPIRES[0])*.95, z-SPIRES[1])+9*(fbm(x, z, 20, 41, 3)-.5); s = smooth(56, 47, d); h = h*(1-s)+(11+3.5*np.floor(noise2(x, z, 17, 43)*2.99))*s
    # the sea channel that cuts off the east
    d, _ = seg_dist(x, z, CHANNEL); d = d+3*(noise2(x, z, 9, 51)-.5); c = smooth(9.5, 5.5, d); h = h*(1-c)-3.2*c
    # the ridge that closes the cliffs, too steep to climb
    d, _ = seg_dist(x, z, RIDGE); d = d+2.6*(noise2(x, z, 6, 61)-.5); top = 13+5*fbm(x, z, 15, 62, 3); R = np.where(d < 3.6, 1, np.where(d < 5.2, .55, 0)); h = np.where(R > 0, np.maximum(h, h*0+top*R+4), h)
    # the lighthouse headland: a plateau behind sheer walls
    d = np.hypot(x-TOWER[0], (z-TOWER[1])*.93)+3.2*(noise2(x, z, 8, 71)-.5); H = HEAD_Y+.6*(noise2(x, z, 9, 72)-.5)
    h = np.where(d < 39, np.maximum(h, H), np.where(d < 41.5, np.maximum(h, H*.62), np.where(d < 43, np.maximum(h, H*.3), h)))
    # flat floor and a cut for the gate and the great stair behind it
    ax = np.abs(x-GATE[0]); st = np.clip((GATE[1]-2-z)/22, 0, 1); cut = (ax < 4.2) & (z < GATE[1]+7) & (z > GATE[1]-24)
    y0 = 6.0; h = np.where(cut, y0+(HEAD_Y-y0)*st, h)
    f = smooth(17, 10, np.hypot(x-GATE[0], z-GATE[1]-9)); f = np.where(z > GATE[1]-1, f, 0); h = np.where(z > GATE[1]-1, h*(1-f)+y0*f, h)
    # roads run smooth
    return h

_H = None
def _grid():
    """Heights with the roads pressed into them, every half metre."""
    global _H
    if _H is None:
        p = '/tmp/emberwick-heights.npy'; src = open(__file__).read(); key = str(int(hash2(len(src), sum(map(ord, src)))*1e9))
        if os.path.exists(p+key+'.npy'): _H = np.load(p+key+'.npy'); return _H
        g = np.arange(-200, 200, .5, np.float32); X, Z = g[:, None], g[None, :]; h = height(X, Z).astype(np.float64)
        for name, pts in ROADS.items():
            d, al = seg_dist(X, Z, pts); n = 160
            q = np.linspace(0, 1, n)*(len(pts)-1); i = np.minimum(q.astype(int), len(pts)-2); f = q-i; P = np.array(pts, float); C = P[i]*(1-f)[:, None]+P[i+1]*f[:, None]
            y = height(C[:, 0], C[:, 1]).astype(float); k = np.ones(15)/15; y = np.convolve(np.pad(y, 7, 'edge'), k, 'valid')
            t = np.interp(al, np.linspace(0, 1, n), y); m = smooth(ROAD_W+4.5, ROAD_W+.4, d); 
            if name == 'cliffs': m = np.where(seg_dist(X, Z, RIDGE)[0] < 6.5, smooth(ROAD_W+2.2, ROAD_W+1.8, d), m)
            h = h*(1-m)+t*m
        _H = h.astype(np.float32); np.save(p+key, _H)
    return _H
def ground(x, z):
    """Final ground height (with roads) at x, z: numbers or arrays."""
    H = _grid(); fx = np.clip((np.asarray(x, np.float32)+200)*2, 0, 798.99); fz = np.clip((np.asarray(z, np.float32)+200)*2, 0, 798.99)
    i = fx.astype(int); k = fz.astype(int); a = fx-i; b = fz-k
    # sheer walls stay sheer: no smoothing over a big jump
    h00, h10, h01, h11 = H[i, k], H[i+1, k], H[i, k+1], H[i+1, k+1]; lo = np.minimum(np.minimum(h00, h10), np.minimum(h01, h11)); hi = np.maximum(np.maximum(h00, h10), np.maximum(h01, h11))
    sm = (h00*(1-a)+h10*a)*(1-b)+(h01*(1-a)+h11*a)*b; near = np.where(a < .5, np.where(b < .5, h00, h01), np.where(b < .5, h10, h11))
    return np.where(hi-lo > 1.1, near, sm)
def road(x, z):
    """Distance to the nearest road's middle."""
    return np.minimum.reduce([np.broadcast_to(seg_dist(x, z, p)[0], np.broadcast(np.asarray(x), np.asarray(z)).shape) for p in ROADS.values()])

if __name__ == '__main__':   # a map to look at
    from PIL import Image
    g = np.arange(-190, 190, .5); X, Z = g[None, :], g[:, None]; X, Z = np.broadcast_arrays(X, Z); h = ground(X, Z); gy, gx = np.gradient(h, .5)
    sh = np.clip(.75+.35*(-gx-gy)/np.sqrt(1+gx**2+gy**2), .25, 1.3); c = np.zeros(h.shape+(3,)); c[:] = (96, 128, 84); c[h > 14] = (140, 135, 125); c[h < 1.0] = (200, 185, 140); c[np.hypot(gx, gy) > 1.3] = (110, 105, 100)
    c[road(X, Z) < ROAD_W] = (170, 140, 100); c = c*sh[..., None]; c[h < 0] = np.array((50, 90, 130))*(1+np.clip(h[h < 0], -8, 0)/14)[:, None]
    Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).save('/tmp/map.png')
