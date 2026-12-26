from poses import *
T0=1.80; CX,CZ=8.43,26.1; MZ=25.96; C=CAT.place((CX,T0,CZ),180,1); sit=K('cat','sit',2.2); CAM=np.array([6.7,2.75,22.7])
sit['at'][1]-=min(low(CAT,sit,w) for w in ('hand_l','hand_r')); C.place((CX,T0,CZ),180,1)
L0=C.tip(sit,'hand_l',(.055,-.1,0)); W=lambda q:C.tip(q,'hand_l',(.055,-.1,0))-L0
def look(q,at,w=1):
    at=np.array(at,float)
    def f(r):
        R,o=C.fk(r)['head']; o=C.R@o+C.at; v=C.R@R; d=(at-o)/np.linalg.norm(at-o); return [*(v[:,0]-d)*.3,(v[1,2])*.3]
    return solve(C,q,[('neck',(1,2)),('head',(0,1,2))],f,soft=.0015)
def paw(x,y,q=sit,lean=False):
    V=[('arm_r',(0,2)),('elbow_r',(2,)),('hand_r',(2,))]+([('spine',(2,)),('chest',(2,)),('hips',(2,)),('arm_l',(2,)),('elbow_l',(2,))] if lean else [])
    s=P(q,arm_r=[0,0,-10],elbow_r=[0,0,40],hand_r=[0,0,0])
    ang=lambda r:sum(r.get(j,[0,0,0])[2] for j in ('hips','spine','chest','arm_r','elbow_r','hand_r'))
    return solve(C,s,V,lambda r:[*(C.tip(r,'hand_r',(.158,-.066,0))-[x,T0+y,MZ]),*(W(r) if lean else [0]),(ang(r)-8)*.002],lim=120)
R=.178; X=[7.75,7.53,7.30,7.03]; out={}
ready=paw(X[0]+R+.12,.34); out['sit']=look(sit,[7.3,2.0,25.9]); out['up']=look(ready,[X[0],1.9,MZ])
for i in range(3):
    lean=i>0; out[f'c{i}']=look(paw(X[i]+R,.24,lean=lean),[X[i]-.1,1.9,MZ]); out[f'p{i}']=look(paw(X[i+1]+R,.22,lean=lean),[X[i+1]-.1,1.9,MZ]); out[f'b{i}']=paw(X[i+1]+R+.14,.36,lean=lean)
    out[f'k{i}']=look(out[f'b{i}'],CAM); out[f'b{i}']=look(out[f'b{i}'],[X[i+1]-.1,1.9,MZ])
out['down']=look(sit,[6.6,.2,25.9]); out['cam']=look(sit,CAM)
for i in range(3): print(i,C.tip(out[f'p{i}'],'hand_r',(.158,-.066,0)).round(3),X[i+1]+R,W(out[f'p{i}']).round(3))
json.dump(dict(out,X=X,MZ=MZ,at=[CX,T0,CZ],R=R),open('h4cat.json','w'))
