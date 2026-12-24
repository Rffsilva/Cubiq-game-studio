"""home.py SHOT WORKER [t1,t2..]: the shots at home, in the storybook look"""
import sys; from act import *
def add(p,**k): return P(p,**{j:[x+y for x,y in zip(p.get(j,[0,0,0]),v if isinstance(v,(list,tuple)) else [0,0,v])] for j,v in k.items()})
curl=K('cat','curl'); sit=K('cat','sit',2.2); eat=K('cat','eat',1); loaf=K('cat','loaf'); idle=K('cat','idle')
S={}
def shot(n,T,cam,hold=4,look=None):
    s=Shot(n,T,None); s.home=True; s.cam=cam if callable(cam) else (lambda t:cam); s.hold=hold; s.look=dict(HOME,**(look or {})); S[n]=s; return s
BED=(22.6,.4,28.1); FLOOR=(24.2,.02,33.2); FY=-20
nap=P(loaf,neck=[0,-10,-46],head=[8,-6,20],spine=[0,-10,-4],chest=[0,-10,-6]); br=add(nap,chest=3,neck=-3)
s=shot('h1',3.2,([26.6,4.6,36.4],[14.5,2.1,24.5],62)); s.add('cat_shut',BED,60,clip(3.2,[(0,nap),(1.6,br),(3.2,nap)]))
s.add('him',(0,0,0),0,'walk',4,path=lambda t:(19.4-t*1.4,.1,22.2-.1*t,180))
s=shot('h2',2.8,([25.6,1.5,30.3],[23.5,1.15,28.9],46)); up=P(loaf,neck=[0,0,-6],head=[0,0,2]); up2=add(up,ear_l=[0,0,-22])
C=clip(2.8,[(0,nap),(.6,br),(1.0,nap),(1.05,nap),(1.6,up),(2.1,up),(2.2,up2),(2.35,up),(2.8,up)])
s.add('cat_shut',BED,60,C,on=(0,1.05)).add('cat',BED,60,C,on=(1.05,9))
BOW=lambda t:.95+.25*t
s=shot('h3',3.2,([46.0,1.9,26.4],[47.8,1.95,20.6],57)); s.add('him',(49.3,.1,20.9),180,clip(3.2,[(i*.1,K('him','bowl',BOW(i*.1)),'lin') for i in range(33)]),4)
s.add('cat',(46.5,.08,20.6),0,clip(3.2,[(0,sit),(1.0,add(sit,neck=[0,0,12],head=[14,0,0])),(1.5,add(sit,neck=[0,0,12],head=[-10,0,0])),(1.9,eat,'out'),(2.3,add(eat,neck=-8)),(2.6,eat),(2.9,add(eat,neck=-8)),(3.2,eat)]))
MUG=lambda t:(7.75-max(0,min(1,(t-.55)/.12))*.22-max(0,min(1,(t-1.35)/.12))*.22-max(0,min(1,(t-2.05)/.1))*.5,1.78 if t<2.12 else max(.1,1.78-22*(t-2.12)**2),26,0)
s=shot('h4',4.0,([5.15,1.75,23.6],[8.0,2.62,26.05],52),3); a=add(sit); r1=P(a,arm_r=[0,0,38],elbow_r=[0,0,20],hand_r=[0,0,-20]); r2=P(a,arm_r=[0,0,60],elbow_r=[0,0,8],hand_r=[0,0,-30]); lk=lambda p:P(p,neck=[0,-18,p['neck'][2]-6],head=[0,-12,p['head'][2]-10])
s.add('cat',(9.1,1.78,26.1),180,clip(4,[(0,a),(.4,r1),(.6,r2,'snap'),(.8,r1),(1.0,lk(r1)),(1.2,lk(r1)),(1.4,lk(P(r2,arm_r=[0,0,66])),'snap'),(1.7,lk(r1)),(2.0,lk(r1)),(2.15,lk(P(r2,arm_r=[0,0,80])),'snap'),(2.5,lk(a)),(4,lk(a))]))
s.add('prop_mug',(7.75,1.78,26),0,None,1,path=MUG)
s=shot('h5',3.2,([6.8,4.5,24.2],[13.2,3.95,27.4],47),4,dict(exposure=1.25,warmth=.35,ambient=1.9)); calm=lambda t:P(K('him','petlap',t%2),arm_r=[14,0,4],elbow_r=[0,0,14],hand_r=[0,0,0]); s.add('him',(13.2,.6,27.5),180,clip(3.2,[(i*.1,calm(i*.1),'lin') for i in range(33)]),4)
s.add('cat_shut',(11.2,2.42,26.75),-90,clip(3.2,[(0,loaf),(.8,add(loaf,neck=4,head=[6,0,2])),(1.6,loaf),(2.4,add(loaf,neck=4,head=[-6,0,2])),(3.2,loaf)]))
WP=lambda t:(28.4-1.1*t+.25*math.sin(t*9),2.9-.25*t+.22*math.sin(t*13),32.0+.3*math.cos(t*7),165)
s=shot('h6',2.0,([28.4,1.5,36.6],[25.1,1.9,31.6],58),2); w=K('cat','sit',2.2); s.add('cat',FLOOR,FY,clip(2,[(0,P(w,neck=[0,0,w['neck'][2]])),(.5,add(w,neck=[0,-4,14])),(1.2,add(w,neck=[0,-8,16])),(2,add(w,neck=[0,-6,10]))])); s.add('wasp',(0,0,0),0,'fly',1,path=WP)
s=shot('h7',1.6,([27.0,2.0,32.2],[24.9,1.62,32.95],36),6); s.add('cat',FLOOR,FY,clip(1.6,[(0,w),(1.0,w),(1.05,add(w,ear_l=[0,0,-26],ear_r=[0,0,-26],head=[0,0,-8])),(1.6,add(w,ear_l=[0,0,-30],ear_r=[0,0,-30],head=[0,0,-10]))]))
s=shot('h8',4.0,([27.6,1.5,36.8],[24.6,1.2,32.5],55),4); g=K('cat','groom',1.0); g2=K('cat','groom',1.4)
s.add('cat',FLOOR,FY,clip(4,[(0,w),(1.1,w),(1.4,add(w,neck=[0,0,-18])),(2.0,add(w,neck=[0,0,-18])),(2.4,g),(2.7,g2),(3.0,g),(3.3,g2),(3.6,g),(4,g2)]))
s.add('wasp',(23.6,3,29.4),200,clip(4,[(0,dict(body=[0,0,0],wing_r=[0,0,0],wing_l=[0,0,0])),(.35,dict(body=[20,0,20],wing_r=[-30,0,0],wing_l=[30,0,0])),(.98,dict(body=[178,0,8],wing_r=[-20,0,0],wing_l=[20,0,0]),'lin'),(1.15,dict(body=[172,0,2],wing_r=[-20,0,0],wing_l=[20,0,0])),(4,dict(body=[172,0,2],wing_r=[-20,0,0],wing_l=[20,0,0]))]),1,path=lambda t:(26.1,max(.22,3.6-9*max(0,t-.35)**2),33.2,165) )
ROOM=dict.fromkeys(S,(-1,31,17,41)); ROOM['h3']=(26,57,17,41)
if __name__=='__main__':
    n,w=sys.argv[1:3]; import os,shutil
    P1=f'{WORK}/hp{w}'
    if not os.path.exists(P1): shutil.copytree(WORK+'/tr',P1)
    s=S[n]; s.proj=P1
    if len(sys.argv)>3: fr=[(i,float(t)) for i,t in enumerate(sys.argv[3].split(','))]; out=f'{WORK}/o_{n}'; size=(640,360)
    else: a,b=1,0; N=int(round(s.T*30)); fr=[(i,i/30) for i in range(0,N,s.hold)]; out=f'{WORK}/film/{n}'; size=(1280,720)
    render(s,fr,out,size,s.look,ROOM[n])
