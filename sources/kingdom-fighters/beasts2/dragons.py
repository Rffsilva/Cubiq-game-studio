"""The dragonkin: soldiers, the four named fighters, the bosses of the Dragon's Roost and the Cinder Spine, Aurelion, and what belongs to their fights."""
from b2_kit import *
from demons import blade, cape, skirt
RACE = 1.25
def size(unit): return RACE*unit/100
W = (.01, -.075, 0)
def spear(head, shaft='scale_d', n=.95, back=.6, ring='gold'): return f'''  tube {-back},0,0 {n},0,0 r=0.034 color={shaft}
  ring r=0.04 thick=0.022 at={-back+.15}+0.32*i,0,0 aim=1,0,0 copies=4 color={ring}
{head}'''
def plates(c, l, w=.3, n=4):     # rows of scales made of metal, down the front
    return f'''  ball at={.02+.075}+0.0*i,0.4-0.12*i,0 size=0.42-0.02*i,0.17,{w*2}-0.05*i copies={n} color={c}
  ball at=0.3-0.012*i,0.38-0.12*i,0.075*((i%2)*2-1) size=0.07,0.1,0.13 copies={n} color={l}'''
def sun(x, y, k, face='gold', core='sun'): return f'''  ball at={x},{y},0 size={k*.35},{k},{k} color={face}
  ball at={x+k*.1},{y},0 size={k*.3},{k*.62},{k*.62} color={core}
  tube {x},{y}+{k*.45}*cos(i*45),{k*.45}*sin(i*45) {x},{y}+{k*.85}*cos(i*45),{k*.85}*sin(i*45) r={k*.13},0.004 sides=4 copies=8 color={face}'''
def soldier(rank, name=None, archer=False, c='scale', d='scale_d', l='scale_l', belly='dbelly', cloth='red', about='', plate='gold', plate_l='gold_l'):
    u = dict(grunt=85, champion=115, elite=130)[rank]
    m = dragon(name or f'dragonkin_{rank}'+('_bow' if archer else ''), f'a dragonkin {rank}{about}', size(u), c, d, l, belly, w=dict(grunt=.92, champion=1, elite=1.12)[rank], fat=dict(grunt=.95, champion=1, elite=1.08)[rank], horns=rank != 'grunt', ridge=True)
    s = m.shoulder; m.anim = dict(style='dragon')
    if rank == 'grunt':
        m.add('hips', '''  ring r=0.22 thick=0.05,0.08 at=0,0.05,0 color=hide_l
  hull 0.21,0.04,-0.11 0.21,0.04,0.11 0.24,-0.28,-0.09 0.24,-0.22,0 0.24,-0.3,0.09 0.16,0.04,0 color=hide''')
        m.add('chest', f'''  tube -0.22,0.42,{-s*.7} 0.18,0.36,{-s*.3} 0.27,0.1,0.12 r=0.05x0.03 wide=0,1,0 color=hide
  ball at=0,0.46,{s*.95} size=0.3,0.17,0.28 pair color=hide
  ball at=-0.22,0.38,0 size=0.05,0.18,0.18 color=cream''')
        if archer:
            m.part('weapon', 'hand_l', W, '''  tube -0.08,0,-0.62 0.14,0,-0.42 0.1,0,-0.18 0.2,0,0 0.1,0,0.18 0.14,0,0.42 -0.08,0,0.62 r=0.012,0.035,0.04,0.04,0.04,0.035,0.012 color=bone
  tube -0.07,0,-0.61 -0.07,0,0.61 r=0.008 color=cream
  ball at=0.17,0,0 size=0.1,0.1,0.2 color=hide
  ball at=0.08,0,0.3 size=0.08,0.08,0.1 pair color=scale_d'''); m.anim['archer'] = 1
        else: m.part('weapon', 'hand_r', W, '''  tube -0.13,0,0 0.08,0,0 r=0.032 color=scale_d
  tube 0.09,-0.12,0 0.09,0.12,0 r=0.03 color=gold
  hull 0.1,0.06,0.02 0.1,0.06,-0.02 0.1,-0.06,0.02 0.1,-0.06,-0.02 0.5,0.13,0.012 0.5,0.13,-0.012 0.5,-0.04,0.012 0.5,-0.04,-0.012 0.78,0.1,0 color=bone''')
    if rank == 'champion':
        m.add('hips', f'''  ring r=0.23 thick=0.06,0.1 at=0,0.05,0 color=hide_d
  ball at=0.23,0.05,0 size=0.06,0.12,0.13 color={plate}
  hull 0.21,0.03,-0.12 0.21,0.03,0.12 0.25,-0.36,-0.1 0.25,-0.3,0 0.25,-0.36,0.1 0.16,0.03,0 color={cloth}''')
        m.add('chest', f'''{plates(plate, plate_l, .27, 3)}
  ball at=0,0.47,{s*1.02} size=0.36,0.26,0.34 pair color={plate}
  hull 0.1,0.5,{s*1.05} -0.1,0.5,{s*1.05} 0,0.46,{s*1.35} 0,0.72,{s*1.3} pair color={l}
  ball at=-0.27,0.36,0 size=0.07,0.24,0.24 color=iron_l
  tube -0.28,0.36+0.1*cos(i*45),0.1*sin(i*45) -0.3,0.36+0.2*cos(i*45),0.2*sin(i*45) r=0.035,0.004 copies=8 color=bone''')
        m.add('head', f'''  ball at=-0.0,0.17,0 size=0.33,0.23,0.3 color={plate}
  hull 0.1,0.27,0.02 0.1,0.27,-0.02 -0.16,0.22,0.02 -0.16,0.22,-0.02 -0.14,0.48,0 0.0,0.42,0 color={cloth}''')
        m.add('elbow', f'''  ball at=0.015,-0.16,0 size=0.24,0.24,0.23 color={plate}''')
        m.part('weapon', 'hand_r', W, '''  tube -0.18,0,0 0.08,0,0 r=0.034 color=scale_d
  ball at=-0.2,0,0 size=0.09 color=gold
  tube 0.09,-0.17,0 0.07,0,0 0.09,0.17,0 r=0.035,0.04,0.035 color=scale
  hull 0.1,0.07,0.022 0.1,0.07,-0.022 0.1,-0.07,0.022 0.1,-0.07,-0.022 0.72,0.16,0.014 0.72,0.16,-0.014 0.72,-0.05,0.014 0.72,-0.05,-0.014 1.02,0.17,0 color=steel
  hull 0.3,0.12,0 0.3,0.16,0 1.03,0.18,0 0.9,0.2,0 0.6,0.13,0.018 0.6,0.13,-0.018 color=gold''')
    if rank == 'elite':
        m.add('hips', f'''  ring r=0.26 thick=0.07,0.11 at=0,0.05,0 color={plate}
  hull 0.23,0.03,-0.13 0.23,0.03,0.13 0.28,-0.46,-0.11 0.28,-0.38,0 0.28,-0.46,0.11 0.18,0.03,0 color={plate}
  hull 0.1,0.03,0.24 -0.12,0.03,0.25 0.1,-0.26,0.32 -0.12,-0.26,0.33 0,0,0.33 pair color={d}''')
        m.add('chest', f'''{plates(d, l, .33, 4)}
  ball at=0,0.48,{s*1.02} size=0.42,0.32,0.4 pair color={d}
  ball at=0,0.4,{s*1.2} size=0.34,0.2,0.3 pair color={l}
  use spike x=0.1-0.11*i y=0.58 z={s*1.05} dx=0.02-0.02*i dy=0.26 dz=0.12 r=0.05 c=bone copies=3 pair
{sun(-.36, .5, .32)}
  tube 0.14,0.5,{s*.8} 0.29,0.36,0 r=0.03 pair color={plate}''')
        m.add('head', f'''  ball at=-0.0,0.17,0 size=0.34,0.25,0.32 color={d}
  tube 0.12,0.2,0.12 0.02,0.26,0.15 -0.12,0.22,0.13 r=0.03 pair color={plate}
  hull 0.12-0.1*i,0.25,0.02 0.12-0.1*i,0.25,-0.02 0.02-0.1*i,0.25,0 0.0-0.12*i,0.5-0.02*i,0 copies=3 color={plate}''')
        m.add('elbow', f'''  ball at=0.015,-0.16,0 size=0.27,0.28,0.26 color={d}
  use spike x=0.06 y=-0.12 z=0.1 dx=0.02 dy=0.1 dz=0.1 r=0.04 c=bone'''); m.add('knee', f'''  ball at=0.0,-0.06,0 size=0.25,0.28,0.25 color={l}''')
        m.part('weapon', 'hand_r', W, spear('''  tube 0.92,0,0 1.0,0.16,0 1.12,0.24,0 r=0.035,0.03,0.004 color=gold
  tube 0.92,0,0 1.0,-0.16,0 1.12,-0.24,0 r=0.035,0.03,0.004 color=gold
  hull 0.94,0.05,0.03 0.94,-0.05,-0.03 0.94,0.05,-0.03 0.94,-0.05,0.03 1.12,0.11,0 1.12,-0.11,0 1.12,0,0.035 1.12,0,-0.035 1.5,0,0 color=bone''')); m.anim.update(two=1, grip=(-.34, -.075, 0))
    return m
# ------------------------------------------------------------------ the four with a name
def syrah():
    m = dragon('dragonkin_syrah_windtalon', 'Syrah Windtalon, Skyshot', size(100), 'quill', 'red_d', 'quill_l', 'cream', w=.84, fat=.82, neck=.05, horn='cream'); s = m.shoulder; m.anim = dict(style='dragon', archer=1, quick=.9)
    m.add('hips', '''  ring r=0.21 thick=0.05,0.08 at=0,0.05,0 color=hide_d
  hull 0.2,0.04,-0.11 0.2,0.04,0.11 0.24,-0.34,-0.08 0.24,-0.34,0.08 0.15,0.04,0 color=quilt''')
    m.add('chest', f'''  ball at=0.02,0.2,0 size=0.4,0.46,0.46 color=quilt
  tube -0.2,0.44,{s*.7} 0.2,0.3,0 0.2,0.06,-0.16 r=0.045x0.03 color=hide_l
  tube -0.24,0.02,-0.14 -0.26,0.5,0.14 r=0.085 color=hide
  tube -0.25,0.5,0.12+0.03*i -0.27,0.72,0.2+0.04*i r=0.012 copies=3 color=bark_l
  ball at=-0.27,0.73,0.2+0.04*i size=0.05,0.1,0.03 copies=3 color=cream''')
    m.add('head', '''  tube -0.02,0.24,0.04*(i-1) -0.2,0.36,0.08*(i-1) -0.42,0.36+0.05*(i%2),0.1*(i-1) r=0.04,0.05x0.02,0.004 copies=3 color=icefire
  ring r=0.14 thick=0.03 at=0,0.2,0 color=gold''')
    bat_wing(m, 'red_d', 'quill_l', .62)
    m.part('weapon', 'hand_l', W, '''  tube -0.1,0,-0.66 0.14,0,-0.44 0.2,0,-0.14 0.2,0,0.14 0.14,0,0.44 -0.1,0,0.66 r=0.012,0.04,0.04,0.04,0.04,0.012 color=gold
  tube -0.09,0,-0.65 -0.09,0,0.65 r=0.008 color=bolt
  hull 0.16,0,0.36 -0.02,0,0.6 -0.12,0,0.44 0.02,0.012,0.46 0.02,-0.012,0.46 pair color=icefire'''); return m
def drakkon():
    m = dragon('dragonkin_drakkon_scalewarden', 'Drakkon Scalewarden, Wyrm-Shield', size(100), 'slate', 'slate_d', 'slate_l', 'dbelly', w=1.2, fat=1.12, head=1.05); s = m.shoulder; m.anim = dict(style='dragon', heavy=1, shield=1)
    m.add('hips', '''  ring r=0.27 thick=0.07,0.12 at=0,0.05,0 color=brass
  hull 0.24,0.03,-0.14 0.24,0.03,0.14 0.29,-0.42,-0.12 0.29,-0.42,0.12 0.19,0.03,0 color=red_d''')
    m.add('chest', f'''{plates('iron', 'iron_l', .33, 4)}
  ball at=0,0.48,{s*1.02} size=0.46,0.36,0.42 pair color=iron
  use spike x=0.08-0.14*i y=0.6 z={s*1.05} dx=0 dy=0.2 dz=0.1 r=0.055 c=brass copies=2 pair''')
    m.add('head', '''  ball at=-0.0,0.17,0 size=0.35,0.25,0.33 color=iron
  hull 0.12,0.24,0.03 0.12,0.24,-0.03 0.2,0.14,0.02 0.2,0.14,-0.02 -0.05,0.36,0 color=brass''')
    m.part('weapon', 'hand_r', W, '''  tube -0.3,0,0 0.75,0,0 r=0.038 color=bark
  box at=0.82,0,0 size=0.28,0.28,0.5 round=0.03 color=iron_d
  box at=0.82,0,0.2 size=0.32,0.32,0.08 round=0.02 pair color=brass''')
    m.part('shield', 'elbow_l', (.05, -.14, .09), '''  plate -0.32,0.42 0,0.5 0.32,0.42 0.36,0.0 0.2,-0.4 0,-0.56 -0.2,-0.4 -0.36,0.0 plane=side thick=0.07 bevel=0.015 at=0,0,0.03 color=iron
  plate -0.25,0.34 0,0.4 0.25,0.34 0.28,0.0 0.15,-0.32 0,-0.44 -0.15,-0.32 -0.28,0.0 plane=side thick=0.04 at=0,0,0.07 color=scale_d
  hull 0.0,0.28,0.12 0.12,0.05,0.12 -0.12,0.05,0.12 0.0,-0.3,0.12 0,0,0.17 0,0.05,0.08 color=brass
  ball at=0,0.04,0.16 size=0.1,0.1,0.06 color=eye'''); return m
def sunjael():
    m = dragon('dragonkin_sunjael_dawnscale', 'Sunjael Dawnscale, the Flame-Priest', size(100), 'ivory_d', 'gold_d', 'ivory', 'cream', w=.92, fat=.92, horn='gold', ridge=False); m.anim = dict(style='float', caster=1); s = m.shoulder
    m.drop('leg', 'knee', 'foot'); m.anim['robe'] = 1
    m.add('hips', skirt('cream', 'gold', .2, .44, .74, 'quill'))
    m.add('chest', f'''  ball at=0.02,0.2,0 size=0.46,0.5,0.52 color=cream
{sun(.25, .3, .19)}
  ball at=0,0.45,{s} size=0.32,0.22,0.3 pair color=gold
  tube 0.05,0.46,0.18 0.26,0.2,0.1 0.27,-0.06,0.1 r=0.06x0.025 wide=0,0,1 pair color=quill''')
    m.add('head', '''  ring r=0.25 thick=0.035 at=-0.12,0.24,0 aim=1,0.3,0 color=gold_l
  tube -0.12+0.0*i,0.24+0.25*cos((i-2)*40),0.25*sin((i-2)*40) -0.17,0.24+0.42*cos((i-2)*40),0.42*sin((i-2)*40) r=0.035,0.004 copies=5 color=gold''')
    m.part('weapon', 'hand_r', W, '''  tube -0.15,0,0 0.24,0,0 r=0.034 color=gold_d
  tube 0.24,0,0 0.5,0.14,0.05 0.75,0.0,0.0 0.98,-0.14,-0.08 1.2,-0.05,0 r=0.022,0.026,0.026,0.026,0.012 color=gold
  ball at=0.38+0.2*i,0.08-0.09*i,0 size=0.07 copies=4 color=ember
  tube 1.18,-0.05,0 1.38,0.02,0 r=0.06,0.004 color=ember_l''')
    m.part('hearth', 'hand_l', W, '''  lathe 0,-0.09 0.09,-0.07 0.13,0.03 0.11,0.04 0,0.0 color=gold
  tube 0.05*cos(i*90),0.02,0.05*sin(i*90) 0.01,0.26+0.05*(i%2),0 r=0.06,0.004 copies=4 color=ember
  tube 0,0.02,0 0,0.36,0 r=0.05,0.004 color=ember_l'''); return m
def ilvane():
    m = dragon('dragonkin_ilvane_frostbrand', 'Ilvane Frostbrand, the Winter Wyrmling', size(100), 'frost_l', 'frost', 'snow', 'snow', w=.82, fat=.82, neck=.06, horn='snow', eye='icefire', fin='ice_l'); m.anim = dict(style='float', caster=1); s = m.shoulder
    m.drop('leg', 'knee', 'foot'); m.anim['robe'] = 1
    m.add('hips', skirt('frost_d', 'snow', .18, .42, .74, 'icefire'))
    m.add('chest', f'''  ball at=0.02,0.2,0 size=0.42,0.48,0.46 color=frost_d
  use shard x=0.24 y=0.24 z=0 dx=0.02 dy=0.16 dz=0 r=0.05 c=icefire
  ball at=0,0.44,{s} size=0.32,0.22,0.3 pair color=snow
  ball at=-0.08,0.48,0 size=0.36,0.18,0.44 color=snow
  use shard x=-0.02 y=0.5 z={s*1.05} dx=-0.04 dy=0.32 dz=0.12 r=0.05 c=ice_l pair''')
    m.add('head', '''  use ringof n=7 r=0.13 h=0.24 y=0.2 k=0.032 lean=0.04 c=ice_l odd=0.4''')
    m.part('weapon', 'hand_r', W, '''  tube -0.12,0,0 0.34,0,0 r=0.022,0.028 color=frost_d
  use shard x=0.32 y=0 z=0 dx=0.34 dy=0 dz=0 r=0.07 c=icefire
  use shard x=0.32 y=0 z=0 dx=0.14 dy=0.08*cos(i*120) dz=0.08*sin(i*120) r=0.035 c=snow copies=3'''); return m
# ------------------------------------------------------------------ the bosses of the Dragon's Roost
def wyrm():
    m = dragon('dragonkin_wyrm', 'Vyrathax the Elder Wyrm: golden crown, teal scales, a dragonbone glaive', size(175), w=1.24, fat=1.1, neck=.2, head=1.12, tail=1.5, snout=1.15, horns=False, fin='gold'); s = m.shoulder
    m.anim = dict(style='wyrm', two=1, grip=(-.36, -.075, 0))
    m.add('hips', '''  ring r=0.28 thick=0.07,0.12 at=0,0.05,0 color=gold
  hull 0.25,0.03,-0.14 0.25,0.03,0.14 0.3,-0.5,-0.12 0.3,-0.4,0 0.3,-0.5,0.12 0.2,0.03,0 color=red''')
    m.add('chest', f'''{plates('scale_d', 'gold', .34, 4)}
  ball at=0,0.48,{s*1.02} size=0.46,0.36,0.44 pair color=gold
  use spike x=0.12-0.12*i y=0.6 z={s*1.05} dx=0.03-0.04*i dy=0.36 dz=0.16 r=0.06 c=gold_l copies=3 pair
  hull 0.27,0.42,0.06 0.27,0.42,-0.06 0.33,0.26,0 0.28,0.26,0.1 0.28,0.26,-0.1 0.26,0.12,0 color=red''')
    m.add('head', '''  ring r=0.15 thick=0.06,0.07 at=-0.01,0.21,0 color=gold
  use ringof n=8 r=0.15 h=0.3 y=0.22 k=0.04 lean=0.05 c=gold_l odd=0.35
  tube -0.04,0.17,0.12 -0.1,0.2,0.27 0.04,0.3,0.36 0.14,0.46,0.32 r=0.07,0.065,0.045,0.004 sides=6 pair color=cream
  tube 0.1-0.1*i,0.26,0 0.04-0.12*i,0.46,0 r=0.04,0.004 copies=3 color=red
  tube 0.2,-0.01,0.05*(i-1) 0.2,-0.22-0.06*(i%2),0.06*(i-1) r=0.03,0.004 copies=3 color=cream''')
    bat_wing(m, 'gold_d', 'scale', 1.25, claw='gold_l', at=(-.16, .4, .14))
    m.part('weapon', 'hand_r', W, spear('''  hull 0.9,0.05,0.03 0.9,0.05,-0.03 0.9,-0.05,0.03 0.9,-0.05,-0.03 1.05,0.22,0.016 1.05,0.22,-0.016 1.1,-0.08,0 1.36,0.26,0 1.56,0.04,0 color=bone
  hull 0.98,0.2,0 1.1,0.27,0 1.4,0.29,0 1.6,0.03,0 1.35,0.2,0.012 1.35,0.2,-0.012 color=cream
  tube 0.92,-0.04,0 1.0,-0.2,0 1.16,-0.26,0 r=0.045,0.035,0.004 color=gold
  ball at=0.9,0,0 size=0.12 color=blood''', 'gold_d', .92, .7)); return m
def skarn():
    m = dragon('dragonkin_ember', 'Skarn the Ember Drake: young, red, the hottest fire in the roost', size(170), 'drake', 'drake_d', 'drake_l', 'quill_l', w=1.2, fat=1.04, neck=.1, head=1.25, tail=1.3, snout=1.05, eye='ember_l', horns=False, fin='ember'); s = m.shoulder
    m.anim = dict(style='wyrm', two=1, grip=(-.3, -.075, 0), lean=8, quick=.9)
    m.add('hips', '''  ring r=0.27 thick=0.07,0.12 at=0,0.05,0 color=gold
  hull 0.24,0.03,-0.13 0.24,0.03,0.13 0.29,-0.4,-0.1 0.29,-0.4,0.1 0.18,0.03,0 color=drake_d''')
    m.add('chest', f'''  ball at=0,0.46,{s*1.02} size=0.46,0.38,0.44 pair color=drake_d
  ball at=0,0.36,{s*1.22} size=0.34,0.2,0.3 pair color=gold
  use spike x=0.1-0.16*i y=0.6 z={s*1.0} dx=0.02 dy=0.3 dz=0.14 r=0.07 c=drake_l copies=2 pair
  tube 0.27,0.36,0.1 0.31,0.2,0.0 0.29,0.02,0.07 r=0.025 color=ember
  tube 0.31,0.2,0 0.27,0.12,-0.14 r=0.02,0.01 color=ember''')
    m.add('head', '''  // two great horns forward like a bull drake, a mane of flame
  ring r=0.15 thick=0.05,0.06 at=-0.01,0.2,0 color=gold
  tube -0.02,0.19,0.11 -0.1,0.32,0.22 -0.02,0.52,0.26 0.12,0.62,0.2 r=0.075,0.065,0.045,0.004 sides=6 pair color=drake_d
  tube 0.05-0.1*i,0.23,0 -0.06-0.14*i,0.48-0.03*i,0 r=0.07,0.004 copies=4 color=ember
  tube 0.0-0.1*i,0.22,0.06 -0.1-0.14*i,0.4-0.03*i,0.1 r=0.05,0.004 copies=3 pair color=ember_l''')
    bat_wing(m, 'drake_d', 'ember', 1.05, claw='gold')
    m.part('weapon', 'hand_r', W, '''  tube -0.5,0,0 0.95,0,0 r=0.038 color=bone_d
  ring r=0.045 thick=0.022 at=-0.4+0.2*i,0,0 aim=1,0,0 copies=6 color=red
  plate 0.66,0.05 0.6,0.3 0.72,0.5 0.95,0.52 1.12,0.34 1.08,0.05 plane=side thick=0.06 bevel=0.02 color=bone
  plate 0.66,-0.05 0.6,-0.3 0.72,-0.5 0.95,-0.52 1.12,-0.34 1.08,-0.05 plane=side thick=0.06 bevel=0.02 color=bone
  tube 0.6,0.32,0 0.73,0.52,0 0.96,0.54,0 1.13,0.34,0 r=0.025 color=ember
  tube 0.6,-0.32,0 0.73,-0.52,0 0.96,-0.54,0 1.13,-0.34,0 r=0.025 color=ember
  ball at=0.86,0,0 size=0.17 color=ember
  use spike x=0.95 y=0 dx=0.3 dy=0 r=0.05 c=cream'''); return m
def nyssara():
    m = dragon('dragonkin_frost', 'Nyssara the Frost Wyrm: white scales, a long neck, a glaive of ice', size(170), 'frost_l', 'frost', 'snow', 'snow', w=1.0, fat=.88, neck=.3, head=1.05, tail=1.7, snout=1.15, eye='icefire', horns=False, fin='ice_l', horn='snow'); s = m.shoulder
    m.anim = dict(style='wyrm', two=1, grip=(-.36, -.075, 0), caster=1)
    m.add('hips', '''  ring r=0.24 thick=0.06,0.1 at=0,0.05,0 color=frost_d
  hull 0.22,0.03,-0.12 0.22,0.03,0.12 0.28,-0.46,-0.1 0.28,-0.38,0 0.28,-0.46,0.1 0.17,0.03,0 color=frost_d''')
    m.add('chest', f'''{plates('frost', 'snow', .28, 4)}
  ball at=0,0.46,{s*1.02} size=0.36,0.28,0.36 pair color=frost_d
  use shard x=0.08-0.1*i y=0.54 z={s*1.05} dx=0.0-0.05*i dy=0.44-0.08*i dz=0.16 r=0.06 c=snow copies=3 pair''')
    m.add('head', '''  tube -0.02,0.2,0.1 -0.16,0.34,0.14 -0.38,0.5,0.12 -0.6,0.52,0.08 r=0.055,0.05,0.035,0.004 sides=6 pair color=snow
  tube 0.02,0.2,0.09 -0.02,0.38,0.13 -0.12,0.56,0.12 r=0.04,0.035,0.004 sides=6 pair color=ice_l
  use shard x=0.06-0.09*i y=0.23 z=0 dx=-0.06 dy=0.26 dz=0 r=0.04 c=ice_l copies=3''')
    bat_wing(m, 'snow', 'ice', 1.3, claw='snow', lean=-36)
    m.part('weapon', 'hand_r', W, spear('''  use shard x=0.88 y=0 z=0 dx=0.72 dy=0.06 dz=0 r=0.14 c=icefire
  hull 0.95,0.06,0 1.05,0.3,0 1.3,0.34,0 1.55,0.08,0 1.1,0.1,0.04 1.1,0.1,-0.04 color=ice_l
  use shard x=0.92 y=0 z=0 dx=0.24 dy=-0.26 dz=0 r=0.06 c=snow''', 'snow', .92, .7, 'ice')); return m
# ------------------------------------------------------------------ the four of the Cinder Spine
def skaldrake():
    m = dragon('dragonkin_skaldrake', 'Skaldrake the Storm Drake: storm-violet, veined with lightning, wings like a sail', size(200), 'storm', 'storm_d', 'storm_l', 'cloud_l', w=1.12, fat=.98, neck=.14, head=1.1, tail=1.35, snout=1.25, eye='bolt', horns=False, fin='bolt'); s = m.shoulder
    m.anim = dict(style='wyrm', two=1, grip=(-.36, -.075, 0), flier=1)
    m.add('hips', '''  ring r=0.26 thick=0.06,0.1 at=0,0.05,0 color=cloud
  hull 0.24,0.03,-0.12 0.24,0.03,0.12 0.28,-0.4,-0.1 0.28,-0.4,0.1 0.18,0.03,0 color=cloud''')
    m.add('chest', f'''  ball at=0,0.46,{s*1.02} size=0.42,0.34,0.4 pair color=storm_d
  tube 0.26,0.44,0.12 0.31,0.34,0.02 0.29,0.28,0.1 0.31,0.14,0.0 0.27,0.04,0.06 r=0.02 color=bolt
  tube 0.14,0.52,{s*1.05} 0.2,0.42,{s*1.15} 0.1,0.38,{s*1.25} 0.14,0.28,{s*1.2} r=0.018 pair color=bolt
  // a thundercloud for a mantle
  ball at=-0.16,0.56,0 size=0.42,0.3,0.42 color=cloud
  ball at=-0.2,0.56,0.24 size=0.36,0.28,0.36 pair color=cloud_l
  ball at=-0.3,0.42,0.12 size=0.34,0.32,0.36 pair color=cloud
  tube -0.34,0.36,0.1 -0.46,0.14,0.16 -0.38,0.08,0.1 -0.5,-0.2,0.14 r=0.03,0.025,0.02,0.004 pair color=bolt''')
    m.add('head', '''  // a crest of fins like a storm sail, sweeping back
  hull 0.1,0.22,0.01 0.1,0.22,-0.01 -0.12,0.2,0.012 -0.12,0.2,-0.012 -0.1,0.5,0 -0.34,0.62,0 -0.16,0.2,0 color=storm_l
  tube 0.08,0.22,0 -0.1,0.5,0 -0.36,0.64,0 r=0.035,0.03,0.004 color=bolt
  hull -0.02,0.16,0.12 -0.08,0.06,0.12 -0.3,0.3,0.32 -0.34,0.1,0.34 -0.16,0.18,0.16 pair color=storm_l
  use spike x=0.36 y=0.12 dx=0.1 dy=0.16 r=0.04 c=bolt''')
    bat_wing(m, 'storm_d', 'storm_l', 1.75, claw='bolt', at=(-.16, .4, .14), lean=-24)
    m.add('wing', '''  tube 0.2,0.03,0.3 -0.1,0.03,0.5 0.0,0.03,0.62 -0.5,0.03,0.9 r=0.024,0.02,0.02,0.006 color=bolt''')
    m.part('weapon', 'hand_r', W, spear('''  tube 0.9,0,0 1.08,0.05,0.2 1.36,0,0.14 1.62,0.0,0.18 r=0.045,0.045,0.035,0.004 pair color=storm_l
  tube 0.9,0,0 1.75,0,0 r=0.05,0.004 color=bolt
  ball at=0.92,0,0 size=0.16 color=bolt''', 'storm_d', .92, .7, 'cloud_l')); return m
def emberquill():
    m = dragon('dragonkin_emberquill', 'Emberquill the Cinder Mother: a hen-drake of coals and quills', size(190), 'cinder', 'cinder_d', 'quill', 'quill', w=1.12, fat=1.24, neck=.16, head=1.05, tail=.7, snout=.86, eye='ember_l', horns=False, ridge=False, claw='quill_l'); s = m.shoulder
    m.anim = dict(style='bird', caster=1)
    f = lambda x0, y0, x1, y1, z0, z1, n, sp, r, c, tip: f'''  tube {x0},{y0},{z0}+{sp[0]}*(i-{(n-1)/2}) {x1},{y1}-0.03*abs(i-{(n-1)/2}),{z1}+{sp[1]}*(i-{(n-1)/2}) r={r},{r*1.3}x{r*.5},0.004 copies={n} color={c}
  ball at={x1},{y1}-0.03*abs(i-{(n-1)/2}),{z1}+{sp[1]}*(i-{(n-1)/2}) size={r*1.6} copies={n} color={tip}'''
    m.add('hips', '''  ball at=0.0,-0.02,0 size=0.6,0.44,0.62 color=cinder
  tube 0.26*cos(i*30),0.05,0.28*sin(i*30) 0.36*cos(i*30),-0.24-0.05*(i%2),0.38*sin(i*30) r=0.075x0.04,0.01 copies=12 color=quill''')
    m.add('tail', f'''{f(-.1, .02, -.95, .42, 0, 0, 9, (.03, .17), .035, 'quill', 'quill_l')}
{f(-.1, .06, -.7, .62, 0, 0, 7, (.03, .15), .032, 'red', 'ember')}''')
    m.add('chest', f'''  hull 0.24-0.02*floor(i/4),0.42-0.13*floor(i/4),0.12*(i%4-1.5)-0.05 0.24-0.02*floor(i/4),0.42-0.13*floor(i/4),0.12*(i%4-1.5)+0.05 0.34-0.02*floor(i/4),0.28-0.13*floor(i/4),0.12*(i%4-1.5) 0.2,0.34-0.13*floor(i/4),0.12*(i%4-1.5) copies=12 color=quill
  ball at=0,0.46,{s*1.02} size=0.4,0.32,0.38 pair color=cinder_d
  tube 0.08-0.09*i,0.52,{s*1.05} 0.02-0.18*i,0.84-0.06*i,{s*1.35} r=0.04,0.004 copies=4 pair color=quill
  tube -0.2,0.44,0.1*(i-2) -0.52,0.72-0.03*abs(i-2),0.17*(i-2) r=0.045,0.004 copies=5 color=quill_l
  ball at=0.1,0.0,0 size=0.6,0.44,0.64 color=cinder
  tube 0.36,0.1,0.1 0.4,0.0,0 0.38,-0.1,0.08 r=0.025 color=ember''')
    m.add('head', f'''  // a beak, and a crest of ember quills
  hull 0.2,0.13,0.07 0.2,0.13,-0.07 0.2,0.02,0.05 0.2,0.02,-0.05 0.44,0.0,0 0.3,0.12,0 color=quill_l
  tube 0.08-0.055*i,0.22,0 0.08-0.13*i,0.52+0.03*i-0.012*i*i,0 r=0.045,0.05x0.02,0.004 copies=7 color=quill
  ball at=0.08-0.13*i,0.52+0.03*i-0.012*i*i,0 size=0.07 copies=7 color=quill_l
  tube 0.04-0.06*i,0.2,0.07 0.0-0.12*i,0.38,0.16 r=0.04,0.004 copies=5 pair color=red''')
    feather_wing(m, 'cinder', 'quill', 'cinder_d', 1.2, lean=-26)
    m.part('weapon', 'hand_r', W, '''  tube -0.4,0,0 0.8,0,0 r=0.038 color=cinder_d
  tube 0.72,0,0 0.72+0.62*cos(i*22-66+90),0.62*sin(i*22-66+90),0 r=0.04,0.05x0.02,0.004 wide=0,0,1 copies=8 color=quill
  ball at=0.72+0.6*cos(i*22-66+90),0.6*sin(i*22-66+90),0 size=0.07 copies=8 color=quill_l
  ball at=0.72,0,0 size=0.17 color=ember'''); return m
def ossuun():
    m = dragon('dragonkin_ossuun', 'Wyrm-Priest Ossuun: a mitre of fangs, a robe of venom green, a staff with a skull', size(160), 'scale', 'scale_d', 'scale_l', 'dbelly', w=.98, fat=.98, neck=.02, head=1.0, tail=0, eye='green', horns=False, ridge=False); s = m.shoulder
    m.drop('leg', 'knee', 'foot'); m.anim = dict(style='float', caster=1, robe=1, two=1, grip=(-.4, -.075, 0), hunch=10)
    m.add('hips', skirt('venom', 'venom_l', .24, .56, .78, 'green')+'''
  tube 0.53*cos(i*30+15),-0.72,0.53*sin(i*30+15) 0.56*cos(i*30+15),-0.82,0.56*sin(i*30+15) 0.6*cos(i*30+15),-0.62,0.6*sin(i*30+15) r=0.035,0.035,0.004 copies=12 color=bone''')
    m.add('chest', f'''  ball at=0.02,0.18,0 size=0.52,0.56,0.58 color=venom
  ball at=-0.02,0.42,0 size=0.5,0.32,{s*2.4} color=venom_l
  tube 0.2,0.44,0.05*(i-3.5) 0.31-0.008*abs(i-3.5),0.3+0.012*abs(i-3.5),0.055*(i-3.5) r=0.03,0.004 copies=8 color=bone
  ball at=0.31,0.16,0 size=0.13,0.19,0.17 color=bone
  ball at=0.37,0.18,0.04 size=0.04,0.05,0.05 pair color=green
  tube -0.02,0.5,{s*1.05} -0.08,0.76,{s*1.35} -0.02,0.94,{s*1.4} r=0.06,0.045,0.004 pair color=bone
{cape('venom_d', 'venom_l', w=.7, ln=1.1, n=6, x=-.2)}''')
    m.add('head', '''  // the mitre
  lathe 0.19,0.17 0.2,0.24 0.17,0.4 0.07,0.62 0,0.68 at=-0.02,0,0 color=venom
  ring r=0.195 thick=0.045 at=-0.02,0.22,0 color=venom_l
  tube -0.02+0.19*cos(i*60),0.22,0.19*sin(i*60) -0.02+0.24*cos(i*60),0.42,0.24*sin(i*60) -0.02+0.17*cos(i*60),0.62,0.17*sin(i*60) r=0.045,0.04,0.004 copies=6 color=bone
  hull 0.18,0.4,0 0.2,0.3,0.05 0.2,0.3,-0.05 0.21,0.24,0 0.1,0.3,0 color=green
  use spike x=-0.02 y=0.62 dx=0 dy=0.26 r=0.05 c=bone''')
    m.add('elbow', '''  lathe 0.1,0.02 0.13,-0.12 0.24,-0.28 0.2,-0.28 0,-0.12 color=venom
  ring r=0.225 thick=0.03 at=0,-0.275,0 color=venom_l''')
    m.part('weapon', 'hand_r', W, '''  tube -0.75,0,0 0.9,0,0 r=0.034 color=bone_d
  use spike x=-0.4+0.22*i y=0.02 dx=0.05 dy=0.1 r=0.025 c=bone copies=6
  ball at=1.02,0.02,0 size=0.3,0.26,0.26 color=bone
  hull 1.05,-0.05,0.09 1.05,-0.05,-0.09 1.3,-0.03,0.05 1.3,-0.03,-0.05 1.05,0.06,0.07 1.05,0.06,-0.07 color=bone
  ball at=1.1,0.07,0.09 size=0.1,0.08,0.07 pair color=green
  tube 0.98,0.1,0.09 0.9,0.26,0.2 1.0,0.42,0.22 r=0.045,0.035,0.004 pair color=bone
  tube 0.94,0.08,0 0.9,0.34,0 r=0.08,0.004 color=green'''); return m
def vael():
    m = dragon('dragonkin_vael', 'Glacial Vael: a white drake frozen into the mountain', size(215), 'frost', 'frost_d', 'ice_l', 'snow', w=1.42, fat=1.22, neck=0, head=1.05, tail=1.0, snout=.95, eye='icefire', horns=False, ridge=False); s = m.shoulder
    m.anim = dict(style='boss_dragon', heavy=1)
    m.add('hips', '''  ball at=0,0,0 size=0.6,0.42,0.7 color=frost_d
  tube 0.28*cos(i*36),0.05,0.32*sin(i*36) 0.33*cos(i*36),-0.22-0.14*(i%2),0.38*sin(i*36) r=0.07,0.004 sides=5 copies=10 color=ice_l''')
    m.add('chest', f'''  ball at=0.03,0.22,0 size=0.64,0.64,0.8 sides=6 color=frost_l
  hull 0.36,0.36,0.16 0.36,0.36,-0.16 0.42,0.16,0.1 0.42,0.16,-0.1 0.34,-0.02,0 0.2,0.2,0 color=snow
  use rocky x=-0.02 y=0.5 z={s*1.05} s=0.6 t=0.5 w=0.56 a=20 c=ice_l pair
  use rocky x=0.1 y=0.4 z={s*1.25} s=0.4 t=0.34 w=0.36 a=60 c=snow pair
  use shard x=0.1-0.16*i y=0.62 z={s*1.08} dx=0.08-0.12*i dy=0.56-0.1*abs(i-1) dz=0.2 r=0.11 c=snow copies=3 pair
  use shard x=-0.24 y=0.46-0.2*i z=0.0 dx=-0.34 dy=0.4 dz=0 r=0.12 c=ice_l copies=3
  use shard x=-0.24 y=0.4-0.2*i z=0.2 dx=-0.24 dy=0.3 dz=0.14 r=0.09 c=snow copies=2 pair
  tube -0.2,0.3,0.12*(i-2) -0.3,-0.35-0.12*(i%2),0.15*(i-2) r=0.08,0.004 sides=5 copies=5 color=ice_l''')
    m.add('head', '''  ball at=-0.0,0.17,0 size=0.35,0.26,0.33 sides=6 color=snow
  use shard x=0.12-0.07*abs(i-2)*0.8 y=0.24 z=0.085*(i-2) dx=0.0-0.03*abs(i-2) dy=0.52-0.1*abs(i-2) dz=0.09*(i-2) r=0.055 c=ice_l copies=5
  tube -0.05,0.12,0.13 -0.02,0.04,0.3 0.12,0.12,0.4 0.24,0.26,0.38 r=0.07,0.065,0.05,0.004 sides=5 pair color=snow
  tube 0.16,-0.0,0.045*(i-1.5) 0.18,-0.2-0.06*(i%2),0.05*(i-1.5) r=0.035,0.004 sides=5 copies=4 color=ice_l''')
    m.add('elbow', '''  ball at=0.015,-0.16,0 size=0.32,0.34,0.32 sides=6 color=ice_l
  use shard x=-0.06 y=-0.1 z=0.02 dx=-0.24 dy=0.16 dz=0.04 r=0.06 c=snow'''); m.add('knee', '''  ball at=0.0,-0.08,0 size=0.3,0.34,0.3 sides=6 color=frost_l'''); m.add('tail2', '''  use shard x=-0.62 y=-0.06 z=0 dx=-0.24*cos((i-1)*50) dy=0.24 dz=0.24*sin((i-1)*50) r=0.07 c=snow copies=3''')
    m.part('weapon', 'hand_r', W, spear('''  use shard x=0.85 y=0.0 z=0 dx=0.9 dy=0.0 dz=0 r=0.12 c=snow
  use shard x=0.85 y=0.02 z=0 dx=0.66 dy=0.3 dz=0.06 r=0.1 c=ice_l
  use shard x=0.85 y=-0.02 z=0 dx=0.62 dy=-0.28 dz=-0.06 r=0.1 c=ice_l
  use shard x=0.85 y=0 z=0 dx=0.44 dy=0.04 dz=0.32 r=0.08 c=icefire pair
  use rocky x=0.86 y=0 z=0 s=0.26 t=0.26 w=0.26 a=20 c=frost_l''', 'frost_d', .85, .55, 'snow')); return m
# ------------------------------------------------------------------ Aurelion, the Sky-Father
def aurelion():
    m = dragon('dragonkin_aurelion', 'Aurelion, the Sky-Father: gold and white, three tiers of wings and a halo of rays', size(365), 'ivory', 'gold_d', 'gold', 'gold_l', w=1.2, fat=1.02, neck=.16, head=1.05, tail=1.35, snout=1.1, eye='sun', horns=False, fin='gold', claw='gold_l'); s = m.shoulder
    m.anim = dict(style='god', two=1, grip=(-.4, -.075, 0), flier=1)
    m.add('hips', '''  lathe 0.24,0.1 0.27,-0.04 0.38,-0.34 0.35,-0.35 0,-0.22 color=cream
  use ringof n=12 r=0.355 h=-0.12 y=-0.32 k=0.05 lean=0.02 c=gold
  ring r=0.27 thick=0.07,0.1 at=0,0.06,0 color=gold
  hull 0.27,0.05,-0.1 0.27,0.05,0.1 0.38,-0.5,-0.08 0.38,-0.42,0 0.38,-0.5,0.08 0.2,0.03,0 color=gold_l''')
    m.add('chest', f'''{plates('gold', 'cream', .32, 4)}
{sun(.33, .3, .24, 'gold_l', 'sun')}
  ball at=0,0.48,{s*1.02} size=0.46,0.36,0.44 pair color=gold
  hull 0.14-0.12*i,0.52,{s*1.0} 0.02-0.12*i,0.52,{s*1.0} 0.08-0.12*i,0.48,{s*1.3} 0.04-0.16*i,0.86-0.05*i,{s*1.6} copies=3 pair color=cream''')
    m.add('head', '''  // the crown, and the halo behind it
  ring r=0.15 thick=0.06,0.08 at=-0.01,0.21,0 color=gold
  use ringof n=9 r=0.15 h=0.34 y=0.22 k=0.042 lean=0.06 c=gold_l odd=0.4
  tube -0.04,0.17,0.12 -0.12,0.24,0.24 -0.04,0.42,0.3 r=0.06,0.055,0.004 sides=6 pair color=cream
  ring r=0.4 thick=0.05 at=-0.2,0.28,0 aim=1,0.35,0 color=sun
  tube -0.2-0.14*cos(i*30),0.28+0.4*cos(i*30),0.42*sin(i*30) -0.2-0.24*cos(i*30),0.28+(0.6+0.12*(i%2))*cos(i*30),(0.62+0.12*(i%2))*sin(i*30) r=0.045,0.004 sides=4 copies=12 color=gold_l
  tube 0.2,-0.01,0.05*(i-1) 0.2,-0.22-0.08*(i%2),0.06*(i-1) r=0.03,0.004 copies=3 color=cream''')
    feather_wing(m, 'cream', 'gold', 'gold_d', 1.75, at=(-.16, .46, .14), lean=-34)
    feather_wing(m, 'ivory', 'gold_l', 'gold_d', 1.3, at=(-.18, .28, .13), lean=-8, name='wingb')
    feather_wing(m, 'ivory_d', 'gold', 'gold_d', .9, at=(-.17, .1, .12), lean=16, name='wingc')
    m.add('knee', '''  ball at=0.0,-0.06,0 size=0.25,0.28,0.25 color=gold'''); m.add('elbow', '''  ball at=0.015,-0.16,0 size=0.26,0.3,0.26 color=gold''')
    m.part('weapon', 'hand_r', W, spear('''  cyl r=0.3 height=0.07 at=1.2,0,0 aim=0,0,1 color=cream
  cyl r=0.17 height=0.1 at=1.2,0,0 aim=0,0,1 color=sun
  tube 1.2+0.28*cos(i*36),0.28*sin(i*36),0 1.2+(0.46+0.12*(i%2))*cos(i*36),(0.46+0.12*(i%2))*sin(i*36),0 r=0.05,0.004 sides=4 copies=10 color=gold_l
  ring r=0.29 thick=0.05 at=1.2,0,0 aim=0,0,1 color=gold''', 'gold', .92, .7, 'gold_l')); return m
# ------------------------------------------------------------------ what stands in their fights
def egg():
    m = Model('dragon_egg', 'a clutch egg in a nest', 1.0); m.part('nest', None, (0, 0, 0), '''  ring r=0.52 thick=0.22,0.2 at=0,0.1,0 color=bark_d
  tube 0.5*cos(i*30),0.12,0.5*sin(i*30) 0.62*cos(i*30+34),0.24+0.06*(i%3),0.62*sin(i*30+34) r=0.035,0.015 copies=12 color=bark_l
  tube 0.62*cos(i*45),0.1,0.62*sin(i*45) 0.36*cos(i*45+70),0.2,0.36*sin(i*45+70) r=0.03 copies=8 color=hide_l''')
    m.part('egg', 'nest', (0, .1, 0), '''  lathe 0,0 0.26,0.06 0.4,0.28 0.38,0.56 0.24,0.88 0.1,1.0 0,1.02 smooth color=scale
  paint ball at=0.38*cos(i*51),0.26+0.22*(i%3),0.38*sin(i*51) size=0.26,0.22,0.26 copies=7 color=dbelly
  tube 0.3,0.82,0.02 0.38,0.68,0.1 0.38,0.58,0.0 0.4,0.46,0.08 r=0.022 color=green
  tube 0.38,0.6,0.02 0.34,0.62,-0.16 r=0.018,0.006 color=green''')
    m.anim = dict(prop=1, egg=1); return m
def crystal(name='frost_crystal', about="a crystal of Nyssara's cold"):
    m = Model(name, about, 1.0); m.part('stone', None, (0, 0, 0), '''  use rocky x=0 y=0.1 z=0 s=1.1 t=0.3 w=1.0 a=10 c=frost_d''')
    m.part('shards', 'stone', (0, 0, 0), '''  use shard x=0 y=0 z=0 dx=0.06 dy=1.95 dz=0 r=0.34 c=ice_l
  use shard x=0.15 y=0 z=0.2 dx=0.36 dy=1.2 dz=0.3 r=0.22 c=icefire
  use shard x=-0.15 y=0 z=-0.2 dx=-0.3 dy=1.35 dz=-0.28 r=0.24 c=ice
  use shard x=0.1 y=0 z=-0.25 dx=0.34 dy=0.8 dz=-0.34 r=0.18 c=snow
  use shard x=-0.2 y=0 z=0.22 dx=-0.44 dy=0.75 dz=0.3 r=0.18 c=snow''')
    m.anim = dict(prop=1); return m
def rod():
    m = Model('storm_rod', "a rod of the Sky-Father's storm", 1.0); m.part('foot', None, (0, 0, 0), '''  cyl r=0.5,0.36 height=0.24 base at=0,0,0 sides=6 color=cloud
  ring r=0.36 thick=0.06 at=0,0.24,0 color=gold
  tube 0,0.1,0 0,1.7,0 r=0.085,0.06 color=gold_d
  ring r=0.12 thick=0.07 at=0,0.5+0.3*i,0 copies=4 color=gold
  tube 0,1.62,0 0.14,1.9,0.14*cos(180*i) 0.05,2.2,0.1*cos(180*i) r=0.045,0.04,0.004 copies=2 color=gold_l
  tube 0,1.6,0 0,2.55,0 r=0.05,0.004 color=gold_l''')
    m.part('spark', 'foot', (0, 1.95, 0), '''  ball at=0,0,0 size=0.3 color=bolt
  tube 0,0,0 0.16*cos(i*72),0.12*cos(i*140),0.16*sin(i*72) 0.2*cos(i*72+20),0.2*cos(i*140),0.2*sin(i*72+20) 0.4*cos(i*72),0.3*cos(i*140),0.4*sin(i*72) r=0.035,0.03,0.025,0.004 copies=5 color=bolt''')
    m.anim = dict(prop=1, spark=1); return m
def pinion():
    m = Model('wing_pinion', "a great feather of Aurelion's wing, standing in the roost", 1.0); m.part('foot', None, (0, 0, 0), '''  use rocky x=0 y=0.05 z=0 s=0.7 t=0.22 w=0.7 a=10 c=rock_d''')
    m.part('quill', 'foot', (0, 0, 0), '''  tube 0,0,0 0.05,1.2,0 -0.1,2.2,0 -0.5,2.9,0 r=0.08,0.07,0.05,0.01 color=gold
  hull 0.03,0.5,0.03 0.03,0.5,-0.03 0.06,1.1,0.42 0.0,2.0,0.4 -0.3,2.7,0.12 -0.45,2.85,0 0.0,1.4,0.0 0.0,1.4,-0.03 color=cream
  hull 0.03,0.5,0.03 0.03,0.5,-0.03 0.06,1.0,-0.4 0.0,1.9,-0.42 -0.3,2.65,-0.14 -0.45,2.85,0 0.0,1.4,0.03 0.0,1.4,0 color=ivory
  tube 0.05,0.8+0.4*i,0.0 0.02-0.06*i,1.05+0.4*i,0.38 r=0.03,0.012 copies=4 pair color=gold_l
  ball at=0.07,1.3,0 size=0.12,0.4,0.16 color=sun''')
    m.anim = dict(prop=1, sway=1); return m
def wyrmling():
    # a hatchling on four short legs would need its own gait: it runs on two, all head and hurry
    m = dragon('wyrmling', 'a hatchling, all teeth and hurry', size(66), 'scale_l', 'scale', 'quill_l', 'cream', w=.86, fat=.98, head=1.55, neck=-.03, eye='green', horns=True, tail=.8, snout=.9); s = m.shoulder
    m.add('head', '''  hull 0.0,0.2,0.05 0.02,0.26,-0.04 -0.12,0.24,0.06 -0.1,0.28,-0.08 0.0,0.33,0 -0.06,0.32,0.02 color=cream''')
    bat_wing(m, 'scale', 'quill_l', .5, at=(-.12, .38, .1)); m.anim.update(style='dragon', quick=.7, bite=1, lean=10); return m
def all():
    out = [soldier('grunt'), soldier('grunt', archer=True), soldier('champion'), soldier('elite')]
    for v, k in dict(ember=dict(c='drake', d='drake_d', l='drake_l', belly='quill_l', cloth='coal', about=' of the ember brood'),
                     frost=dict(c='frost', d='frost_d', l='ice_l', belly='snow', cloth='frost_d', plate='iron_l', plate_l='steel', about=' of the frost brood')).items():
        out += [soldier(r, f'dragonkin_{r}_{v}', **k) for r in ('grunt', 'champion', 'elite')]
    return out+[syrah(), drakkon(), sunjael(), ilvane(), wyrm(), skarn(), nyssara(), skaldrake(), emberquill(), ossuun(), vael(), aurelion(), egg(), crystal(), rod(), pinion(), wyrmling()]
