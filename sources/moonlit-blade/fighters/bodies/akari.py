"""The swordswoman as Clay text. mood: set, shout or calm."""
import math
from face import face,colours,lock
def akari(mood):
    S=.262; cy='chin'; 
    out=['model akari "a swordswoman of fire: long crimson horsetail, sleeveless white and crimson fighting coat, wrapped arms"','output smooth',
     'person woman young athletic height=1.70 muscle=0.55 weight=0.4 asian=0.5 european=0.5 african=0 nose_scale_depth=-0.9 nose_volume=-0.8 head_scale_horiz=-0.7 head_scale_vert=-0.5 head_scale_depth=-0.7 ear_scale=-1 neck_scale_horiz=-0.3 neck_scale_depth=-0.3 upperlegs_height=0.5 lowerlegs_height=0.5 hand_scale=0.15 unreal',
     'skin #f3c6a4 lips=#c9685c brows=0','eyes #d8481c','hair none']
    out+=colours('#f6cdac','#dd9d7e','#b56a52',('#e0481a','#ffb545','#5a1408'),'#5c0a16')
    out+=['color hair_red #a3142a to=#7a0c20 along=down rough=0.55','color hair_light #cf2c38 rough=0.5','color hair_dark #5e0a1c rough=0.6',
     'color white #f4eee4 rough=0.8','color crimson #b3172b rough=0.75','color dark #43303f rough=0.8','color gold #e0a63c rough=0.35 metal=0.8','color wrap #e9dcc4 rough=0.9','color wrap_shade #c4b294 rough=0.9','color cord #f0b23e rough=0.7',
     # cloth
     'wear socks #43303f legs=0.9 loose=0.002',
     'wear trousers #43303f legs=0.62 loose=0.030 creases=0.5',
     'wear shoes #b3172b legs=0.45 trim=#2a1c26 loose=0.006 creases=0.1',
     'wear top #43303f arms=0.0 neck=high loose=0.004 creases=0.1',
     'wear top #f4eee4 arms=0.0 neck=crossed loose=0.014 creases=0.35 low=0.02 trim=#b3172b',
     'wear skirt #f4eee4 up=0.10 length=0.50 top=0.140,0.165 hem=0.29,0.32 arc=62,298 pleats=5 pleat_depth=0.010',
     'wear skirt #b3172b up=0.085 length=0.52 top=0.118,0.138 hem=0.225,0.255 arc=66,294 pleats=5 pleat_depth=0.010',
     'wear belt #b3172b low=0.10 loose=0.036 creases=0.4']
    out+=[f'let cy = chin_up-0.012']
    o=face(S,0,.048,jaw=.98,mood=mood)
    # heights are counted from the chin: shift the part instead
    o[0]='part face on head at=0,chin_up-0.014,0 care=3'
    out+=o
    s=S; cx=.048
    H=lambda x,y,z:(cx+x*s,y*s,z*s)
    q=lambda *r:[v*s for v in r]
    h=['part hair on head at=0,chin_up-0.014,0 care=3',
       # the cap, cut away from the face
       f'  ball at={cx-.075*s:.4f},{.655*s:.4f},0 size={.99*s:.4f},{.84*s:.4f},{.90*s:.4f} color=hair_red',
       f'  cut hull {cx+.22*s:.4f},{.80*s:.4f},{.24*s:.4f} {cx+.22*s:.4f},{.80*s:.4f},{-.24*s:.4f} {cx+.9*s:.4f},{.86*s:.4f},{.24*s:.4f} {cx+.9*s:.4f},{.86*s:.4f},{-.24*s:.4f} {cx+.06*s:.4f},{.50*s:.4f},{.6*s:.4f} {cx+.06*s:.4f},{.50*s:.4f},{-.6*s:.4f} {cx+.0*s:.4f},{-.2*s:.4f},{.6*s:.4f} {cx+.0*s:.4f},{-.2*s:.4f},{-.6*s:.4f} {cx+.9*s:.4f},{-.2*s:.4f},{.6*s:.4f} {cx+.9*s:.4f},{-.2*s:.4f},{-.6*s:.4f} color=hair_dark',
       f'  cut box at={cx-.2*s:.4f},{.08*s:.4f},0 size={.9*s:.4f},{.40*s:.4f},{1.2*s:.4f} color=hair_dark']
    # combed strands over the cap: shallow ridges toward the tie
    for i,(z,c) in enumerate([(-.30,'hair_light'),(-.17,'hair_red'),(-.06,'hair_light'),(.07,'hair_red'),(.19,'hair_light'),(.31,'hair_red')]):
        h.append(lock([H(.27,.86-abs(z)*.35,z),H(.05,1.06-abs(z)*.35,z*1.05),H(-.28,1.04-abs(z)*.3,z*.8),H(-.50,.93,z*.25)],q(.03,.07,.07,.04),c,flat=.5))
    # the back of the head: hair combed up to the tie from the neck and the sides
    for i,(z,y0) in enumerate([(-.40,.46),(-.31,.33),(-.20,.26),(-.08,.24),(.04,.24),(.16,.26),(.28,.32),(.38,.44)]):
        k=math.sqrt(max(0,1-(z/.47)**2))
        h.append(lock([H(-.075-.40*k,y0,z*.98),H(-.075-.515*k,.60,z*1.02),H(-.075-.49*k,.80,z*.80),H(-.53,.96,z*.28)],q(.035,.062,.058,.03),('hair_red','hair_dark','hair_red','hair_light')[i%4],flat=.42))
    # bangs: pointed locks over the brow, one long one between the eyes
    # (root z, root y, tip z, tip y, width)
    B=[(.02,.94,.03,.455,.070),(.07,.94,.115,.52,.078),(-.05,.94,-.075,.50,.078),(.13,.92,.20,.58,.078),(-.12,.92,-.175,.555,.082),(.19,.90,.285,.50,.080),(-.19,.90,-.285,.47,.080),(.25,.87,.37,.43,.072),(-.25,.87,-.375,.38,.072)]
    for i,(z0,y0,z1,y1,w) in enumerate(B):
        f1=.45-.9*max(0,abs(z1)-.05)**1.6; bow=.035 if z1>0 else -.035
        M=lambda t:(z0+(z1-z0)*t, y0+(y1-y0)*t)
        h.append(lock([H(.12,y0+.02,z0*.7),H(.33-.3*abs(z0),M(.12)[1],M(.2)[0]),H(f1+.045,M(.45)[1],M(.55)[0]+bow*.5),H(f1+.050,M(.75)[1],M(.85)[0]+bow*.4),H(f1+.028,y1,z1-bow*.6)],q(.05,w,w*.92,w*.55,.016),('hair_red','hair_light','hair_red','hair_red')[i%4],flat=.34))
    # side locks down past the jaw
    for sd in (1,-1):
        h.append(lock([H(.10,.80,sd*.36),H(.18,.52,sd*.43),H(.17,.22,sd*.40),H(.22,-.10-.05*sd,sd*.35)],q(.05,.062,.05,.027),'hair_red',wide='front'))
        h.append(lock([H(.02,.76,sd*.38),H(.06,.48,sd*.46),H(.03,.24,sd*.44),H(.06,.02,sd*.42)],q(.05,.055,.04,.027),'hair_light',wide='front'))
        h.append(lock([H(-.22,.42,sd*.36),H(-.26,.22,sd*.34),H(-.22,.04,sd*.30)],q(.07,.05,.027),'hair_dark',wide='front'))
    # flyaway tufts on the crown
    h.append(lock([H(-.10,1.02,.05),H(-.02,1.17,.09),H(.12,1.20,.12)],q(.04,.03,.027),'hair_light'))
    h.append(lock([H(-.22,1.02,-.06),H(-.16,1.19,-.10),H(-.02,1.27,-.13)],q(.045,.03,.027),'hair_red'))
    # the tie
    h+=[f'  ring at={cx-.555*s:.4f},{.99*s:.4f},0 r={.085*s:.4f} thick={.05*s:.4f},{.075*s:.4f} aim=-1,0.55,0 color=cord']
    out+=h
    # horsetail: a joint of its own, streaming back, five thick locks and thin ends
    out+=[f'part tail on head at={cx-.55*s:.4f},chin_up-0.014+{.98*s:.4f},0 care=3']
    T=lambda x,y,z:(x*s,y*s,z*s)
    for (z,y,x,w,c) in [(0,0,0,.17,'hair_red'),(.10,-.10,.12,.13,'hair_dark'),(-.10,-.12,.06,.13,'hair_dark'),(.07,.09,-.10,.12,'hair_light'),(-.08,.07,.02,.12,'hair_light')]:
        out.append(lock([T(0,0,0),T(-.26,.17+y*.4,z*.6),T(-.60+x*.3,.02+y,z*1.3),T(-.86+x*.6,-.42+y,z*1.9),T(-.98+x,-.95+y*1.3,z*2.2),T(-1.26+x*1.6,-1.48+y*2,z*3)],q(.055,w,w*1.12,w,w*.62,.027),c,flat=.62,wide='right'))
    # cloth pieces that stay stiff: collar edge, chest cord, gold clasp
    out+=['part clasp on chest at=chest_front+0.012,chest_up*0.15,0','  ball size=0.018,0.04,0.04 color=gold']
    out=[l for l in out if 'part clasp' not in l and 'size=0.018,0.04' not in l]
    # wrapped forearms and shins, a guard on the left shoulder, sash knot with two tails
    for i in range(7):
        pass
    # short crimson shoulder guards: they also cover the open armholes
    out+=['part cap on arm at=0,0.012,0.012','  ball at=0,-0.028,0.004 size=0.146,0.135,0.128 turn=0,10,0 color=crimson','  cut box at=0,-0.125,0 size=0.3,0.10,0.3 turn=0,22,0 color=crimson']
    out+=['part wraps on elbow','  tube -0.004,-0.070,0.009 -0.004,-0.15,0.019 -0.002,-0.232,0.030 r=0.0455,0.0425,0.0335 flat color=wrap']+[f'  ring at=-0.004,{-.080-.027*i:.4f},{.010+.0035*i:.4f} r={.0452-.0022*i:.4f} thick=0.005,0.010 turn={(-1)**i*9},{6*(-1)**(i//2)},0 color=wrap_shade' for i in range(6)]+['  ring at=-0.004,-0.064,0.008 r=0.046 thick=0.010,0.014 color=crimson','  ring at=-0.002,-0.234,0.030 r=0.0335 thick=0.009,0.012 color=crimson']
    out+=['part knot on hips at=-0.125,0.12,0.02','  ball size=0.05,0.05,0.075 color=crimson','  ball at=0,0.012,0.045 size=0.035,0.05,0.07 turn=0,20,0 color=crimson','  ball at=0,0.012,-0.045 size=0.035,0.05,0.07 turn=0,-20,0 color=crimson',
      '  tube 0,0,0.015 -0.05,-0.14,0.04 -0.10,-0.34,0.05 -0.17,-0.52,0.07 r=0.018x0.006,0.026x0.006,0.032x0.006,0.036x0.005 wide=right flat color=crimson',
      '  tube 0,0,-0.015 -0.04,-0.12,-0.04 -0.07,-0.28,-0.07 -0.13,-0.42,-0.08 r=0.018x0.006,0.026x0.006,0.032x0.006,0.036x0.005 wide=right flat color=crimson']
    return '\n'.join(out)+'\n'
