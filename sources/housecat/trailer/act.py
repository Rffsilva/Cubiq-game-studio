"""act.py: poses in time -> clips with a key every 1/30 s; shots; rendering of any drawing of a shot"""
import sys,os,math,json,re; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../lib'))
from mcp import Mcp
WORK=os.environ.get('WORK','/tmp/housecat-trailer')
FPS=30
EASE=dict(lin=lambda u:u, out=lambda u:1-(1-u)**3, inn=lambda u:u**3, io=lambda u:u*u*(3-2*u), snap=lambda u:1-(1-min(1,u*2.2))**3, back=lambda u:1+2.2*(u-1)**3+1.2*(u-1)**2, hold=lambda u:0. if u<1 else 1.)
def P(base,**k):
    """a pose: another one with some joints changed; at=[x,y,z] is where the hips go, from standing"""
    q={j:list(v) if isinstance(v,(list,tuple)) else [0,0,v] for j,v in base.items()}
    for j,v in k.items(): q[j]=list(v) if isinstance(v,(list,tuple)) else [0,0,v]
    return q
def clip(T,keys,wob=None):
    """keys: (t, pose, ease into it). wob: joint -> (amplitudes, per second) added on top"""
    J={j for _,p,*_ in keys for j in p}|set(wob or {}); J.discard('at'); tr={j:[] for j in J|({'hips'} if any('at' in p for _,p,*_ in keys) else set())}
    n=int(round(T*FPS))+1
    for i in range(n):
        t=i/FPS; k=0
        while k+1<len(keys) and keys[k+1][0]<=t+1e-6: k+=1
        a=keys[k]; b=keys[min(k+1,len(keys)-1)]; u=0 if b is a else (t-a[0])/(b[0]-a[0]); u=EASE[b[2] if len(b)>2 else 'io'](u)
        for j in tr:
            A=a[1].get(j,[0,0,0]); B=b[1].get(j,[0,0,0]); r=[x+(y-x)*u for x,y in zip(A,B)]
            if wob and j in wob: am,sp=wob[j]; r=[x+w*math.sin(t*sp*6.283+hash(j)%7) for x,w in zip(r,am)]
            key=dict(t=round(t,4),rot=[round(v,2) for v in r],ease='linear')
            if j=='hips': A=a[1].get('at',[0,0,0]); B=b[1].get('at',[0,0,0]); key['pos']=[round(x+(y-x)*u,4) for x,y in zip(A,B)]
            tr[j].append(key)
    return dict(length=round((n-1)/FPS,4),looping=False,tracks=tr)
LUA='''-- Holds every actor of a shot at one moment, for the film.
local A = {}
local WAY = %s
local CAST = %s
game.on("join", function(p)
    game.move(p, { x = %s, y = %s, z = %s }) game.hide(p)
%s
    for i, a in ipairs(CAST) do
        A[i] = game.spawn { kind = a[1], name = a[1] .. i, pos = { x = a[2], y = a[3], z = a[4] }, rig = a[1]:sub(1, 5) ~= "prop_" and a[1] or nil, model = a[1], yaw = a[5] }
        if a[6] ~= 1 then game.set_movement({ scale = a[6] }, A[i]) end
    end
end)
game.on("chat", function(p, text)
    local v = {}
    for q in text:gmatch("[%%-%%d.]+") do v[#v + 1] = tonumber(q) end
    for i, a in ipairs(CAST) do
        if v[1] >= a[8] - 0.001 and v[1] < a[9] then game.show(A[i]) else game.hide(A[i]) end
        if a[11] > 0 then local q = WAY[math.floor(v[4])][a[11]] game.move(A[i], { x = q[1], y = q[2], z = q[3] }, q[4]) end
        if a[7] ~= "" then game.play(A[i], a[7], { from = math.min(v[1], a[10] - 0.002), speed = 0, fade = 0 }) end
    end
    %s
end)
'''
class Shot:
    def __init__(s,name,T,proj): s.name,s.T,s.proj=name,T,proj; s.cast=[]; s.clips=[]; s.cam=None; s.mode=lambda t:0; s.home=False; s.fov=60; s.paths=[]
    def add(s,rig,at,yaw=0,c=None,scale=1,on=(0,999),path=None):
        """path: time -> x, y, z, yaw"""
        if path: s.paths.append(path); at=path(0)[:3]
        n=''; L=1
        if isinstance(c,str): n=c; L=99
        elif c: n=f'f_{s.name}_{len(s.cast)}'; s.clips.append((rig,n,c)); L=c['length']
        s.cast.append((rig,*at,yaw,scale,n,on[0],on[1],L,len(s.paths) if path else 0)); return s
def lerp(a,b,u): return [x+(y-x)*u for x,y in zip(a,b)]
def render(s,frames,out,size,look=None,furniture=False):
    """frames: times. Each worker owns s.proj."""
    os.makedirs(out,exist_ok=True); L='{\n'+''.join('    { "%s", %g, %g, %g, %g, %g, "%s", %g, %g, %g, %d },\n'%c for c in s.cast)+'}'
    fur='''    for _, q in ipairs(require("film_set")) do if q[2] > %g and q[2] < %g and q[4] > %g and q[4] < %g then game.spawn { kind = "set", name = q[1], pos = { x = q[2], y = q[3], z = q[4] }, rig = q[5] and q[1] or nil, model = q[1] } end end'''%furniture if furniture else ''
    light='' if s.home else 'game.set_lighting({ sun_height = v[2], sun_heading = v[3] })'
    c0=s.cam(0)[0]; open(s.proj+'/scripts/main.luau','w').write(LUA%('{'+','.join('{'+','.join('{%.3f,%.3f,%.3f,%.1f}'%tuple(q(t)) for q in s.paths)+'}' for _,t in frames)+'}',L,c0[0],c0[1]-(0 if s.home else 3),c0[2]-(0 if s.home else 3),fur,light))
    m=Mcp(s.proj)
    for r,n,c in s.clips: m.call('clip_save',dict(rig=r,name=n,clip=c))
    if look: m.call('lighting_set',look)
    m.call('play_start',bots=['tom']); m.call('play_step',ticks=3); W,H=size
    for k,(i,t) in enumerate(frames):
        if os.path.exists(f'{out}/{i:04d}.jpg') and 'film/' in out: continue
        m.call('play_step',ticks=1,inputs=[dict(bot='tom',chat=f't {t:.4f} {10+20*s.mode(t)} {(180-t/12*360)%360:.3f}'+f' {k+1}')]); m.call('play_step',ticks=1)
        c=s.cam(t); m.picture('play_view',dict(width=W,height=H,mark_entities=False,camera=dict(position=c[0],look_at=c[1],fov=c[2])),f'{out}/{i:04d}.jpg')
    m.close()
FIGHT=dict(time=12,sun_heading=0,sun_height=10,fog_m=100000,vignette=0,room_light=1,wind=0,fog_sun=0,sun_strength=1,ambient=2,exposure=1,bloom=.25,saturation=1,contrast=1,warmth=0)

import tomllib
_R={}
def K(rig,name,t=0,proj=None):
    """a moment of a finished clip, as a pose"""
    proj=proj or WORK+'/tr'
    if (proj,rig) not in _R: _R[proj,rig]=tomllib.load(open(f'{proj}/assets/rigs/{rig}.toml','rb'))['clips']
    q={}
    for j,ks in _R[proj,rig][name]['tracks'].items():
        a=[k for k in ks if k['t']<=t+1e-6][-1:] or ks[:1]; b=[k for k in ks if k['t']>t][:1] or a; a,b=a[0],b[0]; u=0 if a is b else (t-a['t'])/(b['t']-a['t'])
        q[j]=[x+(y-x)*u for x,y in zip(a.get('rot',[0,0,0]),b.get('rot',[0,0,0]))]
        if j=='hips' and 'pos' in a: q['at']=[x+(y-x)*u for x,y in zip(a['pos'],b.get('pos',a['pos']))]
    return q
HOME=dict(sun_heading=0,sun_height=44,fog_m=100000,vignette=0,room_light=1,wind=0,fog_sun=0,sun_strength=1.1,ambient=2.2,exposure=1.55,bloom=.35,saturation=1,contrast=.95,warmth=.12)
def _L(rig,name): K(rig,name); return _R[WORK+'/tr',rig][name]['length']
def sig(s,t):
    """what a picture of this moment shows, so that a moment that shows nothing new is not drawn again"""
    o=[s.mode(t),[round(x,3) for x in (*s.cam(t)[0],*s.cam(t)[1])]]
    for c in s.cast:
        if not c[7]-1e-3<=t<c[8]: continue
        o.append([round(float(x),3) for x in s.paths[c[10]-1](t)] if c[10] else 0)
        for r,n,q in s.clips:
            if n==c[6]: k=min(int(round(t*FPS)),len(next(iter(q['tracks'].values())))-1); o.append([[round(x,1) for x in tr[min(k,len(tr)-1)]['rot']] for tr in q['tracks'].values()])
        if c[9]==99: o.append(round(t,3))
    return repr(o)
def frames(s,hold):
    """which pictures to draw: one every `hold` thirtieths, without repeats, nor a moment drawn before (loops)"""
    N=int(round(s.T*30)); out=[]; last=None
    for i in range(0,N,hold):
        g=sig(s,i/30)
        if g!=last: out.append((i,i/30)); last=g
    return out
