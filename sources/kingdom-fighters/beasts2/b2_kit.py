"""How a monster is written: a palette every model shares, a Model that collects parts and their Clay lines, and the
three races' bodies. Lengths are those of a fighter of 1.75 m; Model.size makes the figure as big as it is in the game."""
import re
# name: (colour, metal, glow). Flat colours on purpose: a figure is small on the screen, its big shapes must read.
PAL = {k: (v, 0, 0) for k, v in dict(
    # trolls
    tskin='#6b8ca5', tskin_d='#476479', tskin_l='#93b0c0', tbelly='#b4bfae', bog='#6f8a3c', bog_d='#465c28', bog_l='#a3b85a', ice='#58a0d8', ice_d='#2f69a8', ice_l='#a8dcf8', snow='#eef6fc',
    moss='#4f9a38', moss_d='#2d6428', moss_l='#8cc05a', mud='#5a4630', lime='#cfc8b4', lime_d='#8c8470', lime_l='#f2ecda',
    # stone, wood, hide, cloth, bone
    rock='#8a8a88', rock_d='#545456', rock_l='#b9b9b4', bark='#7a5230', bark_d='#46301e', bark_l='#a87c4c', hide='#8c6a40', hide_d='#573f28', hide_l='#b8925c', strap='#3c2c20',
    bone='#e8dcb8', bone_d='#b09c70', rag='#77743f', rag_d='#4a4a2a', red='#b8242c', red_d='#701820', red_l='#e0483c', cream='#f4ecd6', tallow='#d2b878', tallow_d='#94783e',
    fungus='#e08a34', fungus_l='#f6cc80', cap='#4a3f8c', cap_d='#2a2350', cap_l='#7a6cc0', spot='#dcd2ec', toad='#6a6838', toad_d='#403e22', toad_l='#8e8850', toadb='#d6c48c', pink='#ea8cb8',
    # demons
    dskin='#c2322a', dskin_d='#7c1c20', dskin_l='#e2584a', coal='#35313c', coal_d='#1c1a22', coal_l='#575261', horn='#2a242c', horn_l='#6a5a5a', ash='#9a9690', ash_d='#65625f', ash_l='#cfccc4', wine='#8a1e2a',
    slate='#5c6a80', slate_d='#38414f', slate_l='#8c9cb0', plum='#3a2c4c', plum_l='#6a4e88',
    # dragonkin
    scale='#2a8c74', scale_d='#185848', scale_l='#58b898', dbelly='#d8c890', drake='#a82820', drake_d='#68161a', drake_l='#d8503a', frost='#4a80b0', frost_d='#2c5078', frost_l='#92c4e4', cinder='#43353a', cinder_d='#271f24',
    storm='#4a3a9c', storm_d='#2a2058', storm_l='#7e6cd0', cloud='#5a5c74', cloud_l='#8c90ac', venom='#26401f', venom_d='#16260f', venom_l='#4a6e34', quill='#e0601e', quill_l='#f8b43c', ivory='#f0e8d4', ivory_d='#c4b894', white='#ffffff', quilt='#2c6e8c',
    black='#100e14').items()}
PAL |= {k: (v, 1, 0) for k, v in dict(iron='#7c8490', iron_d='#474e5a', iron_l='#b8c2cc', gold='#e2ae34', gold_d='#94681c', gold_l='#f8dc80', copper='#b86a3a', copper_d='#74401f', copper_l='#e09a64', brass='#b8923c', steel='#ccd6e0').items()}
PAL |= {k: (v, 0, 1) for k, v in dict(ember='#ff7a1a', ember_l='#ffc83c', lava='#ff4a14', eye='#ffd83c', cyan='#40f0dc', icefire='#7ad8ff', violet='#b050ff', green='#5cf04a', jade='#50f08c', bolt='#a0f0ff', sun='#fff0a0', blood='#ff2a2a').items()}
def materials(m):
    """The palette as materials b2_<name>. Clay takes a material that looks the same before it makes a new one."""
    for k, (c, metal, glow) in PAL.items():
        v = c.lstrip('#'); c = '#'+''.join('%02x' % (round(int(v[i:i+2], 16)/5)*5) for i in (0, 2, 4))
        a = dict(name='b2_'+k, color=c, roughness=.4 if metal else .5 if glow else .75, metal=bool(metal), variation=.06, surface=dict(round=1.0))
        if glow: a['emission'] = .8
        m.call('material_define', a)
class Model:
    def __init__(s, name, about, size, style='plain'):
        s.name, s.about, s.size = name, about, size; s.parts = {}; s.defs = []; s.anim = {}; s.detail = None; s.extra = []
    def part(s, name, on, at, text='', pair=False, how=''):
        s.parts[name] = [on, at, pair, how, [text]] ; return s
    def add(s, name, text): s.parts[name][4].append(text); return s
    def swap(s, name, text): s.parts[name][4] = [text]; return s
    def drop(s, *names):
        for n in names: s.parts.pop(n, None)
        return s
    def text(s):
        out = []
        for i, (n, (on, at, pair, how, txt)) in enumerate(s.parts.items()):
            if on is None:
                x, y, z = at; k = s.size; at = (x*k, y*k, z*k); how += f' scale={k:.4g}' if k != 1 else ''
            out.append(f'part {n}'+(f' on {on}' if on else '')+' at='+','.join(f'{v:.4g}' for v in at)+(' pair' if pair and not s.sided(on) else '')+' '+how); out += txt
        body = '\n'.join(out); used = sorted(set(re.findall(r'(?:color|bone|skin|c\d?)=([a-z_]+)', body)) & set(PAL))
        q = lambda c: '#'+''.join('%02x' % (round(int(c[i:i+2], 16)/5)*5) for i in (1, 3, 5))
        head = [f'model {s.name} "{s.about}"', 'style plain shade=0 light=0 grain=0 edges=0 facets=0', 'output voxels']+[f'color {k} {q(PAL[k][0])} rough={.4 if PAL[k][1] else .5 if PAL[k][2] else .75}'+(' metal=1' if PAL[k][1] else '')+(' glow=1' if PAL[k][2] else '') for k in used]
        return '\n'.join(head+[DEFS]+[body])+'\n'
    def sided(s, on): return on in s.parts and (s.parts[on][2] or s.sided(s.parts[on][0]))      # what hangs on a pair comes twice by itself
# Pieces used by many. spike: a cone from a place in a direction; shard: a crystal; plate_: a shoulder guard.
DEFS = '''
def spike x=0 y=0 z=0 dx=0 dy=0.2 dz=0 r=0.04 c=bone n=5
  tube x,y,z x+dx,y+dy,z+dz r=r,0.004 sides=n color=c
end
def shard x=0 y=0 z=0 dx=0 dy=0.3 dz=0 r=0.05 c=ice
  tube x,y,z x+dx*0.6,y+dy*0.6,z+dz*0.6 x+dx,y+dy,z+dz r=r*0.75,r,0.004 sides=5 straight color=c
end
def rocky x=0 y=0 z=0 s=0.3 t=0.25 w=0.3 a=0 c=rock
  ball at=x,y,z size=s,t,w sides=6 turn=a,a*0.7,a*1.7 color=c
end
def cap x=0 y=0 z=0 r=0.1 h=0.08 c=fungus c2=fungus_l
  cyl r=r*0.35,r*0.3 height=h*1.1 base at=x,y-h*0.6,z color=c2
  ball at=x,y+h*0.45,z size=r*2,h*1.2,r*2 color=c
end
def ringof n=8 r=0.15 h=0.2 y=0 k=0.03 lean=0.05 c=bone odd=0
  for q 0..n-1
    let g = h*(1-odd*(q%2))
    tube r*cos(q*360/n),y,r*sin(q*360/n) (r+lean)*cos(q*360/n),y+g,(r+lean)*sin(q*360/n) r=k,0.004 sides=5 color=c
  end
end
'''
# ------------------------------------------------------------------ trolls: great belly, low head, arms to the knees
def troll(name, about, size, c='tskin', d='tskin_d', l='tskin_l', belly='tbelly', w=1.0, fat=1.0, head=1.0, eye='eye', nails='bone_d', ears=1, tusks=1, nose=1):
    m = Model(name, about, size); s = .42*w
    m.part('hips', None, (0, .70, 0), f'''  ball at=0,0.02,0 size=0.5,0.38,{.56*w} color={d}''')
    m.part('chest', 'hips', (-.02, .12, 0), f'''  ball at={.07*fat},0.13,0 size={.62*fat},{.6},{.7*fat*w} color={c}
  ball at=-0.06,0.42,0 size=0.58,0.5,{s*2.15} color={c}
  paint ball at={.36*fat},0.1,0 size=0.36,0.5,{.5*w} color={belly}
  ball at={.07*fat+.31*fat},0.05,0 size=0.03,0.05,0.05 color={d}''')
    m.part('head', 'chest', (.2, .5, 0), f'''  ball at=0.03,0.08,0 size=0.36,0.36,0.34 color={c}
  ball at=0.09,-0.05,0 size=0.36,0.22,0.38 color={l}
  tube 0.17,0.13,-0.15 0.215,0.15,0 0.17,0.13,0.15 r=0.045,0.055,0.045 color={d}
  ball at=0.2,0.085,0.085 size=0.07,0.06,0.075 pair color={eye}
  box at=0.27,-0.06,0 size=0.03,0.025,0.26 color=black'''+(f'''
  ball at=0.28,0.04,0 size=0.19,0.17,0.13 color={l}''' if nose else '')+('''
  tube 0.24,-0.08,0.12 0.29,0.0,0.14 0.28,0.09,0.15 r=0.035,0.028,0.004 sides=5 pair color=bone''' if tusks else '')+(f'''
  hull 0.02,0.12,0.14 0.02,0.0,0.14 -0.05,0.06,0.13 0.05,0.06,0.17 -0.1,0.16,0.4 -0.06,0.13,0.38 color={c} pair''' if ears else ''), how=f'scale={head}')
    m.part('arm', 'chest', (-.02, .42, s), f'''  ball at=0,0,0.02 size=0.32,0.32,0.3 color={c}
  tube 0,0,0.02 0.0,-0.38,0.07 r=0.13,0.11 color={c}''', pair=True)
    m.part('elbow', 'arm', (0, -.38, .07), f'''  tube 0,0.02,0 0.02,-0.18,0 0.05,-0.36,0 r=0.11,0.145,0.12 color={c}
  ball at=0.03,-0.24,0 size=0.31,0.24,0.31 color={d}''', pair=True)
    m.part('hand', 'elbow', (.05, -.36, 0), f'''  ball at=0.01,-0.09,0 size=0.24,0.24,0.2 color={d}
  tube 0.09-0.075*i,-0.14,0.02 0.11-0.075*i,-0.24,0 0.08-0.075*i,-0.29,-0.06 r=0.045,0.045,0.035 copies=3 color={c}
  tube 0.09,-0.06,-0.05 0.15,-0.12,-0.1 r=0.045,0.035 color={c}''', pair=True)
    m.part('leg', 'hips', (0, -.04, .18*w), f'''  tube 0,0.03,0 0.05,-0.27,0.03 r=0.17,0.135 color={d}''', pair=True)
    m.part('knee', 'leg', (.05, -.27, .03), f'''  tube 0,0.02,0 -0.04,-0.27,0 r=0.13,0.115 color={c}''', pair=True)
    m.part('foot', 'knee', (-.04, -.27, 0), f'''  ball at=0.07,-0.06,0.01 size=0.4,0.16,0.28 color={c}
  ball at=0.24,-0.07,0.09*(i-1)+0.01 size=0.13,0.1,0.09 copies=3 color={d}
  ball at=0.295,-0.075,0.1*(i-1)+0.01 size=0.05,0.05,0.06 copies=3 color={nails}''', pair=True)
    m.shoulder = s; return m
# ------------------------------------------------------------------ demons: lean, upright, horned, hooves and a tail
HORNS = dict(
    back='  tube 0.0,0.17,0.07 -0.04,0.27,0.14 -0.14,0.36,0.16 -0.26,0.38,0.13 r=0.05,0.045,0.032,0.004 sides=6 pair color={h}',
    up='  tube 0.02,0.17,0.07 0.03,0.27,0.17 0.02,0.4,0.19 -0.03,0.54,0.13 r=0.055,0.05,0.035,0.004 sides=6 pair color={h}',
    ram='  tube 0,0.18,0.08 -0.08,0.24,0.17 -0.18,0.14,0.22 -0.12,0.0,0.24 0.04,0.0,0.25 0.1,0.08,0.27 r=0.065,0.065,0.055,0.045,0.03,0.004 sides=6 pair color={h}',
    bull='  tube 0.02,0.16,0.08 0.02,0.2,0.24 0.05,0.3,0.36 0.07,0.45,0.36 r=0.06,0.058,0.042,0.004 sides=6 pair color={h}',
    nub='  tube 0.05,0.18,0.07 0.07,0.27,0.1 r=0.04,0.004 sides=6 pair color={h}', none='')
def demon(name, about, size, c='dskin', d='dskin_d', l='dskin_l', w=1.0, thick=1.0, head=1.0, eye='ember_l', horns='back', h='horn', hoof='horn', tail=True, tall=0.0, tailtip='horn'):
    m = Model(name, about, size); s = .25*w; k = thick
    m.part('hips', None, (0, .86+tall, 0), f'''  ball at=0,0.02,0 size={.27*k},0.26,{.34*k} color={d}''')
    m.part('chest', 'hips', (0, .12, 0), f'''  tube 0,-0.04,0 0,0.18,0 r={.125*k},{.14*k} color={c}
  hull 0.1,0.12,{.1*k} 0.1,0.12,{-.1*k} -0.12,0.12,{.1*k} -0.12,0.12,{-.1*k} {.16*k},0.3,{.16*w} {.16*k},0.3,{-.16*w} {-.15*k},0.32,{.2*w} {-.15*k},0.32,{-.2*w} 0.07,0.45,{.2*w} 0.07,0.45,{-.2*w} -0.1,0.47,{.2*w} -0.1,0.47,{-.2*w} round=0.04 color={c}
  ball at={.12*k},0.35,{.085*w} size=0.1,0.15,{.16*w} pair color={l}
  ball at={.115*k},0.17-0.08*i,0.045 size=0.05,0.06,0.075 copies=2 pair color={l}''')
    m.part('head', 'chest', (.03, .47, 0), f'''  tube -0.02,-0.05,0 0.02,0.08,0 r=0.075,0.07 color={d}
  ball at=0.03,0.15,0 size=0.24,0.25,0.21 color={c}
  hull 0.1,0.13,0.07 0.1,0.13,-0.07 0.14,0.08,0.05 0.14,0.08,-0.05 0.15,0.0,0.02 0.15,0.0,-0.02 0.02,0.04,0.07 0.02,0.04,-0.07 color={c}
  tube 0.1,0.17,0.09 0.15,0.185,0 0.1,0.17,-0.09 r=0.03 color={d}
  hull 0.145,0.12,0.02 0.11,0.12,0.09 0.13,0.165,0.095 0.15,0.14,0.03 0.09,0.14,0.05 pair color={eye}
  hull 0.0,0.1,0.09 0.0,0.18,0.09 -0.04,0.14,0.08 0.03,0.14,0.1 -0.08,0.2,0.2 pair color={c}
{HORNS[horns].format(h=h)}''', how=f'scale={head}')
    m.part('arm', 'chest', (-.01, .4, s), f'''  ball at=0,0,0.02 size={.17*k},{.18*k},{.16*k} color={c}
  tube 0,0,0.02 0.0,-0.28,0.04 r={.068*k},{.058*k} color={c}''', pair=True)
    m.part('elbow', 'arm', (0, -.28, .04), f'''  tube 0,0.01,0 0.01,-0.12,0 0.02,-0.27,0 r={.055*k},{.068*k},{.045*k} color={d}''', pair=True)
    m.part('hand', 'elbow', (.02, -.27, 0), f'''  ball at=0.0,-0.05,0 size=0.12,0.13,0.1 color={d}
  tube 0.04-0.04*i,-0.08,0.01 0.05-0.04*i,-0.14,0 0.03-0.04*i,-0.18,-0.03 r=0.024,0.022,0.004 copies=3 color={h}
  tube 0.04,-0.03,-0.03 0.08,-0.08,-0.05 r=0.024,0.012 color={d}''', pair=True)
    m.part('leg', 'hips', (0, -.03, .115*k), f'''  tube 0,0.03,0 0.05,-0.16,0.02 0.09,-0.34,0.02 r={.115*k},{.11*k},{.075*k} color={d}''', pair=True)
    m.part('knee', 'leg', (.09, -.34, .02), f'''  tube 0,0.01,0 -0.05,-0.13,0 -0.15,-0.31-{tall},0 r={.078*k},{.072*k},{.048*k} color={d}''', pair=True)
    m.part('foot', 'knee', (-.15, -.31-tall, 0), f'''  tube 0,0,0 0.07,-0.12,0 r={.05*k},{.055*k} color={d}
  hull 0.0,-0.18,0.06 0.0,-0.18,-0.06 0.2,-0.18,0.05 0.2,-0.18,-0.05 0.12,-0.09,0.045 0.12,-0.09,-0.045 0.02,-0.08,0.05 0.02,-0.08,-0.05 color={hoof}''', pair=True)
    if tail:
        m.part('tail', 'hips', (-.12, .02, 0), f'''  tube 0.04,0,0 -0.14,-0.12,0 -0.24,-0.34,0 r=0.055,0.042,0.034 color={d}''')
        m.part('tail2', 'tail', (-.24, -.34, 0), f'''  tube 0,0,0 -0.12,-0.16,0 -0.32,-0.16,0 -0.46,-0.02,0 r=0.034,0.03,0.026,0.02 color={d}
  hull -0.44,-0.02,0.0 -0.48,0.02,0.09 -0.48,0.02,-0.09 -0.6,0.14,0 -0.47,-0.03,0 -0.5,0.06,0 color={tailtip}''')
    m.shoulder = s; return m
# ------------------------------------------------------------------ dragonkin: scaled bulk, a snout, a ridge, a thick tail
def dragon(name, about, size, c='scale', d='scale_d', l='scale_l', belly='dbelly', w=1.0, fat=1.0, head=1.0, neck=0.0, eye='eye', claw='bone', fin=None, horn='bone', tail=1.0, ridge=True, snout=1.0, horns=True):
    m = Model(name, about, size); s = .32*w; fin = fin or l
    m.part('hips', None, (0, .82, 0), f'''  ball at=0,0.0,0 size=0.42,0.36,{.44*w} color={c}''')
    m.part('chest', 'hips', (0, .1, 0), f'''  ball at=0.03,0.16,0 size={.46*fat},0.52,{.5*w} color={c}
  ball at=0.0,0.37,0 size=0.46,0.36,{.66*w} color={c}
  paint ball at={.26*fat},0.12,0 size=0.3,0.8,{.32*w} color={belly}
  box at={.03+.225*fat}-0.006*(i-1.5)*(i-1.5),0.02+0.1*i,0 size=0.03,0.02,{.26*w}-0.02*abs(i-1.5) copies=4 color=bone_d'''+(f'''
  hull -0.16,0.52-0.17*i,0.02 -0.16,0.52-0.17*i,-0.02 -0.16,0.36-0.17*i,0.02 -0.16,0.36-0.17*i,-0.02 -0.36,0.54-0.17*i,0 copies=3 color={fin}''' if ridge else ''))
    m.part('head', 'chest', (.06+neck*.35, .48+neck, 0), f'''  tube -0.05-{neck*.35},-0.08-{neck},0 -0.02-{neck*.1},-{neck*.4},0 0.02,0.08,0 r={.15+neck*.1},{.125+neck*.05},0.115 color={c}
  ball at=0.03,0.13,0 size=0.29,0.25,0.26 color={c}
  tube 0.08,0.1,0 {.26*snout},0.075,0 {.34*snout},0.07,0 r=0.11,0.085x0.07,0.07x0.05 color={c}
  tube 0.06,0.03,0 {.28*snout},0.01,0 r=0.085x0.05,0.06x0.035 color={belly}
  tube 0.05,0.2,0.085 0.14,0.2,0.09 0.2,0.15,0.05 r=0.035,0.035,0.012 pair color={d}
  ball at=0.135,0.155,0.1 size=0.075,0.055,0.05 pair color={eye}
  ball at={.36*snout},0.1,0.035 size=0.05,0.04,0.035 pair color={d}
  tube {.3*snout}-0.07*i,0.045,0.062+0.01*i {.3*snout}-0.07*i,-0.01,0.066+0.01*i r=0.016,0.003 sides=4 copies=3 pair color=bone'''+(f'''
  tube -0.02,0.2,0.09 -0.14,0.29,0.14 -0.3,0.31,0.15 r=0.045,0.035,0.004 sides=6 pair color={horn}''' if horns else '')+(f'''
  hull 0.06,0.24,0 -0.1,0.2,0.015 -0.1,0.2,-0.015 -0.12,0.4,0 -0.2,0.1,0 color={fin}''' if ridge else ''), how=f'scale={head}')
    m.part('arm', 'chest', (0, .4, s), f'''  ball at=0,0,0.01 size=0.25,0.26,0.24 color={c}
  tube 0,0,0.02 0.0,-0.3,0.05 r=0.1,0.082 color={c}''', pair=True)
    m.part('elbow', 'arm', (0, -.3, .05), f'''  tube 0,0.01,0 0.01,-0.12,0 0.03,-0.28,0 r=0.08,0.1,0.075 color={c}
  hull -0.06,0.02,0.02 -0.06,0.02,-0.02 -0.06,-0.16,0 -0.2,0.06,0 color={fin}''', pair=True)
    m.part('hand', 'elbow', (.03, -.28, 0), f'''  ball at=0.0,-0.06,0 size=0.17,0.16,0.14 color={d}
  tube 0.06-0.055*i,-0.1,0.01 0.075-0.055*i,-0.17,0 0.06-0.055*i,-0.225,-0.03 r=0.033,0.03,0.004 copies=3 color={claw}
  tube 0.05,-0.03,-0.04 0.11,-0.09,-0.06 r=0.034,0.008 color={claw}''', pair=True)
    m.part('leg', 'hips', (0, -.03, .16*w), f'''  tube 0,0.03,0 0.05,-0.14,0.02 0.09,-0.32,0.02 r=0.155,0.145,0.1 color={c}''', pair=True)
    m.part('knee', 'leg', (.09, -.32, .02), f'''  tube 0,0.01,0 -0.05,-0.13,0 -0.13,-0.3,0 r=0.1,0.09,0.068 color={d}''', pair=True)
    m.part('foot', 'knee', (-.13, -.3, 0), f'''  tube 0,0,0 0.08,-0.1,0 r=0.068,0.08 color={d}
  tube 0.05,-0.12,0 0.24,-0.13,0.085*(i-1) r=0.065,0.045 copies=3 color={c}
  tube 0.24,-0.125,0.085*(i-1) 0.34,-0.15,0.1*(i-1) r=0.038,0.004 copies=3 color={claw}''', pair=True)
    if tail:
        t = tail
        m.part('tail', 'hips', (-.14, 0, 0), f'''  tube 0.1,0.02,0 {-.18*t},-0.1,0 {-.4*t},-0.3,0 r=0.17,0.13,0.095 color={c}'''+(f'''
  hull {-.06*t},0.1,0.015 {-.06*t},0.1,-0.015 {-.24*t},-0.03,0 {-.27*t},0.16,0 color={fin}''' if ridge else ''))
        m.part('tail2', 'tail', (-.4*t, -.3, 0), f'''  tube 0.02,0.01,0 {-.2*t},-0.13,0 {-.45*t},-0.16,0 {-.72*t},-0.06,0 r=0.095,0.07,0.045,0.006 color={c}'''+(f'''
  hull {-.02*t},0.07,0.015 {-.02*t},0.07,-0.015 {-.16*t},-0.03,0 {-.22*t},0.13,0 color={fin}''' if ridge else ''))
    m.shoulder = s; return m
# ------------------------------------------------------------------ wings: spread out to the side, seen well from above
def bat_wing(m, bone='scale_d', skin='scale_l', span=1.0, at=(-.14, .42, .12), lean=-28, name='wing', claw='bone', torn=0):
    """an arm of bone with the skin behind it; the joint wingtip folds it. The skin lies flat, tips up by `lean`."""
    k = span
    m.part(name, 'chest', at, f'''  plate {.0*k},0 {.16*k},{.5*k} {-.42*k},{.56*k} {-.3*k},{.3*k} {-.42*k},{.04*k} plane=top thick={.035*max(1, k*.8)} color={skin}
  tube 0,0,0 {.1*k},{.03*k},{.22*k} {.16*k},0,{.5*k} r={.055*k},{.045*k},{.04*k} color={bone}
  tube {.0},0,{.02*k} {-.4*k},0,{.05*k} r={.03*k},{.01*k} color={bone}''', pair=True, how=f'turn=0,{lean},0')
    m.part(name+'tip', name, (.16*k, 0, .5*k), f'''  plate 0,0 {.04*k},{.5*k} {-.14*k},{.98*k} {-.27*k},{.62*k} {-.56*k},{.6*k} {-.46*k},{.32*k} {-.58*k},{.06*k} plane=top thick={.03*max(1, k*.8)} color={skin}
  tube 0,0,0 {.05*k},{.02*k},{.5*k} {-.14*k},0,{1.0*k} r={.042*k},{.032*k},{.008*k} color={bone}
  tube 0,0,0 {-.22*k},{.02*k},{.36*k} {-.57*k},0,{.61*k} r={.034*k},{.026*k},{.008*k} color={bone}
  tube 0,0,0 {-.28*k},{.01*k},{.06*k} {-.59*k},0,{.06*k} r={.034*k},{.024*k},{.008*k} color={bone}
  tube 0,0,0 {.16*k},{.07*k},{.02*k} r={.034*k},0.004 sides=5 color={claw}''', pair=True)
    m.anim['wings'] = m.anim.get('wings', [])+[name]; return m
def feather_wing(m, a='ivory', b='gold', c='gold_d', span=1.0, at=(-.14, .42, .12), lean=-30, name='wing', turn=0):
    k = span
    f = lambda n, z0, dz, l0, dl, w, col, y=0: f'''  hull -0.02,{y},{z0*k}+{dz*k}*i -0.02,{y-.02},{z0*k}+{dz*k}*i -0.02,{y},{(z0+w)*k}+{dz*k}*i {-l0*k}-{dl*k}*i*0.7,{y},{(z0-w*.6)*k}+{dz*k}*1.5*i {-l0*k}-{dl*k}*i*0.7,{y},{(z0+w*.9)*k}+{dz*k}*1.5*i {-l0*k*1.2}-{dl*k}*i*0.8,{y},{(z0+.02)*k}+{dz*k}*1.6*i copies={n} color={col}'''
    m.part(name, 'chest', at, f'''{f(5, .04, .1, .46, .02, .1, a)}
{f(5, .03, .1, .22, .01, .1, b, .035)}
  tube 0,0.01,0 {.08*k},{.04*k},{.24*k} {.08*k},0,{.52*k} r={.06*k},{.052*k},{.045*k} color={c}''', pair=True, how=f'turn={turn},{lean},0')
    m.part(name+'tip', name, (.08*k, 0, .52*k), f'''{f(7, .02, .085, .5, .02, .09, a)}
{f(6, .02, .09, .24, .0, .09, b, .035)}
  tube 0,0.01,0 {.03*k},{.02*k},{.36*k} {-.12*k},0,{.8*k} r={.045*k},{.036*k},{.01*k} color={c}''', pair=True)
    m.anim['wings'] = m.anim.get('wings', [])+[name]; return m
