"""touch.py: the moments where somebody touches something, as they were filmed for the trailer, into touch.json (build.py saves them
in the game). Needs the trailer's $WORK, like reel.py: `cd $WORK && python3 .../fight/touch.py`"""
import sys,json; import os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H+'/../trailer')
import home; from home import *
def by(shot,rig,k=0): return [c for r,n,c in S[shot].clips if r==rig][k]
def cut(c,a,b,loop): i,j=round(a*30),round(b*30); return dict(length=(j-i)/30,looping=loop,tracks={t:[dict(k,t=round(k['t']-i/30,4)) for k in tr[i:j+1]] for t,tr in c['tracks'].items()})
n5=q5['nap']
def loopk(T,keys): c=clip(T,keys); c['looping']=True; return c
OUT={'him':{'feed':cut(by('h3','him'),0,3.2,False),'stroke':cut(by('h5','him'),0,1.6,True)},
 'cat':{'dinner':cut(by('h3','cat'),1.75,2.75,True),'look_up':cut(by('h3','cat'),0,1.45,False),
        'wash':cut(by('h8','cat'),2.3,3.4,True),
        },
 'rest':{'nap':loopk(3.2,[(0,nap),(1.6,br),(3.2,nap)]),
        'rest':loopk(3.2,[(0,up),(1.6,up2),(1.75,up),(3.2,up)]),
        'cuddle':loopk(1.6*2,[(0,n5),(.8,add(n5,neck=3,head=[4,0,2])),(1.6,n5),(2.4,add(n5,neck=3,head=[4,0,2])),(3.2,n5)])},
 'wasp':{'dead':loopk(1,[(0,dict(body=[172,0,2],wing_r=[-20,0,0],wing_l=[20,0,0])),(1,dict(body=[172,0,2],wing_r=[-20,0,0],wing_l=[20,0,0]))])}}
json.dump(OUT,open(H+'/touch.json','w'))
