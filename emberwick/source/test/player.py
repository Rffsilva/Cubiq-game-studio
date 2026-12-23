"""An AI player for Emberwick: walks by the engine's path finder, fights what it meets, uses the
flames as the game teaches them. Everything goes through the same inputs a person has."""
from pt import *
import math, time, json
FOES = {'gloomling', 'spitter', 'husk', 'moth'}
def flat(a, b): return math.hypot(a[0]-b[0], a[2]-b[2])
class Player(Play):
    def __init__(s, *a, **k):
        super().__init__(*a, **k); s.t0 = time.time(); s.flame = 'ember'; s.freed = False; s.deaths = 0; s.trace = []; s.skip = {}; s.tick = 0
    def turn(s, ticks, **k):
        r = s.m.call('play_turn', dict(bot=s.bot, ticks=ticks, map=0, things=1, paths=0, format='json', **k)); return r
    def look(s):
        st = s.state(); s.tick = st.get('tick'); s.b = b = next(b for b in st['bots'] if b['name'] == s.bot); s.pos = b['pos']; s.v = b.get('screen_values', {}); s.ents = st['entities']; return s.v
    def foes(s, r=13):
        s.look(); l = [(math.dist(e['pos'], s.pos), e) for e in s.ents if e.get('kind') in FOES and (e.get('props') or {}).get('hp', 1) > 0 and not (e.get('props') or {}).get('dead')]
        return sorted([q for q in l if q[0] < r and abs(q[1]['pos'][1]-s.pos[1]) < 5], key=lambda q: q[0])
    def pick(s, f):
        n = ['ember', 'tide', 'blast', 'gale'].index(f)+1
        if s.flame != f: s.step(2, act=f'key{n}'); s.flame = f
    def note(s, *t): print(f'[{(s.tick or 0)/30:.0f} s]', *t, flush=True)
    def fight(s, r=10, limit=70):
        """Fight until nobody near is left. Rolls away from blows, steps in, three swings. A foe it cannot get to is left alone."""
        n = 0; best = {}
        while n < limit:
            f = [q for q in s.foes(r) if s.skip.get(q[1]['id'], -1) < s.tick]
            if s.dead(): return False
            if not f: return True
            d, e = f[0]; at = [e['pos'][0], e['pos'][1]+.6, e['pos'][2]]; n += 1; i = e['id']; hp = (e.get('props') or {}).get('hp', 0); b = best.setdefault(i, [d, hp, 0])
            if d < b[0]-.3 or hp < b[1]: b[:] = [min(d, b[0]), hp, 0]
            else: b[2] += 1
            if b[2] > 9: s.skip[i] = s.tick+600; continue
            if s.v.get('hp', 100) < 45 and (s.v.get('buns') or 0) > 0: s.step(4, act='key5')
            if d > 4 and s.v.get('fuel', 0) > 20: s.pick('ember'); s.step(14, act='secondary', aim_at=at)
            elif d > 2.0: s.step(8, toward=e['pos'], run=True)
            else:
                s.step(15, act='primary', aim_at=at)
                if n % 4 == 0: a = math.atan2(s.pos[2]-e['pos'][2], s.pos[0]-e['pos'][0]); s.step(12, act='drop', move=[math.cos(a), math.sin(a)])
        return False
    def ice(s, to, limit=14):
        """Over black water: freeze a strip ahead, walk it, freeze the next."""
        s.look()
        for i in range(limit):
            if flat(s.pos, to) < 1.0: return True
            if s.v.get('fuel', 0) < 25: s.step(60); s.look()
            s.pick('tide'); s.step(20, act='secondary', aim_at=[to[0], s.pos[1]-.2, to[2]]); d = flat(s.pos, to)
            s.step(int(min(d, 4.5)/3.3*30), toward=list(to)); s.look()
            if d < 2.5: s.step(25, toward=list(to), jump=True); s.look()
            if s.trace is not None and '-v' in sys.argv: print('   ice', [round(v, 1) for v in s.pos], s.v.get('hp'), s.v.get('fuel'), flush=True)
        return False
    def shot(s, b, tries=4):
        """A bolt at a brazier, again until it burns."""
        for i in range(tries):
            s.look()
            if s.v.get('fuel', 0) < 25: s.step(90); s.look()
            if any(e['kind'] == 'brazier_lit' and math.dist(e['pos'], b) < .6 for e in s.ents): return True
            s.pick('ember'); s.step(20, act='secondary', aim_at=[b[0], b[1]+.9, b[2]]); s.step(30)
        return False
    def bomb(s, at, stand=None):
        if stand: s.go(stand, near=.8)
        s.pick('blast')
        s.look()
        if s.v.get('fuel', 0) < 45: s.step(120)
        s.step(6, act='secondary', aim_at=list(at)); s.step(90); s.look()
    def glide(s, draft, top, to, up=8):
        """Step into an updraft, hold jump up to `top`, then glide to `to`."""
        if s.pos[1] > to[1]+1.5: return True      # already carried past it
        if abs(draft[1]-s.pos[1]) < 1.5: s.freed = True; s.go(draft, near=.6, fight=False); s.freed = False
        s.step(8, jump=True)
        for i in range(60):
            s.step(6, toward=[draft[0], top, draft[2]] if flat(s.pos, draft) > .5 else None, jump=True) if flat(s.pos, draft) > .5 else s.step(6, jump=True)
            if s.pos[1] > top: break
        for i in range(40):
            if flat(s.pos, to) < .8: break
            s.step(5, toward=list(to), jump=True)
        s.step(20); s.look(); s.note('glided to', [round(v, 1) for v in s.pos], 'wanted', [round(v, 1) for v in to]); return flat(s.pos, to) < 2.5 and abs(s.pos[1]-to[1]) < 2
    def dead(s): return bool(s.v.get('dead')) or s.v.get('hp', 1) <= 0
    def go(s, to, near=1.2, limit=40, fight=True, run=True):
        """Walk to a point; fight on the way."""
        last = None; still = 0
        for i in range(limit):
            if flat(s.pos, to) < near and abs(s.pos[1]-to[1]) < 2.2: return True
            t0 = time.time(); r = s.turn(45 if not still else 120, go_to=list(to), do=dict(run=run)); s.look(); q = str((r.get('data') or r).get('stopped_because') or '')[:110]
            if s.trace is not None: s.trace.append(([round(v, 1) for v in s.pos], round(time.time()-t0, 1), q)); print('   .', s.trace[-1], 'foes', [(e['kind'], round(d, 1)) for d, e in s.foes(9)], s.v.get('hp'), flush=True) if '-v' in sys.argv else None
            if fight and any(s.skip.get(e['id'], -1) < s.tick for d, e in s.foes(8)): s.fight()
            if s.dead(): s.deaths += 1; s.note('fell at', [round(v) for v in s.pos]); s.step(150); s.look()
            if last and math.dist(last, s.pos) < .4:
                still += 1
                if still == 2: s.step(20, toward=list(to), jump=True, run=True)
                if still > 4:
                    s.note('stuck at', [round(v, 1) for v in s.pos], 'on the way to', [round(v, 1) for v in to], 'dist', round(flat(s.pos, to), 1))
                    if s.freed: return False
                    s.freed = True; s.step(4, act='inventory'); s.step(4, click='to_lamp'); s.step(20); s.look(); s.note('went back to the last lamp', [round(v, 1) for v in s.pos]); ok = s.go(to, near, limit, fight, run); s.freed = False; return ok
            else: still = 0
            last = s.pos
        s.note('gave up on', to, 'at', [round(v, 1) for v in s.pos]); return False
    def use(s, at=None):
        if at: s.step(3, aim_at=list(at))
        s.step(5, act='interact', **(dict(aim_at=list(at)) if at else {})); s.step(45); s.look()
    def talk(s, limit=12):
        for i in range(limit):
            s.look(); d = s.b.get('conversation') or s.b.get('dialogue')
            if not d: return i
            s.step(4, choose=1); s.step(6)
        return limit
def boss_of(s):
    return next((e for e in s.ents if e.get('kind') == 'boss' and not (e.get('props') or {}).get('dead')), None)
def rings(s):
    return [m for m in (s.b.get('marks') or []) if m.startswith('ring') and 'red' in m]
def boss(s, name, limit=220):
    """Keep close, hit when it is open or has just struck, roll out of red rings."""
    start = s.tick; seen = False; opens = 0
    for i in range(limit):
        s.look(); e = boss_of(s)
        if s.dead(): s.deaths += 1; s.note('killed by', name, 'left', s.v.get('boss_hp')); return False
        if not e or s.v.get('boss') is None:
            if seen and left > 16: s.note(name, 'has gone back to its place with', left, 'left'); return False      # the player died or was carried away: it heals
            if seen and s.v.get('hp', 100) > 0 and s.dead(): return False
            if seen: s.note('beat', name, 'in', round((s.tick-start)/30), 's, health', s.v.get('hp_text')); return True
            s.step(10); continue
        seen = True; left = float(s.v.get('boss_hp') or 0); d = flat(e['pos'], s.pos); mid = [e['pos'][0], e['pos'][1]+1.4, e['pos'][2]]; marks = s.b.get('marks') or []; opened = any('"OPEN"' in m for m in marks); opens += opened
        coal = next((x for x in s.ents if x.get('kind') == 'burning_coal'), None); dark = [x for x in s.ents if x.get('kind') == 'mirror']
        if i % (6 if name == 'mothking' else 25) == 0: s.note(name, 'at', [round(v, 1) for v in e['pos']], 'left', s.v.get('boss_hp'), 'me', [round(v, 1) for v in s.pos], s.v.get('hp_text'), 'open' if opened else '', 'dark', len(dark), 'fuel', s.v.get('fuel'))
        if s.v.get('hp', 100) < 50 and (s.v.get('buns') or 0) > 0: s.step(4, act='key5')
        if name == 'mothking' and s.pos[1] < 68.5: s.go([0, 70, -115], near=2, fight=False); continue
        if name == 'mothking' and dark and not opened:
            m = min(dark, key=lambda x: flat(x['pos'], s.pos)); s.pick('ember'); t = [m['pos'][0], m['pos'][1]+1.1, m['pos'][2]]
            if flat(m['pos'], s.pos) > 6: s.step(12, toward=m['pos'], run=True)
            elif s.v.get('fuel', 0) > 12: s.step(14, act='secondary', aim_at=t)
            elif d < 3 and e['pos'][1] < s.pos[1]+1.5: s.step(14, act='primary', aim_at=mid)
            else: s.step(12, toward=[0, 70, -114.5] if flat(s.pos, [0, 0, -114.5]) > 2 else [6, 70, -117], run=True)
            continue
        if coal and not opened and flat(coal['pos'], s.pos) < 9:
            if flat(coal['pos'], s.pos) > 1.8: s.step(8, toward=coal['pos'], run=True)
            else: s.step(16, act='primary', aim_at=[coal['pos'][0], coal['pos'][1]+.6, coal['pos'][2]])
            continue
        if name == 'vane' and not opened and 2.5 < d < 9 and s.v.get('fuel', 0) > 30:      # stone feathers: bombs do more than the pole
            s.pick('blast'); s.step(14, act='secondary', aim_at=mid); continue
        danger = any(m.startswith('ring') and ('red' in m or 'orange' in m) for m in marks)
        if opened or not danger:
            if d > 2.4: s.step(8, toward=e['pos'], run=True)
            else: s.step(14, act='primary', aim_at=mid)
        else:
            a = math.atan2(s.pos[2]-e['pos'][2], s.pos[0]-e['pos'][0]); s.step(12, act='drop', move=[math.cos(a), math.sin(a)]); s.step(10, move=[math.cos(a+1.2), math.sin(a+1.2)], run=True)
    s.note('no end with', name); return False
Player.boss = boss
