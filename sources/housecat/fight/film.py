"""film.py PROJECT NAME 'steps' SECONDS CAM|bot [key=value..]: steps as pt.py takes them, then a film of the running game"""
import sys,os,json; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))+'/../lib')
from mcp import Mcp
P,N,S,T,C=sys.argv[1:6]; m=Mcp(P); m.call('play_start',bots=['tom']) if 0 else m.call('play_start',dict(bots=['tom']))
def q(w):
    d=dict(bot='tom')
    for a in w:
        k,_,v=a.partition(':')
        if k=='say': d['chat']=v.replace('_',' ')
        elif k in('to','aim'): d['toward' if k=='to' else k]=[float(x) for x in v.split(',')]
        elif k=='ctl': d['controls']={v:True}
        elif k=='act': d['act']=v
        elif k=='yaw': d['yaw']=float(v)
        elif k=='pitch': d['pitch']=float(v)
        else: d[a]=True
    return d
for st in S.split(';'):
    w=st.split(); m.call('play_step',dict(ticks=int(w[0]),inputs=[q(w[1:])]))
a=dict(seconds=float(T),name=N,fps=24,width=1280,height=720,frames=4,inputs=[q(sys.argv[6:])])
if C=='bot': a['bot']='tom'
else: v=[float(x) for x in C.split(',')]; a['camera']=dict(position=v[:3],look_at=v[3:6],fov=v[6])
print(str(m.call('play_film',a))[:400]); m.close()
