from player import *
import json, os, sys
P = {}
for f in ('nature', 'village', 'lowwick', 'mine', 'cliffs', 'tower'):
    d = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'out', f'places_{f}.json')))
    for q in d if isinstance(d, list) else d['places']: P.setdefault(q['name'], q)
def at(n): return P[n]['pos']
def village(p):
    p.go(at('lamp_beach')); p.use(at('lamp_beach')); p.note('lamps', p.v.get('lamps'), p.v.get('objective'))
    p.go(at('bram')); p.use(at('bram')); p.talk(); p.note(p.v.get('objective'))
    p.go(at('lamp_square')); p.use(at('lamp_square')); p.go(at('etta')); p.use(at('etta')); p.talk(); p.note('buns', p.v.get('buns'))
    p.go(at('pip')); p.use(at('pip')); p.talk(); p.go(at('soot')); p.use(at('soot')); p.go(at('pip')); p.use(at('pip')); p.talk(); p.note('side', p.v.get('side'), 'glimmers', p.v.get('glimmers'))
    p.go(at('lamp_north')); p.use(at('lamp_north')); p.go(at('cross_lamp')); p.use(at('cross_lamp')); p.note('lamps', p.v.get('lamps'), p.v.get('hp_text'))
if __name__ == '__main__':
    p = Player(sys.argv[1])
    for i in range(7): p.step(90)
    p.look(); p.note(p.v.get('objective')); village(p); p.close()
