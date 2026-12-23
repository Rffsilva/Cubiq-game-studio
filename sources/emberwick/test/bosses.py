"""Fight all four bosses in turn: python3 bosses.py PROJECT"""
import sys
import p2
from p2 import *
p = Player(sys.argv[1])
for i in range(7): p.step(90)
close = []
def fight(spot, yaw, name, *flames):
    for f in flames: p.say('flame '+f)
    p.say('tp %s %s %s %s' % (*spot, yaw)); p.step(30); p.look()
    print(name, p.boss(name) if hasattr(p, 'boss') else boss(p, name), 'health', p.v.get('hp_text'), flush=True); p.step(200)
for o in ORDER[:2]: p.say('flag '+o)
fight((-118, .6, -4), 90, 'bellringer')
fight((84.4, -5.8, 0), 90, 'cinder', 'tide')
fight((109, 48.2, -110), 230, 'vane', 'blast')
for o in ORDER[:9]: p.say('flag '+o)
fight((0, 70.2, -115), 270, 'mothking', 'gale')
p.close()
