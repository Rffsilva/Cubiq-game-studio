"""The courtyard's plan in metres (x east, z south): the original's courtyard_layout at 25 px a metre, plus the estate
beyond the west postern. `python3 layout.py` writes it for the scripts (castle_layout.luau)."""
import os
S = 1/25
def r(x, y, w, h): return (x*S, y*S, (x+w)*S, (y+h)*S)          # x0, z0, x1, z1
def c(q): return ((q[0]+q[2])/2, (q[1]+q[3])/2)
OUTLINE = [(x*S, y*S) for x, y in [(-360, -960), (360, -960), (1000, -740), (1300, -400), (1340, 300), (1080, 800), (228, 980), (-228, 980), (-1080, 800), (-1340, 300), (-1300, -400), (-1000, -740)]]
QUARTERS = dict(keep=('The Keep', r(-360, -960, 720, 520)), work=('Work yards', r(-1100, -640, 700, 550)), friends=("Friends' yard", r(400, -720, 830, 650)),
    fighters=("Fighters' row", r(-1290, 20, 950, 410)), market=('Market', r(470, 20, 730, 280)), gates=('The Gates', r(-780, 440, 1560, 560)))
SQUARE = (0, 6, 8.8)
KEEP = r(-360, -960, 720, 520); KEEP_T = 1.6; DOOR = 4.0          # half the opening in the keep's front
PEN = r(-1240, 40, 380, 340); PEN_GATE = (7.6, 13.2)
DUEL = r(700, -370, 500, 300); DUEL_GATE = (-11.6, -6); MARKS = [(33.2, -8.8), (42.8, -8.8)]
STANDS = r(710, -490, 480, 40)
POND = r(-580, -600, 160, 72)
WELL = c(r(-55, 115, 110, 70)); GATE_X = 2.4
# a road's points and half its width
ROADS = [([(0, -2), (0, -17.6)], 2.0), ([(0, 14), (0, 43)], 2.2), ([(-5, 1), (-12, -2.8), (-18, -6.8), (-22.4, -10)], 1.6), ([(5, 1), (11.2, -3.2), (16.8, -9.6), (22, -13.2)], 1.6),
    ([(-8, 10.8), (-16, 10.5), (-25.6, 10.4), (-34, 10.4)], 1.6), ([(8, 10.8), (16, 10.5), (28, 10.2), (42, 10)], 1.6), ([(0, 25.6), (-10, 25.8), (-20, 26)], 1.6), ([(0, 25.6), (10, 26), (18.4, 26.4), (24, 28)], 1.6),
    ([(-8, 2), (-14, -1.7), (-53, -1.7), (-104, -1.7)], 1.4), ([(-62, -1.7), (-62, 14.6), (-101, 14.6)], 1.2), ([(-22.4, -10), (-30, -13.4), (-37, -15)], 1.3), ([(0, 43), (0, 70), (6, 90), (4, 110)], 2.2)]
POSTERN = (-53, -3.6, .2)
# What stands where and changes with the Kingdom: name -> (x, z, w, h, d) of its slot, the middle of its floor.
SLOTS = {
    'keep_w': (-17.2, -36.6, 5.5, 15, 5.5), 'keep_e': (17.2, -36.6, 5.5, 15, 5.5), 'barracks': (-18.2, 2.6, 7.5, 7, 6), 'storehouse': (-31, -27.6, 9.5, 7, 5.5), 'watchtower': (-22.3, -31.2, 5, 15, 5),
    'gate_w': (-5, 41.2, 5, 10, 4), 'gate_e': (5, 41.2, 5, 10, 4),
    'farm': (-70, -10, 13, 7, 10), 'lumber_camp': (-84.5, -10, 13, 7, 10), 'quarry': (-99, -10, 13, 7, 10),
    'plot1': (-69, 7.5, 9, 7.5, 8), 'plot2': (-80.5, 7.5, 9, 7.5, 8), 'plot3': (-92, 7.5, 9, 7.5, 8), 'plot4': (-69, 21.5, 9, 7.5, 8), 'plot5': (-80.5, 21.5, 9, 7.5, 8), 'plot6': (-92, 21.5, 9, 7.5, 8),
    'pile_food': (-31.2, -21.6, 3, 2.5, 2), 'pile_timber': (-18.2, -14.2, 3, 2.5, 2), 'pile_stone': (-35.8, -8, 3, 2.5, 2), 'fish': (-15.3, -20.2, 2.5, 2.5, 1.5), 'kits': (-17.6, -6.2, 2.5, 2.5, 1.2),
    'steel': (-43.4, -4.2, 2, 1.5, 1.2), 'feast': (-32.9, -16.7, 5.4, 1.75, 1.75), 'crates': (40.4, 9.6, 2.5, 2.5, 1.75), 'order': (-32.4, -6.4, 3, 4, 2), 'board': (5, 14.9, 3, 3, 1), 'muster': (-15.6, 14.6, 4, 3, 2),
    'standard_w': (-6.2, -16.6, 1.5, 6, 1.5), 'standard_e': (6.2, -16.6, 1.5, 6, 1.5)}
for _i, (_x, _z) in enumerate([(-6, 18.8), (6, 18.8), (-6, 24.4), (6, 23.2), (-6, 30), (6, 30)]): SLOTS[f'banner{_i+1}'] = (_x, _z, 1.5, 6, 1.5)
for _i, (_x, _z) in enumerate([(-6, -1.2), (6, -1.2), (-9.6, 2.4), (9.6, 2.4), (-10.6, 6.8), (10.6, 6.8)]): SLOTS[f'trophy{_i+1}'] = (_x, _z, 1.5, 2.5, 1.5)
# Everybody and everything one can use: id -> name, where to stand near (x, z), reach in metres, npc (x, z, facing degrees: 90 is south) or None, the verb.
SPOTS = {
    'online': ('Herald', (20.4, -20.6), 2.8, (20.4, -22, 90), 'Talk to the Herald'), 'arena': ('Warden', (-25.8, 26), 2.8, (-25.8, 24.6, 90), 'Talk to the Warden'),
    'duel_pit': ('Pit Marshal', (26, -3.2), 2.8, (26, -4.4, 90), 'Talk to the Pit Marshal'), 'gatekeeper': ('Gatekeeper', (21.6, 28), 2.8, (20.6, 26.6, 60), 'Talk to the Gatekeeper'),
    'armory': ('Armory', (-29.8, 7.4), 2.8, (-29.8, 6.6, 90), 'Open the Armory'), 'blacksmith': ('Celestial Blacksmith', (22.8, 8.4), 2.8, (22.8, 6.4, 90), 'Talk to the Celestial Blacksmith'),
    'kingdom_bank': ('Kingdom Bank', (42.6, 6.4), 2.8, (42.6, 5.4, 90), 'Open the Kingdom Bank'), 'trainer': ('Trainer', (-16.6, 8.6), 2.8, (-17.6, 7.6, 60), 'Talk to the Trainer'),
    'helper': ('Helper', (-6, 11.8), 2.8, (-6, 10.6, 90), 'Talk to the Helper'), 'wardrobe': ('Wardrobe', (7.4, 11.8), 2.6, None, 'Open the Wardrobe'),
    'weapon_master': ('Weapon Master', (-22.6, 15.2), 2.8, (-22.6, 14, 90), 'Talk to the Weapon Master'), 'book': ('Skill book', (-25.4, 9.4), 2.4, None, 'Read the Skill book'),
    'open_world': ('Open World gate', (0, 38.6), 3.6, None, 'Go through the Open World gate'), 'timeline': ('Timeline Manager', (-9.7, 36.4), 2.8, (-9.7, 35.2, 90), 'Talk to the Timeline Manager'),
    'gambler': ('Gambler', (32.4, 8.7), 2.8, (32.4, 6.2, 90), 'Talk to the Gambler'), 'marshal': ('Marshal', (9.2, -20.8), 2.8, (9.2, -22.2, 90), 'Talk to the Marshal'),
    'work_farm': ('Threshing floor', (-26, -19.6), 2.4, None, 'Work the threshing floor'), 'work_lumber': ('Woodyard', (-22.6, -13.8), 2.4, None, 'Work the woodyard'), 'work_quarry': ('Stoneyard', (-37.8, -9.8), 2.4, None, 'Work the stoneyard'),
    'work_build': ('Scaffold', (-29, -9), 2.4, None, 'Work the scaffold'), 'work_pond': ('Fish pond', (-19, -20.2), 2.4, None, 'Fish the pond'), 'work_bench': ("Armourer's bench", (-21.6, -6), 2.2, None, 'Work the bench'),
    'work_stall': ("Merchant's stall", (45.6, 9.8), 2.2, None, 'Mind the stall'), 'work_forge': ('The forge', (-39.4, -4.6), 2.2, None, 'Work the forge'), 'hearth': ('Hearth', (-39.8, -15.6), 2.4, None, 'Cook at the hearth'),
    'feast': ('Long table', (-32.9, -14.9), 2.8, None, 'Eat at the long table'), 'board': ('Deeds board', (5, 16.2), 2.2, None, 'Read the deeds board'), 'stands': ('Spectator stands', (38, -17.2), 4, None, 'Watch from the stands'),
    'throne': ('Throne', (0, -32.4), 3, None, 'Approach the throne'), 'table': ('Castle table', (0, -23.4), 3, None, 'Look at the castle table'), 'roll': ('Roll of fighters', (9, -25), 2.4, None, 'Read the roll of fighters'),
    'map': ('Map table', (-9.6, -24.4), 2.8, None, 'Look at the map table'), 'tree': ('Great Tree', (-9.2, -32.4), 3, None, 'Look at the Great Tree'), 'steward': ('Steward', (5.4, -32), 2.6, (5.4, -34, 90), 'Talk to the Steward'),
    'descent': ('Dungeon gate', (24.4, 29.4), 3, None, 'Go down into the dungeons'), 'deep': ("The Deep's door", (30.6, 28.6), 2.6, None, "Go down into the Deep"), 'survive': ('Survive door', (-29.6, 25), 2.4, None, 'Take the Survive door'),
    'pen': ('Training pen', (-33.2, 10.4), 1.6, None, ''), 'duel0': ('Duel mark', MARKS[0], 1.5, None, 'Take the west mark'), 'duel1': ('Duel mark', MARKS[1], 1.5, None, 'Take the east mark')}
for _i in range(6): _s = SLOTS[f'plot{_i+1}']; SPOTS[f'plot{_i+1}'] = (f'Estate plot {_i+1}', (_s[0], _s[1]-5.2), 3, None, 'Look over the plot')
for _n, _t in (('farm', 'Farm'), ('lumber_camp', 'Lumber camp'), ('quarry', 'Quarry')): SPOTS[_n] = (_t, (SLOTS[_n][0], -3.6), 3, None, f'Look over the {_t.lower()}')
SPOTS['barracks'] = ('Barracks', (-20.8, 6.6), 1.8, None, 'Look over the barracks'); SPOTS['storehouse'] = ('Storehouse', (-31, -23.6), 2, None, 'Look into the storehouse')
SPAWN = (0, 13)
def lua(v):
    if isinstance(v, str): return '"'+v.replace('"', '\\"')+'"'
    if isinstance(v, (int, float)): return f'{round(v, 2):g}'
    if v is None: return 'false'
    if isinstance(v, dict): return '{'+', '.join(f'{k} = {lua(x)}' for k, x in v.items())+'}'
    return '{'+', '.join(map(lua, v))+'}'
def write():
    f = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../games/kingdom-fighters/scripts/castle_layout.luau')
    q = lambda n, w: dict(name=n, **w)
    sp = '\n'.join(f'    {k} = {lua(dict(name=n, x=at[0], z=at[1], reach=rc, npc=(dict(x=np[0], z=np[1], yaw=np[2]) if np else None), verb=vb))},' for k, (n, at, rc, np, vb) in SPOTS.items())
    sl = '\n'.join(f'    {k} = {lua(dict(x=s[0], z=s[1], w=s[2], h=s[3], d=s[4]))},' for k, s in SLOTS.items())
    qu = lua([dict(id=k, name=n, x0=a[0], z0=a[1], x1=a[2], z1=a[3]) for k, (n, a) in QUARTERS.items()])
    box = lambda a: lua(dict(x0=a[0], z0=a[1], x1=a[2], z1=a[3]))
    open(f, 'w').write(f'''-- world: none
-- The courtyard's plan. Made by sources/kingdom-fighters/castle/layout.py. Do not edit.
return {{spawn = {lua(dict(x=SPAWN[0], z=SPAWN[1]))}, square = {lua(dict(x=SQUARE[0], z=SQUARE[1], r=SQUARE[2]))}, keep = {box(KEEP)}, pen = {box(PEN)},
duel = {box(DUEL)}, marks = {lua([dict(x=a, z=b) for a, b in MARKS])}, outline = {lua([dict(x=a, z=b) for a, b in OUTLINE])},
quarters = {qu},
spots = {{
{sp}
}},
slots = {{
{sl}
}}}}
''')
if __name__ == '__main__': write()
