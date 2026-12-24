from poses import *
from mk3 import BX,CZ,MAT
HX=BX+3.0; HZ=CZ-.35; H=HIM
base=K('him','bowl',.95); base['at']=[a for a in base['at']]
H.place((HX,0,HZ),180,4)
kn=low(HIM,base,'knee_l')*4; H.place((HX,0,HZ),180,4); print('knee',kn)
def kneel(q,th=6):
    """knees and toes on the floor, thighs nearly upright"""
    hz=q['hips'][2]; w=lambda *n:min(low(HIM,qq,x) for x in n)*4
    q=P(q,**{f'leg_{a}':[0,0,th-hz+(5 if a=='l' else 0)] for a in 'lr'},**{f'knee_{a}':[0,0,-92-(5 if a=='l' else 0)] for a in 'lr'},**{f'foot_{a}':[0,0,-24] for a in 'lr'},**{f'toe_{a}':[0,0,60] for a in 'lr'})
    for _ in range(3): q['at']=[q['at'][0],q['at'][1]-low(HIM,q,'knee_l'),0]
    for a in 'lr': q=feet(HIM,q,[('knee_'+a,'leg_'+a,2,q['leg_'+a][2]-15,q['leg_'+a][2]+25)]) if abs(low(HIM,q,'knee_'+a))>.004 else q; q=feet(HIM,q,[('toe_'+a,'knee_'+a,2,-130,-60)])
    H.place((HX,0,HZ),180,4); return q
base=P(base,hips=-34,spine=-20,chest=-14,neck=[0,14,4],head=[0,18,4]); base['at']=[0,-.3,0]; base=kneel(base)
print('legs',{k:[round(x) for x in base[k]] for k in('leg_l','knee_l','leg_r','knee_r')},base['at'],[round(low(HIM,base,w)*4,2) for w in ('knee_l','knee_r','toe_l','toe_r','foot_l')]); H.place((HX,0,HZ),180,4)
PALM=(.03,-.075,0)
S=lambda q,s:sum(q.get(j,[0,0,0])[2] for j in ('hips','spine','chest','arm_'+s,'elbow_'+s,'hand_'+s))
def push(bx):
    # the edge of his near hand against the bowl's side, fingers down
    return solve(H,P(base,arm_l=[0,0,50],elbow_l=[0,0,30],hand_l=[0,0,0]),[('arm_l',(0,1,2)),('elbow_l',(0,2)),('hand_l',(0,2)),('spine',(2,)),('chest',(1,))],lambda q:[*(H.tip(q,'hand_l',PALM)-[bx+.52,MAT+.36,CZ+.06]),(S(q,'l')-6)*.004,q['elbow_l'][0]*.004])
def thigh(q,s,k=-.12):
    t=H.tip(q,'leg_'+s,(.10,k,0)); return solve(H,P(q,**{'arm_'+s:[0,0,10],'elbow_'+s:[0,0,50],'hand_'+s:[0,0,0]}),[('arm_'+s,(0,1,2)),('elbow_'+s,(2,)),('hand_'+s,(0,2))],lambda r:[*(H.tip(r,'hand_'+s,(-.0,-.07,.026 if s=='l' else -.026))-t)])
def floor(q,s):
    sh=H.tip(q,'arm_'+s); return solve(H,P(q,**{'arm_'+s:[0,0,30],'elbow_'+s:[0,0,15],'hand_'+s:[0,0,70]}),[('arm_'+s,(0,2)),('elbow_'+s,(2,)),('hand_'+s,(2,))],lambda r:[*(H.tip(r,'hand_'+s,(-.035,-.07,0))-[sh[0]-.25,MAT+.02,sh[2]-.1]),(H.tip(r,'hand_'+s,(-.02,-.14,0))[1]-MAT-.06)])
a=thigh(push(BX+.38),'r'); b=thigh(push(BX),'r')
u=kneel(P(b,hips=-20,spine=-12,chest=-8,neck=[0,14,-4],head=[0,18,-10]))
r=thigh(thigh(u,'l'),'r')
mid=P(b,arm_l=[(x+y)/2 for x,y in zip(b['arm_l'],r['arm_l'])],elbow_l=[0,0,(b['elbow_l'][2]+r['elbow_l'][2])/2+40])
json.dump(dict(a=a,b=b,mid=mid,r=r,at=[HX,0,HZ]),open('h3him.json','w'))
for n,q in dict(a=a,b=b,r=r).items(): print(n,H.tip(q,'hand_l',PALM).round(2),H.tip(q,'hand_r',PALM).round(2),{j:[round(x) for x in q[j]] for j in ('arm_l','elbow_l','hand_l','arm_r','elbow_r','hand_r')})
for n,q in dict(b=b,r=r).items(): print(n,[round(low(HIM,q,w)*4,2) for w in ('knee_l','knee_r','toe_l','foot_l')])
