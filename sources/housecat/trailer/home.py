"""home.py SHOT WORKER [t1,t2..]: the shots at home, in the storybook look"""
import sys; from act import *
def add(p,**k): return P(p,**{j:[x+y for x,y in zip(p.get(j,[0,0,0]),v if isinstance(v,(list,tuple)) else [0,0,v])] for j,v in k.items()})
curl=K('cat','curl'); sit=K('cat','sit',2.2); eat=K('cat','eat',1); loaf=K('cat','loaf'); idle=K('cat','idle')
S={}
def shot(n,T,cam,hold=4,look=None):
    s=Shot(n,T,None); s.home=True; s.cam=cam if callable(cam) else (lambda t:cam); s.hold=hold; s.look=dict(HOME,**(look or {})); S[n]=s; return s
BED=(22.5,.375,28.05); FLOOR=(24.2,.02,33.2); FY=-20; J=lambda f:json.load(open(f'{WORK}/{f}.json'))
from poses import low,HIM
nap=P({},neck=[0,-10,-34],head=[0,-6,6]); br=P(nap,hips=[0,0,1.2],neck=[0,-10,-36])
def onfoot(clip,rate=1):
    """how high he has to stand for his lowest foot to touch the floor, all through a clip"""
    T=[low(HIM,K('him',clip,i/30%act_L(clip)),'toe_l') for i in range(0)]
    def f(t): q=K('him',clip,t*rate%act_L(clip)); return -4*min(low(HIM,q,w) for w in ('toe_l','toe_r','foot_l','foot_r'))
    return f
import act; act_L=lambda c:act._L('him',c); GY=onfoot('walk')
s=shot('h1',3.2,([26.6,4.6,36.4],[14.5,2.1,24.5],62)); s.add('rest_shut',BED,52,clip(3.2,[(0,nap),(1.6,br),(3.2,nap)]))
s.add('him',(0,0,0),0,'walk',4,path=lambda t:(17.0-t*1.35,GY(t),21.35,180))
s=shot('h2',2.8,([25.6,1.75,30.3],[23.2,1.05,28.6],46)); up=P({},neck=[0,-6,-4],head=[0,-4,2]); up2=add(up,ear_l=[0,0,-22])
C=clip(2.8,[(0,nap),(.6,br),(1.0,nap),(1.05,nap),(1.6,up),(2.1,up),(2.2,up2),(2.35,up),(2.8,up)])
s.add('rest_shut',BED,52,C,on=(0,1.05)).add('rest',BED,52,C,on=(1.05,9))
c3=J('h3cat'); h3=J('h3him'); BX,CZ,MAT=46.4,19.75,.117
def BOWL(t): u=max(0,min(1,(t-.25)/.6)); return (BX+.38*(1-u*u*(3-2*u)),MAT,CZ,0)
s=shot('h3',3.2,([46.6,3.1,28.6],[47.5,2.2,19.8],52)); mixp=lambda a,b,u:{k:[x+(y-x)*u for x,y in zip(a.get(k,[0,0,0]),b.get(k,[0,0,0]))] for k in {*a,*b}}
def h3k(t):
    if t<=.85: u=max(0,min(1,(t-.25)/.6)); return mixp(h3['a'],h3['b'],u*u*(3-2*u))
    u=max(0,min(1,(t-.95)/.35)); 
    if u<1: return mixp(h3['b'],h3['mid'],u*u*(3-2*u))
    u=max(0,min(1,(t-1.3)/.5)); return mixp(h3['mid'],h3['r'],u*u*(3-2*u))
s.add('him',h3['at'],180,clip(3.2,[(i/30,h3k(i/30),'lin') for i in range(97)]),4)
s.add('cat',(BX-1.25,MAT,CZ),0,clip(3.2,[(0,add(c3['up'],neck=[0,-12,8],head=[0,-14,0])),(.5,add(c3['up'],neck=[0,-12,0],head=[0,-14,0])),(1.0,add(c3['up'],neck=[0,-6,-6])),(1.45,c3['e2'],'io'),(1.75,c3['e1']),(2.0,c3['e2']),(2.25,c3['e1']),(2.5,c3['e2']),(2.75,c3['e1']),(3.0,c3['e2']),(3.2,c3['e1'])]))
s.add('bowl',(0,0,0),0,None,.75,path=BOWL)
q4=J('h4cat'); X4=q4['X']; ez=lambda t,a,b:(lambda u:u*u*(3-2*u))(max(0,min(1,(t-a)/(b-a))))
PUSH=((.55,.80),(1.55,1.80),(2.45,2.60)); OFF=2.60
def MX(t): return X4[0]+sum((X4[i+1]-X4[i])*ez(t,*PUSH[i]) for i in range(3))
def MUG(t): u=max(0,t-OFF); return (MX(t)-1.7*min(u,.42),max(.17,1.80-11*u*u),q4['MZ'],180)
s=shot('h4',4.0,([6.6,2.95,22.3],[8.0,2.62,26.0],52),2)
def h4k(t):
    # while the paw is on the mug it goes exactly as far as the mug
    for i,(a,b) in enumerate(PUSH):
        if a<=t<=b: return mixp(q4[f'c{i}'],q4[f'p{i}'],ez(t,a,b))
    KS=[(0,'sit'),(.15,'sit'),(.4,'up'),(.55,'c0'),(.80,'p0'),(.95,'b0'),(1.15,'k0'),(1.35,'k0'),(1.5,'b0'),(1.55,'c1'),(1.80,'p1'),(1.95,'b1'),(2.1,'k1'),(2.32,'k1'),(2.4,'b1'),(2.45,'c2'),(2.60,'p2'),(2.8,'b2'),(3.05,'down'),(3.45,'down'),(3.7,'cam'),(9,'cam')]
    for (a,p),(b,q) in zip(KS,KS[1:]):
        if a<=t<b: return mixp(q4[p],q4[q],ez(t,a,b))
s.add('cat',q4['at'],180,clip(4,[(i/30,h4k(i/30),'lin') for i in range(121)]))
s.add('mug',(0,0,0),0,clip(4,[(i/30,dict(main=[0,0,-min(118,560*max(0,i/30-OFF))]),'lin') for i in range(121)]),1,path=MUG)
q5=J('h5'); s=shot('h5',3.2,([5.0,4.5,25.4],[13.6,3.95,26.8],46),3,dict(exposure=1.25,warmth=.35,ambient=1.9))
def h5k(t):
    t=t%1.6; KS=[(0,'a'),(.45,'b'),(.95,'c'),(1.25,'d'),(1.6,'a')]
    for (a,p),(b,q) in zip(KS,KS[1:]):
        if a<=t<b: return mixp(q5[p],q5[q],(t-a)/(b-a))
s.add('him',q5['at'],180,clip(3.2,[(i/30,h5k(i/30),'lin') for i in range(97)]),4)
n5=q5['nap']; s.add('rest_shut',q5['cat'],q5['cy'],clip(3.2,[(0,n5),(.8,add(n5,neck=3,head=[4,0,2])),(1.6,n5),(2.4,add(n5,neck=3,head=[4,0,2])),(3.2,n5)]))
WP=lambda t:(28.4-1.1*t+.25*math.sin(t*9),2.9-.25*t+.22*math.sin(t*13),32.0+.3*math.cos(t*7),165)
s=shot('h6',2.0,([28.4,1.5,36.6],[25.1,1.9,31.6],58),2); w=K('cat','sit',2.2); s.add('cat',FLOOR,FY,clip(2,[(0,P(w,neck=[0,0,w['neck'][2]])),(.5,add(w,neck=[0,-4,14])),(1.2,add(w,neck=[0,-8,16])),(2,add(w,neck=[0,-6,10]))])); s.add('wasp',(0,0,0),0,clip(2.2,[(i/15,dict(body=[0,0,[4,-3][i%2]],wing_r=[[-62,-14][i%2],0,0],wing_l=[[62,14][i%2],0,0]),'lin') for i in range(33)]),1,path=WP)
s=shot('h7',1.6,([27.0,2.0,32.2],[24.9,1.62,32.95],36),6); s.add('cat',FLOOR,FY,clip(1.6,[(0,w),(1.0,w),(1.05,add(w,ear_l=[0,0,-26],ear_r=[0,0,-26],head=[0,0,-8])),(1.6,add(w,ear_l=[0,0,-30],ear_r=[0,0,-30],head=[0,0,-10]))]))
s=shot('h8',4.0,([27.6,1.5,36.8],[24.6,1.2,32.5],55),4); q8=J('h8'); w=q8['w']; g,g2=q8['a'],q8['b']
C8=clip(4,[(0,w),(1.1,w),(1.4,add(w,neck=[0,0,-18])),(1.85,add(w,neck=[0,0,-18])),(2.3,g),(2.6,g2),(2.85,g),(3.15,g2),(3.4,g),(3.7,g2),(4,g)]); s.add('cat',FLOOR,FY,C8,on=(0,2.2)).add('cat_shut',FLOOR,FY,C8,on=(2.2,9))
s.add('wasp',(23.6,3,29.4),200,clip(4,[(0,dict(body=[0,0,0],wing_r=[0,0,0],wing_l=[0,0,0])),(.35,dict(body=[20,0,20],wing_r=[-30,0,0],wing_l=[30,0,0])),(.98,dict(body=[178,0,8],wing_r=[-20,0,0],wing_l=[20,0,0]),'lin'),(1.15,dict(body=[172,0,2],wing_r=[-20,0,0],wing_l=[20,0,0])),(4,dict(body=[172,0,2],wing_r=[-20,0,0],wing_l=[20,0,0]))]),1,path=lambda t:(26.1,max(.22,3.6-9*max(0,t-.35)**2),33.2,165) )
ROOM=dict.fromkeys(S,(-1,31,17,41)); ROOM['h3']=(26,57,17,41)
if __name__=='__main__':
    n,w=sys.argv[1:3]; import os,shutil
    P1=f'{WORK}/hp{w}'
    if not os.path.exists(P1): shutil.copytree(WORK+'/tr',P1)
    s=S[n]; s.proj=P1
    if len(sys.argv)>3: fr=[(i,float(t)) for i,t in enumerate(sys.argv[3].split(','))]; out=f'{WORK}/o_{n}'; size=(640,360)
    else: fr=[f for f in frames(s,dict(h1=3,h2=3).get(n,2)) if n!='h5' or f[0]<48]; out=f'{WORK}/film/{n}'; size=(1280,720)
    render(s,fr,out,size,s.look,ROOM[n])
