"""The fight's movements for the game, from the trailer's shots: clips.json (rig -> name -> clip) and games/.../scripts/reel.luau
(where the cat, the wasp and the camera are, 30 times a second).  python3 reel.py OUT_JSON OUT_LUAU   (needs the trailer's $WORK)"""
import sys,json; import fight as F; from fight import *
C=dict(cat_fight={},wasp_fight={})
def loop(c): c['looping']=True; return c
cat,wasp=C['cat_fight'],C['wasp_fight']
own=lambda n,rig:[c for r,_,c in S[n].clips if r==rig][0]
br=add(low,at=[0,-.05,0],chest=-3,neck=3,jaw=-4,tail=8,tail2=10)
cat['stand']=loop(clip(.8,[(0,low),(.4,br),(.8,low)]))
cat['turn']=own('f1','cat'); cat['breath']=own('f7','cat'); cat['finish']=own('f8','cat'); cat['flurry']=own('f5','cat')
cat['strike']=clip(.95,[(0,windL),(.1,add(windL,hips=6)),(.2,stL,'snap'),(.55,add(stL,hips=-3)),(.72,leap),(.95,low,'out')])
cat['dodge']=clip(.7,[(0,low),(.08,add(low,at=[0,-.1,0])),(.2,ball,'out'),(.46,ball),(.58,land,'snap'),(.7,low)])
cat['hurt']=clip(.8,[(0,low),(.06,P(ball,jaw=-30),'snap'),(.3,ball),(.42,land,'snap'),(.8,low)])
wings_=lambda c,**k:wings(c,**k); w4=4/11
wasp['hover']=loop(W_(w4*3,[(0,hov),(w4*1.5,add(hov,body=5,legs=8)),(w4*3,hov)]))
wasp['threat']=loop(W_(w4*2,[(0,scr),(w4,add(scr,body=4,head=6)),(w4*2,scr)],a=34))
wasp['dive']=W_(.5,[(0,scr),(.12,add(scr,body=16)),(.26,sting,'snap'),(.5,sting)])
wasp['open']=loop(W_(w4*3,[(0,add(limp,body=[-30,0,-30])),(w4*1.5,add(limp,body=[-12,0,-22],head=[0,-30,-20])),(w4*3,add(limp,body=[-30,0,-30]))],a=14))
wasp['hurt']=W_(.7,[(0,scr),(.02,hurt,'snap'),(.4,add(hurt,body=8)),(.7,limp)],a=10)
wasp['turn']=own('f2','wasp'); wasp['finish']=own('f8','wasp'); wasp['flurry']=own('f5','wasp')
json.dump(C,open(sys.argv[1],'w'))
OY=10; L=['-- world: none','-- Written by sources/housecat/fight/reel.py: where the cat, the wasp and the camera are, 30 times a second, from the trailer.','-- cam: x, y, z, look x, y, z, fov; cat and wasp: x, y, z, yaw; ink: 0 ember, 1 ink, 2 ink turned over. Metres from the middle of the ring.','return {']
class still0: pass
def clean(n):
    """the camera without its shaking: the game shakes by itself"""
    return S[n].cam
F_=F.shake
for g,n in (('turn_cat','f1'),('turn_wasp','f2'),('flurry','f5'),('breath','f7'),('finish','f8')):
    s=S[n]; N=int(round(s.T*30)); who={}
    for r in ('cat','wasp'):
        a=[c for c in s.cast if c[0]==r]
        if a: a=a[0]; who[r]=s.paths[a[10]-1] if a[10] else (lambda t,a=a:(a[1],a[2],a[3],a[4])); who[r+'_scale']=a[5]
    f=lambda v:'{'+','.join('%g'%round(x,2) for x in v)+'}'
    L.append(f'    {g} = {{ seconds = {s.T:g}, wasp_scale = {who.get("wasp_scale",1):g},')
    def off(v): v=list(v); v[1]-=OY; return v
    def cm(t): c=s.cam(t); a=list(c[0]); b=list(c[1]); a[1]-=OY; b[1]-=OY; return [*a,*b,c[2]]
    L.append('        cam = { '+', '.join(f(cm(i/30)) for i in range(N+1))+' },')
    for r in ('cat','wasp'):
        if r in who: L.append(f'        {r} = {{ '+', '.join(f(off(who[r](i/30))) for i in range(N+1))+' },')
    L.append('        ink = { '+', '.join('%d'%s.mode(i/30+1e-4) for i in range(N+1))+' } },')
L.append('}'); open(sys.argv[2],'w').write('\n'.join(L)+'\n'); print({k:list(v) for k,v in C.items()})
