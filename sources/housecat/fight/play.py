"""pt.py PROJECT OUT 'step;step': step = N ticks [key[,key]] [say:text] [@pic[:name]]"""
import sys,os,re; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))+'/../lib')
from mcp import Mcp
P,O,S=sys.argv[1:4]; os.makedirs(O,exist_ok=True); m=Mcp(P); print(str(m.call('play_start',bots=['tom']))[:300])
W,H=[int(v) for v in os.environ.get('SIZE','640x360').split('x')]; k=0; cam=None
for st in S.split(';'):
    w=st.split(); n=int(w[0]); q=dict(bot='tom'); pic=None; each=0
    for a in w[1:]:
        if a.startswith('say:'): q['chat']=a[4:].replace('_',' ')
        elif a.startswith('aim:'): q['aim']=[float(x) for x in a[4:].split(',')]
        elif a.startswith('act:'): q['act']=a[4:]
        elif a.startswith('cam:'): v=[float(x) for x in a[4:].split(',')] if a[4:] else None; cam=v and dict(position=v[:3],look_at=v[3:6],fov=v[6])
        elif a.startswith('@'): pic=a[1:]
        elif a.startswith('each'): each=int(a[4:])
        elif a.startswith('ctl:'): q['controls']={a[4:]:True}
        elif a.startswith('to:'): q['toward']=[float(v) for v in a[3:].split(',')]
        else: q[a]=True
    left=n; first=True
    while left>0:
        d=min(each or left,left); r=m.call('play_step',ticks=d if not (first and ('chat' in q)) else 1,inputs=[q]); left-=d if not (first and ('chat' in q)) else 1; first=False
        q={x:v for x,v in q.items() if x in('bot','toward','run')}
        if isinstance(r,dict):
            for e in r.get('log') or []: print('LOG',str(e)[:500])
        if os.environ.get('V'): print(str(r)[:1500])
        if pic is not None and (each or left<=0):
            m.picture('play_view',dict(width=W,height=H,mark_entities=False,**(dict(camera=cam) if cam else dict(bot='tom'))),f'{O}/{k:03d}{pic}.jpg'); k+=1
m.close()
