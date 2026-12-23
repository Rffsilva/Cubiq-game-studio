"""The demons: soldiers, the four named fighters, the bosses of the Ember Forge and the Ember Marches, Zul'Vahar, and what belongs to their fights."""
from b2_kit import *
def size(unit): return unit/100
W = (.0, -.06, 0)
def blade(ln=.8, w=.09, c='coal_d', edge='ember', guard='coal_l', two=0, wave=0): return f'''  tube {-.12-.14*two},0,0 0.08,0,0 r=0.028 color=coal_l
  ball at={-.15-.14*two},0,0 size=0.08 color={edge}
  tube 0.09,{-.15-.04*two},0 0.09,{.15+.04*two},0 r=0.032,0.03 color={guard}
  hull 0.1,{w*.7},0.022 0.1,{w*.7},-0.022 0.1,{-w*.7},0.022 0.1,{-w*.7},-0.022 {ln*.7},{w*1.25},0.016 {ln*.7},{w*1.25},-0.016 {ln*.7},{-w*.7},0.016 {ln*.7},{-w*.7},-0.016 {ln},{w*.6},0 color={c}
  hull 0.14,{w*.2},0.036 0.14,{w*.2},-0.036 0.14,{-w*.2},0.036 0.14,{-w*.2},-0.036 {ln*.8},{w*.5},0.026 {ln*.8},{w*.5},-0.026 {ln*.8},{w*.1},0.026 {ln*.8},{w*.1},-0.026 color={edge}'''
def skirt(c, hem, r0=.17, r1=.42, ln=.8, d=None):
    """a robe to the ground: a bell in one piece, its hem in the second colour"""
    return f'''  lathe {r0},0.12 {r0*1.08},-0.05 {r0+(r1-r0)*.45},{-ln*.5} {r1},{-ln} {r1-.03},{-ln} 0,{-ln*.8} smooth color={c}
  lathe {r1*.965},{-ln*.93} {r1+.015},{-ln-.005} {r1-.04},{-ln-.005} color={hem}
  tube {r0*1.1},-0.04,0.0 {r0+(r1-r0)*.5+.01},{-ln*.5},0 {r1+.005},{-ln*.97},0 r=0.02,0.045,0.06 color={d or hem}'''
def cape(c, hem=None, n=5, ln=.95, w=.42, y=.45, x=-.17):
    return f'''  tube {x+.05},{y},{w/n*.8}*(i-{(n-1)/2}) {x-.08},{y-ln*.45},{w/n}*(i-{(n-1)/2}) {x-.17},{y-ln}-0.09*(i%2),{w/n*1.15}*(i-{(n-1)/2}) r={w/n*.8}x0.03,{w/n*.85}x0.026,{w/n*.5}x0.02 wide=0,0,1 flat copies={n} color={c}'''+(f'''
  tube {x-.14},{y-ln*.82}-0.09*(i%2),{w/n*1.1}*(i-{(n-1)/2}) {x-.175},{y-ln-.03}-0.09*(i%2),{w/n*1.15}*(i-{(n-1)/2}) r={w/n*.66}x0.03,{w/n*.42}x0.024 wide=0,0,1 flat copies={n} color={hem}''' if hem else '')
def robed(m):
    m.drop('leg', 'knee', 'foot', 'tail', 'tail2'); m.anim['robe'] = 1; return m
def eye(x, y, k=.1, z=0): return f'''  hull {x},{y+k*1.3},{z} {x},{y-k*1.3},{z} {x},{y},{z+k*.75} {x},{y},{z-k*.75} {x-.03},{y},{z} color=ember
  ball at={x+.005},{y},{z} size=0.03,{k*1.3},{k*.8} color=coal_d
  ball at={x+.015},{y},{z} size=0.03,{k*.9},{k*.3} color=ember_l'''
def soldier(rank, archer=False):
    u = dict(grunt=85, champion=115, elite=130)[rank]
    m = demon(f'demon_{rank}'+('_bow' if archer else ''), f'a demon {rank}', size(u), horns=dict(grunt='nub', champion='back', elite='bull')[rank], thick=dict(grunt=1.05, champion=1.18, elite=1.3)[rank], w=dict(grunt=1, champion=1.15, elite=1.3)[rank], h=dict(grunt='horn', champion='horn', elite='coal_l')[rank])
    s = m.shoulder; m.anim = dict(style='demon')
    if rank == 'grunt':
        m.add('hips', '''  ring r=0.17 thick=0.04,0.07 at=0,0.09,0 color=hide
  hull 0.17,0.08,-0.1 0.17,0.08,0.1 0.2,-0.26,-0.08 0.2,-0.2,0 0.2,-0.28,0.08 0.13,0.08,0 color=plum''')
        m.add('chest', f'''  ball at=0.0,0.27,0 size=0.43,0.44,0.5 color=plum
  box at=0.2,0.26,0 size=0.05,0.24,0.03 color=red_d
  tube -0.16,0.42,{-s*.7} 0.17,0.3,0 0.14,0.06,0.14 r=0.04x0.025 wide=0,1,0 color=hide
  use spike x=-0.02 y=0.44 z={s*1.05} dx=-0.02 dy=0.17 dz=0.1 r=0.055 c=horn pair''')
        m.add('head', '''  ball at=-0.0,0.2,0 size=0.29,0.2,0.27 color=plum
  hull 0.14,0.24,0.0 0.14,0.17,0 0.145,0.205,0.03 0.145,0.205,-0.03 0.1,0.2,0 color=cream''')
        if archer:
            m.part('weapon', 'hand_l', W, '''  tube -0.06,0,-0.56 0.12,0,-0.36 0.16,0,-0.1 0.16,0,0.1 0.12,0,0.36 -0.06,0,0.56 r=0.012,0.035,0.035,0.035,0.035,0.012 color=coal
  tube -0.05,0,-0.55 -0.05,0,0.55 r=0.008 color=cream
  ball at=-0.06,0,0.57 size=0.08 pair color=ember
  ball at=0.16,0,0 size=0.07,0.08,0.18 color=red_d'''); m.anim['archer'] = 1
        else: m.part('weapon', 'hand_r', W, blade(.72, .085))
    if rank == 'champion':
        m.add('hips', '''  ring r=0.2 thick=0.05,0.09 at=0,0.09,0 color=coal
  ball at=0.2,0.09,0 size=0.05,0.09,0.1 color=gold
  hull 0.19,0.07,-0.12 0.19,0.07,0.12 0.23,-0.36,-0.09 0.23,-0.3,0 0.23,-0.36,0.09 0.14,0.07,0 color=coal_d
  hull 0.06,0.07,0.2 -0.1,0.07,0.2 0.08,-0.24,0.25 -0.1,-0.24,0.25 0,0,0.26 pair color=red_d''')
        m.add('chest', f'''  ball at=0.02,0.28,0 size=0.48,0.48,0.6 color=coal
  hull 0.2,0.42,0.09 0.2,0.42,-0.09 0.25,0.3,0.1 0.25,0.3,-0.1 0.22,0.14,0 0.15,0.3,0 color=red
  ball at=-0.02,0.44,{s*1.05} size=0.3,0.24,0.27 pair color=coal_l
  use spike x=0.0 y=0.52 z={s*1.1} dx=0 dy=0.2 dz=0.12 r=0.055 c=gold pair
  ball at=-0.01,0.33,{s*1.15} size=0.24,0.14,0.2 pair color=red''')
        m.add('head', '''  ball at=0.0,0.19,0 size=0.31,0.25,0.29 color=red
  tube 0.15,0.18,0 0.09,0.17,0.13 -0.07,0.15,0.14 -0.15,0.15,0 -0.07,0.15,-0.14 0.09,0.17,-0.13 0.15,0.18,0 r=0.022 color=coal_d
  hull 0.155,0.25,0.02 0.155,0.25,-0.02 0.1,0.33,0 -0.1,0.33,0 0.05,0.24,0 color=coal
  hull 0.165,0.28,0.0 0.165,0.2,0 0.17,0.24,0.035 0.17,0.24,-0.035 0.12,0.24,0 color=cream''')
        m.add('elbow', '''  ball at=0.01,-0.15,0 size=0.19,0.24,0.18 color=red''')
        m.add('knee', '''  tube 0,0,0 -0.06,-0.16,0 r=0.105,0.09 color=red''')
        m.part('weapon', 'hand_r', W, blade(.95, .11, two=.4))
    if rank == 'elite':
        m.add('hips', '''  ring r=0.23 thick=0.06,0.1 at=0,0.09,0 color=coal_d
  ball at=0.23,0.09,0 size=0.05,0.1,0.12 color=ember
  hull 0.21,0.07,-0.12 0.21,0.07,0.12 0.26,-0.42,-0.1 0.26,-0.34,0 0.26,-0.42,0.1 0.15,0.07,0 color=red_d
  hull 0.08,0.07,0.21 -0.12,0.07,0.22 0.1,-0.28,0.28 -0.12,-0.28,0.29 0,0,0.29 pair color=coal_l''')
        m.add('chest', f'''  ball at=0.02,0.28,0 size=0.54,0.54,0.7 color=coal
{eye(.295, .3, .1)}
  ball at=-0.02,0.46,{s*1.05} size=0.36,0.28,0.32 pair color=coal_l
  use spike x=0.1-0.12*i y=0.54 z={s*1.08} dx=0.02-0.03*i dy=0.24 dz=0.12 r=0.05 c=horn copies=3 pair
  tube -0.05,0.38,{s*1.28} 0.08,0.36,{s*1.2} r=0.018 pair color=ember
{cape('red_d', 'ember', w=.62, ln=.95)}''')
        m.add('head', '''  ball at=0.0,0.18,0 size=0.33,0.29,0.31 color=coal
  hull 0.17,0.2,0.02 0.17,0.2,-0.02 0.17,0.04,0.012 0.17,0.04,-0.012 0.12,0.14,0 color=coal_l
  hull 0.08,0.12,0.12 -0.06,0.12,0.15 0.1,-0.05,0.08 -0.04,-0.05,0.12 0,0.05,0.16 pair color=coal_l
  tube 0.1-0.07*i,0.3,0 0.08-0.09*i,0.46-0.03*i,0 r=0.032,0.004 sides=5 copies=4 color=ember
  ball at=0.05,0.42,0.36 size=0.05 pair color=ember''')
        m.add('elbow', '''  ball at=0.01,-0.15,0 size=0.21,0.26,0.2 color=coal_l
  use spike x=-0.06 y=-0.1 z=0.02 dx=-0.14 dy=0.08 dz=0.02 r=0.035 c=horn''')
        m.add('knee', '''  tube 0,0.02,0 -0.06,-0.18,0 r=0.12,0.1 color=coal_l
  use spike x=0.08 y=-0.02 z=0 dx=0.1 dy=0.08 dz=0 r=0.04 c=ember''')
        m.part('weapon', 'hand_r', W, '''  tube -0.62,0,0 0.8,0,0 r=0.032 color=coal_l
  use spike x=-0.6 y=0 dx=-0.16 dy=0 r=0.045 c=ember
  ball at=0.8,0,0 size=0.13 color=ember
  hull 0.84,0.03,0.02 0.84,-0.03,-0.02 0.98,0.17,0 0.98,-0.13,0 1.3,0.12,0.012 1.3,-0.04,-0.012 1.5,0,0 1.0,0.03,0.035 1.0,0.03,-0.035 color=coal_d
  hull 0.92,0.02,0.045 0.92,0.02,-0.045 1.3,0.05,0.025 1.3,0.05,-0.025 1.38,0.0,0 1.1,-0.05,0 color=ember''')
        m.anim.update(two=1, grip=(-.34, -.06, 0))
    return m
# ------------------------------------------------------------------ the four with a name
def zelthara():
    m = demon('demon_zelthara_cindermind', "Zel'thara Cindermind, Mistress of the Pyre", 1.0, horns='up', h='gold', w=.88, thick=.88); m.anim = dict(style='float', caster=1); robed(m)
    m.add('hips', skirt('red', 'ember', .16, .42, .78, 'ember_l'))
    m.add('chest', f'''  ball at=0.0,0.27,0 size=0.32,0.38,0.38 color=red_d
  use shard x=0.14 y=0.34 z=0 dx=0.03 dy=0.1 dz=0 r=0.04 c=ember_l
  tube 0.1,0.44,0.1 -0.08,0.6,0.22 -0.12,0.72,0.2 r=0.05x0.03,0.09x0.025,0.02 pair color=red
{cape('red_d', 'ember', w=.5, ln=1.15)}''')
    m.add('head', '''  tube 0.02,0.26,0.035*(i-1.5) -0.03,0.42+0.06*(i%2),0.05*(i-1.5) -0.1,0.56+0.08*(i%2),0.04*(i-1.5) r=0.05,0.045,0.004 copies=4 color=ember
  tube -0.05,0.24,0 -0.1,0.46,0 -0.2,0.62,0 r=0.08,0.06,0.004 color=ember_l
  ring r=0.12 thick=0.025 at=0.02,0.22,0 color=gold''')
    m.part('weapon', 'hand_r', W, '''  tube -0.6,0,0 0.8,0,0 r=0.026 color=coal
  tube 0.78,0,0.02 0.92,0,0.14 1.08,0,0.08 r=0.026,0.022,0.006 pair color=gold
  ball at=0.96,0,0 size=0.17 color=ember
  tube 1.0,0,0 1.22,0.03,0 r=0.06,0.004 color=ember_l'''); return m
def vex():
    m = demon('demon_vex_silkblade', 'Vex Silkblade, the Pact-Breaker', 1.0, c='plum_l', d='plum', l='plum_l', horns='back', h='cream', w=.88, thick=.86, eye='green'); m.anim = dict(style='demon', quick=.85, dual=1)
    m.add('hips', '''  ring r=0.15 thick=0.04,0.07 at=0,0.08,0 color=coal_d
  hull 0.1,0.07,-0.17 -0.1,0.07,-0.17 0.12,-0.45,-0.2 -0.16,-0.5,-0.2 0,-0.1,-0.22 color=wine''')
    m.add('chest', f'''  ball at=0.0,0.25,0 size=0.31,0.4,0.36 color=coal_d
  tube -0.1,0.44,0.12 0.13,0.44,0.0 -0.1,0.44,-0.12 r=0.075 color=wine
  tube -0.12,0.44,0.06 -0.36,0.3,0.12 -0.62,0.32,0.06 r=0.06x0.025,0.075x0.02,0.05x0.015 wide=0,1,0 color=wine
  tube -0.12,0.44,-0.04 -0.34,0.2,-0.1 -0.56,0.12,-0.04 r=0.06x0.025,0.07x0.02,0.05x0.015 wide=0,1,0 color=red_d''')
    m.add('head', '''  ball at=-0.03,0.18,0 size=0.27,0.29,0.26 color=coal_d
  hull 0.1,0.1,0.09 0.1,0.1,-0.09 0.165,0.05,0.03 0.165,0.05,-0.03 0.1,-0.02,0.04 0.1,-0.02,-0.04 0.0,0.06,0.1 0.0,0.06,-0.1 color=wine''')
    kn = '''  tube -0.08,0,0 0.07,0,0 r=0.024 color=wine
  tube 0.07,-0.06,0 0.07,0.06,0 r=0.02 color=gold
  hull 0.08,0.035,0.012 0.08,-0.035,-0.012 0.26,0.075,0 0.26,0.0,0 0.38,0.0,0 0.38,0.06,0 0.56,0.04,0 0.2,0.02,0.02 0.2,0.02,-0.02 color=icefire'''
    m.part('weapon', 'hand_r', W, kn); m.part('weapon2', 'hand_l', W, kn); return m
def karzul():
    m = demon('demon_karzul_oathbreaker', 'Karzul Oathbreaker, the Hellbound Knight', 1.0, horns='ram', h='gold', w=1.2, thick=1.2); s = m.shoulder; m.anim = dict(style='demon', heavy=1, shield=1)
    m.add('hips', '''  ring r=0.21 thick=0.05,0.1 at=0,0.09,0 color=gold
  hull 0.2,0.07,-0.13 0.2,0.07,0.13 0.24,-0.48,-0.12 0.24,-0.48,0.12 0.15,0.07,0 color=cream
  hull 0.25,-0.1,0.02 0.25,-0.1,-0.02 0.26,-0.36,0.02 0.26,-0.36,-0.02 0.2,-0.2,0 color=red''')
    m.add('chest', f'''  ball at=0.02,0.28,0 size=0.5,0.5,0.62 color=slate
  box at=0.265,0.3,0 size=0.03,0.24,0.05 color=gold
  box at=0.265,0.34,0 size=0.03,0.05,0.18 color=gold
  ball at=-0.02,0.45,{s*1.05} size=0.32,0.25,0.29 pair color=slate_l
  tube -0.02,0.34,{s*1.22} 0.12,0.4,{s*1.1} r=0.02 pair color=gold
{cape('cream', 'red', w=.6, ln=1.0)}''')
    m.add('head', '''  ball at=0.0,0.18,0 size=0.31,0.28,0.29 color=slate
  hull 0.16,0.27,0.02 0.16,0.27,-0.02 0.17,0.02,0.015 0.17,0.02,-0.015 0.12,0.14,0 color=gold
  ring r=0.17 thick=0.022 at=-0.02,0.42,0 turn=-8,0,0 arc=250 color=ember''')
    m.add('elbow', '''  ball at=0.01,-0.15,0 size=0.19,0.25,0.18 color=slate_l'''); m.add('knee', '''  tube 0,0.02,0 -0.06,-0.18,0 r=0.11,0.09 color=slate''')
    m.part('weapon', 'hand_r', W, '''  tube -0.14,0,0 0.42,0,0 r=0.028 color=gold_d
  ring r=0.035 thick=0.014 at=0.46+0.06*i,-0.01*i,0 turn=90*(i%2),0,90 copies=5 color=iron_l
  ball at=0.86,-0.04,0 size=0.26,0.24,0.24 color=gold
  ball at=0.86,-0.04,0 size=0.2,0.26,0.26 color=ember
  use spike x=0.86 y=-0.04 z=0 dx=0.22*cos(i*72) dy=0.22*sin(i*72) dz=0 r=0.05 c=gold copies=5''')
    m.part('shield', 'elbow_l', (.05, -.16, .07), '''  plate -0.22,0.3 0.22,0.3 0.24,0.0 0,-0.36 -0.24,0.0 plane=side thick=0.05 bevel=0.012 at=0,0,0.03 color=slate
  plate -0.15,0.22 0.15,0.22 0.16,0.0 0,-0.24 -0.16,0.0 plane=side thick=0.03 at=0,0,0.06 color=cream
  box at=0,0.02,0.08 size=0.05,0.3,0.02 color=red
  box at=0,0.07,0.08 size=0.2,0.05,0.02 color=red'''); return m
def mammon():
    m = demon('demon_mammon_ledgerhorn', 'Mammon Ledgerhorn, the Collector of Debts', 1.0, horns='ram', h='horn_l', w=1.0, thick=1.25, eye='gold_l'); m.anim = dict(style='demon', caster=1)
    m.add('hips', '''  ball at=0.05,0.05,0 size=0.42,0.34,0.46 color=wine
  lathe 0.2,0.06 0.24,-0.14 0.3,-0.4 0.27,-0.41 0.0,-0.3 color=wine
  lathe 0.29,-0.37 0.315,-0.42 0.27,-0.42 color=gold''')
    m.add('chest', f'''  ball at=0.05,0.14,0 size=0.44,0.46,0.46 color=wine
  ball at=-0.0,0.36,0 size=0.34,0.26,0.52 color=wine
  hull 0.24,0.36,0.04 0.24,0.36,-0.04 0.3,0.0,0.05 0.3,0.0,-0.05 0.14,0.2,0 color=gold
  ball at=0.285,0.08+0.1*i,0 size=0.04,0.04,0.04 copies=3 color=red_d
  tube -0.1,0.46,0.16 0.12,0.44,0.14 0.2,0.32,0.0 0.12,0.44,-0.14 -0.1,0.46,-0.16 r=0.06 color=cream''')
    m.add('head', '''  lathe 0.21,0.23 0.22,0.23 0.13,0.27 0.13,0.44 0.0,0.45 at=-0.01,0,0 color=coal_d
  ring r=0.135 thick=0.03 at=-0.01,0.29,0 color=gold
  ring r=0.045 thick=0.014 at=0.15,0.145,0.06 aim=1,0,0 color=gold''')
    m.part('weapon', 'hand_l', (.02, -.08, 0), '''  hull 0.02,0.05,0.0 0.02,0.05,0.26 0.36,0.05,0.0 0.36,0.05,0.26 0.02,0.0,0 0.02,0.02,0.27 0.36,0.0,0 0.36,0.02,0.27 color=red_d
  hull 0.02,0.05,0.0 0.02,0.05,-0.26 0.36,0.05,0.0 0.36,0.05,-0.26 0.02,0.0,0 0.02,0.02,-0.27 0.36,0.0,0 0.36,0.02,-0.27 color=red_d
  box at=0.19,0.075,0.125 size=0.3,0.05,0.21 pair color=cream
  box at=0.13+0.07*i,0.105,0.125 size=0.02,0.01,0.15 copies=3 pair color=coal_l''')
    m.part('quill', 'hand_r', W, '''  hull -0.05,0,0 0.12,0.01,0.05 0.12,-0.01,-0.05 0.4,0,0.05 0.4,0,-0.05 0.54,0,0 0.2,0.012,0 color=gold_l
  tube -0.14,0,0 0,0,0 r=0.004,0.014 color=coal_d'''); return m
# ------------------------------------------------------------------ the bosses of the Ember Forge
def forgelord(name='demon_forgelord'):
    m = demon(name, 'Azrakul the Forgelord: black plate cracked with molten fire', size(170), horns='bull', h='coal_l', w=1.62, thick=1.75, head=1.05, hoof='gold_d'); s = m.shoulder; m.anim = dict(style='boss', two=1, grip=(-.26, -.06, 0), shoulder=1)
    m.add('hips', '''  ring r=0.29 thick=0.08,0.13 at=0,0.08,0 color=coal_d
  box at=0.3,0.08,0 size=0.08,0.16,0.18 round=0.02 color=gold
  hull 0.27,0.05,-0.15 0.27,0.05,0.15 0.33,-0.52,-0.12 0.33,-0.44,0 0.33,-0.52,0.12 0.2,0.05,0 color=hide_d
  hull 0.1,0.05,0.27 -0.14,0.05,0.28 0.12,-0.28,0.36 -0.14,-0.28,0.37 0,0,0.36 pair color=coal''')
    m.add('chest', f'''  ball at=0.02,0.26,0 size=0.62,0.6,0.8 color=coal
  ball at=-0.1,0.44,0 size=0.5,0.4,0.84 color=coal_d
  // the cracks: fire under the plate
  tube 0.3,0.44,0.16 0.34,0.34,0.05 0.33,0.26,0.1 0.34,0.14,0.0 0.31,0.04,0.06 r=0.022 color=ember
  tube 0.34,0.34,0.05 0.31,0.38,-0.14 0.26,0.3,-0.26 r=0.018 color=ember
  tube 0.33,0.2,0.05 0.28,0.12,0.22 r=0.016 color=ember_l
  box at=-0.34,0.34,0 size=0.1,0.34,0.44 round=0.03 color=coal_l
  box at=-0.385,0.34,0.12-0.12*i size=0.04,0.24,0.05 copies=3 color=lava
  ball at=-0.02,0.48,{s*1.02} size=0.46,0.4,0.44 pair color=coal_l
  ball at=-0.02,0.6,{s*1.02} size=0.26,0.2,0.26 pair color=lava
  tube -0.02+0.08*cos(i*120),0.62,{s*1.02}+0.08*sin(i*120) -0.04,0.86+0.08*(i%2),{s*1.02} r=0.07,0.004 copies=3 pair color=ember
  tube 0.08,0.42,{s*1.32} -0.04,0.32,{s*1.36} -0.14,0.4,{s*1.3} r=0.02 pair color=ember''')
    m.add('head', '''  ball at=-0.01,0.18,0 size=0.33,0.29,0.31 color=coal_d
  use spike x=0.1 y=0.28 dx=0.04 dy=0.18 r=0.045 c=coal_l
  tube 0.15,0.02,0.03*(i-1) 0.19,-0.14-0.03*(i%2),0.035*(i-1) r=0.035,0.006 copies=3 color=ember''')
    m.add('elbow', '''  ball at=0.01,-0.15,0 size=0.29,0.32,0.28 color=coal
  tube 0.12,-0.04,0.06 0.15,-0.16,0.02 0.12,-0.26,0.05 r=0.018 color=ember'''); m.add('hand', '''  ball at=0,-0.05,0 size=0.19,0.19,0.17 color=gold_d'''); m.add('knee', '''  tube 0,0.02,0 -0.07,-0.2,0 r=0.17,0.13 color=coal
  tube 0.14,-0.02,0 0.06,-0.16,0.0 r=0.02 color=ember''')
    m.part('weapon', 'hand_r', W, '''  tube -0.5,0,0 0.9,0,0 r=0.04,0.05 color=coal_l
  ring r=0.055 thick=0.025 at=-0.4+0.12*i,0,0 aim=1,0,0 copies=7 color=coal_d
  box at=1.02,0,0 size=0.36,0.36,0.72 round=0.03 color=coal_d
  box at=1.02,0,0.33 size=0.4,0.4,0.12 round=0.02 pair color=coal_l
  box at=1.02,0,0.12 size=0.38,0.38,0.06 pair color=ember
  use spike x=1.18 y=0 dx=0.26 dy=0 r=0.07 c=coal_l'''); return m
def ashwitch(name='demon_ashwitch', dbl=False):
    k = dict(c='ash', d='ash_d', l='ash_l') if dbl else {}
    m = demon(name, 'a copy of Vexara made of ash' if dbl else 'Vexara the Ashen Witch: ash-dark robes and violet fire', 1.4 if dbl else size(150), horns='up', h='ash_d' if dbl else 'coal', w=.96, thick=.92, eye='violet', **k)
    dark, mid, hem, glow = ('ash_d', 'ash', 'ember', 'ember') if dbl else ('coal_d', 'plum', 'plum_l', 'violet'); s = m.shoulder; m.anim = dict(style='float', caster=1, two=1, grip=(-.34, -.06, 0)); robed(m)
    m.add('hips', skirt(mid, hem, .165, .5, .8, glow)+f'''
  tube 0.42*cos(i*40),-0.72,0.42*sin(i*40) 0.52*cos(i*40+12),-0.84,0.52*sin(i*40+12) r=0.06,0.01 copies=9 color={dark}''')
    m.add('chest', f'''  ball at=0.0,0.26,0 size=0.33,0.42,0.4 color={dark}
  hull 0.155,0.4,0 0.185,0.27,0.05 0.185,0.27,-0.05 0.17,0.14,0 0.1,0.27,0 color={glow}
  ball at=-0.01,0.43,{s} size=0.24,0.17,0.24 pair color={dark}
  use spike x=0.05-0.07*i y=0.48 z={s*1.05} dx=-0.02-0.04*i dy=0.26-0.03*i dz=0.1 r=0.04 c={dark} copies=4 pair
{cape(dark, hem, w=.62, ln=1.2, n=6)}''')
    m.add('head', f'''  ball at=-0.03,0.18,0 size=0.28,0.3,0.27 color={dark}
  hull 0.155,0.26,0 0.16,0.21,0.03 0.16,0.21,-0.03 0.15,0.16,0 0.1,0.2,0 color={glow}
  tube -0.08,0.2,0.05*(i-1.5) -0.2,0.02,0.08*(i-1.5) -0.26,-0.24,0.09*(i-1.5) r=0.05,0.05,0.004 copies=4 color={'ash_l' if dbl else 'ash'}''')
    m.add('elbow', f'''  lathe 0.06,0.02 0.09,-0.12 0.17,-0.27 0.14,-0.27 0,-0.14 color={mid}
  ring r=0.165 thick=0.022 at=0,-0.265,0 color={glow}''')
    m.part('weapon', 'hand_r', W, f'''  tube -0.62,0,0 0.95,0,0 r=0.028 color={mid}
  ball at=-0.64,0,0 size=0.09 color={glow}
  ball at=0.95,0,0 size=0.11 color={'cream' if not dbl else 'ash_l'}
  // the blade curves down and back
  hull 0.9,0.05,0.014 0.9,0.05,-0.014 1.02,-0.02,0.014 1.02,-0.02,-0.014 0.98,-0.36,0.01 0.98,-0.36,-0.01 1.12,-0.3,0 color={dark}
  hull 0.98,-0.34,0.01 0.98,-0.34,-0.01 1.12,-0.28,0 0.86,-0.62,0 1.02,-0.6,0 color={dark}
  hull 0.88,-0.58,0.008 0.88,-0.58,-0.008 1.02,-0.58,0 0.62,-0.86,0 color={glow}
  tube 1.07,-0.03,0 1.13,-0.29,0 1.03,-0.6,0 r=0.016 color={glow}'''); return m
def pitwarden():
    m = demon('demon_pitwarden', 'Malphas the Pit Warden: crimson plate hung with chains, a headsman', size(170), horns='none', w=1.5, thick=1.55, eye='ember_l'); s = m.shoulder; m.anim = dict(style='boss', two=1, grip=(-.3, -.06, 0))
    m.add('hips', '''  ring r=0.27 thick=0.07,0.12 at=0,0.08,0 color=iron_l
  hull 0.25,0.05,-0.15 0.25,0.05,0.15 0.31,-0.56,-0.13 0.31,-0.46,0 0.31,-0.56,0.13 0.18,0.05,0 color=red_d
  ring r=0.045 thick=0.02 at=0.08,-0.02-0.08*i,0.32+0.01*i turn=0,0,90*(i%2) copies=6 aim=0,0,1 pair color=iron_l
  ball at=0.08,-0.5,0.38 size=0.14,0.16,0.08 color=gold''')
    m.add('chest', f'''  ball at=0.02,0.25,0 size=0.58,0.58,0.72 color=red
  ball at=-0.06,0.44,0 size=0.5,0.36,0.8 color=red_d
  tube 0.12,0.52,0.3 0.33,0.3,0.0 0.26,0.06,-0.28 r=0.045 color=iron_l
  tube 0.12,0.52,-0.3 0.33,0.3,0.0 0.26,0.06,0.28 r=0.045 color=iron_l
  ball at=0.34,0.3,0 size=0.09,0.17,0.17 color=gold
  ball at=-0.02,0.48,{s*1.02} size=0.44,0.36,0.42 pair color=red
  use spike x=-0.02 y=0.6 z={s*1.05} dx=-0.02 dy=0.34 dz=0.12 r=0.08 c=red_l pair
  ring r=0.05 thick=0.022 at=-0.24-0.012*i,0.34-0.09*i,{s*.8} aim=1,0,0 turn=0,0,90*(i%2) copies=7 pair color=iron
  ring r=0.05 thick=0.022 at=-0.28-0.012*i,0.3-0.09*i,0.1 aim=1,0,0 turn=0,0,90*(i%2) copies=6 pair color=iron''')
    m.add('head', '''  // the headsman's hood: a bucket of red iron with a slit
  cyl r=0.185,0.165 height=0.33 base at=0.02,0.0,0 round=0.03 color=red
  box at=0.185,0.17,0 size=0.05,0.035,0.24 color=black
  box at=0.19,0.09,0 size=0.05,0.17,0.035 color=black
  box at=0.2,0.17,0.06 size=0.03,0.03,0.05 pair color=ember_l
  ring r=0.18 thick=0.03 at=0.02,0.29,0 color=gold
  use spike x=0.0 y=0.3 z=0.13 dx=-0.03 dy=0.36 dz=0.1 r=0.06 c=red_l pair
  tube 0.02,0.33,0 -0.04,0.46,0 r=0.05,0.01 color=red_d''')
    m.add('elbow', '''  ball at=0.01,-0.15,0 size=0.27,0.32,0.26 color=red_d
  ring r=0.12 thick=0.035 at=0.01,-0.08-0.12*i,0 copies=2 color=iron_l'''); m.add('knee', '''  tube 0,0.02,0 -0.07,-0.2,0 r=0.16,0.12 color=red
  use spike x=0.1 y=-0.02 dx=0.12 dy=0.06 r=0.05 c=gold''')
    m.part('weapon', 'hand_r', W, '''  tube -0.55,0,0 1.0,0,0 r=0.038 color=red_d
  ring r=0.045 thick=0.022 at=-0.45+0.14*i,0,0 aim=1,0,0 copies=8 color=gold
  plate 0.72,0.03 0.62,0.3 0.72,0.56 0.95,0.66 1.18,0.56 1.28,0.3 1.18,0.03 plane=side thick=0.05 bevel=0.02 color=red
  plate 0.66,0.34 0.74,0.58 0.95,0.69 1.17,0.59 1.25,0.34 1.14,0.5 0.95,0.58 0.78,0.5 plane=side thick=0.03 color=steel
  use spike x=1.0 y=0 dx=0.3 dy=0.02 r=0.05 c=gold
  tube 0.95,-0.03,0 0.98,-0.2,0 0.84,-0.3,0 r=0.04,0.035,0.005 color=iron_l''')
    m.part('chain', 'hand_l', (.02, -.1, 0), '''  ring r=0.055 thick=0.024 at=0.02*i,-0.05-0.085*i,0 aim=1,0,0 turn=0,0,90*(i%2) copies=5 color=iron_l''')
    m.part('chain2', 'chain', (.1, -.46, 0), '''  ring r=0.055 thick=0.024 at=0.05*i,-0.02-0.07*i,0 aim=1,0,0 turn=0,0,90*(i%2) copies=4 color=iron_l
  ball at=0.24,-0.28,0 size=0.17 color=iron_d
  use spike x=0.24 y=-0.28 dx=0.17*cos(i*72) dy=0.17*sin(i*72) r=0.04 c=iron_l copies=5'''); m.anim['chain'] = 1; return m
# ------------------------------------------------------------------ the four of the Ember Marches
def axel():
    m = demon('demon_axel', 'Forgeborn Axel: a smith in cooling plate, a hammer like an anvil', size(175), horns='none', w=1.7, thick=1.7, eye='bolt', head=1.05); s = m.shoulder; m.anim = dict(style='boss', heavy=1)
    m.add('hips', '''  ring r=0.29 thick=0.08,0.12 at=0,0.08,0 color=hide_d
  hull 0.28,0.1,-0.24 0.28,0.1,0.24 0.34,-0.54,-0.22 0.34,-0.54,0.22 0.22,0.1,0 0.3,-0.5,0 color=hide
  tube 0.06,0.04,0.32 0.06,-0.3,0.36 r=0.03 color=iron_l
  box at=0.06,-0.34,0.36 size=0.18,0.09,0.09 color=iron_d
  tube 0.1,0.04,-0.32 0.08,-0.26,-0.36 r=0.03 color=bark_l''')
    m.add('chest', f'''  ball at=0.03,0.25,0 size=0.64,0.62,0.82 color=slate
  hull 0.3,0.46,-0.2 0.3,0.46,0.2 0.37,0.1,-0.26 0.37,0.1,0.26 0.3,-0.06,-0.24 0.3,-0.06,0.24 0.2,0.2,0 color=hide
  box at=0.37,0.28,0 size=0.07,0.22,0.2 round=0.01 color=iron_l
  box at=0.4,0.28,0 size=0.05,0.13,0.12 color=bolt
  tube 0.1,0.52,0.24 0.3,0.44,0.18 r=0.05x0.03 pair color=hide_d
  box at=-0.02,0.5,{s*1.04} size=0.46,0.26,0.4 round=0.05 pair color=slate_l
  hull -0.02,0.62,{s*1.0} 0.14,0.54,{s*1.2} -0.18,0.54,{s*1.2} -0.02,0.54,{s*1.7} -0.02,0.46,{s*1.2} pair color=slate_l
  tube 0.18,0.4,{s*1.2} -0.2,0.4,{s*1.2} r=0.022 pair color=bolt
  // the chimney of his back forge
  box at=-0.36,0.24,0 size=0.24,0.5,0.5 round=0.03 color=slate_d
  cyl r=0.09,0.075 height=0.5 base at=-0.38,0.46,0.13 color=iron_d
  ring r=0.08 thick=0.035 at=-0.38,0.95,0.13 color=iron_l
  cyl r=0.075 height=0.34 base at=-0.38,0.46,-0.14 color=iron_d
  ball at=-0.38,0.95,0.13 size=0.12,0.08,0.12 color=bolt
  box at=-0.49,0.22,0 size=0.03,0.14,0.26 color=bolt''')
    m.add('head', '''  cyl r=0.19,0.17 height=0.24 base at=0.0,0.12,0 round=0.03 color=slate
  cyl r=0.25 height=0.05 base at=0.0,0.12,0 color=hide_d
  box at=0.17,0.17,0 size=0.09,0.05,0.24 round=0.01 color=bolt
  hull 0.18,0.1,0.08 0.18,0.1,-0.08 0.2,-0.08,0.06 0.2,-0.08,-0.06 0.05,0.06,0.13 0.05,0.06,-0.13 0.05,-0.08,0.08 0.05,-0.08,-0.08 color=slate_l
  tube -0.02,0.24,0.18 0.0,0.34,0.27 r=0.06,0.05 pair color=horn_l''')
    m.add('elbow', '''  ball at=0.01,-0.15,0 size=0.3,0.34,0.3 color=slate_l
  ring r=0.145 thick=0.03 at=0.01,-0.2,0 color=bolt'''); m.add('hand', '''  ball at=0,-0.06,0 size=0.22,0.2,0.2 color=hide_d'''); m.add('knee', '''  tube 0,0.02,0 -0.07,-0.2,0 r=0.17,0.13 color=slate''')
    m.part('weapon', 'hand_r', W, '''  tube -0.3,0,0 0.78,0,0 r=0.042 color=bark_l
  // an anvil on a pole
  hull 0.74,0.16,-0.18 0.74,-0.16,-0.18 0.74,0.16,0.26 0.74,-0.16,0.26 0.96,0.16,-0.18 0.96,-0.16,-0.18 0.96,0.16,0.26 0.96,-0.16,0.26 color=iron_d
  hull 0.74,0.13,-0.18 0.74,-0.13,-0.18 0.94,0.13,-0.18 0.94,-0.13,-0.18 0.82,0.0,-0.52 color=iron
  box at=0.86,0,0.3 size=0.32,0.38,0.12 round=0.02 color=iron_l
  box at=0.86,0,0.2 size=0.25,0.35,0.05 color=bolt'''); return m
def brimstone():
    m = demon('demon_brimstone', 'Lady Brimstone: a duchess who floats over a lake of fire', size(135), horns='none', w=.95, thick=.88, eye='ember_l'); s = m.shoulder; m.anim = dict(style='float', caster=1, robe=1); robed(m)
    m.add('hips', '''  lathe 0.15,0.12 0.2,-0.02 0.44,-0.22 0.62,-0.55 0.68,-0.84 0.62,-0.84 0,-0.6 smooth color=quill
  lathe 0.6,-0.66 0.695,-0.86 0.6,-0.86 color=quill_l
  tube 0.2*cos(i*45),-0.02,0.2*sin(i*45) 0.46*cos(i*45),-0.24,0.46*sin(i*45) 0.7*cos(i*45),-0.82,0.7*sin(i*45) r=0.02,0.035,0.05 copies=8 color=red
  tube 0.67*cos(i*30+15),-0.8,0.67*sin(i*30+15) 0.78*cos(i*30+15),-0.7,0.78*sin(i*30+15) 0.76*cos(i*30+15),-0.56,0.76*sin(i*30+15) r=0.06,0.05,0.004 copies=12 color=ember''')
    m.add('chest', f'''  ball at=0.0,0.27,0 size=0.33,0.4,0.36 color=quill
  hull 0.15,0.36,0 0.18,0.26,0.035 0.18,0.26,-0.035 0.17,0.1,0 0.1,0.26,0 color=quill_l
  ball at=-0.01,0.42,{s} size=0.24,0.22,0.24 pair color=quill
  // a standing collar like a fan
  hull -0.12,0.4,0.1*(i-1.5)-0.05 -0.12,0.4,0.1*(i-1.5)+0.05 -0.28,0.86-0.05*abs(i-1.5),0.21*(i-1.5) -0.24,0.76,0.18*(i-1.5)-0.06 -0.24,0.76,0.18*(i-1.5)+0.06 -0.15,0.42,0.1*(i-1.5) copies=4 color=coal_d
  tube -0.13,0.44,0.1*(i-1.5) -0.285,0.88-0.05*abs(i-1.5),0.21*(i-1.5) r=0.018 copies=4 color=ember''')
    m.add('head', '''  ball at=-0.03,0.2,0 size=0.28,0.28,0.26 color=coal_d
  ball at=-0.12,0.32,0 size=0.24,0.24,0.24 color=coal_d
  ring r=0.13 thick=0.045,0.05 at=0.0,0.25,0 color=coal
  tube 0.13*cos(i*51),0.25,0.13*sin(i*51) 0.17*cos(i*51),0.46+0.06*(i%2),0.17*sin(i*51) r=0.03,0.012 copies=7 color=coal_d
  ball at=0.17*cos(i*51),0.48+0.06*(i%2),0.17*sin(i*51) size=0.065 copies=7 color=ember''')
    m.add('elbow', '''  lathe 0.05,0.02 0.08,-0.12 0.2,-0.3 0.16,-0.3 0,-0.12 color=quill
  ring r=0.18 thick=0.03 at=0,-0.29,0 color=quill_l''')
    m.part('weapon', 'hand_r', (.04, -.08, 0), '''  // a fan of fire: seven blades that open from the hand
  hull 0.05,0.012,0.0 0.05,-0.012,0 0.52,0.012,-0.05 0.52,-0.012,0.05 0.62,0,0 spin=0,22,0 turn=0,-66,0 copies=7 color=quill
  hull 0.4,0.02,-0.03 0.4,-0.02,0.03 0.55,0.018,-0.06 0.55,-0.018,0.06 0.66,0,0 spin=0,22,0 turn=0,-66,0 copies=7 color=quill_l
  ball at=0.03,0,0 size=0.1,0.08,0.1 color=coal_d'''); return m
def cinderwick():
    m = demon('demon_cinderwick', 'Cinderwick the Contractor: a thin clerk in a red coat with a quill for a lance', size(140), horns='none', w=.8, thick=.72, tall=.12, eye='ember_l'); s = m.shoulder; m.anim = dict(style='demon', caster=1, two=1, grip=(-.3, -.06, 0))
    m.add('hips', '''  tube 0.02,0.1,0.13 -0.1,-0.25,0.2 -0.24,-0.72,0.17 r=0.09x0.035,0.12x0.03,0.07x0.02 wide=1,0,0 flat pair color=red
  tube -0.12,0.1,0.05 -0.24,-0.25,0.08 -0.38,-0.74,0.07 r=0.09x0.035,0.11x0.03,0.07x0.02 wide=0,0,1 flat pair color=red_d
  ring r=0.12 thick=0.03,0.05 at=0,0.1,0 color=gold''')
    m.add('chest', f'''  ball at=0.0,0.25,0 size=0.29,0.44,0.36 color=red
  hull 0.13,0.42,0.02 0.13,0.42,-0.02 0.155,0.2,0.05 0.155,0.2,-0.05 0.14,0.02,0 0.08,0.2,0 color=coal_d
  ball at=0.155,0.12+0.09*i,0 size=0.03 copies=3 color=gold
  hull -0.1,0.4,0.05 0.1,0.42,0.06 -0.12,0.62,0.12 0.06,0.56,0.17 0.02,0.42,0.12 pair color=red
  box at=0.15,0.42,0 size=0.05,0.12,0.09 color=cream
  ball at=-0.01,0.42,{s} size=0.2,0.15,0.2 pair color=red_d''')
    m.add('head', '''  // a tall crooked hat with a quill in the band
  cyl r=0.22 height=0.035 base at=0.0,0.22,0 color=coal_d
  tube 0,0.22,0 0.0,0.42,0 -0.05,0.66,0 r=0.13,0.125,0.14 color=coal_d
  cyl r=0.138 height=0.07 base at=0,0.255,0 color=red
  tube -0.02,0.28,0.13 -0.16,0.62,0.22 -0.36,0.82,0.2 r=0.02,0.06x0.015,0.006 color=gold_l
  tube 0.13,0.06,0.025 0.19,0.02,0.09 0.15,0.05,0.14 r=0.016,0.012,0.004 pair color=coal_d
  hull 0.12,0.02,0.03 0.12,0.02,-0.03 0.17,-0.12,0 0.05,0.0,0 color=coal_d
  ring r=0.04 thick=0.012 at=0.145,0.145,-0.055 aim=1,0,0 color=gold''')
    m.part('ledger', 'chest', (-.06, .06, -.19), '''  box at=0,0,-0.05 size=0.3,0.36,0.1 round=0.01 color=red_d
  box at=0.02,0,-0.05 size=0.3,0.32,0.07 color=cream
  box at=0,0,-0.105 size=0.12,0.12,0.02 color=gold''')
    m.part('weapon', 'hand_r', W, '''  tube -0.62,0,0 0.8,0,0 r=0.022 color=gold_d
  hull 0.78,0,0.03 0.78,0,-0.03 0.95,0.012,0.055 0.95,-0.012,-0.055 1.3,0,0 color=steel
  tube 0.95,0.01,0 1.32,0,0 r=0.012 color=blood
  hull -0.12,0,0.01 -0.28,0,0.12 -0.28,0,-0.1 -0.6,0,0.17 -0.62,0,-0.12 -0.92,0,0.1 -1.0,0,0 -0.5,0.015,0 -0.5,-0.015,0 color=red
  tube -0.2,0.012,0 -0.95,0.012,0.02 r=0.018 color=gold_l'''); return m
def magistrate():
    m = demon('demon_magistrate', 'The Ashen Magistrate: a judge of grey ash in a burning wig', size(165), c='ash', d='ash_d', l='ash_l', horns='back', h='ash_d', w=1.25, thick=1.15, eye='green'); s = m.shoulder; m.anim = dict(style='float', heavy=1); robed(m)
    m.add('hips', skirt('coal_d', 'ash_d', .22, .52, .82, 'coal')+'''
  tube 0.25,0.0,0.05 0.4,-0.4,0.08 0.52,-0.78,0.09 r=0.018 pair color=green''')
    m.add('chest', f'''  ball at=0.0,0.25,0 size=0.44,0.5,0.52 color=coal_d
  ball at=-0.03,0.4,0 size=0.44,0.32,0.74 color=coal
  tube 0.2,0.4,0.05 0.23,0.2,0.07 0.22,-0.02,0.06 r=0.02 pair color=green
  hull 0.17,0.45,0.09 0.17,0.45,-0.09 0.25,0.26,0.05 0.25,0.26,-0.05 0.25,0.16,0.08 0.25,0.16,-0.08 0.12,0.3,0 color=cream
  ball at=-0.02,0.44,{s*1.06} size=0.38,0.26,0.34 pair color=coal
{cape('coal', 'green', w=.72, ln=1.2, n=6)}''')
    m.add('head', '''  // the wig: rolls of curls to the shoulders, burning on top
  ball at=-0.05,0.22,0 size=0.34,0.28,0.38 color=cream
  ball at=0.05-0.09*(i%3),0.25-0.1*floor(i/3),0.19+0.015*floor(i/3) size=0.12,0.11,0.12 copies=15 pair color=cream
  ball at=-0.16-0.01*i,0.2-0.1*i,0.09*(i%2)-0.045 size=0.14,0.12,0.3 copies=5 color=ash_l
  tube 0.06-0.06*i,0.32,0.06*((i%3)-1) 0.0-0.07*i,0.52+0.08*(i%2),0.09*((i%3)-1) r=0.06,0.004 copies=5 color=green''')
    m.add('elbow', '''  lathe 0.08,0.02 0.11,-0.12 0.22,-0.28 0.18,-0.28 0,-0.12 color=coal_d
  lathe 0.15,-0.27 0.2,-0.27 0.13,-0.34 0,-0.32 color=cream''')
    m.part('weapon', 'hand_r', W, '''  tube -0.34,0,0 0.75,0,0 r=0.036 color=bark_d
  cyl r=0.2 height=0.62 at=0.88,0,0 aim=0,0,1 color=bark
  cyl r=0.215 height=0.08 at=0.88,0,0.29 aim=0,0,1 pair color=ash_l
  cyl r=0.21 height=0.06 at=0.88,0,0.1 aim=0,0,1 pair color=green
  ball at=-0.36,0,0 size=0.11 color=green''')
    m.part('scales', 'hand_l', (.02, -.08, 0), '''  tube 0.0,-0.02,0 0.0,0.18,0 r=0.018 color=iron_l
  tube 0,0.16,-0.24 0,0.2,0 0,0.16,0.24 r=0.018 color=iron_l
  tube 0,0.16,0.24 0,-0.08,0.24 r=0.008 pair color=iron_l
  lathe 0,-0.05 0.09,-0.02 0.1,0.02 0,0 at=0,-0.1,0.24 pair color=green'''); return m
def zulvahar():
    m = demon('demon_zulvahar', "Zul'Vahar, the Ember Crown: a king of black glass under an upright eye", size(320), c='coal_d', d='coal', l='coal_l', horns='none', h='ember', w=1.3, thick=1.12, eye='ember', tail=False); s = m.shoulder; m.anim = dict(style='god_float', caster=1, eye=1); robed(m)
    m.add('hips', '''  lathe 0.22,0.12 0.24,-0.05 0.4,-0.4 0.66,-0.86 0.6,-0.86 0,-0.6 smooth color=coal_d
  tube 0.25*cos(i*40),0.0,0.25*sin(i*40) 0.42*cos(i*40),-0.42,0.42*sin(i*40) 0.68*cos(i*40),-0.84,0.68*sin(i*40) r=0.03,0.05,0.07 copies=9 color=coal
  hull 0.62*cos(i*40+20)-0.1*sin(i*40+20),-0.86,0.62*sin(i*40+20)+0.1*cos(i*40+20) 0.62*cos(i*40+20)+0.1*sin(i*40+20),-0.86,0.62*sin(i*40+20)-0.1*cos(i*40+20) 0.5*cos(i*40+20),-0.52,0.5*sin(i*40+20) 0.66*cos(i*40+20),-0.8,0.66*sin(i*40+20) 0.48*cos(i*40+20),-0.7,0.48*sin(i*40+20) copies=9 color=ember''')
    m.add('chest', f'''  hull 0.2,0.44,0.16 0.2,0.44,-0.16 0.26,0.24,0.14 0.26,0.24,-0.14 0.16,0.0,0.12 0.16,0.0,-0.12 -0.2,0.2,0.2 -0.2,0.2,-0.2 -0.16,0.48,0.26 -0.16,0.48,-0.26 0.08,0.5,0.22 0.08,0.5,-0.22 color=coal
  tube 0.22,0.46,0 0.28,0.3,0 0.27,0.18,0 0.19,0.0,0 r=0.025,0.05,0.04,0.02 color=ember
  tube 0.27,0.28,0 0.2,0.36,0.17 r=0.022,0.012 pair color=ember
  tube 0.26,0.18,0 0.18,0.2,0.18 r=0.02,0.01 pair color=ember
  ball at=-0.02,0.46,{s*1.05} size=0.36,0.24,0.34 pair color=coal_d
  hull 0.1-0.1*i,0.5,{s*1.0} 0.0-0.1*i,0.5,{s*1.0} 0.05-0.1*i,0.5,{s*1.25} 0.02-0.13*i,1.02-0.14*i,{s*1.6} copies=4 pair color=coal_l
{cape('coal', 'ember', w=.8, ln=1.3, n=6, x=-.2)}''')
    m.add('head', '''  hull 0.15,0.1,0.06 0.15,0.1,-0.06 0.12,0.27,0.1 0.12,0.27,-0.1 -0.1,0.28,0.1 -0.1,0.28,-0.1 0.12,-0.06,0.02 0.12,-0.06,-0.02 -0.08,0.02,0.08 -0.08,0.02,-0.08 color=coal
  hull 0.155,0.13,0.02 0.12,0.12,0.1 0.13,0.18,0.1 0.16,0.155,0.03 0.09,0.14,0.05 pair color=ember_l
  ring r=0.15 thick=0.05,0.08 at=0.0,0.28,0 color=coal_l
  hull 0.15*cos(i*45)-0.04*sin(i*45),0.3,0.15*sin(i*45)+0.04*cos(i*45) 0.15*cos(i*45)+0.04*sin(i*45),0.3,0.15*sin(i*45)-0.04*cos(i*45) 0.11*cos(i*45),0.3,0.11*sin(i*45) 0.21*cos(i*45),0.52+0.1*(i%2),0.21*sin(i*45) copies=8 color=coal_l
  tube 0.1*cos(i*72),0.3,0.1*sin(i*72) 0.13*cos(i*72+20),0.5,0.13*sin(i*72+20) 0.05*cos(i*72+40),0.74+0.08*(i%2),0.05*sin(i*72+40) r=0.07,0.055,0.004 copies=5 color=ember
  tube 0,0.3,0 0.02,0.55,0 0,0.88,0 r=0.09,0.07,0.004 color=ember_l''')
    # the eye that stands behind him, a disc of night with a rim of fire
    m.part('eye', 'chest', (-.34, .82, 0), '''  plate 0.62*sin(i*0) ,0.98 0.34,0.72 0.52,0.3 0.56,-0.1 0.42,-0.5 0,-0.86 -0.42,-0.5 -0.56,-0.1 -0.52,0.3 -0.34,0.72 plane=front thick=0.06 smooth color=ember
  plate 0,0.9 0.29,0.66 0.45,0.28 0.49,-0.1 0.36,-0.46 0,-0.78 -0.36,-0.46 -0.49,-0.1 -0.45,0.28 -0.29,0.66 plane=front thick=0.1 smooth color=coal_d
  hull 0.06,0.1,0.28 0.06,0.1,-0.28 0.06,0.28,0.12 0.06,0.28,-0.12 0.06,-0.08,0.12 0.06,-0.08,-0.12 0.0,0.1,0 color=ember
  ball at=0.05,0.1,0 size=0.08,0.27,0.27 color=coal_d
  ball at=0.075,0.1,0 size=0.07,0.24,0.09 color=ember_l
  use spike x=0 y=0.95*cos((i-3)*24) z=0.6*sin((i-3)*24) dx=0 dy=0.3*cos((i-3)*24) dz=0.3*sin((i-3)*24) r=0.06 c=coal_l copies=7'''.replace('0.62*sin(i*0) ,0.98', '0,0.98'))
    m.add('elbow', '''  hull 0.08,0,0.07 0.08,0,-0.07 -0.08,0,0.07 -0.08,0,-0.07 0.12,-0.26,0.1 0.12,-0.26,-0.1 -0.08,-0.26,0.1 -0.08,-0.26,-0.1 -0.2,0.08,0 color=coal
  ring r=0.13 thick=0.025 at=0.02,-0.25,0 color=ember'''); m.add('hand', '''  tube 0.05-0.045*i,-0.08,0.01 0.08-0.045*i,-0.17,0 0.04-0.045*i,-0.28,-0.04 r=0.032,0.028,0.004 copies=3 color=ember''')
    m.part('weapon', 'hand_r', W, '''  tube -0.7,0,0 0.8,0,0 r=0.034 color=coal_l
  use spike x=-0.68 y=0 dx=-0.24 dy=0 r=0.05 c=ember
  tube 0.78,0,0 0.92,0,0.2 1.14,0,0.22 1.34,0,0.1 r=0.045,0.045,0.035,0.004 pair color=coal_d
  hull 0.9,0,0 1.06,0.09,0 1.06,-0.09,0 1.06,0,0.11 1.06,0,-0.11 1.28,0,0 color=ember
  ball at=1.06,0,0 size=0.12,0.21,0.1 color=ember_l'''); return m
# ------------------------------------------------------------------ what stands in their fights
def anvil():
    m = Model('forge_anvil', "an anvil from Azrakul's forge, white-hot", 1.0); m.part('block', None, (0, 0, 0), '''  cyl r=0.44,0.38 height=0.5 base at=0,0,0 sides=8 color=bark_d
  ring r=0.42 thick=0.06,0.08 at=0,0.36,0 color=iron''')
    m.part('anvil', 'block', (0, .5, 0), '''  hull 0.26,0,0.3 0.26,0,-0.3 -0.26,0,0.3 -0.26,0,-0.3 0.14,0.2,0.18 0.14,0.2,-0.18 -0.14,0.2,0.18 -0.14,0.2,-0.18 color=coal
  box at=0,0.24,0 size=0.24,0.2,0.36 color=coal_d
  box at=0,0.42,-0.02 size=0.42,0.22,0.86 round=0.02 color=coal
  hull 0.2,0.5,0.4 -0.2,0.5,0.4 0.2,0.34,0.4 -0.2,0.34,0.4 0,0.48,0.92 color=coal_l
  box at=0,0.54,-0.02 size=0.4,0.05,0.82 round=0.01 color=ember
  box at=0,0.56,-0.05 size=0.26,0.04,0.5 color=ember_l
  tube 0.22,0.42,0.2 0.23,0.36,-0.02 0.22,0.44,-0.28 r=0.022 color=lava
  tube -0.22,0.42,0.2 -0.23,0.36,-0.02 -0.22,0.44,-0.28 r=0.022 color=lava
  tube 0.09*cos(i*90),0.56,0.2*sin(i*90) 0.05*cos(i*90),0.86+0.1*(i%2),0.12*sin(i*90) r=0.08,0.004 copies=4 color=ember''')
    m.anim = dict(prop=1); return m
def collector():
    m = demon('collector', "an imp of the Ember Crown's debt office with his sack", size(80), horns='nub', c='dskin_l', d='dskin', head=1.25)
    m.add('chest', """  ball at=0.0,0.24,0 size=0.42,0.46,0.46 color=coal
  tube 0.17,0.4,0.1 0.2,0.24,0 0.17,0.4,-0.1 r=0.03 color=gold
  ball at=-0.36,0.34,0 size=0.6,0.74,0.62 color=strap
  tube -0.1,0.6,0.14 -0.16,0.7,0 -0.1,0.6,-0.14 r=0.045 color=gold
  ball at=-0.3+0.1*cos(i*72),0.72,0.12*sin(i*72) size=0.15,0.06,0.15 copies=5 color=gold""")
    m.add('head', """  cyl r=0.15 height=0.04 at=0.02,0.28,0 color=coal
  cyl r=0.1 height=0.16 at=0.01,0.36,0 color=coal
  ring r=0.105 thick=0.02,0.04 at=0.01,0.31,0 color=gold""")
    m.part('weapon', 'hand_r', W, """  tube -0.1,0,0 0.34,0,0 r=0.022 color=gold
  ring r=0.12 thick=0.035 at=0.44,0,0 aim=0,0,1 color=gold
  ball at=0.44,0,0 size=0.12 color=ember""")
    m.anim = dict(style='demon', quick=.8, lean=10); return m
def all():
    return [soldier('grunt'), soldier('grunt', True), soldier('champion'), soldier('elite'), zelthara(), vex(), karzul(), mammon(), forgelord(), ashwitch(), pitwarden(), axel(), brimstone(), cinderwick(), magistrate(), zulvahar(), ashwitch('ash_double', True), anvil(), collector()]
