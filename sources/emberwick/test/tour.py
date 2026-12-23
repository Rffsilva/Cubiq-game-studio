"""Look at every place in the running game: python3 tour.py PROJECT OUT [names]"""
from pt import *
VIEWS = {'beach': (-37.2, 3, 122.4, 300), 'village': (-20, 6, 100, 0), 'stones': (-3.6, 9, 24, 270), 'lowwick': (-70, 6, 10, 180), 'bell': (-118, 1, 4, 180), 'mineyard': (72, 14, 20, 0), 'cinder': (84.4, -5.8, 10, 270), 'cliffroad': (56, 13, -71, 330), 'vane': (105, 48.2, -108, 270), 'gate': (0, 7, -66, 270), 'top': (0, 70.2, -114, 270)}
def tour(project, out, names=None):
    p = Play(project); [p.step(90) for _ in range(7)]
    for c in ('god', 'flame tide', 'flame blast', 'flame gale', 'flame ember'): p.say(c)
    for n in names or VIEWS:
        x, y, z, yaw = VIEWS[n]; p.say(f'tp {x} {y} {z} {yaw}'); p.step(60); p.step(2, yaw=yaw, pitch=-4); print(n, [round(v, 1) for v in p.pos]); p.view(w=640, h=360)
    p.sheet(out, 3); p.close()
if __name__ == '__main__': tour(sys.argv[1], sys.argv[2], sys.argv[3:] or None)
