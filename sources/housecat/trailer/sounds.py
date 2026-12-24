DRIVE=1.25; HOMEUP=1.9
h,e=G['h1'],G['h4']+D['h4']
bed('birds',0,e,.30,.4,.3); bed('music_day',.15,smash,.62,.05,.03)
for i in range(6): put('step_shoe'+['','_1','_2','_3'][i%4],h+.2+i*.55,.45,.45)
put('him_talk',G['h3']+.05,.5,-.2); put('knock',G['h3']+.84,.3,-.1); [put(n,G['h3']+t,.7,.1) for n,t in (('eat',1.5),('eat_1',2.0),('eat_2',2.5),('eat_3',3.0))]
put('meow_1',G['h2']+1.75,.6)
put('knock',G['h4']+.55,.45,.2); put('knock',G['h4']+1.55,.5,.2); put('swipe',G['h4']+2.40,.7,.2); put('smash',smash,1.1,.2); put('him_talk_2',G['h4']+3.3,.55,.6)
bed('crickets',G['h5'],G['h5']+D['h5']+.1,.32,.2,.2); bed('music_night',G['h5'],G['h5']+D['h5'],.6,.05,.5); bed('purr',G['h5']+.1,G['h5']+D['h5'],.9,.3,.3)
a=G['h6']; bed('birds',a,G['h7']+1.0,.2,.1,.05); bed('wasp_buzz',a,G['h7']+1.12,(.12,1.0),.1,.02); put('focus_in',G['h7']+.95,.5)
F=G['f1']; put('blast',F,.8); put('roar',F+.16,1.25); bed('music_fight',F+.02,G['f7']+.02,.85,.01,.02)
put('wasp_roar',G['f2']+.24,1.15,.1); bed('wasp_buzz',G['f2'],G['f6'],.35,.05,.1)
put('jump',G['f3']+.2,.8,-.4); put('whoosh',G['f3']+.25,1.0,-.2); put('claw',G['f3']+.7,1.1); put('blow',G['f3']+.71,1.2)
for t,n,p in ((.16,'whoosh_1',.3),(.55,'whoosh_2',-.3),(.92,'whoosh',.2)): put(n,G['f4']+t,.95,p)
put('claw_1',G['f4']+1.08,1.1); put('blow_1',G['f4']+1.09,1.2)
for i,b in enumerate(B): put(['claw','claw_1','claw_2'][i%3],G['f5']+b-.02,.8,-.3+.6*(i%2),1+.03*i); put('blow_1' if i%2 else 'blow',G['f5']+b,.7,.3-.6*(i%2),1.12)
put('land',G['f6']+.24,1.2); put('blow_1',G['f6']+.25,.7); put('swipe_2',G['f6']+.4,.7,-.2)
put('charge',G['f7'],1.3)
X=G['f8']+.25; put('whoosh_1',X-.22,1.1,-.2); put('blast',X,1.6); put('claw_2',X,1.1); put('blow',X,1.2); put('blast',X+.55,1.3,0,.8); put('roar',X+.05,.5)
q=G['h8']; mix[int((q+.02)*SR):]*=np.exp(-np.arange(N-int((q+.02)*SR))/(.22*SR))[:,None].astype(np.float32)
bed('birds',q+.3,END,.30,.6,.6); put('step_wood',q+.98,.9,.3); [put('swipe_3',q+t,.12) for t in (2.6,3.15,3.7)]
put('meow_2',G['title']+.75,.8); bed('music_day',G['title']+.02,END,.65,.02,.9); put('knock',G['title']+.02,.5)
