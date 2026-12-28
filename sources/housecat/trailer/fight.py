"""fight.py SHOT WORKER [t1,t2..]: the wasp fight; mode 0 Ember, 1 Ink, 2 Ink turned over"""
import sys,json,random; from act import *
W=WORK+'/fd'
st=json.load(open(WORK+'/pose.json'))
def add(p,**k): return P(p,**{j:[x+y for x,y in zip(p.get(j,[0,0,0]),v if isinstance(v,(list,tuple)) else [0,0,v])] for j,v in k.items()})
def flip(p): return {(j[:-1]+('l' if j[-1]=='r' else 'r') if j[-2:] in ('_l','_r') else j):([-v[0],-v[1],v[2]] if j!='at' else v) for j,v in p.items()}
low=dict(at=[0,-.34,0],hips=[0,0,-6],spine=[0,0,4],chest=[0,0,-10],neck=[0,0,-14],head=[0,0,18],jaw=-14,arm_r=[14,0,34],elbow_r=-30,hand_r=8,arm_l=[-14,0,20],elbow_l=-44,hand_l=20,leg_r=[-10,0,48],knee_r=-66,foot_r=24,leg_l=[10,0,38],knee_l=-60,foot_l=26,ear_r=-24,ear_l=-24,tail=-46,tail2=-20,tail3=30)
low=P(low); roar=add(low,at=[-.06,.14,0],chest=10,neck=9,head=-7,jaw=-32,ear_r=-14,ear_l=-14,tail=-14)
coil=add(low,at=[-.34,-.1,0],hips=[0,0,-14],spine=-10,head=8,arm_r=30,arm_l=30,elbow_r=-20,elbow_l=-20,leg_r=20,leg_l=20,knee_r=-24,knee_l=-24)
leap=P({},hips=12,spine=6,chest=2,neck=10,head=-14,jaw=-30,arm_r=[-22,0,38],elbow_r=2,hand_r=12,arm_l=[22,0,22],elbow_l=4,hand_l=16,leg_r=-62,knee_r=6,foot_r=-44,leg_l=-44,knee_l=-6,foot_l=-50,ear_r=-30,ear_l=-30,tail=-30,tail2=14,tail3=12)
ball=P({},hips=0,spine=-34,chest=-34,neck=-30,head=-10,jaw=-6,arm_r=30,elbow_r=60,arm_l=20,elbow_l=70,leg_r=80,knee_r=-100,leg_l=70,knee_l=-90,tail=40,tail2=50,tail3=40,ear_r=-20,ear_l=-20)
land=P(low,at=[0,-.4,0],hips=[0,0,8],chest=[8,0,-22],arm_r=[34,0,50],arm_l=[-40,0,10],tail=[0,0,-80],head=[0,0,30],jaw=-20)
wind=P(st,hips=34,chest=[0,40,14],neck=[0,-20,-20],head=[0,-20,-26],arm_r=[-70,0,-60],elbow_r=60,hand_r=-20,arm_l=[26,0,34],elbow_l=8,jaw=-16)
stL=flip(st); windL=flip(wind)
hov=dict(body=[0,0,6],head=[0,0,-4],legs=[0,0,0]); scr=dict(body=[0,0,30],head=[0,0,-16],legs=[0,0,-26]); div=dict(body=[0,0,-34],head=[0,0,14],legs=[0,0,30]); sting=dict(body=[0,0,78],head=[0,0,-40],legs=[0,0,-30]); hurt=K('wasp','hurt',9,W); limp=dict(body=[30,0,60],head=[0,20,50],legs=[0,0,40])
def wings(c,f=11,a=26):
    for j,s in (('wing_r',1),('wing_l',-1)):
        c['tracks'][j]=[dict(t=round(i/60,4),rot=[s*(a*math.sin(i/60*f*6.283)-6),0,8*math.cos(i/60*f*6.283)],ease='linear') for i in range(int(c['length']*60)+1)]
    return c
def W_(T,keys,**k): return wings(clip(T,keys),**k)
def seg(*ks):
    """a path or camera through places in time: (t, values, ease)"""
    def f(t):
        for a,b in zip(ks,ks[1:]):
            if t<b[0]: return lerp(a[1],b[1],EASE[b[2] if len(b)>2 else 'lin'](max(0,(t-a[0])/(b[0]-a[0]))))
        return list(ks[-1][1])
    return f
def shake(cam,a,when=lambda t:1):
    def f(t):
        r=random.Random(int(round(t*30))); w=a*when(t); c,l,v=cam(t); d=[r.uniform(-w,w) for _ in range(3)]; return ([x+y*.6 for x,y in zip(c,d)],[x+y for x,y in zip(l,d[::-1])],v)
    return f
def CAM(*ks): f=seg(*[(k[0],[*k[1],*k[2],k[3]],*(k[4:])) for k in ks]); return lambda t:(f(t)[:3],f(t)[3:6],f(t)[6])
def rocks(s,c,t0,n=9,sp=7,seed=1,up=3,sc=(.5,1.6)):
    r=random.Random(seed)
    for i in range(n):
        v=[r.uniform(-sp,sp),r.uniform(.2,1)*up+1,r.uniform(-sp,.05*sp)]; a=r.uniform(0,360); o=[r.uniform(-.4,.4) for _ in range(3)]
        s.add('rock',(0,0,0),0,None,round(r.uniform(*sc),2),on=(t0,99),path=lambda t,v=v,a=a,o=o:(c[0]+o[0]+v[0]*max(0,t-t0),c[1]+o[1]+v[1]*max(0,t-t0)-4*max(0,t-t0)**2,c[2]+o[2]+v[2]*max(0,t-t0),a+400*t))
S={}
def shot(n,T,cam,mode=lambda t:0,hold=2): s=Shot(n,T,W); s.cam=cam; s.mode=mode; s.hold=hold; s.look=FIGHT; S[n]=s; return s
def still(x,y,z,w=0): return lambda t:(x,y,z,w)
# f1: the cat becomes the other cat
s=shot('f1',1.5,shake(CAM((0,[3.3,10.7,1.9],[.3,11.0,0],54),(.25,[2.9,10.8,1.55],[.3,11.05,0],56,'out'),(1.5,[2.2,11.0,1.15],[.4,11.15,0],60,'io')),.05,lambda t:.3 if t<.2 else 1.6 if t<.9 else .7),lambda t:2 if t<.066 else 1 if t<.13 else 2 if t<.19 else 0)
s.add('mark',(0,0,0),0,None,1,path=still(-.2,11.2,0)); s.add('cat',(0,10,0),0,clip(1.5,[(0,low),(.2,add(low,neck=-10)),(.32,roar,'out'),(1.0,add(roar,neck=6,jaw=-6)),(1.5,add(roar,neck=4,jaw=-2))],dict(chest=([1.2,0,1.5],9),head=([1,1.5,1.5],13),tail=([0,6,5],3))))
rocks(s,(-1.5,10,-1.3),.25,10,1.3,3,4,(.2,.6))
# f2: and the wasp the other wasp
face=dict(body=[0,0,16],head=[0,0,-34],legs=[0,0,-48])
s=shot('f2',1.5,shake(CAM((0,[-2.6,9.7,1.9],[1.3,11.3,.1],64),(.35,[-1.7,9.8,1.5],[1.2,11.6,0],64,'out'),(1.5,[-1.2,9.9,1.2],[1.1,11.7,0],68)),.06,lambda t:1.4 if .3<t<.9 else .5))
s.add('mark',(0,0,0),0,None,1,path=still(3.2,11.9,-.4)); s.add('wasp',(0,0,0),0,W_(1.5,[(0,P(hov,body=[0,0,-20])),(.22,P(hov,body=[0,0,-26],head=[0,0,-20])),(.38,face,'out'),(1.0,add(face,body=5,head=-7,legs=8)),(1.5,add(face,body=2,legs=-4))]),1.55,path=seg((0,[2.6,11.6,-.5,195]),(.38,[1.7,10.3,-.2,190],'out'),(1.5,[1.35,10.15,-.1,190])))
# f3: they fly at each other
cx=seg((0,[-6.5,10,0,0]),(.22,[-6.2,10,0,0]),(.72,[-.75,10.75,0,0],'inn'),(.86,[-.45,10.85,0,0]),(1.2,[1.8,11.0,.4,10],'out'))
wx=seg((0,[7.2,11.6,-.3,180]),(.72,[1.6,10.3,-.2,185],'inn'),(.86,[1.75,10.35,-.2,190]),(1.2,[4.6,12.0,-1.0,215],'out'))
HIT=lambda a:(lambda t:0 if t<a else 2 if t<a+.05 else 1 if t<a+.1 else 2 if t<a+.14 else 0)
s=shot('f3',1.2,shake(lambda t:([max(cx(t)[0]+1.6,-9) if t<.72 else .85+.5*(t-.72),10.3,4.1+1.0*min(max(0,t-.3)/.35,1)-.3*max(0,t-.72)],[cx(t)[0]+.9 if t<.72 else .6+1.6*(t-.72),(10.75+.8*min(max(0,t-.2)/.3,1))+(3.0*(t-.86) if t>.86 else 0),0],66 if t<.86 else 66+30*(t-.86)),.12,lambda t:1 if t>.72 else .25),HIT(.72),1)
s.add('mark',(0,0,0),0,None,1,path=still(.75,11.4,-.1)); s.add('cat',(0,0,0),0,clip(1.2,[(0,coil),(.22,add(coil,at=[-.12,-.05,0])),(.34,leap,'out'),(.5,leap),(.63,windL),(.72,stL,'snap'),(.86,stL),(1.2,add(stL,hips=30,arm_l=-60))]),path=cx)
s.add('wasp',(0,0,0),0,W_(1.2,[(0,hov),(.4,div),(.72,hurt,'snap'),(1.2,limp)]),1.15,path=wx); s.add('slash',(0,0,0),0,None,1.15,on=(.7,.93),path=still(.55,9.75,.1,8)); rocks(s,(.8,11.2,-1.2),.74,9,6,5,3,(.3,1.0))
# f4: stings, and a cat that is not there
s=shot('f4',1.5,shake(lambda t:([3.9*math.cos(1.9-t*.75),10.3+.4*t,4.5*math.sin(1.9-t*.75)],[.25,12.0,0],76),.08,lambda t:1.6 if any(0<=t-q<.12 for q in (.28,.68,1.1)) else .3),hold=1)
s.add('mark',(0,0,0),0,None,1,path=still(0,11.3,-1))
s.add('cat',(0,0,0),0,clip(1.5,[(0,leap),(.14,ball,'out'),(.4,ball),(.52,P(low,hips=10)),(.6,ball,'out'),(.92,leap,'out'),(1.0,wind),(1.1,st,'snap'),(1.5,add(st,hips=14))]),path=lambda t:(-1.15+(.35*math.sin(t*5)) ,10.55+(1.9*math.sin(min(1,t/.5)*3.14) if t<.5 else 1.7*math.sin((t-.5)/.45*3.14) if t<.95 else .5*(t-.95)),.0+.9*math.sin(t*4.2),0))
s.add('wasp',(0,0,0),0,W_(1.5,[(0,hov),(.16,scr),(.28,sting,'snap'),(.4,sting),(.54,scr),(.68,sting,'snap'),(.8,sting),(.96,hov),(1.1,hurt,'snap'),(1.5,limp)]),1.15,path=seg((0,[2.4,10.7,0,180]),(.28,[.7,10.5,.1,180],'inn'),(.5,[2.0,10.8,-.2,185],'out'),(.68,[.6,10.6,.3,175],'inn'),(.98,[1.6,10.6,0,180],'out'),(1.1,[1.5,10.5,0,185]),(1.5,[2.9,11.4,-.3,205],'out')))
s.add('slash',(0,0,0),0,None,1,on=(1.08,1.24),path=still(-.1,10.1,.4,0)); s.mode=HIT(1.1)
# f5: claws, faster than anyone can look
B=(.10,.24,.38,.52,.64,.76,.86,.96); ks=[(0,wind)]; sk=[(0,hov)]
for i,b in enumerate(B): p=st if i%2==0 else flip(st); ks+=[(b,p,'snap'),(b+.05,p)]; sk+=[(b,[hurt,scr,limp,hurt][i%4],'snap')]
s=shot('f5',1.2,shake(CAM((0,[-2.6,12.1,3.0],[.55,11.35,0],64),(1.2,[-1.1,10.1,3.9],[.75,11.6,0],64)),.13,lambda t:1),lambda t:next(((2 if i%2 else 1) for i,b in enumerate(B) if 0<=t-b<.034),0),1)
s.add('mark',(0,0,0),0,None,1,path=still(1.2,11.5,0)); s.add('cat',(0,0,0),0,clip(1.2,ks+[(1.2,add(st,hips=20))]),path=lambda t:(-.55+.3*t,10.3+.35*math.sin(t*3),.12*math.sin(t*22),0)); s.add('wasp',(0,0,0),0,W_(1.2,sk+[(1.2,limp)],a=10),1.15,path=lambda t:(1.5+.75*t+.12*math.sin(t*40),10.4+.4*t,-.1+.14*math.sin(t*33),185+12*math.sin(t*30)))
for i,b in enumerate(B): s.add('slash',(0,0,0),0,None,.95,on=(b-.01,b+.1),path=still(.25+.3*b,(10.1 if i%2==0 else 10.35),.35-.7*(i%2),(8 if i%2==0 else 172)))
rocks(s,(1.4,11.3,-1.4),.1,8,5,9,3,(.3,.9))
# f6: thrown back, claws in the ground
gx=seg((0,[2.4,11.2,0,0]),(.26,[.6,10,0,0],'inn'),(.95,[-1.7,10,0,0],'out'))
s=shot('f6',.95,shake(lambda t:([gx(t)[0]+1.5,10.2,3.0-.5*t],[gx(t)[0]+.35,gx(t)[1]+.95-.2*t,0],60),.09,lambda t:1.5 if .24<t<.4 else .3)); s.add('mark',(0,0,0),0,None,1,path=still(3.4,11.4,-1)); s.add('cat',(0,0,0),0,clip(.95,[(0,ball),(.18,P(leap,hips=-10)),(.28,land,'snap'),(.95,add(land,at=[0,.06,0],neck=6))]),path=gx); rocks(s,(.4,10,-.6),.26,9,3,11,3.4,(.2,.7))
# f7: a breath in
s=shot('f7',1.2,shake(CAM((0,[3.15,10.8,1.05],[.62,10.92,.05],42),(1.2,[2.8,10.85,.85],[.66,10.98,.05],36)),.03,lambda t:t*1.4)); s.add('mark',(0,0,0),0,None,1,path=still(.3,10.9,-.1)); s.add('cat',(0,10,0),0,clip(1.2,[(0,P(low,jaw=-2)),(.9,add(P(low,jaw=0),neck=-6,head=6)),(1.2,add(P(low,jaw=-10),neck=-8,head=8))],dict(head=([.6,.6,.6],14))))
for i in range(7): s.add('rock',(0,0,0),0,None,.25+.1*(i%3),path=lambda t,i=i:(-.2+.35*math.cos(i*2.4)*2,10.0+.5*(i%3)+t*(1.0+.2*i),-.9+.5*math.sin(i*1.7),i*50+90*t))
# f8: the one that counts
def m8(t): return 0 if t<.26 else [2,1,2,2,1,1,2,1][int((t-.26)/.0667)] if t<.26+.53 else 0
s=shot('f8',1.7,shake(CAM((0,[1.9,9.9,4.5],[.65,11.05,-.1],64),(.26,[2.35,9.9,3.75],[1.38,11.15,-.1],66,'inn'),(.79,[2.45,9.85,3.5],[1.35,11.2,-.1],64),(2.0,[.9,9.8,5.4],[3.7,11.7,-1],72,'out')),.16,lambda t:0.2 if t<.26 else 1.2 if t<1.2 else .5),m8,1)
s.add('mark',(0,0,0),0,None,1,path=seg((0,[1.6,11.2,0,0]),(.79,[1.6,11.2,0,0]),(2.0,[5.5,12.4,-3,0],'out'))); s.add('cat',(0,0,0),0,clip(2.0,[(0,windL),(.18,add(windL,hips=6,chest=[0,-8,0])),(.27,stL,'snap'),(.79,add(stL,hips=-3)),(1.1,add(stL,hips=14,arm_l=-40)),(2.0,add(stL,hips=10,arm_l=-56,arm_r=10))]),path=seg((0,[-1.5,10,0,0]),(.27,[0,10,0,0],'inn'),(.79,[.08,10,0,0]),(2,[.3,10.25,0,0],'out')))
s.add('wasp',(0,0,0),0,W_(2,[(0,scr),(.27,hurt,'snap'),(.79,add(hurt,body=10)),(1.1,limp),(2.0,add(limp,body=[0,0,-420]))],a=8),1,path=seg((0,[2.7,10.5,-.9,205]),(.79,[2.95,10.55,-.95,207]),(2.0,[17,14.5,-9,260],'out'))); s.add('slash',(0,0,0),0,None,1.3,on=(.25,.95),path=still(1.15,9.75,.1,8)); rocks(s,(2.2,11,-1.6),.3,16,5,21,4,(.4,1.5))

def touch(n,times,deep=.10):
    """move the wasp so that the claw really lands on it at every blow; kept in touch.json"""
    F=WORK+'/touch.json'; T=json.load(open(F)) if os.path.exists(F) else {}
    s=S[n]; wi=[c for c in s.cast if c[0]=='wasp'][0][-1]-1; old=s.paths[wi]
    if n not in T:
        import check; from fk import gap; D=[]
        for t in times:
            A=check.actors(s,t+.001,WORK+'/fd'); c=[a for a in A if a[0]=='cat'][0]; w=[a for a in A if a[0]=='wasp'][0]; b=np.isin(w[1].main,['body','head']); best=min((gap(c[3][c[1].main==h],w[3][b]) for h in ('hand_r','hand_l')),key=lambda g:-g[1][0])
            v=best[1]-best[2]; v=v*(1+deep/max(1e-3,np.linalg.norm(v))); D.append([t,*[round(float(x),3) for x in v]]); print(n,t,'moved',D[-1][1:])
        if n=='f4': D=[[0,0,0,0],[.82,0,0,0]]+D
        T[n]=D; json.dump(T,open(F,'w'))
    D=T[n]
    def path(t):
        p=list(old(t)); d=[float(np.interp(t,[k[0] for k in D],[k[a] for k in D])) for a in (1,2,3)]; return [p[0]+d[0],p[1]+d[1],p[2]+d[2],*p[3:]]
    s.paths[wi]=path
import os,numpy as np
if 'check' not in sys.modules or True:
    for _n,_t in (('f3',(.72,.86)),('f4',(1.1,)),('f5',B),('f8',(.27,.79))): touch(_n,_t)
if __name__=='__main__':
    n,w=sys.argv[1:3]; import os,shutil
    P1=f'{WORK}/fp{w}'
    if not os.path.exists(P1): shutil.copytree(W,P1,ignore=shutil.ignore_patterns('.voxel'))
    s=S[n]; s.proj=P1
    if len(sys.argv)>3: fr=[(i,float(t)) for i,t in enumerate(sys.argv[3].split(','))]; out=f'{WORK}/o_{n}'; size=(480,270)
    else: N=int(round(s.T*30)); fr=[(i,i/30) for i in range(0,N,dict(f3=1,f5=1).get(n,2))]; out=f'{WORK}/film/{n}'; size=(1280,720)
    render(s,fr,out,size,FIGHT)
