from poses import *
H=HIM; at=[13.0,0,27.75]; SEAT=1.84; pl=lambda:H.place(at,180,4)
q=K('him','sit',1); q['at']=[0,0,0]; pl(); 
def bottom(q): b=low(H,q,'hips')*4; pl(); return b
q['at'][1]=(SEAT-.05-bottom(q))/4
for a in 'lr': q['leg_'+a][2]-=17
q=feet(H,q,[('toe_'+a,'knee_'+a,2,-100,-45) for a in 'lr']); pl()
for a in 'lr': q['foot_'+a][2]=-(q['hips'][2]+q['leg_'+a][2]+q['knee_'+a][2])
q=feet(H,q,[('toe_'+a,'knee_'+a,2,-105,-45) for a in 'lr']); pl(); print('low',[ (w,round(low(H,q,w)*4,2)) for w in ('hips','leg_l','toe_l','foot_l')]); pl()
C=Body(WORK+'/tr','rest_shut'); cat_at=[13.9,1.90,25.62]; CY=-90; C.place(cat_at,CY,1); nap=P({},neck=[0,22,-30],head=[0,18,6])
S,N=C.pose(nap,True,['hips'])
def top(x,z): m=(abs(S[:,0]-x)<.12)&(abs(S[:,2]-z)<.1); return S[m][:,1].max()
PZ=-.03
def pet(x,z,lift=0):
    y=top(x,z)+lift+.03
    return solve(H,P(q,arm_r=[-40,-20,-10],elbow_r=[0,0,30],hand_r=[0,0,0]),[('arm_r',(0,1,2)),('elbow_r',(0,1,2)),('hand_r',(0,2))],lambda r:[*(H.tip(r,'hand_r',(0,-.07,PZ))-[x,y,z]),*np.array(H.tip(r,'hand_r',(0,-.14,PZ*.8))-[x-.05,y+.0,z-.29])*.6],soft=.002,lim=130)
def look(q,at): return P(q,neck=[0,-16,-12],head=[0,-20,-10])
out={n:look(p,[13.6,2.3,26.3]) for n,p in dict(a=pet(13.85,25.6),b=pet(13.85,25.78),c=pet(13.85,25.98),d=pet(13.85,25.78,.22)).items()}
json.dump(dict(out,at=at,cat=cat_at,cy=CY,nap=nap),open('h5.json','w'))
for n in 'abcd': print(n,H.tip(out[n],'hand_r',(0,-.07,PZ)).round(2),{k:[round(x) for x in out[n][k]] for k in ('arm_r','elbow_r','hand_r','neck','head')})

for n in 'abcd':
    A,AN=H.pose(out[n],True); C.place(cat_at,CY,1); B,BN=C.pose(nap,True); 
    for w in ('hand_r','elbow_r'): d=into(A[H.main==w],B,BN,.6); print(n,w,'in cat',d.max().round(3),'gap',round(gap(A[H.main==w],B)[0],3))
