"""check.py home|fight SHOT [times|step]: before filming: which parts go into which things and how deep (metres)"""
import sys,re,itertools; from fk import *
def pose_at(c,t):
    q={}
    for j,ks in c['tracks'].items():
        i=max(0,min(len(ks)-1,sum(k['t']<=t+1e-6 for k in ks)-1)); k=ks[i]; q[j]=k['rot']
        if 'pos' in k: q['at']=k['pos']
    return q
B_={}
def body(p,n):
    if (p,n) not in B_: B_[p,n]=Body(p,n)
    return B_[p,n]
NEAR={'hand':('arm','elbow'),'elbow':('hand','arm','chest'),'head':('neck','jaw','collar','ear','eyeball','whiskers','hairdo','glasses','lanyard')}
def actors(s,t,proj):
    out=[]; k=0
    for i,c in enumerate(s.cast):
        rig,x,y,z,yaw,sc,clip,a,b,L,w=c; p=None
        if w: p=s.paths[w-1](t); x,y,z=p[:3]; yaw=p[3]
        if not a-1e-3<=t<b: continue
        q={}
        if clip:
            cc=[q_ for r,n,q_ in s.clips if n==clip]; import act; q=pose_at(cc[0],t) if cc else act.K(rig,clip,t%L if L<99 else t%act._L(rig,clip))
        o=body(proj,rig).place((x,y,z),yaw,sc); P,N=o.pose(q,True); out.append((f'{rig}',o,q,P,N))
    return out
def sets(proj,box):
    out=[]
    for n,x,y,z in re.findall(r'"(set_\d+)", ([-\d.]+), ([-\d.]+), ([-\d.]+)',open(proj+'/scripts/film_set.luau').read()):
        x,y,z=map(float,(x,y,z))
        if not(box[0]-6<x<box[1]+6 and box[2]-6<z<box[3]+6): continue
        o=body(proj,n).place((x,y,z),0,1); P=o.V+[x,y,z]; out.append((n,o,{},P,o.N))
    return out
def run(s,proj,times,home,skip=(),deep=.6,lim=.03,only=None):
    worst={}
    for t in times:
        A=actors(s,t,proj); T=[]
        if home:
            al=np.concatenate([a[3] for a in A]); lo,hi=al.min(0),al.max(0); T=sets(proj,(lo[0],hi[0],lo[2],hi[2]))
        def note(k,d):
            if d>worst.get(k,(0,))[0]: worst[k]=(d,t)
        for a in A:
            for b in A+T:
                if a is b or (a[0],b[0]) in skip: continue
                lo,hi=b[3].min(0),b[3].max(0); m=((a[3]>lo)&(a[3]<hi)).all(1)
                if not m.any(): continue
                if ((b[3]>a[3].min(0)-.6)&(b[3]<a[3].max(0)+.6)).all(1).sum()<50: continue
                mb=((b[3]>a[3].min(0)-.6)&(b[3]<a[3].max(0)+.6)).all(1); d=into(a[3][m],b[3][mb],b[4][mb],deep)
                for p in set(a[1].main[m]): note((a[0]+'.'+p,b[0]),float(d[a[1].main[m]==p].max()))
            o=a[1]   # into itself: hands, forearms and head against the rest
            for p in set(o.main):
                stem=p.split('_')[0]
                if stem not in NEAR: continue
                me=o.main==p; r=~me&~np.array([x.split('_')[0] in NEAR[stem] and (x.split('_')[-1]==p.split('_')[-1] or stem=='head') for x in o.main]); d=into(a[3][me],a[3][r],a[4][r],deep*.6)
                note((a[0]+'.'+p,'itself'),float(np.sort(d)[-8:].min()))
            if home and a[3][:,1].min()<-.04: note((a[0],'floor'),float(-a[3][:,1].min()))
    for k,(d,t) in sorted(worst.items(),key=lambda x:-x[1][0]):
        if d>lim: print(f'  {d:.3f}  {k[0]:18} into {k[1]:10} at {t:.2f}')
    return worst
if __name__=='__main__':
    kind,n=sys.argv[1:3]; mod=__import__(kind); s=mod.S[n]; proj=None if kind=='home' else WORK+'/fd'
    T=[float(x) for x in sys.argv[3].split(',')] if len(sys.argv)>3 and ',' in sys.argv[3] else list(np.arange(0,s.T-.01,float(sys.argv[3]) if len(sys.argv)>3 else .2))
    print(n); run(s,proj,T,kind=='home')
