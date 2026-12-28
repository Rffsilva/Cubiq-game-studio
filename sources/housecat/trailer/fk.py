"""fk.py: where every surface point of a posed figure is, without the engine; contact, clipping and reaching.
World and clay axes: x forward, y up, z right at yaw 0."""
import json,struct,math,tomllib; import numpy as np; from scipy.spatial import cKDTree
def glb(path):
    d=open(path,'rb').read(); l=struct.unpack('<I',d[12:16])[0]; g=json.loads(d[20:20+l]); b=d[28+l:]; T={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}; C=dict(SCALAR=1,VEC2=2,VEC3=3,VEC4=4,MAT4=16)
    def acc(i): a=g['accessors'][i]; v=g['bufferViews'][a['bufferView']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); n=C[a['type']]; t=np.dtype(T[a['componentType']]); st=v.get('byteStride',n*t.itemsize); r=np.ndarray((a['count'],n),t,b,o,(st,t.itemsize)).copy(); return r
    return g,acc
def rot(r): x,y,z=[math.radians(a) for a in r]; cx,sx,cy,sy,cz,sz=math.cos(x),math.sin(x),math.cos(y),math.sin(y),math.cos(z),math.sin(z); X=np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]]); Y=np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]]); Z=np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]]); return Z@Y@X
A=np.array([[0,0,1],[0,1,0],[-1,0,0]],float)   # glb (x left.., y up, z forward) -> world
class Body:
    def __init__(s,proj,name):
        g,acc=glb(f'{proj}/assets/clay/{name}.glb'); s.name=name; V=[];N=[];J=[];Wt=[]
        for nd in g['nodes']:
            if 'mesh' not in nd: continue
            for p in g['meshes'][nd['mesh']]['primitives']:
                a=p['attributes']; v=acc(a['POSITION']); V.append(v@A.T); N.append(acc(a['NORMAL'])@A.T); J.append(acc(a['JOINTS_0']) if 'JOINTS_0' in a else np.zeros((len(v),4),int)); w=acc(a['WEIGHTS_0']).astype(float) if 'WEIGHTS_0' in a else np.tile([1.,0,0,0],(len(v),1)); Wt.append(w/w.sum(1,keepdims=True))
                break_=0
            # small spare meshes are other sizes of the same thing: the first skinned one is the figure
            if 'JOINTS_0' in a: break
        s.V=np.concatenate(V); s.N=np.concatenate(N); s.J=np.concatenate(J); s.W=np.concatenate(Wt); s.parts=[]
        try: R=tomllib.load(open(f'{proj}/assets/rigs/{name}.toml','rb'))['parts']
        except FileNotFoundError: R=[]
        if R and 'skins' in g:
            s.names=[g['nodes'][j]['name'] for j in g['skins'][0]['joints']]; s.piv={q['name']:np.array(q['pivot'],float) for q in R}; s.par={q['name']:q.get('parent') for q in R}; s.order=[q['name'] for q in R]
            nb=np.array(g['nodes'][[n.get('name') for n in g['nodes']].index('hips')]['translation'])@A.T if 'hips' in s.piv else None
            s.rest=s.fk({}); s.dy=0 if nb is None else s.piv['hips']-nb   # the engine stands it on its feet
            s.V=s.V+s.dy; s.main=np.array([s.names[a] for a in s.J[np.arange(len(s.J)),s.W.argmax(1)]])
        else: s.names=['x']; s.rest={'x':(np.eye(3),np.zeros(3))}; s.order=[]; s.main=np.array(['x']*len(s.V))
        s.t=cKDTree(s.V)
    def fk(s,q):
        M={}
        for n in s.order:
            r=rot(q.get(n,[0,0,0])); o=s.piv[n]+(np.array(q.get('at',[0,0,0]),float) if n=='hips' else 0)
            if s.par[n]: R0,o0=M[s.par[n]]; M[n]=(R0@r,R0@o+o0)
            else: M[n]=(r,o)
        for n in s.names:
            if n not in M: M[n]=M[s.order[0]]
        return M
    def place(s,at,yaw,sc):
        y=math.radians(yaw); s.R=np.array([[math.cos(y),0,-math.sin(y)],[0,1,0],[math.sin(y),0,math.cos(y)]])*sc; s.at=np.array(at,float); s.sc=sc; return s
    def pose(s,q,normals=False,only=None):
        M=s.fk(q) if s.order else s.rest; k=slice(None) if only is None else np.isin(s.main,only); V,J,W=s.V[k],s.J[k],s.W[k]; R=np.stack([M[n][0]@s.rest[n][0].T for n in s.names]); T=np.stack([M[n][1]-R[i]@s.rest[n][1] for i,n in enumerate(s.names)])
        out=np.einsum('vj,vjab,vb->va',W,R[J],V)+np.einsum('vj,vja->va',W,T[J]); out=out@s.R.T+s.at
        if not normals: return out
        n=np.einsum('vj,vjab,vb->va',W,R[J],s.N[k])@(s.R.T/s.sc); return out,n/np.linalg.norm(n,axis=1,keepdims=True)
    def tip(s,q,part,off=(0,0,0)): R,o=s.fk(q)[part]; return s.R@(R@np.array(off,float)+o)+s.at
def into(P,B,BN,deep=9):
    """how far each point of P is inside the closed surface B (0: outside)"""
    t=cKDTree(B); d,i=t.query(P,k=6); s=np.einsum('pka,pka->pk',P[:,None]-B[i],BN[i]); inside=(s<0).mean(1)>.7; r=np.where(inside,d[:,0],0); return np.where(r>deep,0,r)
def gap(P,B): d,i=cKDTree(B).query(P); k=d.argmin(); return float(d[k]),P[k],B[i[k]]
def reach(body,q,joints,part,off,target,weight=None,soft=.002,limits=60,extra=None):
    """change some joints ([name, axes]) so that a point of a part comes to a place in the world"""
    from scipy.optimize import least_squares
    ix=[(j,a) for j,ax in joints for a in ax]; x0=np.array([q.get(j,[0,0,0])[a] for j,a in ix],float); target=np.array(target,float)
    def mk(x): r={k:list(v) for k,v in q.items()}; [r.setdefault(j,[0,0,0]).__setitem__(a,float(v)) for (j,a),v in zip(ix,x)]; return r
    def f(x): r=mk(x); e=(body.tip(r,part,off)-target)/body.sc; return np.concatenate([e*10,(x-x0)*soft]+([np.atleast_1d(extra(r))] if extra else []))
    s=least_squares(f,x0,bounds=(x0-limits,x0+limits)); r=mk(s.x); return r,float(np.linalg.norm(body.tip(r,part,off)-target))
