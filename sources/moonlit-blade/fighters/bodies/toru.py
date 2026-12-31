"""The storm fist fighter as Clay text. mood: set, shout or calm."""
import math
from face import face,colours,lock
def toru(mood):
    S=.268; s=S; cx=.050; dy='chin_up-0.012'
    out=['model toru "a storm fist fighter: broad, silver hair blown to one side over dark shaved sides, open night-blue jacket, bandaged fists"','output smooth',
     'person man young strong height=1.86 muscle=0.95 weight=0.55 v_shape=0.5 shoulders=0.4 asian=0.5 european=0.5 african=0 nose_scale_depth=-0.9 nose_volume=-0.8 head_scale_horiz=-0.8 head_scale_vert=-0.6 head_scale_depth=-0.8 ear_scale=-1 upperlegs_height=0.4 lowerlegs_height=0.4 hand_scale=0.12 unreal',
     'skin #dba47c lips=#b5705a brows=0 stubble=0','eyes #2a8fd0','hair none']
    out+=colours('#e2ad86','#bd8060','#96583f',('#2c8fdc','#8fe6ff','#0b2a55'),'#5f6f8c',line='#10131f')
    out+=['color hair_red #e4edf6 to=#a9bdd8 along=back rough=0.5','color hair_light #ffffff rough=0.45','color hair_dark #7f95b8 rough=0.6','color shaved #39435a rough=0.9',
     'color navy #25325c rough=0.75','color trim #46c8f0 rough=0.5 glow=0.15','color bolt #f0be3a rough=0.5 glow=0.1','color wrap #ece4d2 rough=0.9','color wrap_shade #c9bda4 rough=0.9','color ash #3a4152 rough=0.8','color steel #b8c2cf rough=0.3 metal=0.85',
     'wear socks #ece4d2 legs=0.75 loose=0.003 creases=0.6',
     'wear trousers #7d879b legs=0.70 loose=0.030 creases=0.7',
     'wear shoes #151a2a legs=0.12 trim=#46c8f0 loose=0.006',
     'wear top #d9dee6 arms=0.05 neck=round loose=0.004 creases=0.25 low=-0.06',
     'wear top #25325c arms=0.40 neck=vee loose=0.024 creases=0.5 low=0.0 trim=#46c8f0',
     'wear skirt #25325c up=0.10 length=0.30 top=0.152,0.186 hem=0.215,0.255 arc=28,332 pleats=3 pleat_depth=0.006',
     'wear belt #f0be3a low=0.10 loose=0.040 creases=0.4']
    o=face(S,0,cx,jaw=1.2,mood=mood,female=0,eye=.66,lash=.85,big=.88,browk=2.1)
    o[0]=f'part face on head at=0,{dy},0 care=3'
    # a scar through the left brow
    o.append(f'  paint tube {cx+.42*s:.4f},{.64*s:.4f},{-.25*s:.4f} {cx+.42*s:.4f},{.50*s:.4f},{-.22*s:.4f} {cx+.42*s:.4f},{.33*s:.4f},{-.235*s:.4f} r={.006*s:.4f},{.011*s:.4f},{.004*s:.4f} color=skin_deep')
    out+=o
    H=lambda x,y,z:(cx+x*s,y*s,z*s); q=lambda *r:[v*s for v in r]
    h=[f'part hair on head at=0,{dy},0 care=3',
       f'  ball at={cx-.07*s:.4f},{.64*s:.4f},0 size={.94*s:.4f},{.80*s:.4f},{.835*s:.4f} color=shaved',
       f'  cut hull {cx+.20*s:.4f},{.80*s:.4f},{.30*s:.4f} {cx+.20*s:.4f},{.80*s:.4f},{-.30*s:.4f} {cx+.9*s:.4f},{.84*s:.4f},{.3*s:.4f} {cx+.9*s:.4f},{.84*s:.4f},{-.3*s:.4f} {cx+.10*s:.4f},{.55*s:.4f},{.6*s:.4f} {cx+.10*s:.4f},{.55*s:.4f},{-.6*s:.4f} {cx+.03*s:.4f},{-.2*s:.4f},{.6*s:.4f} {cx+.03*s:.4f},{-.2*s:.4f},{-.6*s:.4f} {cx+.9*s:.4f},{-.2*s:.4f},{.6*s:.4f} {cx+.9*s:.4f},{-.2*s:.4f},{-.6*s:.4f} color=shaved',
       f'  cut box at={cx-.2*s:.4f},{.06*s:.4f},0 size={.9*s:.4f},{.42*s:.4f},{1.2*s:.4f} color=shaved',
       # the mass of silver hair on top
       f'  ball at={cx-.06*s:.4f},{.86*s:.4f},{.02*s:.4f} size={.84*s:.4f},{.46*s:.4f},{.72*s:.4f} color=hair_dark']
    # spikes: root, tip; blown back and to the right, the front ones fall over the brow
    # Everything leans one way, as if a gale had set it: up, back and to his right.
    wind=(-.16,.0,.16)
    K=[]
    for row,(x,y,lean,ln,ws) in enumerate([(.26,.90,.55,.46,.105),(.10,1.00,.15,.58,.125),(-.08,1.03,-.30,.66,.135),(-.26,.97,-.80,.68,.135),(-.40,.84,-1.35,.60,.12),(-.47,.68,-1.9,.42,.10)]):
        for i,z in enumerate((-.27,-.09,.09,.27) if row%2 else (-.19,0,.19)):
            a=(x,y-abs(z)*.35,z); up=max(.12,1.0-.18*abs(lean))
            dx=lean*.45; dz=z*(2.1 if z>0 else 1.3); l=math.sqrt(dx*dx+up*up+dz*dz); ln2=ln*(1.12 if (i+row)%2 else .86)
            d=(dx/l*ln2,up/l*ln2,dz/l*ln2)
            b=tuple(a[n]+d[n]*.55 for n in range(3)); c=tuple(a[n]+d[n]+wind[n]*1.25 for n in range(3))
            K.append((a,b,c,ws))
    for i,(a,b,c,w) in enumerate(K):
        h.append(lock([H(*a),H(*b),H(*c)],q(w*1.12,w*.92,.016),('hair_red','hair_light','hair_red','hair_dark')[i%4],flat=1))
    for (a,b,c,w,co) in [((.24,.92,.05),(.44,.84,.13),(.47,.60,.045),.075,'hair_light'),((.24,.92,.16),(.40,.82,.27),(.37,.55,.30),.075,'hair_red'),((.22,.92,-.12),(.42,.86,-.18),(.43,.66,-.13),.065,'hair_red'),((.16,.90,.27),(.27,.76,.39),(.22,.48,.42),.06,'hair_light')]:
        h.append(lock([H(*a),H(*b),H(*c)],q(w,w*.9,.027),co))
    out+=h
    # stiff turned-up collar, a band of light on its edge
    out+=['part collar on neck at=-0.01,-0.035,0',
      '  tube 0.055,0.0,0.085 0.0,0.012,0.098 -0.065,0.022,0.066 -0.088,0.026,0 -0.065,0.022,-0.066 0.0,0.012,-0.098 0.055,0.0,-0.085 r=0.036x0.008 wide=up color=navy',
      '  tube 0.057,0.034,0.088 0.0,0.047,0.103 -0.068,0.057,0.070 -0.092,0.061,0 -0.068,0.057,-0.070 0.0,0.047,-0.103 0.057,0.034,-0.088 r=0.006 color=trim']
    # bandages: forearm and fist
    out+=['part wraps on elbow','  tube -0.002,-0.075,0.002 0,-0.16,0.004 0.004,-0.272,0.006 r=0.0570,0.0540,0.0400 flat color=wrap']+[f'  ring at=-0.001,{-.086-.031*i:.4f},{.002+.0008*i:.4f} r={.0566-.0024*i:.4f} thick=0.006,0.012 turn={(-1)**i*9},{6*(-1)**(i//2)},0 color=wrap_shade' for i in range(6)]
    # the whole fist is wrapped: it covers the engine's half-open fingers
    out+=['part fist on hand','  box at=0.020,-0.082,-0.014 size=0.106,0.122,0.092 round=0.034 color=wrap','  box at=0.016,-0.030,-0.004 size=0.080,0.060,0.066 round=0.028 blend=0.012 color=wrap']
    out+=[f'  ball at={-.014+.023*i:.3f},{-.137+.002*abs(i-1.5):.4f},0.006 size=0.029,0.032,0.046 blend=0.008 color=wrap' for i in range(4)]
    out+=['  tube 0.066,-0.052,-0.020 0.070,-0.088,-0.044 0.036,-0.104,-0.058 r=0.017,0.017,0.014 blend=0.006 color=wrap',
      '  raise tube -0.04,-0.050,0.03 0.02,-0.066,0.035 0.075,-0.058,0.02 r=0.005 by=0.003 color=wrap_shade','  raise tube -0.04,-0.076,0.03 0.02,-0.090,0.035 0.078,-0.080,0.02 r=0.005 by=0.003 color=wrap_shade','  raise tube -0.03,-0.100,-0.055 0.01,-0.075,-0.06 0.05,-0.060,-0.055 r=0.005 by=0.003 color=wrap_shade']
    # sash ends and a storm mark on the back
    out+=['part knot on hips at=0.135,0.12,-0.07','  ball size=0.05,0.05,0.06 color=bolt',
      '  tube 0,0,0 0.03,-0.10,-0.01 0.025,-0.24,-0.03 r=0.02x0.007,0.026x0.007,0.030x0.006 wide=right flat color=bolt','  tube 0,0,0.01 0.035,-0.08,0.03 0.03,-0.17,0.04 r=0.018x0.007,0.022x0.007,0.026x0.006 wide=right flat color=bolt',
      'part mark on chest at=chest_back-0.030,0.10,0 cling','  plate plane=front thick=0.02 0.075,0.15 -0.085,-0.015 -0.008,-0.015 -0.075,-0.20 0.09,0.045 0.015,0.045 color=bolt']
    return '\n'.join(out)+'\n'
