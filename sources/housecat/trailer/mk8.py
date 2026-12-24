from poses import *
C=CAT.place((0,0,0),0,1); w=K('cat','sit',2.2); w['at'][1]-=min(low(CAT,w,x) for x in ('hand_l','hand_r')); C.place((0,0,0),0,1)
def lick(n,h,up):
    q=add(w,neck=[0,-8,n],head=[0,-10,h]); m=C.tip(q,'head',(.50,.05,0)); r=solve(C,P(q,arm_r=[0,0,10],elbow_r=[0,0,60],hand_r=[0,0,10]),[('arm_r',(0,1,2)),('elbow_r',(2,)),('hand_r',(2,))],lambda r:[*(C.tip(r,'hand_r',(.10,-.02+up,0))-m)],lim=110)
    A,N=C.pose(r,True); hd=np.isin(C.main,['head','eyeball_r','eyeball_l']); pw=np.isin(C.main,['hand_r','elbow_r']); print('paw in head',into(A[pw],A[hd],N[hd],.4).max().round(3),'gap',round(gap(A[pw],A[hd])[0],3)); return r
json.dump(dict(w=w,a=lick(-14,-14,0),b=lick(-10,-6,-.05)),open('h8.json','w'))
