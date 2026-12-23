"""Where everything stands in the six lands, in metres from a land's centre (x east, z south).
A land is a fixed, branching map as in the original: the castle gate and the outpost in the south, a trunk to the clearing with
the god's gate and the four braziers, four branches with camps and a field boss's yard at each tip, spurs to spring, mast and dungeon.
Shared by the painter (paint.py) and the rules (land_<id>.luau is written from it)."""
import math
IDS = 'scrapmoor barrowfields warcamp deepmoss ember_marches cinderspine'.split()
RACE = dict(scrapmoor='goblin', barrowfields='skeleton', warcamp='orc', deepmoss='troll', ember_marches='demon', cinderspine='dragonkin')
PURPOSE = dict(scrapmoor='cook gambling smithy bomb_shed pig_pen', barrowfields='ossuary vigil gallows reliquary charnel', warcamp='warband blood_pit war_forge drum_hall wolf_pen',
    deepmoss='stew_pit toll_bridge quarry moss_farm bone_den', ember_marches='cook gambling smithy bomb_shed pig_pen', cinderspine='hatchery scale_forge hoard_cairn sun_shrine frost_cave')
BOSSES = dict(scrapmoor='snaggle fenwick gutrot mazka', barrowfields='choir knell marrow cartographer', warcamp='brakka urzha gorrek hakka',
    deepmoss='mossback boulderchin greasetooth stalagmaw', ember_marches='cinderwick brimstone magistrate axel', cinderspine='skaldrake emberquill ossuun vael')
R = dict(gate=6, out=12.5, hub=17, camp=9.8, yard=14.6, spring=7, mast=7, mouth=7, turn=6.5)
GATE, OUT, HUB = (0, 91), (0, 79), (0, 4)
# trunk: turns between outpost and clearing. branch: camps (x, z, height) in order, the last is the yard; 't' first = only a turn in the road.
# spurs: name -> (from, x, z, height); from = 'trunk0', 'hub' or 'b<branch>.<step>'.
PLAN = dict(
    scrapmoor=dict(h=(.6, .4), trunk=[(-8, 57, .3), (6, 36, .8)],
        branch=[[(-34, 18, .5), (-58, 38, .2), (-72, 70, .4)], [(-36, -14, 1.2), (-66, -12, 1.8), (-80, -44, 1)], [(-6, -32, 1.4), (-26, -58, 2.2), (-50, -80, 1.6)], [(36, -4, 1), (64, -14, .4), (54, -46, 1.2), (74, -76, 2)]],
        spurs=dict(spring=('trunk0', 22, 58, .2), mast=('trunk1', 36, 34, 2.6), mouth=('b2.0', 20, -54, 1.8))),
    barrowfields=dict(h=(.4, 1.4), trunk=[(10, 58, .6), (0, 36, 1)],
        branch=[[(38, 14, 1.2), (66, 24, .8), (70, 60, .3)], [(32, -26, 2), (60, -30, 2.6), (78, -64, 3)], [(-14, -34, 2.2), (6, -60, 1.6), (34, -82, 1)], [(-38, 2, 1), (-66, -8, .5), (-46, -40, 1.2), (-72, -70, 1.8)]],
        spurs=dict(spring=('trunk1', -30, 38, .8), mast=('b3.1', -80, 22, 2.8), mouth=('trunk0', 38, 48, .5))),
    warcamp=dict(h=(.6, .8), trunk=[(-6, 60, .6), (-6, 38, .6)],
        branch=[[(34, 22, 1.2), (52, 50, 1.8), (80, 72, 1.4)], [(40, -14, 1.6), (74, -8, 2.4), (76, -44, 3)], [(4, -34, 1.4), (30, -56, 2), (18, -84, 2.8)], [(-40, 8, .6), (-70, 22, .3), (-78, -14, 1), (-50, -46, 1.8)]],
        spurs=dict(spring=('trunk0', -38, 62, .4), mast=('b3.2', -86, -50, 3), mouth=('b2.0', -22, -58, 1.6))),
    deepmoss=dict(h=(.5, 1), trunk=[(8, 57, .5), (-4, 37, .8)],
        branch=[[(-36, 26, .6), (-54, 54, .4), (-82, 74, .8)], [(-40, -10, 2), (-74, -2, 2.8), (-78, -38, 3)], [(12, -34, 1.8), (-14, -56, 2.6), (-36, -82, 2)], [(38, 10, .8), (64, -10, .4), (50, -42, 1.4), (76, -72, 2.2)]],
        spurs=dict(spring=('b3.0', 52, 40, .3), mast=('b3.1', 86, 14, 3), mouth=('b2.0', 24, -66, 1.2))),
    ember_marches=dict(h=(.8, 1.6), trunk=[(-10, 58, .8), (4, 38, 1.2)],
        branch=[[(38, 20, 1.4), (68, 34, 1), (62, 72, .8)], [(36, -18, 2.2), (68, -14, 2.8), (80, -50, 2)], [(-4, -36, 2.4), (18, -62, 3), (48, -82, 2.4)], [(-38, -4, 1.2), (-52, -36, 2), (-78, -14, 1.4), (-76, 34, .8)]],
        spurs=dict(spring=('trunk0', -42, 54, .8), mast=('b3.1', -36, -68, 3.2), mouth=('b0.0', 40, 48, 1))),
    cinderspine=dict(h=(.6, 2), trunk=[(6, 57, 1), (-8, 38, 1.6)],
        branch=[[(-38, 16, 1.6), (-70, 28, 1), (-66, 68, .6)], [(-34, -24, 2.6), (-68, -22, 3.2), (-80, -58, 2.6)], [(6, -34, 2.8), (-18, -60, 3.6), (-2, -83, 4)], [(40, 4, 1.8), (70, 16, 1.2), (72, -24, 2.4), (50, -62, 3.2)]],
        spurs=dict(spring=('trunk0', 36, 60, .6), mast=('b0.1', -36, 46, 3), mouth=('b2.0', 26, -36, 2.2))))

def land(i):
    """nodes: name -> (x, z, radius, height); roads: (a, b) names; camps in the original's order (camps along the branches, then the yards)."""
    P = PLAN[IDS[i]]; ho, hh = P['h']; N = dict(gate=(*GATE, R['gate'], ho), out=(*OUT, R['out'], ho), hub=(*HUB, R['hub'], hh)); E = [('gate', 'out')]; last = 'out'
    for k, (x, z, h) in enumerate(P['trunk']): N[f'trunk{k}'] = (x, z, R['turn'], h); E.append((last, f'trunk{k}')); last = f'trunk{k}'
    E.append((last, 'hub')); purposes = PURPOSE[IDS[i]].split(); camps = []; yards = []; loops = []; n = 0
    for b, br in enumerate(P['branch']):
        last = 'hub'; loop = []
        for k, (x, z, h) in enumerate(br):
            y = k == len(br)-1; name = f'b{b}.{k}'; N[name] = (x, z, R['yard' if y else 'camp'], h); E.append((last, name)); last = name
            if y: yards.append(dict(node=name, x=x, z=z, h=h, boss=BOSSES[IDS[i]].split()[b]))
            else: camps.append(dict(node=name, x=x, z=z, h=h, purpose=purposes[n % 5], branch=b)); loop.append((x, z)); n += 1
        loops.append(loop)
    for s, (a, x, z, h) in P['spurs'].items(): N[s] = (x, z, R[s], h); E.append((a, s))
    return dict(id=IDS[i], race=RACE[IDS[i]], cx=600*(i+1), cz=1200, nodes=N, roads=E, camps=camps, yards=yards, loops=loops)
WIDE = 5.2          # half the width of an open road
def check():
    for i in range(6):
        L = land(i); N = L['nodes']; near = {frozenset(e) for e in L['roads']}
        for a in N:
            for b in N:
                if a < b and frozenset((a, b)) not in near and {a, b} != {'gate', 'trunk0'}:
                    d = math.hypot(N[a][0]-N[b][0], N[a][1]-N[b][1])-N[a][2]-N[b][2]
                    if d < 4: print(L['id'], a, b, 'too close', round(d, 1))
            for e in L['roads']:
                if a in e: continue
                (x0, z0), (x1, z1) = N[e[0]][:2], N[e[1]][:2]; dx, dz = x1-x0, z1-z0; t = max(0, min(1, ((N[a][0]-x0)*dx+(N[a][1]-z0)*dz)/(dx*dx+dz*dz))); d = math.hypot(N[a][0]-x0-dx*t, N[a][1]-z0-dz*t)-N[a][2]-WIDE
                if d < 3 and not (a in ('out', 'gate')): print(L['id'], a, e, 'road too close', round(d, 1))
            if max(abs(N[a][0]), abs(N[a][1]))+N[a][2] > 99: print(L['id'], a, 'over the edge')
if __name__ == '__main__': check()
