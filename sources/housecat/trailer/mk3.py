from poses import *
MAT=.117; BX=46.4; CZ=19.75; out={}
# the cat, standing on the mat, front paws behind the bowl; then its mouth in it
CX=BX-.63-.62; C=CAT.place((CX,MAT,CZ),0,1); st=K('cat','idle',0)
def paws(q,fx,bx): 
    r=[]
    for s,z in (('r',.13),('l',-.13)):
        r+=[*(C.tip(q,'hand_'+s,(.06,-.105,0))-[fx-.12,MAT,CZ+z]),*(C.tip(q,'foot_'+s,(.08,-.25,0))-[bx,MAT,CZ+z*1.1])]
    return r
flat=lambda q:[(sum(q[j][2] if j in q else 0 for j in ('hips','spine','chest','arm_r','elbow_r','hand_r')))*.002,(sum(q[j][2] if j in q else 0 for j in ('hips','leg_r','knee_r','foot_r')))*.002]
V=[('at',(0,1)),('hips',(2,)),('spine',(2,)),('chest',(2,)),('neck',(2,)),('head',(2,))]+[(j+s,(2,)) for j in ('arm','elbow','hand','leg','knee','foot') for s in ('_r','_l')]
FX=BX-.60; HB=C.tip(st,'foot_r',(.08,-.25,0))[0]
up=solve(C,P(st,neck=[0,0,8],head=[0,0,4]),V,lambda q:paws(q,FX,HB)+flat(q)); up['neck'][2]+=14; up['head'][2]+=6
def eating(y): return solve(C,P(K('cat','eat',1)),V,lambda q:paws(q,FX,HB)+flat(q)+[*(C.tip(q,'head',MOUTH)-[BX-.17,y,CZ])])
e1,e2=eating(MAT+.24),eating(MAT+.33); out.update(up=up,e1=e1,e2=e2)
print('mouth',C.tip(e1,'head',MOUTH),'paws',C.tip(e1,'hand_r',(.155,-.066,0)),low(CAT,e1,'hand_r'),low(CAT,e1,'foot_r'))
json.dump(out,open('h3cat.json','w'))
