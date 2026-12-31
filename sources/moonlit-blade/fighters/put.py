#!/usr/bin/env python3
"""put.py PROJECT [people|moves]: puts Akari and Toru into a Cubiq project (needs Python 3.11 and the engine 0.15).

people  writes the models akari, akari_shout, toru, toru_shout (a person each: body, rig, face), the sword into
        Akari's fist and a roll of bandage into both of Toru's, so that the fingers close.
moves   gives them their half of the duel as the clip `duel`.
Without a word: both. Close the project in the engine first. A face that shouts is a model of its own with the same body
and clips: swap them while a clip runs.  $CUBIQ says where the engine is; else tools/cubiq finds it."""
import json,os,re,subprocess,sys,tempfile,tomllib

HERE=os.path.dirname(os.path.abspath(__file__))
CUBIQ=os.environ.get('CUBIQ') or os.path.join(HERE,'..','..','..','tools','cubiq')
WHO={'akari':('akari','akari_shout'),'toru':('toru','toru_shout')}
HIP=.525        # a Kata person's hips are this share of its height
read=lambda f:open(os.path.join(HERE,f)).read()

class Engine:
    """Talks to `cubiq mcp` over stdio."""
    def __init__(s,project):
        s.err=tempfile.TemporaryFile('w+')
        s.p=subprocess.Popen([CUBIQ,'mcp','--project',project],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=s.err,text=True,bufsize=1); s.n=0
        s.ask('initialize',dict(protocolVersion='2025-06-18',capabilities={},clientInfo=dict(name='fighters',version='1')))
        s.say(dict(method='notifications/initialized'))
    def say(s,m): s.p.stdin.write(json.dumps(dict(jsonrpc='2.0',**m))+'\n'); s.p.stdin.flush()
    def ask(s,method,params):
        s.n+=1; s.say(dict(id=s.n,method=method,params=params))
        for line in s.p.stdout:
            r=json.loads(line)
            if r.get('id')==s.n:
                if 'error' in r: raise SystemExit(json.dumps(r['error'])[:3000])
                return r['result']
        s.err.seek(0); raise SystemExit('the engine ended: '+s.err.read()[-2000:])
    def call(s,tool,**args):
        r=s.ask('tools/call',dict(name=tool,arguments=args)); t='\n'.join(c.get('text','') for c in r.get('content',[]))
        if r.get('isError'): raise SystemExit(f'{tool}: {t[:3000]}')
        return r.get('structuredContent') or t
    def close(s): s.p.stdin.close(); s.p.wait(60)

def people(project):
    m=Engine(project)
    for n in sum(WHO.values(),()):
        m.call('model_write',name=n,source=read(f'models/{n}.clay'),detail=4,close_detail=4,overwrite=True); print('model',n,flush=True)
    m.call('model_write',name='sword',source=read('models/sword.clay').replace('turn=15,0,0','turn=0,0,0'),detail=16,overwrite=True)
    m.close()
    # What they hold is drawn with the person and hangs on a part of the rig.
    sword=read('models/sword.clay').replace('turn=15,0,0','turn=105,0,0'); roll=read('models/fist.clay').replace('cyl at=0,0,0','cyl at=0,0,0 aim=1,0,0')
    for n in sum(WHO.values(),()):
        held=[('sword','hand_r',sword,220)] if n.startswith('akari') else [('roll_r','hand_r',roll,40),('roll_l','hand_l',roll,40)]
        f=f'{project}/assets/people/{n}.json'; d=json.load(open(f))
        d['things']=[dict(on=part,clay=clay,cells=cells) for part,_,clay,cells in held]; json.dump(d,open(f,'w'),indent=1)
        f=f'{project}/assets/rigs/{n}.toml'; s=open(f).read()
        # Finger parts would hold the fingers straight; without them the hand closes by itself.
        s=re.sub(r'\[\[parts\]\]\nname = "(?:index|middle|ring|little|thumb)\d?_[lr]"\n(?:[^\[\n].*\n)*\n?','',s)
        for part,hand,_,_ in held:
            if f'name = "{part}"\nmodel' in s: continue
            new=f'[[parts]]\nname = "{part}"\nmodel = "sword"\nparent = "{hand}"\npivot = [0.01, -0.075, {-0.02 if hand[-1]=="r" else 0.02}]\noffset = [0.0, 0.0, 0.0]\n\n'
            i=min([i for i in (s.find('[clips'),s.find('[[clips')) if i>=0] or [len(s)]); s=s[:i]+new+s[i:]
        open(f,'w').write(s)

def fit(text,hip):
    """The engine carries a movement onto another body by the height of the hips, distances on the ground included. So the
    text is told of a person with these hips: every `fwd` and `on=` stays the metres it was written in, and the two still
    meet. Only how low the hips go is scaled with the legs."""
    k=hip/(HIP*1.75); usual=HIP*1.75
    def up(m):
        h=usual+float(m[2]); h=h*k if h<=usual else h+usual*(k-1)*max(0,1-(h-usual))
        return f'{m[1]}up={h-hip:.4f}'
    return re.sub(r'(hips (?:[a-z]+=\S+ )*)up=([-0-9.]+)',up,re.sub(r'(body human height=)1\.75',lambda m:f'{m[1]}{hip/HIP:.4f}',text))

def moves(project):
    m=Engine(project)
    for who,rigs in WHO.items():
        # the same numbers for both faces, so that a swap does not move the body
        hip=next(p for p in tomllib.load(open(f'{project}/assets/rigs/{who}.toml','rb'))['parts'] if p['name']=='hips')['pivot'][1]
        for rig in rigs:
            r=m.call('motion_write',name='duel',source=fit(read(f'moves/{who}_duel.kata'),hip),rig=rig,overwrite=True)
            print('clip duel on',rig,r['clip']['seconds'],'s, travels',r['clip']['travel'],flush=True)
    m.close()

if __name__=='__main__':
    if len(sys.argv)<2: raise SystemExit(__doc__)
    project=os.path.abspath(sys.argv[1]); what=sys.argv[2:] or ['people','moves']
    if not os.path.exists(f'{project}/voxel.project.toml'): raise SystemExit(f'{project} is no Cubiq project')
    if 'people' in what: people(project)
    if 'moves' in what: moves(project)
