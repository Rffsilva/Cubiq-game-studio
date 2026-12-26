"""poses.py: home poses that touch what they should: the floor, a bowl, a mug. Worked out once and kept in poses.json"""
import json,os; from fk import *; from act import P,K
def add(p,**k): return P(p,**{j:[x+y for x,y in zip(p.get(j,[0,0,0]),v if isinstance(v,(list,tuple)) else [0,0,v])] for j,v in k.items()})
CAT=Body(WORK+'/tr','cat'); HIM=Body(WORK+'/tr','him')
def low(b,q,part): b.place((0,0,0),0,1); return b.pose(q,only=[part])[:,1].min()
def feet(b,q,parts,y=0):
    """turn one joint of each limb until the paw is on the floor"""
    from scipy.optimize import brentq
    for p,j,a,lo,hi in parts:
        f=lambda v:low(b,P(q,**{j:[*q.get(j,[0,0,0])[:a],v,*q.get(j,[0,0,0])[a+1:]]}),p)-y
        try: v=brentq(f,lo,hi,xtol=.05); q=P(q,**{j:[*q.get(j,[0,0,0])[:a],v,*q.get(j,[0,0,0])[a+1:]]})
        except ValueError: print('no floor for',p,round(f(lo),2),round(f(hi),2))
    return q
def solve(body,q,var,res,soft=.004,lim=70):
    """var: joints with axes, 'at' too; res(pose) -> list of misses in metres; stays near the first pose"""
    from scipy.optimize import least_squares
    ix=[(j,a) for j,ax in var for a in ax]; k=np.array([.01 if j=='at' else 1. for j,a in ix]); x0=np.array([q.get(j,[0,0,0])[a] for j,a in ix],float)/k
    def mk(x): r={j:list(v) for j,v in q.items()}; [r.setdefault(j,[0,0,0]).__setitem__(a,float(v)) for (j,a),v in zip(ix,x*k)]; return r
    s=least_squares(lambda x:np.concatenate([np.ravel(res(mk(x)))*10,(x-x0)*soft]),x0,bounds=(x0-lim,x0+lim)); r=mk(s.x); e=np.abs(np.ravel(res(r))).max()
    if e>.03: print('   miss',round(float(e),3))
    return r
PAWF=(.155,-.1,0); PAWB=(.06,-.11,0); MOUTH=(.46,.08,0)
