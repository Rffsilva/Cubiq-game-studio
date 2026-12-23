import sys,math,random; sys.path.insert(0,'/tmp/hs')
from tool import *
S={}
def sfx(name,meant,note,body,lufs,length=None,extra=''):
    S[name]=(meant,note,body.strip(),lufs,length,extra)
SOFT='bolt_ember cinder_crack ice_crack rock_break hit_gloom hurt_wick ui_move low_health cinder_step bell_slam bell_toll slam husk_slam vane_stomp boom'.split()
def lift(body):
    lv=[float(x) for x in re.findall(r'  level (-?[\d.]+)',body)]; B=min(16,24-max(lv+[0]))
    out=[];cur=None
    def close():
        if cur is not None and not cur[1]: out.append(f'  level {B}')
    for l in body.split('\n'):
        if l.startswith('voice '): close(); cur=[l,False]; out.append(l); continue
        if cur is not None and not l.startswith(' '): close(); cur=None
        m=re.match(r'  level (-?[\d.]+)',l)
        if m: cur[1]=True; out.append(f'  level {float(m[1])+B:g}'); continue
        if l.startswith('ring:'): l='ring: '+' '.join('{}:{}:{:g}:{}:90'.format(*(lambda q:(q[0],q[1],float(q[2])+B,q[3]))(p.split(':'))) for p in l[6:].split())
        if l.startswith('tone:'): l='tone: '+' '.join('{}:{}:{:g}'.format(*(lambda q:(q[0],q[1],float(q[2])+(B if float(q[2])>-60 else 0)))(p.split(':'))) for p in l[6:].split())
        out.append(l)
    close(); return '\n'.join(out)
def src(name,gain):
    meant,note,body,l,length,extra=S[name]; body=lift(body)
    if name in SOFT: extra=(extra+'\n' if extra else '')+'envelope hop=2ms   // no tick at the start\n~ -50 -14 -5 -1 0'
    return f'// Emberwick: {name}. {note}\nmeant {meant}\n'+(f'length {length}\n' if length else '')+(extra+'\n' if extra else '')+f'gain {gain:.1f}\n{body}\n'
LIM={}
def solve(name):
    j0=hear(src(name,-24),name,False); L0=j0['facts']['loudest_lufs']; g=min(12,S[name][3]-L0-24)
    for i in range(4):
        j=hear(src(name,g),name); L=j['facts']['loudest_lufs']; lim=L0+24+g-L; LIM[name]=lim; d=S[name][3]-L
        if abs(d)<.4 or lim>4 and d>0: break
        g=max(-60,min(12,g+d))
    open(f'{OUT}/{name}.hum','w').write(src(name,g)); return j,g
def nv(n,color,lo,hi,a,d,s=0,r=.03,lv=0,filt='',more=''):
    if color=='brown': lo=max(lo,48); lv-=6; more='drive 0.15;'+more
    elif a<=.006 and d>=.05: more='drive 0.2;'+more
    t=f'voice {n}\n  noise 1 color={color}'+(f' hp={lo}' if lo else '')+(f' lp={hi}' if hi else '')+'\n'
    if filt: t+=f'  filter {filt}\n'
    t+=f'  amp {a} {d} {s} {r}\n'+(f'  level {lv}\n' if lv else '')
    for m in more.split(';'):
        if m.strip(): t+=f'  {m.strip()}\n'
    return t
def at(*ev): return ''.join(f'at {t:.3f} {v} x {l} {q:.2f}\n' for t,v,l,q in ev)
def ring(*m): # (t,hz,db,ms)
    return ''.join('ring: '+' '.join(f'{t:.3f}:{h:.0f}:{d:.0f}:{ms:.0f}' for t,h,d,ms in m[i:i+10])+'\n' for i in range(0,len(m),10))
def modes(t,f0,ratios,db,ms,tilt=5,jit=0,seed=1):
    r=random.Random(seed); return [(t,f0*k*(1+r.uniform(-jit,jit)),db-tilt*math.log2(k)*1.0+r.uniform(-2,2),ms/(k**.6)) for k in ratios]
def interp(p,t):
    if t<=p[0][0]: return p[0][1]
    for (a,x),(b,y) in zip(p,p[1:]):
        if t<=b: return x+(y-x)*(t-a)/(b-a)
    return p[-1][1]
def throat(t0,dur,f0,forms,env,db=-12,top=5000,tilt=7,rough=0,step=.02,seed=3,trem=None,ratio=1,maxh=40):
    """A throat: every harmonic of a moving pitch as a tone path, shaped by moving formants [(points hz, bandwidth, dB)]."""
    r=random.Random(seed); n=int(dur/step)+1; j=[r.uniform(-1,1) for _ in range(n)]; out=''
    fmin=min(v for _,v in f0)
    for k in range(1,maxh):
        if k*fmin>top: break
        pts=[]
        for i in range(n):
            t=i*step; f=interp(f0,t)*(1+rough*.02*j[i])*k**ratio
            g=sum(10**(d/20)/math.sqrt(1+((f-interp(p,t))/(bw/2))**2) for p,bw,d in forms)
            a=db+20*math.log10(g+1e-4)-tilt*math.log2(k)*.5+interp(env,t)
            if trem: a+=trem[1]*(math.sin(2*math.pi*trem[0]*t+k*.4)-1)/2
            a+=rough*1.2*r.uniform(-1,1)
            pts.append(f'{t0+t:.3f}:{min(f,20000):.0f}:{max(-90,a):.0f}')
        out+='tone: '+' '.join(pts)+'\n'
    return out
def grains(v,t0,t1,n,l0,l1,q0,q1,seed,shape=1.):
    r=random.Random(seed); ev=[]
    for i in range(n):
        u=r.random()**shape; ev.append((t0+(t1-t0)*u,v,round(r.uniform(l0,l1),3),r.uniform(q0,q1)*(1-.5*u)))
    return at(*sorted(ev))
def whoosh(l,cut,env,peak=.45,body=-2,edge=-21):
    a=l*peak; d=l*(1-peak)
    return nv('air','white',0,0,round(a,3),round(d*.8,3),0,.04,0,f'bp cut={cut} res=0.35 env={env} a={a:.3f} d={d:.3f}')+nv('body','pink',200,1400,round(a*1.1,3),round(d*.7,3),0,.04,body)+nv('edge','white',5000,9000,round(a*.9,3),round(l*.25,3),0,.03,edge)+at((0,'air',round(l*.95,2),.95),(0,'body',round(l*.95,2),.95),(0,'edge',round(l*.8,2),.95))
# ---- the hero
sfx('swing_1','pole swing','The pole cuts the air, the lantern on its hook rattles behind it.',whoosh(.34,560,1.7)+nv('chain','white',2600,7000,.001,.03,0,.02,-17,'bp cut=3900 res=0.7')+at((.2,'chain',.05,.6),(.245,'chain',.05,.45),(.27,'chain',.05,.3)),-16.5,.42)
sfx('swing_2','pole swing','The backhand: higher and quicker.',whoosh(.3,640,1.7,.4)+nv('chain','white',2600,7000,.001,.03,0,.02,-18,'bp cut=4400 res=0.7')+at((.17,'chain',.05,.6),(.215,'chain',.05,.4)),-16.5,.38)
sfx('slam','pole slam on the ground','Wood and iron foot into earth: thump, crack, a breath of flame, pebbles.',
 nv('wood','pink',0,0,.001,.09,0,.04,3,'bp cut=780 res=0.6')+nv('earth','brown',0,320,.002,.3,0,.12,8)+nv('grit','white',1200,6000,.002,.11,0,.05,-3)+nv('flame','pink',0,0,.09,.4,0,.2,1,'bp cut=700 res=0.2 env=1.3 a=0.1 d=0.4')+nv('stone','white',0,0,.001,.035,0,.02,-6,'bp cut=2400 res=0.65')
 +at((0,'wood',.14,1),(0,'earth',.4,1),(0,'grit',.16,1),(.04,'flame',.6,.9))+grains('stone',.16,.75,12,.04,.06,.35,.8,4,1.3)+ring((0,72,-10,260),(0,118,-16,140)),-12,1.1)
sfx('hit_gloom','pole striking wet fur and shell','A dull slap in wet fur, the shell gives, soot puffs out.',
 nv('slap','pink',250,2600,.004,.09,0,.04,2)+nv('wet','white',0,0,.004,.22,0,.06,4,'bp cut=1300 res=0.45 env=-1.6 d=0.13')+nv('shell','white',0,0,.002,.035,0,.02,11,'bp cut=2300 res=0.6')+nv('thud','brown',70,300,.001,.1,0,.05,2)+nv('soot','white',2500,8000,.03,.25,0,.1,-15)
 +at((0,'slap',.12,1),(0,'thud',.16,1),(.012,'wet',.2,.9),(.018,'shell',.05,1),(.041,'shell',.05,.7),(.07,'shell',.05,.8),(.105,'shell',.05,.4),(.05,'soot',.3,.8)),-13,.5)
sfx('hurt_wick','hero hit','A blow through an oilskin coat and a short breath knocked out of a sixteen year old.',
 nv('cloth','pink',300,3200,.001,.08,0,.04,3)+nv('thud','brown',0,300,.001,.12,0,.05,6)+nv('breath','white',0,0,.03,.2,0,.08,-6,'bp cut=1500 res=0.3 env=-0.6 d=0.2')
 +at((0,'cloth',.12,1),(0,'thud',.15,1),(.05,'breath',.28,.9))+throat(.045,.26,[(0,290),(.05,320),(.26,205)],[([(0,620),(.1,720),(.26,480)],150,0),([(0,1250),(.26,1050)],200,-5),([(0,2700)],300,-14)],[(0,-40),(.03,0),(.12,-3),(.26,-40)],-17,4200,6,1.5),-14,.5)
sfx('dodge','tumble dodge in a big coat','Oilskin flaps, a roll over the ground.',
 nv('coat','pink',500,4500,.05,.16,0,.05,0,'bp cut=1100 res=0.2 env=1.2 a=0.07 d=0.14')+nv('flap','pink',250,2200,.004,.05,0,.03,0)+nv('roll','brown',60,700,.03,.12,0,.06,4)+at((0,'coat',.25,.9),(.09,'flap',.07,.7),(.15,'flap',.07,.55),(.2,'roll',.17,.8),(.235,'flap',.06,.45)),-17,.46)
sfx('bomb_throw','clay bomb thrown with a burning fuse','An arm goes over, the fuse spits.',
 whoosh(.36,560,1.7,.4)+nv('fuse','white',1800,7000,.05,.6,.35,.15,-13)+nv('spit','white',0,0,.001,.02,0,.012,-7,'bp cut=3600 res=0.4')+nv('low','pink',300,1600,.08,.5,.3,.15,-12)+at((.12,'fuse',.75,.9),(.12,'low',.75,.9))+grains('spit',.12,.88,22,.025,.04,.4,.9,8),-15.5,1.05)
sfx('boom','explosion of a clay bomb','Clay bursts, the ground jumps, the hill answers and stones come down.',
 nv('burst','white',900,7000,.001,.09,0,.06,3)+nv('blast','pink',120,2600,.002,.6,0,.2,6,'lp cut=900 env=2 d=0.35','drive 0.35')+nv('deep','brown',0,260,.004,.8,0,.3,6)+'voice sub\n  osc sine fixed=47\n  osc sine fixed=71 level=0.4 decay=0.5\n  pitch from=11 time=0.22\n  amp 0.004 1.1 0 0.3\n  drive 0.12\n  level 3\n'+nv('hill','pink',90,1200,.2,2.4,0,.5,3)+nv('clay','white',0,0,.001,.04,0,.02,-6,'bp cut=1900 res=0.65')+nv('stone','pink',0,0,.001,.07,0,.03,0,'bp cut=620 res=0.6')+nv('dust','white',1200,5000,.3,1.8,0,.5,-11)
 +at((0,'burst',.16,1),(0,'blast',.8,1),(0,'deep',1.2,1),(0,'sub',1.7,1),(.1,'hill',2,.8),(.2,'dust',1.9,.8))+grains('clay',.08,.6,10,.04,.06,.4,.8,5)+grains('stone',.45,2.0,17,.07,.1,.35,.95,6,1.2)+ring((0,46,-7,900),(0,63,-10,500)),-10,2.8)
sfx('rock_break','rock breaking apart','A deep split, then the pieces roll away.',
 nv('split','white',700,6000,.001,.07,0,.04,3)+nv('crunch','pink',200,2200,.004,.22,0,.08,4)+nv('low','brown',0,260,.002,.35,0,.12,9)+nv('stone','pink',0,0,.001,.07,0,.03,3,'bp cut=700 res=0.55')+nv('chip','white',0,0,.001,.03,0,.02,-4,'bp cut=2100 res=0.6')
 +at((0,'split',.1,1),(.055,'split',.08,.6),(0,'crunch',.3,1),(0,'low',.45,1),(.13,'crunch',.2,.7))+grains('stone',.12,1.15,18,.07,.1,.4,.95,11,1.2)+grains('chip',.05,1.2,16,.03,.05,.3,.8,12,1.2),-12,1.5)
# ---- light and flames
bx=''' voice box
  osc sine
  osc sine oct=2 level=0.25 decay=0.3
  osc sine semi=38 level=0.08 decay=0.06
  amp 0.001 1.3 0 0.6
  reverb 0.25 0.8
'''[1:]
sfx('lamp_light','lamp catching light','Flint, the wick takes with a soft whump, glass hums the first two notes of the call.',
 nv('flint','white',2500,9000,.001,.03,0,.02,-6)+nv('whump','pink',60,2500,.05,.28,0,.12,2,'lp cut=700 env=1.8 a=0.06 d=0.3')+nv('deep','brown',0,200,.03,.25,0,.1,6)+nv('flame','pink',700,3500,.1,.7,.2,.3,-3)+nv('tick','white',0,0,.001,.02,0,.015,-13,'bp cut=3400 res=0.5')+bx+'  level -5\n'
 +at((0,'flint',.05,.9),(.07,'flint',.05,1),(.11,'whump',.4,1),(.11,'deep',.3,.8),(.14,'flame',.9,.9))+grains('tick',.25,1.2,9,.02,.035,.3,.8,3)+'at 0.2 box A5 0.7 0.6\nat 0.42 box D6 1.1 0.75\n',-15,1.9)
sfx('brazier_light','iron brazier catching fire','A bowl of oil goes up all at once, iron ticks as it warms.',
 nv('whump','pink',60,1800,.06,.5,0,.2,7,'lp cut=450 env=2.2 a=0.07 d=0.45')+nv('roar','pink',200,3500,.18,1.1,.15,.4,0)+nv('tick','white',0,0,.001,.022,0,.015,-9,'bp cut=2900 res=0.55')+nv('deep','brown',0,200,.03,.5,0,.2,8)+at((0,'whump',.7,1),(0,'deep',.7,.9),(.08,'roar',1.4,.9))+grains('tick',.2,1.7,20,.02,.04,.3,.9,9)+ring((.45,612,-34,600),(.45,1130,-37,420),(.46,1715,-40,300),(.95,655,-38,500),(.95,1212,-41,300)),-13,2.0)
sfx('bolt_ember','small bolt of fire leaving the lantern','A coal spat out of the lantern with a tail of sparks.',
 nv('pop','pink',200,2400,.001,.07,0,.04,4)+nv('fly','white',0,0,.02,.3,0,.08,2,'bp cut=2300 res=0.3 env=-1.3 d=0.28')+nv('body','pink',150,900,.01,.22,0,.07,3)+nv('spark','white',0,0,.001,.018,0,.012,-6,'bp cut=4600 res=0.45')+at((0,'pop',.1,1),(0,'body',.28,.9),(.01,'fly',.36,1))+grains('spark',.04,.42,12,.02,.03,.4,.9,2),-15,.55)
sfx('bolt_tide','bolt of cold blue light','A drop of the sea thrown hard: wet, round, cold at the edge.',
 nv('pop','pink',250,2600,.001,.06,0,.04,2)+nv('fly','white',0,0,.02,.3,0,.09,1,'bp cut=1500 res=0.5 env=1.1 a=0.09 d=0.24')+nv('spray','white',3500,9000,.04,.25,0,.1,-9)+at((0,'pop',.09,.9),(.005,'fly',.38,1),(.05,'spray',.32,.9))+'tone: 0.000:420:-60 0.020:480:-20 0.070:760:-20 0.110:980:-38\ntone: 0.090:620:-60 0.105:660:-23 0.150:1020:-24 0.190:1320:-46\ntone: 0.180:820:-60 0.195:860:-27 0.235:1290:-30 0.270:1600:-50\n',-15,.55)
r=random.Random(21); ick=grains('ick',.02,1.35,60,.02,.035,.3,1,21,1.25)+grains('ick2',.0,1.2,30,.03,.05,.4,1,22,1.4)
sfx('freeze','ice crackling as it spreads over water','A sheet runs out over the water: crackle, a long groan of new ice, frost settling.',
 nv('ick','white',0,0,.002,.02,0,.015,0,'bp cut=3300 res=0.45')+nv('ick2','white',0,0,.001,.035,0,.02,3,'bp cut=1900 res=0.6')+nv('sheet','white',1000,6000,.08,1.0,0,.3,-9,'bp cut=1700 res=0.15 env=1 a=0.5 d=0.6')+nv('bodyw','pink',150,1100,.02,.9,0,.3,4)+ick+at((0,'sheet',1.4,.9),(0,'bodyw',.8,.9))
 +'tone: 0.100:2600:-60 0.110:2300:-25 0.150:1250:-24 0.220:640:-27 0.330:390:-36 0.420:330:-60\ntone: 0.520:3100:-60 0.530:2700:-29 0.565:1500:-28 0.630:760:-31 0.740:470:-40 0.820:410:-60\ntone: 0.880:2200:-60 0.890:1950:-32 0.930:1100:-32 1.000:600:-36 1.100:420:-60\n',-14,1.7)
sfx('ice_crack','ice breaking under your feet','One sharp split and plates knocking in the water.',
 nv('snap','white',1200,9000,.001,.05,0,.03,4)+nv('plate','pink',0,0,.001,.1,0,.04,4,'bp cut=1050 res=0.6')+nv('ick','white',0,0,.001,.022,0,.015,0,'bp cut=3700 res=0.55')+nv('wash','white',400,3500,.1,.45,0,.2,-9)+nv('low','brown',0,300,.002,.18,0,.08,5)
 +at((0,'snap',.08,1),(0,'plate',.14,1),(0,'low',.25,.9),(.09,'plate',.12,.7),(.24,'plate',.12,.5),(.12,'wash',.7,.9))+grains('ick',.02,.7,22,.025,.04,.3,.95,13,1.4)+'tone: 0.010:2900:-60 0.016:2500:-22 0.050:1200:-24 0.110:560:-32 0.190:380:-60\n',-13.5,1.0)
# ---- wind
sfx('gust','whoosh of the gale','The Gale flame shoves the air.',nv('air','white',0,0,.14,.55,0,.25,0,'bp cut=520 res=0.3 env=1.9 a=0.18 d=0.6')+nv('low','pink',70,600,.1,.5,0,.25,4)+nv('leaf','white',3200,9000,.2,.5,0,.25,-15)+at((0,'air',.95,1),(0,'low',.8,1),(.08,'leaf',.8,.9)),-14,1.2)
sfx('glide','coat snapping open into a glide','Oilskin snaps full of wind and holds.',nv('snap','pink',250,3500,.002,.07,0,.04,4)+nv('low','brown',50,350,.002,.12,0,.05,6)+nv('air','white',0,0,.2,.8,.2,.4,1,'bp cut=600 res=0.3 env=1.1 a=0.3 d=0.9')+nv('flut','pink',300,2500,.01,.05,0,.03,-7)+at((0,'snap',.1,1),(0,'low',.16,.9),(.07,'snap',.08,.55),(.05,'air',1.2,.9))+at(*[(.2+i*.083+(i%3)*.009,'flut',.07,.75-.05*i) for i in range(9)]),-15,1.6)
# ---- small rewards: notes of the call
sfx('glimmer','glimmer pickup','A small warm light goes into the pocket: two notes of the box, a breath.',bx.replace('reverb 0.25 0.8','delay 0.11 0.25 0.18')+nv('puff','white',3000,9000,.004,.09,0,.05,-14)+at((0,'puff',.12,.8))+'at 0 box A5 0.12 0.75\nat 0.07 box D6 0.4 0.85\n',-17.5,.65)
sfx('chest_open','old wooden chest opening','Latch, a dry hinge, the lid knocks back, something glows inside.',
 nv('latch','white',0,0,.001,.03,0,.02,0,'bp cut=2300 res=0.6')+nv('wood','pink',0,0,.001,.1,0,.05,5,'bp cut=560 res=0.6')+nv('hinge','white',0,0,.04,.35,.3,.1,-3,'bp cut=1150 res=0.86 env=0.7 a=0.3 d=0.3','tremolo 27 0.8')+nv('lid','brown',0,350,.002,.14,0,.06,5)+bx+'  level -4\n'
 +at((0,'latch',.05,1),(.05,'latch',.05,.7),(.06,'wood',.12,.7),(.12,'hinge',.42,.8),(.62,'wood',.14,1),(.62,'lid',.2,1),(.7,'wood',.1,.45))+'at 0.72 box D5 0.5 0.6\nat 0.84 box F#5 0.5 0.6\nat 0.96 box A5 1 0.7\n',-15,2.1)
warm='''voice glow
  osc sine
  osc tri level=0.4
  osc sine oct=1 level=0.2
  filter lp cut=1500 env=0.8 a=0.2 d=0.6 key=0.4
  amp 0.08 0.7 0.4 0.6
  pitch vib=4.6/0.08
  reverb 0.35 0.85
'''
sfx('heart_up','heart grows','Two heartbeats, then warmth rising in thirds up to the high D.',warm+bx+'  level -3\n'+nv('beat','brown',30,400,.003,.14,0,.06,10)+at((0,'beat',.18,.9),(.2,'beat',.18,.65))+'at 0.12 glow D4 1.8 0.4\nat 0.3 glow F#5 1.6 0.5\nat 0.5 glow A5 1.5 0.5\nat 0.42 box A5 0.4 0.75\nat 0.56 box D6 0.4 0.8\nat 0.7 box F#6 0.4 0.75\nat 0.84 box A6 1.2 0.8\n',-15.5,2.6)
sfx('page_found','page of an old diary picked up','Dry paper turned over, one low and one high note.',nv('paper','white',1500,8000,.03,.11,0,.05,0,'bp cut=2600 res=0.25 env=1 a=0.06 d=0.1')+nv('rust','white',0,0,.001,.02,0,.015,-3,'bp cut=3600 res=0.4')+nv('pap2','pink',500,2500,.02,.1,0,.05,0)+bx+'  level 5\n'+at((0,'paper',.2,.9),(0,'pap2',.16,.8),(.2,'paper',.2,.65),(.21,'pap2',.12,.5))+grains('rust',.03,.42,14,.015,.03,.3,.8,17)+'at 0.26 box D5 0.5 0.7\nat 0.42 box Bb5 0.9 0.65\n',-16,1.5)
sfx('ui_ok','menu select','A fingertip on a warm wooden key.','''voice key
  osc sine
  osc sine oct=1 level=0.3 decay=0.05
  osc tri level=0.3
  pitch jump=5@0.055
  amp 0.003 0.22 0 0.08
'''+nv('tap','pink',0,0,.001,.05,0,.03,2,'bp cut=1100 res=0.5')+at((0,'tap',.07,.8))+'at 0 key A5 0.24 0.9\n',-20.8,.3)
sfx('ui_move','menu click','A smaller tap, one note.','''voice key
  osc sine
  osc tri level=0.3
  pitch jump=5@0.04
  amp 0.003 0.2 0.2 0.05
'''+nv('tap','pink',0,0,.001,.045,0,.02,3,'bp cut=1400 res=0.5')+at((0,'tap',.07,.8))+'at 0 key D5 0.15 0.9\n',-21.5,.18)
sfx('checkpoint','checkpoint reached','The lamp remembers you: the first three notes of the call, A D E, over an open fifth.',warm+bx+nv('air','white',2500,8000,.15,.6,0,.3,-20)+at((0,'air',.9,.8))+'at 0 glow D4 1.7 0.4\nat 0.02 glow A5 1.6 0.35\nat 0 box A5 0.4 0.8\nat 0.18 box D6 0.4 0.85\nat 0.42 box E6 1.3 0.85\n',-16,2.3)
sfx('quest_done','task finished','The whole call on the box, small and quick, and it gets home.',warm+bx+nv('air','white',2500,8000,.1,.6,0,.3,-20)+at((.7,'air',.9,.8))+'at 0 box A5 0.3 0.7\nat 0.14 box D6 0.3 0.75\nat 0.35 box E6 0.2 0.7\nat 0.45 box F#6 0.12 0.8\nat 0.62 box B6 0.5 0.75\nat 0.92 box A6 0.3 0.7\nat 1.08 box D6 1.3 0.9\nat 1.1 box F#6 1.2 0.5\nat 0 glow D4 0.5 0.4\nat 0 glow A4 0.5 0.4\nat 0.62 glow G4 0.4 0.45\nat 0.62 glow D5 0.4 0.4\nat 1.06 glow D4 1.4 0.45\nat 1.06 glow A4 1.4 0.4\nat 1.06 glow F#5 1.4 0.4\n',-15.5,3.2)
sfx('flame_won','flame won','A great breath of fire, then the call by horn, choir and bells, all the way home.',
'''voice horn
  osc saw level=0.45
  osc tri
  osc sine oct=1 level=0.3
  filter lp cut=700 res=0.05 env=1.2 a=0.08 d=0.6 key=0.6
  amp 0.05 0.4 0.8 0.4
  reverb 0.35 0.85
voice ahh
  osc saw unison=5 detune=20
  filter bp cut=1150 res=0.45
  amp 0.25 0.5 0.9 0.8
  pitch vib=4.7/0.12
  reverb 0.45 0.9
  level -11
'''+bx+'  level 5\n'+nv('whump','pink',60,1800,.06,.6,0,.2,5,'lp cut=450 env=2.2 a=0.07 d=0.5')+nv('drum','brown',30,500,.002,.5,0,.15,9)+nv('shine','white',4000,10000,.4,1.6,0,.5,-22)
 +at((0,'whump',.8,1),(.1,'drum',.6,.8),(1.74,'drum',.8,1),(1.6,'shine',2.2,.9))+'at 0.1 horn A4 0.3 0.8\nat 0.46 horn D5 0.55 0.85\nat 1.0 horn E5 0.2 0.75\nat 1.18 horn F#5 0.36 0.85\nat 1.54 horn B5 0.55 0.95\nat 2.08 horn A5 0.35 0.85\nat 2.42 horn D6 1.9 1\nat 0.1 ahh D4 1.4 0.7\nat 0.1 ahh A4 1.4 0.7\nat 1.54 ahh D4 0.85 0.8\nat 1.54 ahh G4 0.85 0.7\nat 1.54 ahh B4 0.85 0.7\nat 2.42 ahh D4 1.9 0.8\nat 2.42 ahh F#4 1.9 0.7\nat 2.42 ahh A4 1.9 0.8\nat 2.42 ahh D5 1.9 0.75\nat 1.54 box B6 0.5 0.6\nat 2.08 box A6 0.3 0.5\nat 2.42 box D6 1.6 0.8\nat 2.56 box F#6 1.4 0.5\nat 2.7 box A6 1.3 0.4\n',-13.5,5.4)
sfx('door_open','heavy keepers gate door opening','Bolts drop, the stone drags up its groove, it stops with a knock.',
 nv('bolt','pink',0,0,.001,.09,0,.04,3,'bp cut=880 res=0.65')+nv('grind','pink',300,3400,.2,.6,.8,.2,7,'','tremolo 11 0.4')+nv('scrape','white',0,0,.25,.5,.6,.2,-3,'bp cut=1700 res=0.5','tremolo 17 0.5')+nv('low','brown',30,220,.15,.5,.8,.2,2)+nv('stop','brown',0,500,.002,.3,0,.12,9)+nv('knock','pink',0,0,.001,.1,0,.05,4,'bp cut=520 res=0.55')+nv('chip','white',0,0,.001,.03,0,.02,-7,'bp cut=2300 res=0.6')
 +at((0,'bolt',.12,1),(.13,'bolt',.12,.8),(.25,'grind',1.35,.9),(.27,'scrape',1.3,.9),(.25,'low',1.35,.9),(1.66,'stop',.4,1),(1.66,'knock',.14,1))+grains('chip',.3,2.1,12,.03,.05,.3,.8,31)+ring((0,1240,-30,260),(0,1985,-34,180),(.13,1180,-32,240)),-13,2.4)
# ---- the enemies
sfx('gloomling_voice','small creature chittering growl','A throat full of soot: clicks and a low rattle.',
 throat(0,.5,[(0,150),(.12,235),(.25,180),(.36,250),(.5,140)],[([(0,500),(.12,900),(.25,600),(.36,1000),(.5,500)],220,0),([(0,1700),(.12,2300),(.5,1500)],350,-5)],[(0,-40),(.03,-2),(.2,-7),(.33,0),(.5,-40)],-16,4500,5,5,.01,5,(31,16))+nv('click','white',0,0,.001,.02,0,.012,2,'bp cut=2700 res=0.65')+nv('breath','pink',500,3800,.05,.3,.2,.1,1,'bp cut=1300 res=0.3 env=0.8 a=0.15 d=0.25','tremolo 31 0.8')+at((0,'breath',.45,.9))+at(*[(.02+i*.034+(i*i%5)*.004,'click',.025,.55+.4*((i*7%5)/5)) for i in range(13)]),-15.5,.62)
sfx('gloomling_die','small creature of soot bursting','A thin cry that falls, then it is only soot.',
 throat(0,.42,[(0,420),(.05,540),(.42,170)],[([(0,1100),(.42,550)],260,0),([(0,2400),(.42,1500)],380,-5)],[(0,-40),(.02,0),(.2,-4),(.42,-45)],-17,5000,5,4,.012,7,(27,10))+nv('burst','pink',200,3500,.004,.2,0,.08,4)+nv('soot','white',0,0,.06,.6,0,.25,-2,'bp cut=2600 res=0.15 env=-1.3 d=0.6')+nv('low','brown',0,300,.003,.2,0,.08,6)+nv('crumb','white',0,0,.001,.02,0,.012,-5,'bp cut=3300 res=0.5')+at((.2,'burst',.28,1),(.2,'low',.28,.9),(.22,'soot',.8,.9))+grains('crumb',.25,.95,16,.02,.03,.3,.9,41),-14.5,1.15)
sfx('spit','creature spitting teal fire','A wet cough, a hiss of cold fire.',
 nv('cough','pink',250,2600,.004,.09,0,.04,4,'bp cut=700 res=0.35 env=1 a=0.01 d=0.08')+nv('hiss','white',0,0,.03,.35,0,.12,0,'bp cut=3000 res=0.25 env=-1.2 d=0.35')+nv('wet','white',0,0,.002,.04,0,.02,0,'bp cut=1300 res=0.6 env=0.9 a=0.02 d=0.03')+nv('body','pink',150,800,.02,.25,0,.1,2)+at((0,'cough',.13,1),(.02,'wet',.06,.9),(.06,'wet',.05,.7),(.085,'wet',.05,.6),(.05,'hiss',.45,1),(.05,'body',.35,.9))+throat(0,.14,[(0,190),(.05,260),(.14,150)],[([(0,600),(.14,900)],250,0),([(0,1800)],400,-6)],[(0,-30),(.02,0),(.14,-40)],-20,4000,5,5,.01),-14.5,.65)
sfx('husk_groan','drowned man groaning','A long breath through water and a chest full of sea; his chain drags.',
 throat(0,1.7,[(0,84),(.4,98),(1.0,88),(1.7,66)],[([(0,380),(.5,560),(1.1,420),(1.7,300)],160,0),([(0,900),(.5,1100),(1.7,700)],220,-5),([(0,2300)],400,-15)],[(0,-45),(.25,-3),(.6,0),(1.1,-4),(1.7,-45)],-17,3000,4,4,.02,9,(9,7))+nv('breath','pink',300,2600,.35,.9,0,.4,1,'bp cut=900 res=0.3 env=0.7 a=0.5 d=0.8')+nv('gurgle','white',0,0,.004,.05,0,.03,-1,'bp cut=700 res=0.75 env=1 a=0.03 d=0.04')+nv('chain','white',0,0,.001,.045,0,.03,-10,'bp cut=2900 res=0.7')+at((0,'breath',1.6,.9))+grains('gurgle',.1,1.4,17,.05,.07,.4,.9,51)+grains('chain',.9,1.85,9,.04,.06,.4,.9,52),-15.5,2.1)
sfx('husk_slam','drowned man slamming his lamp and chain down','Iron lamp and wet weight on stone.',
 nv('iron','white',0,0,.004,.1,0,.05,5,'bp cut=1450 res=0.6')+nv('wetb','pink',150,2200,.002,.2,0,.08,4)+nv('low','brown',0,240,.002,.4,0,.15,10)+nv('splat','white',800,5000,.02,.25,0,.1,-6)+nv('chain','white',0,0,.001,.05,0,.03,4,'bp cut=2700 res=0.7')+at((0,'iron',.14,1),(0,'wetb',.28,1),(0,'low',.5,1),(.02,'splat',.35,.9),(.05,'chain',.06,.9),(.1,'chain',.06,.7),(.15,'chain',.06,.8),(.23,'chain',.06,.5),(.34,'chain',.06,.35))+ring((0,58,-9,420),(0,487,-19,420),(0,823,-19,340),(0,1291,-20,280),(0,1977,-23,200),(0,2710,-26,150)),-12,1.1)
# ---- the bell
BELL=[(.5,-3,1.0),(1,-3,.75),(1.19,-5,.62),(1.5,-10,.45),(2.0,-1,.55),(2.51,-4,.4),(2.67,-5,.36),(3.01,-1,.38),(4.17,-3,.28),(5.43,-8,.2),(6.8,-12,.13)]
def bell(t,f,db,sec,crack=1.):
    m=[]
    for k,d,l in BELL:
        m.append((t,f*k,db+d,sec*l*1000)); m.append((t,f*k*(1+.006*crack+.002*k*crack),db+d-5,sec*l*800))
    return m
sfx('bell_toll','huge cracked church bell tolling, drowned noise=0.02-1','G below the staff, its overtones a G minor chord; cracked, so it beats and buzzes; the lagoon takes the top off.',
 ring(*bell(0,196,-9,13.))+nv('clap','pink',150,2600,.001,.08,0,.04,-3)+nv('buzz','white',0,0,.004,.5,0,.2,-12,'bp cut=1250 res=0.6','tremolo 23 0.7')+nv('water','pink',120,1200,.5,3,0,1,-14,'','tremolo 0.9 0.5')+nv('bub','white',0,0,.004,.05,0,.03,-11,'bp cut=800 res=0.8 env=1.2 a=0.04 d=0.04')+at((0,'clap',.12,1),(0,'buzz',.8,.9),(.1,'water',4.5,.8))+grains('bub',.5,4.2,20,.05,.08,.3,.8,61),-13,6.5,'reverb 0.35\nband 40 5000')
sfx('bell_slam','church bell swung into the floor','The bell comes down: iron mouth on stone, a choked ring, the water jumps.',
 ring(*[(t,f,d-(7 if 250<f<500 else 0)+(2 if f>500 else 0),ms*.32) for t,f,d,ms in bell(0,233,-7,4.6,1.6) if f>200])+ring((0,52,-12,520),(.0,81,-15,300))+nv('clank','white',0,0,.001,.1,0,.05,9,'bp cut=1700 res=0.5')+nv('stone','pink',300,3000,.002,.18,0,.08,1)+nv('low','brown',0,220,.002,.4,0,.2,-1)+nv('spl','white',900,6000,.08,.55,0,.25,-1)+nv('chip','pink',0,0,.001,.06,0,.03,0,'bp cut=900 res=0.6')+at((0,'clank',.15,1),(0,'stone',.3,1),(0,'low',.6,1),(.06,'spl',.8,.9))+grains('chip',.12,.9,10,.05,.08,.4,.9,62),-10.5,1.9,'reverb 0.15')
# ---- coal and iron
sfx('cinder_roar','coal golem roaring','A furnace door opens in a mountain: fire breath, grinding stone, a chest too big.',
 throat(0,2.1,[(0,58),(.35,82),(1.2,74),(2.1,44)],[([(0,300),(.4,650),(1.2,560),(2.1,300)],240,0),([(0,800),(.4,1350),(2.1,800)],350,-4),([(0,2500)],600,-12)],[(0,-45),(.22,0),(1.2,-1),(2.1,-45)],-15,3600,4,6,.015,11,(17,8))+nv('fire','pink',200,4200,.25,1.3,.2,.5,5,'bp cut=700 res=0.2 env=1.2 a=0.4 d=1.2')+nv('grind','pink',100,1400,.2,1.0,.4,.4,3,'','tremolo 19 0.7')+nv('low','brown',25,180,.2,1.3,.3,.5,10)+nv('tick','white',0,0,.001,.025,0,.015,-3,'bp cut=2700 res=0.55')+at((0,'fire',1.8,1),(.05,'grind',1.7,.9),(.05,'low',1.7,.95))+grains('tick',.2,2.3,34,.02,.04,.3,.9,71),-11.5,2.6,'reverb 0.12')
sfx('cinder_step','heavy stomp of a coal golem','A cart of coal set down on rock.',nv('low','brown',0,200,.003,.28,0,.1,9)+nv('coal','pink',300,3500,.003,.14,0,.06,8)+nv('bit','pink',0,0,.001,.045,0,.02,6,'bp cut=1300 res=0.6')+at((0,'low',.36,1),(0,'coal',.18,.9))+grains('bit',.05,.45,9,.04,.06,.3,.8,72,1.2)+ring((0,49,-10,300)),-15,.7)
sfx('cinder_crack','stone plate cracking off a coal golem','The plate splits, falls and rings on the floor; heat hisses out.',nv('snap','white',900,7000,.001,.06,0,.03,4)+nv('split','pink',250,2600,.003,.18,0,.07,4)+nv('stone','pink',0,0,.001,.1,0,.05,5,'bp cut=640 res=0.6')+nv('bit','white',0,0,.001,.035,0,.02,0,'bp cut=1900 res=0.6')+nv('low','brown',0,260,.002,.25,0,.1,7)+nv('steam','white',2200,8000,.12,.9,0,.4,-12)+at((0,'snap',.09,1),(.045,'snap',.07,.6),(0,'split',.25,1),(.36,'stone',.14,1),(.36,'low',.3,1),(.5,'stone',.12,.7),(.6,'stone',.1,.45),(.1,'steam',1.2,.9))+grains('bit',.04,1.0,18,.03,.05,.3,.9,73),-12.5,1.6)
sc=''; 
for k,(m,d) in enumerate([(1,0),(1.483,-4),(2.17,-5),(2.93,-8),(3.61,-11),(4.4,-15)]):
    rr=random.Random(80+k); pts=[]
    for i in range(0,121):
        t=i*.012; u=t/1.44; f=(690+430*math.sin(math.pi*min(1,u*1.15))**1.2+60*math.sin(t*41)+rr.uniform(-14,14))*m
        e=interp([(0,-45),(.06,-4),(.4,0),(.95,-3),(1.44,-50)],t)+rr.uniform(-4,2)+(-7 if int(t*47)%3==0 else 0)
        pts.append(f'{t:.3f}:{f:.0f}:{max(-90,-15+d+e):.0f}')
    sc+='tone: '+' '.join(pts)+'\n'
sfx('vane_screech','rusted iron screeching','A weathercock turning on a pole that has not seen oil for a hundred years.',sc+nv('scr','white',0,0,.05,.9,.3,.3,2,'bp cut=1900 res=0.5 env=0.7 a=0.4 d=0.7','tremolo 39 0.6')+nv('rust','pink',250,1500,.05,.9,.3,.3,3,'','tremolo 23 0.7')+at((0,'scr',1.2,.9),(0,'rust',1.2,.9)),-14,1.7,'reverb 0.1\nband 120 7000')
IR=[1,1.58,2.24,2.76,3.41,4.13,5.2,6.35]
sfx('vane_stomp','iron leg stamped on rock','A broken iron pole driven into the mountain.',nv('hit','white',0,0,.004,.08,0,.04,6,'bp cut=1900 res=0.45')+nv('stone','pink',200,2600,.004,.18,0,.07,4)+nv('low','brown',0,230,.002,.3,0,.12,9)+nv('rat','white',0,0,.001,.03,0,.02,-5,'bp cut=3100 res=0.65')+at((0,'hit',.11,1),(0,'stone',.24,1),(0,'low',.4,1),(.08,'rat',.05,.7),(.13,'rat',.05,.6),(.17,'rat',.05,.4))+ring(*modes(0,236,IR,-19,700,4,.02,5))+ring((0,61,-9,300)),-12.5,1.0)
def flapev(t,q): return (t,'sheet',.13,q),(t,'air',.16,q),(t+.015,'low',.14,q)
sfx('vane_flap','iron sheet wings flapping','Sheets of iron that have learned to beat: a buckling thunder in each stroke.',nv('sheet','pink',0,0,.004,.11,0,.05,3,'bp cut=1050 res=0.45 env=-0.8 d=0.1')+nv('air','white',0,0,.05,.12,0,.05,0,'bp cut=700 res=0.25 env=1 a=0.06 d=0.1')+nv('low','brown',30,300,.004,.14,0,.06,8)+at(*[e for i,t in enumerate((0,.27,.53)) for e in flapev(t,(.95,.85,1)[i])])+ring(*[x for i,t in enumerate((0,.27,.53)) for x in modes(t+.01,173,[1,1.7,2.6,3.9,5.7],-24,200,3,.04,90+i)]),-14,.95)
# ---- moths
sfx('moth_wing','moth wings fluttering soft and low','Big soft wings: ten quick strokes of felt with a low body under them.',nv('felt','pink',0,0,.02,.035,0,.02,2,'bp cut=780 res=0.2 env=0.8 a=0.02 d=0.03')+nv('body','brown',40,360,.014,.04,0,.02,7)+nv('dust','white',2500,7000,.02,.03,0,.02,-13)+at(*[e for i in range(10) for t,q in [(i*.058+(i%2)*.006,(.55,.8,.95,1,.95,.85,.75,.6,.45,.3)[i])] for e in ((t,'felt',.05,q),(t+.006,'body',.05,q),(t,'dust',.05,q))]),-18,.7)
sfx('moth_shriek','giant moth king shriek','Not a mouth but the air tearing: a cry over a chest of dust.',
 throat(0,1.5,[(0,520),(.12,820),(.5,900),(1.0,760),(1.5,380)],[([(0,900),(.15,1700),(1.0,1500),(1.5,800)],500,0),([(0,2600),(.2,3100),(1.5,2000)],700,-6)],[(0,-45),(.05,-2),(.35,0),(1.0,-3),(1.5,-50)],-9,6500,6,5,.012,13,(23,9))+throat(.02,1.5,[(0,65),(.2,98),(1.5,52)],[([(0,400),(.3,700),(1.5,350)],260,0)],[(0,-45),(.15,0),(1.0,-2),(1.5,-45)],-15,1600,4,6,.015,14,(14,7))+nv('tear','white',0,0,.05,.9,.2,.4,3,'bp cut=1700 res=0.3 env=0.8 a=0.3 d=0.9','tremolo 29 0.5')+nv('low','brown',30,260,.08,.9,.2,.4,3)+at((0,'tear',1.3,1),(0,'low',1.3,.95)),-12,2.2,'reverb 0.2\nband 35 8000')
sfx('moth_dust','cloud of moth dust falling','A soft burst of wings and a glitter that hangs and stings.',nv('puff','pink',120,1800,.03,.25,0,.1,4)+nv('fall','white',0,0,.15,1.3,0,.5,0,'bp cut=3000 res=0.2 env=-1.1 a=0.1 d=1.2')+nv('soft','pink',250,1500,.12,1.0,0,.4,0)+nv('mote','white',0,0,.001,.022,0,.015,-5,'bp cut=4300 res=0.7')+at((0,'puff',.35,1),(.03,'fall',1.6,.9),(.03,'soft',1.3,.9))+grains('mote',.1,1.7,36,.02,.035,.3,.8,91)+ring(*[(random.Random(i).uniform(.15,1.4),random.Random(i+50).choice([1244,1480,1661,1865,2217]),-40,260) for i in range(12)]),-16,2.1)
# ---- the rest
sfx('low_health','heartbeat warning','Two dull beats in the ears and a short tight breath.',nv('beat','brown',30,420,.006,.13,0,.05,9)+nv('ear','pink',300,1800,.004,.08,0,.04,7)+nv('breath','white',0,0,.1,.22,0,.1,-9,'bp cut=1500 res=0.35 env=0.6 a=0.12 d=0.2')+at((0,'beat',.17,1),(0,'ear',.1,.9),(.21,'beat',.17,.75),(.21,'ear',.1,.65),(.42,'breath',.35,.8))+ring((0,57,-12,220),(.21,53,-15,220)),-20.5,.95)
sfx('cat_meow','black cat meowing','Soot wants something.',
 throat(0,.78,[(0,470),(.12,610),(.35,690),(.55,600),(.78,400)],[([(0,420),(.15,650),(.35,1050),(.6,800),(.78,450)],220,0),([(0,2500),(.15,2200),(.35,1650),(.78,1000)],300,-4),([(0,3700),(.78,3200)],500,-13)],[(0,-50),(.05,-9),(.16,-3),(.35,0),(.55,-3),(.78,-50)],-15,7500,5,.7,.02,15)+nv('purr','pink',500,4000,.08,.45,0,.15,-8,'bp cut=1500 res=0.3 env=0.7 a=0.25 d=0.3')+at((.02,'purr',.65,.8)),-16,.9)
sfx('black_water','black water pulling you under','The dark sea closes a hand: a surge, a gulp, voices under it.',
 nv('surge','white',0,0,.12,.6,0,.25,4,'bp cut=750 res=0.25 env=1.3 a=0.18 d=0.6')+nv('deepw','pink',90,700,.1,.9,0,.4,2)+nv('gulp','white',0,0,.006,.07,0,.04,2,'bp cut=560 res=0.75 env=1.4 a=0.05 d=0.05')+nv('foam','white',2500,8000,.25,.8,0,.4,-12)+at((0,'surge',1.0,1),(.05,'deepw',1.4,.9),(.15,'foam',1.3,.9))+grains('gulp',.2,1.5,15,.06,.1,.4,1,95)+throat(.2,1.4,[(0,92),(1.4,69)],[([(0,420),(1.4,300)],140,0),([(0,870)],200,-6)],[(0,-50),(.5,-2),(1.4,-50)],-24,1600,4,3,.02,16)+throat(.25,1.35,[(0,97.5),(1.35,73)],[([(0,400),(1.35,320)],140,0),([(0,900)],200,-6)],[(0,-50),(.5,-3),(1.35,-50)],-25,1600,4,3,.02,17),-14,2.0,'reverb 0.15')
# ---- loops
def loop(name,meant,note,body,lufs,length,_=0): sfx(name,meant,note,body,lufs,length,"loop")
def bed(n,L,q=1): return f'at 0 {n} x {L} {q}\n'
loop('sea','sea waves on a beach at night ambience','Three waves of different size come in, break and drag the shingle back.',
 nv('far','pink',60,500,1,1,1,1,-8)+nv('swell','pink',200,2600,1.3,1.8,0,.8,3,'bp cut=620 res=0.15 env=1.2 a=1.4 d=1.6')+nv('brk','white',500,5500,.5,1.9,0,.8,-1,'lp cut=1500 env=1.3 a=0.5 d=1.5')+nv('drag','white',1800,8000,.7,1.5,0,.7,-15)
 +bed('far',12)+at((.3,'swell',3.4,.9),(1.5,'brk',2.6,.85),(2.7,'drag',2.6,.8),(4.6,'swell',3.4,.75),(5.8,'brk',2.4,.65),(6.8,'drag',2.2,.6),(8.4,'swell',3.4,1),(9.7,'brk',2.6,1),(10.9,'drag',2.6,.9)),-20,12)
loop('wind','night wind on a cliff ambience','It leans, lets go, and finds a gap in the stones to whistle through.',
 nv('bodyw','pink',150,1800,1.5,1.5,1,1.5,0)+nv('g1','white',0,0,1.4,2,0,1,-3,'bp cut=560 res=0.45 env=0.9 a=1.6 d=1.8')+nv('g2','white',0,0,1.1,1.6,0,1,-9,'bp cut=800 res=0.72 env=0.5 a=1.2 d=1.4')+nv('lf','white',2800,8000,1,1.6,0,.8,-22)+bed('bodyw',10,.6)+at((.2,'g1',3.6,.9),(3.3,'g1',3.4,.7),(6.2,'g1',3.8,1),(1.4,'g2',2.8,.8),(6.9,'g2',3,1),(1.0,'lf',2.6,.8),(6.8,'lf',2.6,1)),-20,10)
loop('fire','campfire crackle ambience','A small fire of driftwood.',
 nv('bodyf','pink',150,1500,1,1,1,1,-3,'','tremolo 0.9 0.35')+nv('lick','pink',450,3200,.15,.35,0,.2,-1)+nv('snap','white',0,0,.001,.02,0,.012,2,'bp cut=2700 res=0.5')+nv('pop','pink',0,0,.001,.045,0,.02,4,'bp cut=1100 res=0.6')+nv('hiss','white',3500,9000,1,1,1,1,-25)
 +bed('bodyf',6)+bed('hiss',6)+at(*[(t,'lick',.5,q) for t,q in ((.2,.7),(.9,.9),(1.7,.6),(2.4,1),(3.3,.7),(4.1,.9),(4.9,.6),(5.5,.8))])+grains('snap',0,5.9,52,.015,.03,.3,1,101)+grains('pop',.1,5.8,11,.04,.06,.5,1,102),-20.5,6)
def drip(t,f,d): return f'tone: {t:.3f}:{f*.92:.0f}:-60 {t+.006:.3f}:{f:.0f}:{d} {t+.045:.3f}:{f*1.32:.0f}:{d-7} {t+.09:.3f}:{f*1.5:.0f}:{d-28} {t+.12:.3f}:{f*1.52:.0f}:-80\n'
loop('drips','cave drips ambience','Water finds its way down through the hill.',
 nv('hall','pink',150,1500,1.5,1,1,1.5,-4)+nv('run','white',0,0,1,1,1,1,-8,'bp cut=1500 res=0.3','tremolo 0.4 0.5')+nv('tik','white',0,0,.001,.02,0,.015,-4,'bp cut=2600 res=0.6')+bed('hall',8)+bed('run',8)+''.join(drip(t,f,d) for t,f,d in ((.35,900,-19),(1.22,640,-24),(1.5,1180,-27),(2.7,760,-20),(3.62,980,-28),(4.3,560,-21),(4.52,1240,-28),(5.6,850,-19),(6.55,700,-25),(7.1,1080,-24)))+at(*[(t,'tik',.03,q) for t,q in ((.35,.8),(1.22,.5),(2.7,.8),(4.3,.7),(5.6,.9),(6.55,.5),(7.1,.5))]),-20.5,8,'')
S['drips']=S['drips'][:5]+('loop\nreverb 0.4',)
cr=lambda t,f,q,l=.5: (t,f,q,l)
loop('tower_creak','old tower creaking in the wind ambience','Beams taking the weight of the wind, a rope, the lamp room far above.',
 nv('hollow','pink',150,1300,1.5,1,1,1.5,-2,'','tremolo 0.2 0.4')+nv('whis','white',0,0,1.4,1.8,0,1,-13,'bp cut=640 res=0.7 env=0.4 a=1.5 d=1.8')+nv('crk1','pink',0,0,.1,.5,.2,.15,6,'bp cut=690 res=0.8 env=0.6 a=0.35 d=0.4','tremolo 21 0.9')+nv('crk2','pink',0,0,.08,.4,.2,.12,4,'bp cut=1050 res=0.82 env=-0.4 d=0.4','tremolo 33 0.9')+nv('knk','pink',0,0,.001,.09,0,.04,1,'bp cut=430 res=0.6')
 +bed('hollow',10)+at((.8,'whis',3.4,.9),(5.8,'whis',3.4,.8),(1.3,'crk1',.6,.8),(3.7,'crk2',.45,.7),(4.25,'crk2',.3,.5),(6.4,'crk1',.75,.95),(8.6,'crk2',.5,.6),(2.05,'knk',.12,.7),(7.3,'knk',.12,.8),(7.52,'knk',.12,.4)),-20.5,10)
if __name__=='__main__':
    names=[n for n in S if len(sys.argv)<2 or any(a in n for a in sys.argv[1:])]
    with ThreadPoolExecutor(3) as ex:
        def go(n):
            try: return n,solve(n)
            except Exception as e: return n,e
        for n,j in ex.map(go,names):
            if isinstance(j,Exception): print(n,'ERR',str(j)[:700])
            else: show(n,j[0]); f=j[0]['facts']; print(f"      lim {LIM[n]:.1f} want {S[n][3]} gain {j[1]:.1f} noisy {f['noisiness']:.2f} bright {f['brightness_hz']:.0f} rough {f['roughness']:.2f}")
