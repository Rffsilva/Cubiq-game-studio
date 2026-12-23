"""One stage of the game at a time: python3 p2.py PROJECT village|lowwick|mine|back|cliffs|tower|king [god] [-v]
Needs the chat commands of cheat.luau in the project (test/copy.sh makes such a copy)."""
from p1 import *
ORDER = ['lamp', 'bram', 'tide', 'ford', 'blast', 'pass', 'gale', 'gate', 'climb', 'king', 'maren']
def arena(p, spot, near, name):
    for i in range(6):
        p.go(spot, near=near, limit=80)
        if p.boss(name): return True
        p.step(150); p.look(); p.note('again', name, [round(v, 1) for v in p.pos], p.v.get('hp_text'))
        if i > 1 and flat(p.pos, spot) > 25: break
    raise SystemExit('gave up on '+name)
def lamp(p, n):
    p.go(at(n)); p.use(at(n)); p.note(n, p.v.get('lamps'), p.v.get('objective'), p.v.get('hp_text'))
def lowwick(p):
    for n in ('lw_shore', 'lw_loft', 'lw_netyard', 'lw_square_gate'): p.go(at(n)); p.use(at(n)); p.note(n, p.v.get('lamps'), p.v.get('hp_text'))
    arena(p, [-118, .5, 0], 3, 'bellringer'); p.step(150); p.go(at('tide_flame'), near=1.6); p.use(at('tide_flame')); p.step(270); p.look(); p.note(p.v.get('objective'), p.v.get('flame_name'))
def mine(p):
    p.go([49, .5, 40.5], near=1.6, limit=120); p.ice([57, .5, 42.6]); lamp(p, 'mine_mouth_lamp'); lamp(p, 'mine_first_hall_lamp')
    p.go([115.2, 5.1, 44.6], near=.9); p.ice([110, 5.1, 45.9]); p.ice([105, 5.1, 43.6]); p.fight(); p.ice([92.8, 5.1, 43.7]); lamp(p, 'mine_lamp_room_lamp')
    for n in ('mine_brazier_1', 'mine_brazier_2', 'mine_brazier_3'): b = at(n); p.go([90.8, 3.5, 31.2], near=.8); p.shot(b)
    p.look(); p.note('note:', p.v.get('note')); p.step(90)
    for n in ('mine_cavern_lamp', 'mine_husk_lamp', 'mine_lake_lamp', 'mine_furnace_lamp'): lamp(p, n)
    arena(p, [84.4, -6, 2], 2.5, 'cinder'); p.step(150); p.go(at('mine_blast_flame'), near=1.6); p.use(at('mine_blast_flame')); p.step(270); p.look(); p.note(p.v.get('objective'), p.v.get('flame_name'))
def back(p):
    p.go([84, -5.6, 20.6], near=.8); p.bomb(at('mine_crack_lesson')); p.go([87, -6, 30.6], near=1); p.bomb(at('mine_crack_shaft')); p.go([81.8, 10, 30], near=1.2)
    p.go([98.4, 10, 34], near=1.2); p.bomb(at('mine_crack_first_hall')); p.go(at('mine_mouth_lamp')); p.go(at('tam')); p.use(at('tam')); p.talk(); p.note(p.v.get('objective'), p.v.get('hp_text'))
def cliffs(p):
    p.go(at('pass_lamp')); p.use(at('pass_lamp')); p.pick('blast')
    for i in range(4): c = at('pass_3' if i < 2 else 'pass_1'); p.go([45, 9, -48], near=3); p.step(30, act='secondary', aim_at=c); p.step(60)
    p.look(); p.note('objective', p.v.get('objective'))
    for n in ('clearing_lamp', 'stair_stone_lamp', 'mill_lamp', 'ledge_lamp', 'arena_lamp'): p.go(at(n)); p.use(at(n)); p.note(n, p.v.get('hp_text'))
    arena(p, [109, 48, -112], 2.5, 'vane'); p.step(150); p.go(at('gale_flame'), near=1.6); p.use(at('gale_flame')); p.step(330); p.look(); p.note(p.v.get('objective'), p.v.get('flame_name'))
def third(p): p.look(); return any(e['kind'] == 'brazier_lit' and math.dist(e['pos'], at('lamp_stair_3')) < .6 for e in p.ents)
def tower(p):
    if p.pos[0] > 60:      # home on the new flame: off the edge of the arena and down to the pass
        p.go([101, 48, -106], near=.8); p.step(3, toward=[88, 0, -97], jump=True, run=True)
        for to in ([88, 0, -97], [34.5, 0, -43.6]):
            for i in range(60):
                p.step(10, toward=to, jump=True, run=True)
                if flat(p.pos, to) < 1.5: break
        p.step(90); p.look(); p.note('glided home to', [round(v, 1) for v in p.pos], p.v.get('hp_text')); p.go(at('pass_lamp')); p.use(at('pass_lamp'))
    p.go([0, 6, -74], near=1.5); p.use([0, 7.5, -75.4]); p.step(330); p.look(); p.note(p.v.get('objective'))
    lamp(p, 'keepers_yard'); p.go([0, 22, -113], near=1); T = (0, -122); pt = lambda a, r, y: [T[0]+math.cos(math.radians(a))*r, y, T[1]+math.sin(math.radians(a))*r]
    p.ice(pt(268, 5.6, 22)); lamp(p, 'tower_store')
    c = at('tower_rubble_1'); p.go([c[0], 28, c[2]+3.2], near=.9); p.bomb([c[0], c[1]-.4, c[2]]); p.go(pt(230, 5.5, 32), near=2)
    c = at('tower_rubble_2'); p.go([c[0], 34, c[2]-3.4], near=.9); p.bomb([c[0], c[1]-.4, c[2]]); lamp(p, 'broken_shaft')
    lit = False
    for i in range(40):      # up the broken shaft on the wind; whoever falls down the hole starts again from the floor he lands on
        y = p.pos[1]
        if y > 62: break
        if y < 43: p.glide(at('draft_1'), 47, pt(100, 5.4, 44.5))
        elif y < 50 and flat(p.pos, [0, 0, -122]) > 2.6: p.glide(at('draft_2'), 52.5, pt(250, 5.6, 51))
        elif y < 56: p.fight(); p.shot(at('lamp_stair_3')); p.glide([0, 49, -122], 58.6, pt(300, 5.2, 57))
        elif not lit: p.freed = True; p.go(at('clock_floor')); p.freed = False; lit = p.pos[1] > 56; lit and lamp(p, 'clock_floor')
        else:
            for n in ('lamp_stair_1', 'lamp_stair_2'):
                p.freed = True; p.go(pt(300, 4.1, 57), near=.5, limit=8); p.freed = False
                if p.pos[1] > 56: p.shot(at(n)); p.note(n, p.v.get('note'))
            if not third(p):      # over the rail and down the hole
                p.step(8, toward=[0, 0, -122], jump=True, run=True); p.step(14, toward=[0, 0, -122], run=True); p.step(30); p.look(); p.note('down to the third bowl', [round(v, 1) for v in p.pos]); continue
            p.step(60); p.freed = True; p.go(at('watch_room')); p.freed = False
    lamp(p, 'watch_room')
    king(p)
def king(p):
    arena(p, [0, 70, -115], 3, 'mothking'); p.step(240); p.go(at('maren')); p.use(at('maren')); p.talk(); p.go(at('great_lamp'), near=2.2); p.use(at('great_lamp')); p.step(900); p.look(); p.note('ended', p.v.get('ended'), p.v.get('objective'))
STAGES = dict(village=(village, None, 0), lowwick=(lowwick, (-28, 6.6, 17.5), 2), mine=(mine, (40, 8, 30), 3), cliffs=(cliffs, (30, 8, -38), 5), back=(back, (84, -5, 17), 5), king=(king, (0, 70, -113), 9), tower=(tower, (0, 6, -60), 7))
if __name__ == '__main__':
    n = sys.argv[2]; fn, start, k = STAGES[n]; p = Player(sys.argv[1])
    for i in range(7): p.step(90)
    for o in ORDER[:k]: p.say('flag '+o)
    for i, f in enumerate(('tide', 'blast', 'gale')):
        if k > (2, 4, 6)[i]: p.say('flame '+f); p.say('set boss_'+('bellringer', 'cinder', 'vane')[i])
    if 'god' in sys.argv: p.say('god')
    if start: p.say('tp %s %s %s 0' % tuple(start)); p.step(60)
    p.flame = None; p.look(); p.note(n, p.v.get('objective'), [round(v, 1) for v in p.pos]); fn(p); p.close()
