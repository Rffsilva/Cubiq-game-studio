"""Emberwick from the title to the ending, with nothing but the inputs a person has."""
from p2 import *
if __name__ == '__main__':
    p = Player(sys.argv[1])
    for i in range(7): p.step(90)
    p.look(); p.note('start', p.v.get('objective'))
    for fn in (village, lowwick, mine, back, cliffs, tower):
        p.note('=====', fn.__name__, p.v.get('objective'), p.v.get('hp_text'), 'deaths', p.deaths); fn(p)
    p.note('THE END' if p.v.get('ended') else 'not ended', p.v.get('objective'), 'lamps', p.v.get('lamps'), 'glimmers', p.v.get('glimmers'), 'deaths', p.deaths, 'real minutes', round((time.time()-p.t0)/60, 1)); p.close()
