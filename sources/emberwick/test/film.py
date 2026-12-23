"""Films the game while the AI player plays: python3 film.py PROJECT SCENE OUTDIR [w h]. 15 pictures a second."""
from p2 import *
class Film(Player):
    on = False; late = 0; n = 0; W = 1280; H = 720; most = 9999
    def shoot(s):
        r = s.m.raw('play_view', dict(bot=s.bot, width=s.W, height=s.H, mark_entities=False)); im = [c for c in r['content'] if c['type'] == 'image']
        Image.open(io.BytesIO(base64.b64decode(im[0]['data']))).convert('RGB').save(f'{s.out}/{s.n:05d}.jpg', quality=93); s.n += 1
        if s.n >= s.most: raise SystemExit
    def step(s, n, until=None, **inp):
        if s.late > 0 and s.on: s.late -= n; return super().step(n, until, **inp)      # a scene that starts in the middle of a fight
        if not s.on: return super().step(n, until, **inp)
        r = None; first = True
        while n > 0:
            k = min(2, n); q = dict(inp)
            if not first: q.pop('act', None); q.pop('chat', None); q.pop('choose', None)
            r = super().step(k, **{a: b for a, b in q.items() if b is not None}); s.shoot(); n -= k; first = False
        return r
    def turn(s, ticks, **k):
        if not s.on: return super().turn(ticks, **k)
        for i in range(ticks//2): r = super().turn(2, **k); s.shoot()
        return r
def tp(p, x, y, z, yaw): p.say(f'tp {x} {y} {z} {yaw}'); p.step(45, yaw=yaw, pitch=-6)
S = {}
def scene(secs):
    def f(fn): S[fn.__name__] = (fn, secs); return fn
    return f
@scene(7)
def beach(p): p.go(at('lamp_beach')); p.use(at('lamp_beach')); p.go([-20, 3, 113], fight=False)
@scene(6)
def town(p): tp(p, -14, 3.5, 107, 330); p.on = True; p.go(at('lamp_square'), fight=False)
@scene(6)
def folk(p):
    import math; n = 0
    for who, (x, y, z), yaw, r in (('bram', (-.4, 2.2, 124.6), 270, 2.6), ('etta', (12.12, 4, 89.84), 189, 2.2), ('hob', (17.36, 2.95, 110.55), 184, 2.6)):
        tp(p, x+4.5*math.cos(math.radians(yaw+50)), y+.3, z+4.5*math.sin(math.radians(yaw+50)), yaw+230)
        for i in range(max(1, p.most//3)):
            super(Film, p).step(2); a = math.radians(yaw-28+i*1.1); c = [x+r*math.cos(a), y+1.45, z+r*math.sin(a)]
            q = p.m.raw('play_view', dict(camera=dict(position=c, look_at=[x, y+1.18, z]), width=p.W, height=p.H, mark_entities=False)); im = [c for c in q['content'] if c['type'] == 'image']
            Image.open(io.BytesIO(base64.b64decode(im[0]['data']))).convert('RGB').save(f'{p.out}/{n:05d}.jpg', quality=93); n += 1
@scene(8)
def bell(p): tp(p, -118, .6, -4, 90); p.on = True; p.late = 330; p.boss('bellringer')
@scene(7)
def ice(p): p.say('flame tide'); p.flame = None; tp(p, 115.2, 5.2, 44.6, 180); p.on = True; p.ice([110, 5.1, 45.9]); p.ice([105, 5.1, 43.6])
@scene(8)
def cinder(p): p.say('flame tide'); tp(p, 84.4, -5.8, 2.5, 90); p.on = True; p.late = 330; p.boss('cinder')
@scene(6)
def blast(p):
    for f in ('tide', 'blast'): p.say('flame '+f)
    p.flame = None; tp(p, 45, 9.5, -47, 280); p.on = True; c = at('pass_3'); p.bomb(c); p.bomb(at('pass_1'))
@scene(8)
def vane(p): tp(p, 109, 48.2, -110, 230); p.on = True; p.late = 330; p.boss('vane')
@scene(7)
def wind(p):
    for f in ('tide', 'blast', 'gale'): p.say('flame '+f)
    tp(p, 0, 40.2, -119, 270); p.on = True; p.glide(at('draft_1'), 47, [-.9, 44.5, -116.7])
@scene(14)
def king(p):
    for f in ('tide', 'blast', 'gale'): p.say('flame '+f)
    p.flame = None; tp(p, 0, 70.2, -113, 270); p.on = True; p.late = 420; p.boss('mothking')
FLAGS = dict(beach=0, town=1, folk=1, bell=2, ice=3, cinder=3, blast=5, vane=6, wind=9, king=9)
if __name__ == '__main__':
    n, out = sys.argv[2], sys.argv[3]+'/'+sys.argv[2]; os.makedirs(out, exist_ok=True); p = Film(sys.argv[1]); p.out = out; fn, secs = S[n]
    if len(sys.argv) > 5: p.W, p.H = int(sys.argv[4]), int(sys.argv[5])
    for i in range(7): p.step(90)
    for o in ORDER[:FLAGS[n]]: p.say('flag '+o)
    if n != 'beach': p.say('god')
    p.most = int(os.environ.get("MOST", secs*15)); p.look()
    if n == 'beach': p.on = True
    fn(p); p.close()
