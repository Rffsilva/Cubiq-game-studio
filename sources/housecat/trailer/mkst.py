from poses import *
C=Body(WORK+'/fd','cat').place((0,0,0),0,1); st=json.load(open('pose.json')) if not os.path.exists('pose_old.json') else json.load(open('pose_old.json'))
json.dump(st,open('pose_old.json','w')); TIP=(.25,-.1,0)
base=P(st,chest=[0,14,0],spine=[0,8,4],neck=[0,-12,-14],head=[0,-10,-24],jaw=-26,arm_r=[-10,20,70],elbow_r=8,hand_r=10,arm_l=[30,0,-50],elbow_l=40,hand_l=0)
C.place((0,0,0),0,1); q=solve(C,base,[('arm_r',(0,1,2)),('elbow_r',(2,)),('hand_r',(2,)),('chest',(1,)),('spine',(1,))],lambda q:[*(C.tip(q,'hand_r',TIP)-[1.34,1.25,.1]),(C.tip(q,'hand_r',TIP)-C.tip(q,'elbow_r'))[2]*.2],soft=.002)
print({w:C.tip(q,w,TIP).round(2).tolist() for w in ('hand_r','hand_l')},{k:[round(x) for x in v] for k,v in q.items() if k in('arm_r','elbow_r','hand_r','chest')}); json.dump(q,open('pose.json','w'))
