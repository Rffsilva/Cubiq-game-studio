"""The trolls: soldiers, the four named fighters, the bosses of the Caverns and the Deepmoss, Ulgrim, and what belongs to their fights."""
from b2_kit import *
RACE = 1.4
def size(unit, tall=1.75): return RACE*unit/100
W = (.02, -.1, 0)      # where a troll's fist holds
def club(b='bark', d='bark_d', l='bark_l', n=1.0, stud='iron_l'): return f'''  tube -0.2,0,0 0.3,0,0 {.62*n},0.01,0 {.92*n},0,0 r=0.045,0.05,0.12,0.13 color={b}
  tube -0.22,0,0 -0.12,0,0 r=0.06 color={d}
  ring r=0.062 thick=0.03 at=0.05+0.09*i,0,0 aim=1,0,0 copies=2 color=strap
  use spike x={.7*n}+0.12*(i%2) y=0.1*cos(i*72) z=0.1*sin(i*72) dx=0 dy=0.1*cos(i*72) dz=0.1*sin(i*72) r=0.035 c={stud} copies=5'''
def maul(head, shaft='bark', ln=1.0): return f'''  tube -0.3,0,0 {ln},0,0 r=0.042,0.05 sides=7 color={shaft}
  ring r=0.055 thick=0.03 at=-0.24+0.1*i,0,0 aim=1,0,0 copies=2 color=strap
{head}'''
def bow(c='bark', s='cream', tip='moss', k=1.0, g=.05): return f'''  tube 0.0,{.0},{-.62*k} 0.2,0,{-.42*k} 0.27,0,{-.15*k} 0.2,0,0 0.27,0,{.15*k} 0.2,0,{.42*k} 0.0,0,{.62*k} r=0.02,0.04,0.045,0.04,0.045,0.04,0.02 color={c}
  tube 0.0,0,{-.62*k} 0.0,0,{.62*k} r=0.012 color={s}
  ball at=0.2,0,0 size=0.12,0.11,0.13 color={tip}
  ball at=0.1,0,{.54*k} size=0.09 pair color={tip}'''
def soldier(rank, name=None, c='tskin', d='tskin_d', l='tskin_l', belly='tbelly', archer=False, moss='moss', rock='rock', rock_l='rock_l', rock_d='rock_d', about=''):
    u = dict(grunt=85, champion=115, elite=130)[rank]
    m = troll(name or f'troll_{rank}'+('_bow' if archer else ''), f'a troll {rank}{about}', size(u), c, d, l, belly, w=dict(grunt=.92, champion=1, elite=1.08)[rank])
    s = m.shoulder; m.anim = dict(style='troll')
    if rank == 'grunt':
        m.add('hips', f'''  ring r=0.27 thick=0.05,0.09 at=0,0.06,0 color=hide_d
  hull 0.27,0.05,-0.14 0.27,0.05,0.14 0.3,-0.26,-0.11 0.3,-0.2,0.02 0.3,-0.28,0.12 0.23,0.05,0 0.26,-0.2,0 color=rag
  hull -0.24,0.05,-0.2 -0.24,0.05,0.2 -0.3,-0.24,-0.18 -0.3,-0.16,0 -0.3,-0.26,0.18 -0.22,0.05,0 -0.25,-0.2,0 color=rag_d''')
        m.add('chest', f'''  tube -0.3,0.55,{-s*.8} 0.12,0.42,{-s*.62} 0.37,0.1,0 0.2,-0.08,0.28 r=0.07x0.03 wide=0,1,0 color=strap
  ball at=-0.08,0.57,{s*.72} size=0.34,0.2,0.34 pair color={moss}''')
        m.add('head', f'''  ball at=-0.02,0.19,0 size=0.42,0.25,0.42 color=rag
  ball at=0.1-0.12*i,0.29,0.09-0.12*(i%2) size=0.1,0.06,0.1 copies=3 color=cream''')
        if archer: m.part('weapon', 'hand_l', W, bow(tip=moss)); m.anim.update(archer=1)
        else: m.part('weapon', 'hand_r', W, club())
    if rank == 'champion':
        m.add('hips', '''  ring r=0.29 thick=0.05,0.11 at=0,0.06,0 color=strap
  ball at=0.3,0.06,0 size=0.07,0.14,0.16 color=iron_l
  hull 0.28,0.03,-0.13 0.28,0.03,0.13 0.32,-0.3,-0.1 0.32,-0.3,0.1 0.24,0.03,0 color=hide''')
        m.add('chest', f'''  hull 0.36,0.32,0.26 0.36,0.32,-0.26 0.43,0.12,0.2 0.43,0.12,-0.2 0.38,-0.04,0.16 0.38,-0.04,-0.16 0.24,0.2,0 0.3,0.38,0 color={rock}
  hull 0.41,0.26,0.13 0.41,0.26,-0.13 0.455,0.06,0.1 0.455,0.06,-0.1 0.36,0.15,0 color={rock_l}
  tube -0.3,0.55,0.3 0.2,0.5,0.24 0.4,0.28,0.2 r=0.06x0.03 pair color=strap
  use rocky x=-0.03 y=0.55 z={s*.98} s=0.44 t=0.34 w=0.42 a=20 c={rock_l}
  use rocky x=-0.03 y=0.44 z={s*1.12} s=0.4 t=0.26 w=0.32 a=50 c={rock}
  ball at=-0.06,0.56,{-s*.85} size=0.32,0.18,0.3 color={moss}''')
        m.add('head', f'''  ball at=-0.02,0.16,0 size=0.43,0.3,0.42 color=hide
  tube 0.2,0.15,0 0.12,0.13,0.18 -0.1,0.11,0.21 -0.22,0.11,0 -0.1,0.11,-0.21 0.12,0.13,-0.18 0.2,0.15,0 r=0.035 color=iron_l
  use spike x=0.0 y=0.17 z=0.2 dx=0 dy=0.14 dz=0.16 r=0.055 c=bone pair
  use cap y=0.32 x=-0.03 r=0.17 h=0.11 c=bark c2=lime
  ball at=0.05-0.13*(i%2),0.4,0.06*(i-1) size=0.07,0.05,0.07 copies=3 color=bone''')
        m.add('elbow', f'''  ball at=0.03,-0.22,0 size=0.34,0.22,0.34 color={rock}''')
        m.part('weapon', 'hand_r', W, maul(f'''  use rocky x=0.88 y=0 z=0 s=0.36 t=0.38 w=0.44 a=20 c={rock_l}
  ring r=0.19 thick=0.05 at=0.88,0,0 aim=0,1,0.2 color=strap
  use spike x=0.88 y=0.1 z=0.15 dx=0 dy=0.18 dz=0.14 r=0.06 c={rock_d} pair''', ln=.9))
    if rank == 'elite':
        m.add('hips', f'''  ring r=0.31 thick=0.06,0.12 at=0,0.06,0 color=strap
  ball at=0.32,0.06,0 size=0.08,0.16,0.18 color=iron_l
  hull 0.3,0.03,-0.14 0.3,0.03,0.14 0.34,-0.36,-0.1 0.34,-0.36,0.1 0.26,0.03,0 color={"moss_d" if moss == "moss" else moss}
  hull 0.1,0.02,0.24 -0.12,0.02,0.26 0.14,-0.26,0.32 -0.14,-0.26,0.34 0.0,0.02,0.34 pair color={rock_l}''')
        m.add('chest', f'''  ball at=0.06,0.16,0 size=0.68,0.56,0.76 color={rock}
  ball at=-0.08,0.42,0 size=0.6,0.52,{s*1.9} color={rock}
  hull 0.36,0.36,0.24 0.36,0.36,-0.24 0.46,0.14,0.2 0.46,0.14,-0.2 0.4,-0.02,0.12 0.4,-0.02,-0.12 0.24,0.2,0 color={rock_l}
  use rocky x=-0.02 y=0.56 z={s*1.0} s=0.46 t=0.36 w=0.44 a=20 c={rock_l} pair
  use rocky x=-0.02 y=0.42 z={s*1.14} s=0.42 t=0.26 w=0.36 a=50 c={rock} pair
  use spike x=0.04-0.14*i y=0.66 z={s*1.0} dx=0 dy=0.24 dz=0.1 r=0.06 c=bone copies=2 pair
  use shard x=-0.28 y=0.5 z=0.0 dx=-0.16 dy=0.5 dz=0 r=0.09 c=cyan
  use shard x=-0.3 y=0.44 z=0.12 dx=-0.2 dy=0.3 dz=0.08 r=0.07 c=cyan pair''')
        m.add('head', f'''  ball at=-0.02,0.15,0 size=0.44,0.32,0.44 color={rock}
  hull 0.21,0.2,0.03 0.21,0.2,-0.03 0.18,0.04,0.02 0.18,0.04,-0.02 0.25,0.1,0 0.1,0.2,0 color={rock_l}
  hull 0.1,0.1,0.18 -0.1,0.1,0.2 0.12,-0.12,0.18 -0.06,-0.12,0.2 0.0,0.0,0.23 pair color={rock_l}
  use cap y=0.34 x=-0.03 r=0.25 h=0.16 c=cap c2=cyan
  ball at=0.1-0.13*i,0.44-0.02*abs(i-1),0.11*(i%2)-0.05 size=0.08,0.06,0.08 copies=3 color=spot''')
        m.add('elbow', f'''  ball at=0.03,-0.21,0 size=0.35,0.28,0.35 color={rock_l}
  use spike x=-0.1 y=-0.12 z=0.06 dx=-0.16 dy=0.08 dz=0.06 r=0.05 c=bone''')
        m.add('knee', f'''  ball at=0.03,-0.06,0 size=0.26,0.24,0.28 color={rock_l}''')
        m.part('weapon', 'hand_r', W, '''  tube -0.4,0,0 0.3,0.01,0 0.8,-0.01,0 1.3,0.02,0 r=0.06,0.085,0.13,0.17 color=bark
  tube 1.27,0.02,0 1.33,0.02,0 r=0.15 color=bark_l
  tube 0.85,0.05,0.06 1.0,0.18,0.22 1.15,0.24,0.3 r=0.05,0.035,0.004 color=bark_d
  tube 0.7,-0.02,-0.08 0.86,0.08,-0.24 0.98,0.2,-0.3 r=0.045,0.03,0.004 color=bark_d
  tube 1.1,0,-0.1 1.25,-0.12,-0.25 r=0.05,0.004 color=bark_d
  ring r=0.1 thick=0.04 at=0.02+0.12*i,0,0 aim=1,0,0 copies=3 color=strap''')
        m.anim.update(two=1, grip=(-.26, -.1, 0), shoulder=1)
    return m
# ------------------------------------------------------------------ the four with a name
def tuk():
    m = troll('troll_boulderhand_tuk', "Boulderhand Tuk, the Mountain's Son", size(100), 'tskin_l', 'tskin', 'tbelly', w=1.1, fat=1.05); s = m.shoulder
    m.add('hips', '''  ring r=0.29 thick=0.06,0.13 at=0,0.06,0 color=iron_d
  hull 0.28,0.03,-0.16 0.28,0.03,0.16 0.32,-0.32,-0.12 0.32,-0.32,0.12 0.24,0.03,0 color=red''')
    m.add('chest', f'''  tube -0.3,0.55,-0.32 0.2,0.42,-0.2 0.4,0.12,0.06 0.24,-0.06,0.28 r=0.09x0.03 color=strap
  use rocky x=-0.02 y=0.58 z={s} s=0.5 t=0.42 w=0.5 a=20 c=rock_l
  ball at=-0.04,0.58,{-s} size=0.42,0.26,0.4 color=iron''')
    m.add('head', '''  tube 0.12,0.23,0 -0.02,0.32,0 -0.16,0.27,0 r=0.05,0.09,0.05 color=red
  tube 0.12,0.32,0 -0.03,0.45,0 -0.2,0.36,0 r=0.02,0.05,0.02 color=red_l
  use rocky x=0.12 y=-0.1 z=0 s=0.3 t=0.14 w=0.36 a=0 c=rock''')
    m.add('hand_l' if 0 else 'elbow', '''  ball at=0.03,-0.24,0 size=0.33,0.2,0.33 color=iron''')
    m.part('weapon', 'hand_r', W, maul('''  box at=0.86,0,0 size=0.3,0.3,0.56 round=0.03 color=rock
  box at=0.86,0,0.24 size=0.34,0.34,0.08 round=0.02 pair color=iron_l
  box at=0.86,0,0 size=0.12,0.33,0.2 color=iron_d''', ln=.95))
    m.part('shield', 'elbow_l', (.06, -.2, .17), '''  use rocky x=0 y=0 z=0.03 s=0.62 t=0.72 w=0.2 a=0 c=rock
  ball at=0,0,0.12 size=0.2,0.2,0.12 color=iron_l''')
    m.anim = dict(style='troll', shield=1); return m
def gurl():
    m = troll('troll_mossmother_gurl', 'Mossmother Gurl, Hag of the Bog', size(100), 'bog', 'bog_d', 'bog_l', 'tbelly', w=.9, fat=.95); s = m.shoulder
    m.add('hips', '''  lathe 0.27,0.12 0.32,-0.1 0.42,-0.42 0.38,-0.44 0.0,-0.3 color=moss_d
  use ringof n=11 r=0.39 h=-0.13 y=-0.4 k=0.07 lean=0.02 c=moss''')
    m.add('chest', f'''  ball at=-0.12,0.44,0 size=0.6,0.5,{s*2.1} color=moss_d
  use cap x=-0.2 y=0.66 z=0.16 r=0.17 h=0.13 c=red c2=cream
  use cap x=-0.28 y=0.6 z=-0.1 r=0.13 h=0.1 c=fungus c2=cream
  use cap x=-0.1 y=0.66 z=-0.24 r=0.1 h=0.09 c=red c2=cream
  tube 0.34,0.3,-0.2 0.4,0.16,0 0.34,0.3,0.2 r=0.02 color=strap
  ball at=0.4,0.15,0 size=0.1,0.12,0.12 color=bone''')
    m.add('head', '''  tube 0.06,0.22,0.03*(i-3) -0.12,0.22,0.055*(i-3) -0.24,0.0-0.03*(i%2),0.07*(i-3) r=0.045,0.05,0.01 copies=7 color=moss
  use cap y=0.27 x=-0.03 r=0.26 h=0.2 c=red_d c2=cream
  ball at=0.12-0.14*i,0.4,0.1*(i%2) size=0.09,0.07,0.09 copies=3 color=cream''')
    m.part('weapon', 'hand_r', W, '''  tube -0.2,0,0 0.35,0.02,0 0.7,-0.02,0 r=0.04,0.05,0.08 color=bark
  tube 0.7,-0.02,0 0.95,0.02,0.1 0.9,0.05,0.24 r=0.08,0.06,0.01 color=bark_d
  tube 0.68,0,0 0.9,0.05,-0.12 1.02,0,-0.2 r=0.07,0.05,0.01 color=bark_d
  ball at=0.88,0.02,0.02 size=0.16 color=green
  use spike x=0.35+0.12*i y=0.04 dx=0.03 dy=0.12 r=0.03 c=moss_l copies=3''')
    m.anim = dict(style='troll', caster=1); return m
def knobb():
    m = troll('troll_old_knobb', 'Old Knobb, the Riddler', size(100), 'ash_l', 'ash', 'cream', 'cream', w=.88, fat=.9, nose=1); s = m.shoulder
    m.add('hips', '''  lathe 0.28,0.12 0.3,-0.1 0.34,-0.4 0.3,-0.42 0.0,-0.3 color=storm_d
  ring r=0.29 thick=0.05,0.06 at=0,0.08,0 color=gold''')
    m.add('chest', f'''  ball at=-0.02,0.2,0 size=0.66,0.6,0.7 color=storm_d
  ball at=-0.08,0.46,0 size=0.6,0.44,{s*2.2} color=storm
  hull 0.3,0.4,0.05 0.3,0.4,-0.05 0.37,0.0,0.07 0.37,0.0,-0.07 0.2,0.2,0 color=gold
  tube -0.34,0.34,-0.3 -0.36,0.5,0.3 r=0.08 color=cream
  ball at=-0.34,0.34,-0.32 size=0.18,0.18,0.06 color=gold''')
    m.add('head', '''  tube 0.17,-0.1,0.05*(i-2) 0.24,-0.3,0.06*(i-2) 0.18,-0.5+0.05*abs(i-2),0.04*(i-2) r=0.05,0.055,0.01 copies=5 color=cream
  tube 0.17,0.17,0.06 0.2,0.18,0.16 0.12,0.14,0.26 r=0.035,0.03,0.005 pair color=cream
  ring r=0.055 thick=0.018 at=0.235,0.09,0.085 aim=1,0,0 pair color=gold
  lathe 0.24,0.17 0.27,0.17 0.2,0.24 0.12,0.4 0.03,0.52 0,0.53 at=-0.04,0,0 color=storm''')
    m.part('weapon', 'hand_l', W, '''  tube 0.1,0.06,-0.3 0.1,0.06,0.3 r=0.055 color=cream
  ball at=0.1,0.06,0.32 size=0.1,0.1,0.07 pair color=gold
  hull 0.12,0.03,-0.24 0.12,0.03,0.24 0.36,-0.05,-0.24 0.36,-0.05,0.24 0.12,0.01,0 0.36,-0.07,0 color=ivory''')
    m.anim = dict(style='troll', caster=1); return m
def brom():
    m = troll('troll_brom_ridgehunter', 'Brom Ridgehunter, the Cave-Stalker', size(100), 'tskin_d', 'slate_d', 'tskin', 'tskin', w=.92, fat=.82); s = m.shoulder
    m.add('hips', '''  ring r=0.27 thick=0.06,0.1 at=0,0.06,0 color=strap
  hull 0.27,0.05,-0.14 0.27,0.05,0.14 0.3,-0.3,-0.1 0.3,-0.3,0.1 0.23,0.05,0 color=hide_d''')
    m.add('chest', f'''  ball at=-0.08,0.46,0 size=0.66,0.46,{s*2.3} color=moss_d
  tube -0.3,0.5,0.11*(i-2) -0.44,0.1,0.13*(i-2) -0.5,-0.4-0.08*(i%2),0.12*(i-2) r=0.09x0.04,0.1x0.035,0.06x0.03 wide=0,0,1 flat copies=5 color=moss_d
  tube -0.2,0.58,{s*.75} 0.26,0.4,0.2 0.4,0.12,-0.1 0.24,-0.06,-0.3 r=0.07x0.03 color=strap
  hull 0.28+0.05*i,0.44-0.13*i,0.2-0.13*i 0.33+0.05*i,0.42-0.13*i,0.24-0.13*i 0.33+0.05*i,0.36-0.13*i,0.14-0.13*i 0.44+0.04*i,0.24-0.13*i,0.17-0.13*i copies=3 color=steel''')
    m.add('head', '''  ball at=-0.04,0.13,0 size=0.42,0.42,0.42 color=moss_d
  cut ball at=0.2,0.02,0 size=0.34,0.34,0.3
  ball at=0.05,0.05,0 size=0.33,0.3,0.32 color=tskin_d
  ball at=0.2,0.085,0.085 size=0.07,0.05,0.07 pair color=eye
  ball at=0.27,0.03,0 size=0.17,0.16,0.12 color=tskin
  tube 0.22,-0.09,0.1 0.27,0.0,0.12 r=0.03,0.004 pair color=bone''')
    m.part('weapon', 'hand_r', W, '''  tube -0.1,0,0 0.1,0,0 r=0.035 color=strap
  hull 0.1,0.02,0.03 0.1,-0.02,0.03 0.1,0.02,-0.03 0.1,-0.02,-0.03 0.3,0.012,0.09 0.3,-0.012,-0.05 0.56,0,-0.02 color=steel''')
    m.anim = dict(style='troll', thrower=1); return m
# ------------------------------------------------------------------ the bosses of the Troll Caverns
def mountain():
    m = troll('troll_mountain', 'Mogrash the Mountain: stone for armour, a slab of rock for a maul', size(185), 'tskin', 'tskin_d', 'tskin_l', w=1.16, fat=1.12, head=.92); s = m.shoulder
    m.add('hips', '''  ring r=0.32 thick=0.09,0.14 at=0,0.05,0 color=bark_d
  hull 0.3,0.03,-0.18 0.3,0.03,0.18 0.36,-0.38,-0.14 0.36,-0.38,0.14 0.26,0.03,0 color=moss_d
  use rocky x=0.0 y=-0.06 z=0.32 s=0.4 t=0.3 w=0.18 a=0 c=rock pair''')
    m.add('chest', f'''  box at=0.36,0.18,0 size=0.2,0.5,0.62 round=0.03 turn=12,0,0 color=rock
  box at=0.45,0.2,0 size=0.08,0.32,0.4 round=0.02 turn=12,0,0 color=rock_l
  use shard x=0.44 y=0.06 z=0.0 dx=0.08 dy=0.26 dz=0 r=0.07 c=jade
  use rocky x=-0.04 y=0.62 z={s*.98} s=0.58 t=0.52 w=0.56 a=20 c=rock pair
  use rocky x=0.06 y=0.5 z={s*1.18} s=0.44 t=0.36 w=0.36 a=60 c=rock_d pair
  tube -0.04,0.7,{s*1.02} -0.08,1.15,{s*1.16} r=0.17,0.01 sides=5 color=rock_d pair
  use shard x=0.12 y=0.72 z={s*.9} dx=0.08 dy=0.34 dz=0.04 r=0.07 c=jade pair
  ball at=-0.2,0.66,0 size=0.5,0.24,{s*1.5} color=moss
  use rocky x=-0.3 y=0.42 z=0 s=0.4 t=0.56 w=0.62 a=15 c=rock_d''')
    m.add('head', '''  ring r=0.18 thick=0.09,0.1 at=-0.01,0.2,0 color=rock_d
  tube 0.17*cos(i*45),0.2,0.17*sin(i*45) 0.2*cos(i*45),0.42+0.1*(i%2),0.2*sin(i*45) r=0.07,0.05 sides=5 copies=8 color=rock_l
  use shard x=0.1 y=0.2 z=0.07 dx=0.03 dy=0.3 dz=0.02 r=0.05 c=jade pair''')
    m.add('elbow', '''  use rocky x=0.03 y=-0.2 z=0 s=0.4 t=0.36 w=0.4 a=20 c=rock''')
    m.add('knee', '''  use rocky x=0.02 y=-0.08 z=0 s=0.34 t=0.32 w=0.34 a=20 c=rock''')
    m.part('weapon', 'hand_r', W, maul('''  box at=1.0,0,0 size=0.52,0.3,0.84 round=0.03 color=rock
  box at=1.0,0,0 size=0.36,0.36,0.6 round=0.03 color=rock_d
  box at=1.0,0,0.36 size=0.56,0.34,0.1 round=0.02 pair color=rock_l
  use shard x=0.78 y=0.05 z=0.16 dx=-0.2 dy=0.06 dz=0.1 r=0.05 c=jade pair''', ln=1.0))
    m.anim = dict(style='boss_troll', two=1, grip=(-.24, -.1, 0), shoulder=1); return m
def bog():
    m = troll('troll_bog', 'Murkgut the Bog Troll: fat on the swamp, mossy and dripping', size(180), 'bog', 'bog_d', 'bog_l', 'bog_l', w=1.05, fat=1.34, head=.95, nose=1); s = m.shoulder
    m.add('hips', '''  ball at=0.02,-0.04,0 size=0.72,0.42,0.74 color=bog_d
  tube 0.36*cos(i*33),0.02,0.38*sin(i*33) 0.4*cos(i*33),-0.2-0.12*rnd(i),0.42*sin(i*33) r=0.06,0.01 copies=11 color=moss_d''')
    m.add('chest', f'''  tube 0.46*cos(i*30-60),0.32,0.42*sin(i*30-60) 0.5*cos(i*30-60),0.1-0.16*rnd(i),0.47*sin(i*30-60) r=0.07,0.01 copies=5 color=moss
  ball at=-0.12,0.6,0 size=0.6,0.32,{s*2.2} color=moss_d
  ball at=-0.02,0.62,{s*.9} size=0.46,0.3,0.44 pair color=moss
  ball at=0.06,0.76,{s*.95} size=0.2,0.1,0.2 color=pink
  use spike x=-0.3 y=0.6 z=0.1*(i-1)*2 dx=-0.05 dy=0.5+0.12*(i%2) dz=0.04*(i-1) r=0.03 c=bog_l copies=3
  tube -0.35,1.0+0.12*(i%2),0.24*(i-1) -0.36,1.18+0.12*(i%2),0.25*(i-1) r=0.05 copies=3 color=bark
  ball at={.5},{-.08},0.22 size=0.12,0.14,0.14 color=moss_l
  ball at={.42},0.3,-0.26 size=0.1,0.12,0.12 color=moss_l''')
    m.add('head', '''  ball at=-0.02,0.2,0 size=0.42,0.16,0.42 color=moss_d
  tube 0.15*cos(i*60),0.22,0.17*sin(i*60) 0.17*cos(i*60),0.5+0.12*(i%2),0.2*sin(i*60) r=0.022 copies=6 color=bog_l
  tube 0.17*cos(i*60),0.42+0.12*(i%2),0.2*sin(i*60) 0.175*cos(i*60),0.56+0.12*(i%2),0.205*sin(i*60) r=0.045 copies=6 color=bark
  ball at=0.14,0.27,-0.13 size=0.14,0.09,0.14 color=pink''')
    m.add('elbow', '''  tube 0.12*cos(i*72),-0.2,0.13*sin(i*72) 0.13*cos(i*72)+0.02,-0.42,0.15*sin(i*72) r=0.05,0.01 copies=5 color=moss''')
    m.part('weapon', 'hand_r', W, '''  tube -0.3,0,0 0.4,0.02,0 1.0,-0.01,0 1.35,0.02,0 r=0.06,0.09,0.17,0.2 color=bark_d
  tube 1.32,0.02,0 1.38,0.02,0 r=0.17 color=bog_l
  ball at=0.9,0.14,0.02 size=0.7,0.18,0.3 color=moss
  tube 1.0,0.06,0.12 1.12,0.2,0.32 1.1,0.32,0.4 r=0.05,0.035,0.004 color=bark
  tube 0.8,0,-0.12 0.95,0.1,-0.34 1.1,0.18,-0.36 r=0.05,0.035,0.004 color=bark
  use cap x=0.6 y=0.14 z=0.06 r=0.1 h=0.08 c=fungus c2=cream
  tube 0.7+0.14*i,-0.12,0.04*(i%2) 0.72+0.14*i,-0.36-0.06*(i%2),0 r=0.04,0.008 copies=4 color=moss_l''')
    m.anim = dict(style='boss_troll', wide=1); return m
def frost():
    m = troll('troll_frost', 'Frostgrim the Ice Troll: blue as a glacier, a maul of ice', size(185), 'ice', 'ice_d', 'ice_l', 'snow', w=1.12, fat=1.0, head=.95, eye='icefire'); s = m.shoulder
    m.add('hips', '''  ring r=0.29 thick=0.08,0.14 at=0,0.04,0 color=snow
  tube 0.3*cos(i*36),0.0,0.32*sin(i*36) 0.33*cos(i*36),-0.24-0.14*(i%2),0.35*sin(i*36) r=0.06,0.004 sides=5 copies=10 color=ice_l''')
    m.add('chest', f'''  ball at=-0.1,0.5,0 size=0.64,0.44,{s*2.0} color=snow
  box at=0.36,0.14,0 size=0.14,0.36,0.44 round=0.02 turn=10,0,0 color=ice_l
  use rocky x=-0.02 y=0.6 z={s} s=0.48 t=0.4 w=0.48 a=20 c=ice_l pair
  use shard x=0.02 y=0.66 z={s*1.05} dx=0.02 dy=0.66 dz=0.16 r=0.13 c=snow pair
  use shard x=0.16 y=0.62 z={s*1.1} dx=0.14 dy=0.4 dz=0.2 r=0.09 c=ice_l pair
  use shard x=-0.18 y=0.62 z={s*.95} dx=-0.18 dy=0.46 dz=0.1 r=0.1 c=ice_l pair
  use shard x=-0.34 y=0.5-0.18*i z=0 dx=-0.3 dy=0.3 dz=0 r=0.1 c=ice_l copies=3''')
    m.add('head', '''  ring r=0.17 thick=0.07,0.09 at=0,0.2,0 color=ice_d
  use ringof n=9 r=0.17 h=0.44 y=0.2 k=0.055 lean=0.05 c=snow odd=0.4
  tube 0.16,-0.12,0.045*(i-2) 0.2,-0.26,0.05*(i-2) 0.18,-0.4+0.05*abs(i-2),0.05*(i-2) r=0.045,0.04,0.004 sides=5 copies=5 color=snow''')
    m.add('elbow', '''  ball at=0.03,-0.24,0 size=0.35,0.28,0.35 color=ice_l
  use shard x=-0.1 y=-0.2 z=0 dx=-0.24 dy=0.16 dz=0 r=0.07 c=snow''')
    m.add('knee', '''  ball at=0,-0.14,0 size=0.3,0.22,0.3 color=snow''')
    m.part('weapon', 'hand_r', W, maul('''  box at=0.98,0,0 size=0.44,0.44,0.62 round=0.02 turn=0,0,0 color=ice
  box at=0.98,0,0.0 size=0.48,0.3,0.4 round=0.02 color=ice_l
  use shard x=1.1-0.16*i y=0 z=0.3 dx=0.05 dy=0 dz=0.3 r=0.08 c=snow copies=3 pair
  use shard x=1.16 y=0 z=0.14 dx=0.34 dy=0 dz=0.03 r=0.09 c=snow pair''', shaft='frost_d', ln=.9))
    m.anim = dict(style='boss_troll', two=1, grip=(-.24, -.1, 0)); return m
# ------------------------------------------------------------------ the four of the Deepmoss
def mossback():
    m = troll('troll_mossback', 'Mossback: so old that a wood grows on him', size(185), 'tskin_d', 'bark_d', 'tskin', 'moss_l', w=1.0, fat=1.05, head=.95); s = m.shoulder
    m.add('hips', '''  ring r=0.29 thick=0.08,0.12 at=0,0.05,0 color=bark
  tube 0.3*cos(i*36),0.05,0.31*sin(i*36) 0.34*cos(i*36),-0.28-0.1*(i%2),0.35*sin(i*36) r=0.075,0.02 copies=10 color=moss''')
    m.add('chest', f'''  ball at=-0.3,0.5,0 size=0.86,0.86,{s*2.35} color=moss
  ball at=-0.44,0.74,0.12 size=0.5,0.46,0.56 color=moss_l
  ball at=-0.42,0.2,0 size=0.6,0.7,0.8 color=moss_d
  use cap x=-0.36 y=1.0 z=0.2 r=0.24 h=0.2 c=fungus c2=fungus_l
  use cap x=-0.5 y=0.96 z=-0.14 r=0.17 h=0.14 c=fungus c2=fungus_l
  use cap x=-0.12 y=0.92 z=-0.3 r=0.14 h=0.12 c=fungus c2=fungus_l
  tube -0.2,0.8,-0.02 -0.24,1.2,0.0 -0.1,1.42,0.08 r=0.07,0.05,0.01 color=bark
  tube -0.24,1.16,0 -0.36,1.36,-0.12 r=0.04,0.01 color=bark
  ball at=-0.12,1.42,0.06 size=0.34,0.24,0.34 color=moss_l
  ball at=-0.38,1.38,-0.14 size=0.24,0.18,0.24 color=moss
  hull 0.36,0.38,0.24 0.36,0.38,-0.24 0.46,0.1,0.18 0.46,0.1,-0.18 0.4,-0.08,0 0.26,0.2,0 color=bark
  ball at=0.03,0.52,{s} size=0.36,0.26,0.36 pair color=bark_l''')
    m.add('head', '''  ring r=0.17 thick=0.07,0.1 at=-0.01,0.2,0 color=bark_d
  tube 0.17*cos(i*60),0.2,0.17*sin(i*60) 0.22*cos(i*60),0.44+0.08*(i%2),0.22*sin(i*60) r=0.055,0.035 sides=6 copies=6 color=bark
  ball at=-0.01,0.27,0 size=0.3,0.12,0.3 color=hide_l
  ball at=0.05*(i-1),0.33,0.05*(i%2) size=0.07,0.09,0.07 copies=3 color=icefire
  tube 0.16,-0.1,0.06*(i-2) 0.22,-0.3,0.07*(i-2) 0.18,-0.46+0.04*abs(i-2),0.05*(i-2) r=0.055,0.06,0.01 copies=5 color=moss''')
    m.add('elbow', '''  tube 0.1*cos(i*90),0.0,0.11*sin(i*90) 0.14*cos(i*90+60),-0.18,0.15*sin(i*90+60) 0.12*cos(i*90+120),-0.36,0.13*sin(i*90+120) r=0.04 copies=4 color=bark''')
    m.part('weapon', 'hand_r', W, '''  tube -0.26,0,0 0.5,0.02,0 1.05,0,0 r=0.055,0.075,0.12 color=bark
  ball at=1.15,0,0 size=0.6,0.44,0.46 color=moss
  ball at=1.22,0.1,0.1 size=0.36,0.3,0.32 color=moss_l
  use spike x=1.0 y=0.1 z=0.15 dx=0.1 dy=0.2 dz=0.16 r=0.05 c=bark_d pair
  tube 0.94,-0.02,0 0.7,0.14,0.12 r=0.04,0.008 color=bark_d''')
    m.anim = dict(style='boss_troll', slow=1.12); return m
def boulderchin():
    m = troll('troll_boulderchin', 'Boulderchin: a jaw like a quarry, a boulder in a sling', size(180), 'tskin', 'tskin_d', 'tskin_l', w=1.12, fat=1.02, head=1.12, tusks=0); s = m.shoulder
    m.add('hips', '''  ring r=0.29 thick=0.08,0.13 at=0,0.05,0 color=strap
  hull 0.28,0.03,-0.16 0.28,0.03,0.16 0.33,-0.32,-0.12 0.33,-0.32,0.12 0.24,0.03,0 color=hide_d''')
    m.add('chest', f'''  use rocky x=0.32 y=0.32-0.17*i z=0.15-0.02*i s=0.24 t=0.22 w=0.28 a=i*50 c=rock_l copies=3 pair
  use rocky x=0.4 y=0.24-0.17*i z=0 s=0.2 t=0.2 w=0.2 a=i*30 c=rock copies=2
  tube -0.34,0.5,0.34 0.2,0.52,0.3 0.42,0.2,0 0.26,-0.06,-0.3 r=0.07x0.03 color=strap
  tube -0.34,0.5,-0.34 0.2,0.52,-0.3 0.42,0.2,0 0.26,-0.06,0.3 r=0.07x0.03 color=strap
  use rocky x=-0.02 y=0.64 z={s*1.0} s=0.62 t=0.58 w=0.6 a=20 c=rock pair
  use rocky x=0.08 y=0.76 z={s*.95} s=0.36 t=0.34 w=0.34 a=70 c=rock_l pair
  // his stock of boulders, on his back
  ball at=-0.4,0.3,0 size=0.6,0.7,0.8 color=hide
  use rocky x=-0.42 y=0.68 z=0.2 s=0.44 t=0.42 w=0.42 a=15 c=rock_l
  use rocky x=-0.44 y=0.66 z=-0.2 s=0.42 t=0.4 w=0.42 a=55 c=rock
  use rocky x=-0.42 y=0.94 z=0.0 s=0.38 t=0.36 w=0.36 a=80 c=rock_l''')
    m.add('head', '''  box at=0.16,-0.13,0 size=0.36,0.24,0.54 round=0.03 color=rock
  box at=0.33,-0.1,0 size=0.06,0.18,0.36 round=0.02 color=rock_l
  box at=0.31,0.04,0.09*(i-1.5) size=0.07,0.1,0.07 round=0.01 copies=4 color=lime_l
  ball at=-0.02,0.2,0 size=0.42,0.22,0.4 color=rock_d
  use spike x=-0.05 y=0.26 z=0.09 dx=-0.05 dy=0.24 dz=0.03 r=0.06 c=rock_d pair''')
    m.add('elbow', '''  use rocky x=0.03 y=-0.26 z=0 s=0.36 t=0.3 w=0.36 a=20 c=rock_d''')
    m.part('weapon', 'hand_r', W, '''  tube -0.2,0,0 0.6,0,0 r=0.045,0.055 color=bark
  tube 0.58,0,0.03 0.7,0,0.22 0.98,0,0.24 r=0.035,0.03,0.02 pair color=strap
  use rocky x=0.88 y=0 z=0 s=0.5 t=0.46 w=0.48 a=20 c=rock_l
  ring r=0.24 thick=0.05 at=0.8+0.14*i,0,0 aim=1,0,0 copies=2 color=hide_l''')
    m.anim = dict(style='boss_troll', thrower=1); return m
def greasetooth():
    m = troll('troll_greasetooth', 'Old Greasetooth: a cook under a copper pot, ladle in hand', size(170), 'tskin', 'tskin_d', 'tskin_l', 'tallow', w=.98, fat=1.3, head=1.0); s = m.shoulder
    m.add('hips', '''  ball at=0,-0.02,0 size=0.66,0.4,0.7 color=hide_d
  hull 0.34,0.1,-0.26 0.34,0.1,0.26 0.42,-0.42,-0.22 0.42,-0.42,0.22 0.3,0.1,0 0.36,-0.42,0 color=tallow
  ball at=0.05,-0.1,0.38 size=0.26,0.26,0.24 pair color=copper
  ring r=0.13 thick=0.04 at=0.05,0.0,0.38 pair color=copper_l
  ball at=0.42,-0.24,0.08 size=0.08,0.18,0.16 color=fungus''')
    m.add('chest', f'''  hull 0.4,0.4,-0.24 0.4,0.4,0.24 0.55,0.1,-0.3 0.55,0.1,0.3 0.44,-0.1,-0.28 0.44,-0.1,0.28 0.3,0.2,0 color=tallow
  ball at=0.54,0.12,-0.12 size=0.1,0.2,0.18 color=fungus
  ball at=0.52,0.26,0.14 size=0.08,0.12,0.12 color=hide_d
  tube 0.36,0.4,0.2 -0.05,0.72,0.24 r=0.05x0.03 pair color=tallow_d
  ball at=-0.02,0.52,{s} size=0.42,0.28,0.42 pair color=copper_d
  tube -0.3,0.5,0.3*(i-1) -0.4,0.8,0.34*(i-1) r=0.03 copies=3 color=iron
  use spike x=-0.4 y=0.78 z=0.34*(i-1) dx=0.1 dy=0.1 r=0.04 c=iron_l copies=3
  ball at=-0.42,0.36,0 size=0.36,0.4,0.42 color=copper
  tube -0.42,0.36,0.22 -0.66,0.5,0.3 r=0.03 color=iron''')
    m.add('head', '''  lathe 0,0.46 0.2,0.42 0.27,0.32 0.27,0.16 0.31,0.15 0.31,0.12 0.0,0.12 at=-0.03,0,0 color=copper
  ring r=0.29 thick=0.04 at=-0.03,0.15,0 color=copper_l
  tube -0.06,0.3,0.26 -0.06,0.32,0.4 -0.06,0.24,0.42 r=0.03 pair color=copper_d
  ball at=-0.03,0.48,0 size=0.1,0.1,0.1 color=copper_l
  ball at=0.2,0.3,0.1 size=0.08,0.12,0.14 color=copper_d''')
    m.add('elbow', '''  ball at=0.03,-0.24,0 size=0.33,0.24,0.33 color=hide_d
  ring r=0.15 thick=0.04 at=0.03,-0.14,0 color=copper''')
    m.part('weapon', 'hand_r', W, '''  tube -0.3,0,0 0.95,0,0 r=0.04 color=iron_d
  lathe 0,-0.16 0.16,-0.12 0.26,0.02 0.27,0.1 0.22,0.1 0.18,-0.02 0,-0.08 at=1.14,0.02,0 color=iron
  ball at=1.14,0.07,0 size=0.42,0.08,0.42 color=green
  tube 1.3,0.08,0.14 1.34,-0.16,0.16 r=0.04,0.01 color=green''')
    m.anim = dict(style='boss_troll', wide=1); return m
def stalagmaw():
    m = troll('troll_stalagmaw', 'Stalagmaw: more cave than troll, teeth like stalagmites', size(190), 'lime', 'lime_d', 'lime_l', 'rock_d', w=1.08, fat=.88, head=1.18, eye='icefire', tusks=0, nose=0, ears=0); s = m.shoulder
    m.add('hips', '''  tube 0.24*cos(i*36),0.04,0.28*sin(i*36) 0.27*cos(i*36),-0.24-0.14*(i%2),0.31*sin(i*36) r=0.07,0.004 sides=5 copies=10 color=lime_d''')
    m.add('chest', f'''  tube 0.1,0.42-0.13*i,{.36-.02} 0.36,0.38-0.13*i,0.2 0.41,0.36-0.13*i,0.04 r=0.05,0.05,0.03 copies=4 pair color=lime_l
  ball at=0.32,0.16,0 size=0.14,0.26,0.16 color=icefire
  use rocky x=-0.02 y=0.58 z={s} s=0.46 t=0.36 w=0.46 a=20 c=lime_d pair
  tube 0.1-0.13*i,0.6,{s*1.05} 0.1-0.17*i,1.15-0.14*abs(i-1),{s*1.2} r=0.11,0.004 sides=5 copies=3 pair color=lime_l
  tube 0.08-0.12*i,0.44,{s*1.15} 0.08-0.12*i,0.1+0.08*(i%2),{s*1.2} r=0.06,0.004 sides=5 copies=3 pair color=lime_l
  tube -0.26,0.62-0.2*i,0 -0.62,0.96-0.24*i,0 r=0.13,0.004 sides=5 copies=4 color=lime_l
  use shard x=-0.22 y=0.6 z=0.18 dx=-0.14 dy=0.5 dz=0.08 r=0.09 c=icefire pair''')
    m.swap('head', '''  // all mouth: a cave with teeth above and below
  ball at=-0.02,0.14,0 size=0.42,0.32,0.46 color=lime_d
  hull 0.3,0.12,0.16 0.3,0.12,-0.16 0.0,0.1,0.22 0.0,0.1,-0.22 0.22,0.28,0.12 0.22,0.28,-0.12 -0.1,0.3,0.1 -0.1,0.3,-0.1 color=lime
  hull 0.3,-0.2,0.15 0.3,-0.2,-0.15 -0.05,-0.18,0.2 -0.05,-0.18,-0.2 0.28,-0.1,0.18 0.28,-0.1,-0.18 -0.08,0.0,0.18 -0.08,0.0,-0.18 color=lime
  ball at=0.08,0.0,0 size=0.36,0.26,0.36 color=black
  tube 0.29-0.03*abs(i-2.5),0.14,0.062*(i-2.5) 0.31-0.03*abs(i-2.5),-0.02-0.03*(i%2),0.064*(i-2.5) r=0.035,0.004 sides=4 copies=6 color=cream
  tube 0.29-0.03*abs(i-2),-0.12,0.07*(i-2) 0.31-0.03*abs(i-2),0.05+0.03*(i%2),0.072*(i-2) r=0.038,0.004 sides=4 copies=5 color=cream
  ball at=0.24,0.21,0.1 size=0.09,0.06,0.09 pair color=icefire
  use shard x=0.02 y=0.26 z=0.11 dx=0 dy=0.4 dz=0.08 r=0.07 c=icefire pair
  use shard x=-0.04 y=0.28 z=0 dx=-0.05 dy=0.56 dz=0 r=0.08 c=icefire''')
    m.add('elbow', '''  use spike x=0 y=-0.1-0.12*i z=0.12 dx=-0.06 dy=0.02 dz=0.18 r=0.06 c=lime_l copies=3''')
    m.part('weapon', 'hand_r', W, '''  tube -0.3,0,0 1.0,0,0 r=0.045,0.055 color=bark
  tube 0.9,0,0 0.96,0.02,0.3 0.78,0,0.66 r=0.11,0.08,0.004 sides=5 pair color=lime_l
  tube 0.95,0,0 1.4,0,0 r=0.09,0.004 sides=5 color=lime_l
  use shard x=0.9 y=0.05 z=0 dx=0.02 dy=0.24 dz=0 r=0.07 c=icefire''')
    m.anim = dict(style='boss_troll', lean=6, quick=.92); return m
# ------------------------------------------------------------------ Ulgrim: a vast sleepy toad under a mushroom cap
def ulgrim():
    m = Model('troll_ulgrim', 'Ulgrim, the Mountain: a vast sleepy cave toad under an indigo mushroom cap', size(325))      # 360% of a troll, but he squats
    m.part('hips', None, (-.04, .46, 0), '''  ball at=-0.06,0.02,0 size=1.02,0.72,1.16 color=toad_d
  ball at=0.3,-0.06,0 size=0.6,0.56,0.86 color=toadb
  ball at=-0.3,0.2,0.36 size=0.24,0.2,0.24 pair color=toad_l''')
    m.part('chest', 'hips', (0, .14, 0), '''  ball at=-0.04,0.2,0 size=0.94,0.84,1.1 color=toad
  ball at=0.24,0.02,0 size=0.6,0.6,0.86 color=toadb
  ball at=-0.24,0.42,0.38 size=0.22,0.18,0.22 pair color=toad_l
  ball at=-0.02,0.34,0.5 size=0.18,0.16,0.14 pair color=toad_l
  ball at=-0.42,0.2,0.24 size=0.2,0.24,0.2 pair color=toad_l
  // the trolls' rope, charms and cairn stones
  ring r=0.56 thick=0.08 at=0.0,0.18,0 turn=16,0,0 color=hide_l
  tube 0.58-0.05*abs(i-2),0.08,0.15*(i-2) 0.66-0.06*abs(i-2),-0.08-0.06*(i%2),0.15*(i-2) r=0.03 copies=5 color=strap
  ball at=0.67-0.06*abs(i-2),-0.12-0.06*(i%2),0.15*(i-2) size=0.09,0.15,0.11 copies=5 color=bone
  use shard x=-0.3-0.06*i y=0.52-0.2*i z=0 dx=-0.24 dy=0.44-0.06*i dz=0 r=0.13 c=cyan copies=3
  use shard x=-0.32 y=0.36 z=0.18 dx=-0.24 dy=0.28 dz=0.12 r=0.09 c=cyan pair''')
    m.part('head', 'chest', (.18, .44, 0), '''// the cap
  cyl r=0.24,0.2 height=0.24 at=-0.18,0.32,0 color=lime
  ball at=-0.24,0.54,0 size=1.16,0.5,1.36 color=cap
  cut box at=-0.24,0.24,0 size=2,0.46,2
  ball at=0.04,0.06,0 size=0.72,0.48,0.88 color=toad
  ball at=0.14,-0.08,0 size=0.6,0.32,0.8 color=toadb
  tube 0.28,-0.04,0.34 0.44,-0.0,0.16 0.47,-0.01,0 0.44,-0.0,-0.16 0.28,-0.04,-0.34 r=0.025 color=black
  ball at=0.2,0.24,0.25 size=0.26,0.25,0.25 pair color=toad_l
  ball at=0.27,0.22,0.27 size=0.17,0.17,0.17 pair color=eye
  box at=0.355,0.2,0.27 size=0.03,0.035,0.1 pair color=black
  ball at=0.24,0.3,0.26 size=0.25,0.16,0.27 turn=14,0,0 pair color=toad_d
  ball at=0.42,0.08,0.05 size=0.04,0.03,0.03 pair color=black
  tube -0.24+0.53*cos(i*30),0.47,0.63*sin(i*30) -0.24+0.53*cos(i*30+30),0.47,0.63*sin(i*30+30) r=0.045 copies=12 color=cyan
  ball at=-0.24,0.59,0 size=1.1,0.44,1.28 color=cap
  ball at=-0.24+0.34*cos(i*72),0.72,0.4*sin(i*72) size=0.22,0.13,0.22 copies=5 color=spot
  ball at=-0.22,0.81,0.04 size=0.26,0.09,0.24 color=spot
  tube -0.24+0.54*cos(i*40+20),0.47,0.64*sin(i*40+20) -0.24+0.55*cos(i*40+20),0.3-0.07*(i%2),0.65*sin(i*40+20) r=0.022,0.008 copies=9 color=cyan''')
    m.part('arm', 'chest', (.06, .22, .52), '''  ball at=0,0,0.02 size=0.42,0.42,0.38 color=toad
  tube 0,0,0.02 0.06,-0.32,0.1 r=0.17,0.14 color=toad''', pair=True)
    m.part('elbow', 'arm', (.06, -.32, .1), '''  tube 0,0.02,0 0.08,-0.28,0.0 r=0.15,0.13 color=toad
  ring r=0.14 thick=0.05 at=0.04+0.02*i,-0.14-0.07*i,0 copies=2 color=hide_l
  ball at=-0.04,0.0,0.1 size=0.14,0.14,0.12 color=toad_l''')
    m.part('hand', 'elbow', (.08, -.28, 0), '''  ball at=0.03,-0.08,0 size=0.32,0.22,0.3 color=toad_d
  tube 0.06,-0.08,0.04*(i-1) 0.24,-0.12,0.15*(i-1) r=0.07,0.055 copies=3 color=toad_d
  ball at=0.26,-0.12,0.16*(i-1) size=0.13,0.11,0.13 copies=3 color=toad_l''')
    m.part('leg', 'hips', (-.04, -.04, .42), '''  ball at=0.04,-0.02,0.08 size=0.7,0.5,0.4 color=toad''', pair=True)
    m.part('knee', 'leg', (.16, -.12, .1), '''  ball at=-0.02,-0.05,0 size=0.4,0.32,0.3 color=toad''')
    m.part('foot', 'knee', (-.02, -.18, .02), '''  ball at=0.06,-0.05,0 size=0.44,0.16,0.3 color=toad_d
  ball at=0.3-0.03*abs(i-1),-0.06,0.13*(i-1) size=0.18,0.12,0.13 copies=3 color=toad_l''')
    m.part('weapon', 'hand_r', (.06, -.1, 0), '''  tube -0.3,0,0 0.9,0,0 r=0.055,0.065 color=bark
  use rocky x=0.98 y=0 z=0 s=0.3 t=0.5 w=0.56 a=0 c=rock_d
  use rocky x=1.22 y=0.02 z=0.02 s=0.32 t=0.44 w=0.46 a=30 c=rock
  use rocky x=1.44 y=0 z=0 s=0.26 t=0.32 w=0.34 a=60 c=rock_l
  ring r=0.14 thick=0.05 at=0.8,0,0 aim=1,0,0 color=hide_l
  use shard x=1.0 y=0 z=0.2 dx=0.3 dy=0.02 dz=0.22 r=0.09 c=cyan pair
  use shard x=1.05 y=0.2 z=0 dx=0.24 dy=0.24 dz=0 r=0.08 c=cyan''')
    m.anim = dict(style='toad'); return m
# ------------------------------------------------------------------ what stands in their fights: models without joints of their own to move
def boulder():
    m = Model('troll_boulder', 'a thrown boulder at rest', 1.0); m.part('rock', None, (0, 0, 0), '''  use rocky x=0 y=0.62 z=0 s=1.5 t=1.35 w=1.45 a=20 c=rock
  use rocky x=0.2 y=0.9 z=0.15 s=1.0 t=0.85 w=1.0 a=60 c=rock_l
  use rocky x=-0.3 y=0.34 z=-0.3 s=1.0 t=0.7 w=1.0 a=10 c=rock_d
  ball at=-0.2,1.22,-0.1 size=0.8,0.2,0.7 color=moss
  tube 0.6,0.9,0.3 0.7,0.6,0.1 0.62,0.35,0.25 r=0.03 color=rock_d''')
    m.part('chip', 'rock', (0, 0, 0), '  use rocky x=0.75 y=0.12 z=0.55 s=0.36 t=0.28 w=0.36 a=40 c=rock')
    m.anim = dict(prop=1); return m
def cauldron():
    m = Model('troll_cauldron', "Greasetooth's cauldron, bubbling", 1.0); m.part('pot', None, (0, 0, 0), '''  lathe 0,0.3 0.5,0.36 0.82,0.7 0.86,1.0 0.72,1.24 0.84,1.34 0.84,1.42 0.66,1.4 0.6,1.24 0,1.2 smooth color=iron_d
  ring r=0.84 thick=0.08 at=0,1.38,0 color=iron
  ring r=0.87 thick=0.07 at=0,0.92,0 color=copper
  cyl r=0.7 height=0.06 at=0,1.27,0 color=green
  tube 0.55*cos(i*120),0.45,0.55*sin(i*120) 0.72*cos(i*120),0,0.72*sin(i*120) r=0.1,0.07 copies=3 color=iron_d
  ring r=0.2 thick=0.06 at=0,1.1,0.95 aim=0,0,1 pair color=copper
  tube 0.1+0.32*cos(i*45),0.06,0.32*sin(i*45) 0.1+0.06*cos(i*45+50),0.3,0.06*sin(i*45+50) r=0.07 copies=8 color=bark_d
  tube 0.45*cos(i*72),0.05,0.45*sin(i*72) 0.35*cos(i*72),0.42,0.35*sin(i*72) r=0.09,0.01 copies=5 color=ember
  tube 0.8,1.4,0.2 0.88,1.0,0.22 0.86,0.78,0.22 r=0.07,0.06,0.02 color=green
  tube -0.4,1.38,-0.72 -0.44,1.05,-0.78 r=0.07,0.02 color=green''')
    m.part('bubble', 'pot', (.12, 1.28, .1), '''  ball at=0,0.02,0 size=0.34,0.28,0.34 color=green
  ball at=-0.3,0.0,0.2 size=0.2,0.18,0.2 color=green
  ball at=-0.1,0.0,-0.36 size=0.24,0.2,0.24 color=green''')
    m.part('stirrer', 'pot', (0, 1.25, 0), '''  tube -0.1,-0.3,0 0.4,0.9,-0.16 r=0.045 color=bark_l''')
    m.anim = dict(prop=1, cauldron=1); return m
def grease_blob():
    m = Model('grease_blob', 'a blob of grease with two dull eyes', 1.0); m.part('pot', None, (0, 0, 0), """  ball at=0,0.1,0 size=1.3,0.3,1.2 color=green
  ball at=0.62*cos(i*72),0.07,0.6*sin(i*72) size=0.34,0.14,0.3 copies=5 color=green""")
    m.part('bubble', 'pot', (0, .1, 0), """  ball at=0,0.36,0 size=0.95,0.9,0.9 color=green
  ball at=-0.12,0.78,0.08 size=0.4,0.36,0.4 color=lime
  ball at=0.4,0.5,0.17 size=0.16,0.2,0.16 pair color=cream
  ball at=0.47,0.5,0.17 size=0.08,0.1,0.08 pair color=coal_d
  tube 0.42,0.28,0.16 0.47,0.24,0 0.42,0.28,-0.16 r=0.035 color=bog_d""")
    m.anim = dict(prop=1, blob=1); return m
def moss_patch():
    m = Model('moss_patch', 'living moss with glowing caps', 1.0); m.part('pot', None, (0, 0, 0), """  ball at=0,0.08,0 size=1.6,0.34,1.5 color=moss_d
  ball at=0.45*cos(i*60),0.2,0.45*sin(i*60) size=0.55,0.42,0.5 copies=6 color=moss
  ball at=0.8*cos(i*51+20),0.07,0.76*sin(i*51+20) size=0.4,0.18,0.4 copies=7 color=moss_d""")
    m.part('bubble', 'pot', (0, .2, 0), """  ball at=0,0.16,0 size=0.75,0.6,0.7 color=moss
  use cap x=0.05 y=0.4 z=0.05 r=0.26 h=0.3 c=fungus c2=fungus_l
  use cap x=-0.28 y=0.22 z=0.34 r=0.17 h=0.24 c=fungus c2=fungus_l
  use cap x=0.36 y=0.12 z=-0.34 r=0.18 h=0.22 c=fungus c2=fungus_l""")
    m.anim = dict(prop=1, blob=1); return m
def all():
    out = [soldier('grunt'), soldier('grunt', archer=True), soldier('champion'), soldier('elite')]
    for v, k in dict(bog=dict(c='bog', d='bog_d', l='bog_l', belly='bog_l', rock='bark', rock_l='bark_l', rock_d='bark_d', about=' of the bog'),
                     frost=dict(c='ice', d='ice_d', l='ice_l', belly='snow', moss='snow', rock='frost', rock_l='ice_l', rock_d='frost_d', about=' of the high caves'),
                     mountain=dict(c='rock_l', d='rock', l='lime', belly='lime', rock='rock_d', rock_l='rock', rock_d='slate_d', about=' of the mountain')).items():
        out += [soldier(r, f'troll_{r}_{v}', **k) for r in ('grunt', 'champion', 'elite')]
    return out+[tuk(), gurl(), knobb(), brom(), mountain(), bog(), frost(), mossback(), boulderchin(), greasetooth(), stalagmaw(), ulgrim(), boulder(), cauldron(), grease_blob(), moss_patch()]
