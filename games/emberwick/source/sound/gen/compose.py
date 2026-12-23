import sys,re; sys.path.insert(0,'/tmp/hs')
from tool import *
N={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
def midi(s): m=re.match(r'([A-G])([#b]?)(-?\d)',s); return N[m[1]]+{'#':1,'b':-1,'':0}[m[2]]+12*(int(m[3])+1)
FL=['C','Db','D','Eb','E','F','F#','G','Ab','A','Bb','B']; SH=['C','C#','D','D#','E','F','F#','G','G#','A','A#','B']
def nm(m,sharp=False): return (SH if sharp else FL)[m%12]+str(m//12-1)
Q={'':(0,4,7),'m':(0,3,7),'5':(0,7),'7':(0,4,7,10),'m7':(0,3,7,10),'sus':(0,5,7),'dim':(0,3,6),'m7b5':(0,3,6,10),'add':(0,2,7),'maj':(0,4,7,11)}
def ch(c):
    c=c.split('/')[0]; m=re.match(r'([A-G][#b]?)(.*)',c); r=midi(m[1]+'4')%12; return r,[(r+i)%12 for i in Q[m[2]]]
def pads(chords,lo,hi,n=3,sharp=False,bar=1):
    """Voice-leading: each chord the closest spread voicing to the one before."""
    import itertools
    out=[];prev=None
    for c in chords:
        r,p=ch(c); cand=[m for m in range(lo,hi+1) if m%12 in p]; best=None
        for v in itertools.combinations(cand,n):
            if len({x%12 for x in v})<min(n,len(p)) or min(b-a for a,b in zip(v,v[1:]))<3 and n<4: continue
            cost=(sum(abs(a-b) for a,b in zip(v,prev)) if prev else abs(sum(v)/n-(lo+hi)/2))+.15*abs(sum(v)/n-(lo+hi)/2)
            if best is None or cost<best[0]: best=(cost,v)
        prev=best[1]; out.append('['+' '.join(nm(m,sharp) for m in prev)+']'+('','@0.65','@0.75','@0.6')[len(out)%4])
    return '| '+' | '.join(out)+' |'
def arp(chords,pats,lo=50,k=5,sharp=False,root=False):
    """Broken chords: pattern digits count chord notes up from the lowest at or above `lo`."""
    out=[]
    for i,c in enumerate(chords):
        r,p=ch(c); b=[m for m in range(lo,110) if m%12 in p]
        while root and b[0]%12!=r: b=b[1:]
        out.append(re.sub(r'(?<![@.\d])\d+',lambda m:nm(b[int(m[0])],sharp),pats[i%len(pats)]))
    return '| '+' | '.join(out)+' |'
def row(s): return '| '+' | '.join(x.strip() for x in s.strip().strip('|').split('|'))+' |'
V={
'box':'''voice box
  osc sine
  osc sine oct=2 level=0.28 decay=0.4
  osc sine semi=38 level=0.12 decay=0.09
  noise 0.05 color=white hp=2500 lp=8000 decay=0.012
  amp 0.001 1.7 0 0.9
  reverb 0.3 0.8''',
'harp':'''voice harp = harp: reverb 0.28 0.75''',
'celli':'''voice celli
  osc saw unison=3 detune=8
  osc tri level=0.5
  filter lp cut=850 res=0.05 key=0.4
  amp 0.22 0.6 0.85 0.55
  pitch vib=4.8/0.07
  reverb 0.28 0.8''',
'solo':'''voice solo
  osc saw unison=2 detune=5
  osc tri level=0.5
  filter lp cut=1500 res=0.08 key=0.5
  amp 0.11 0.5 0.85 0.4
  pitch vib=5.2/0.14 glide=0.07
  eq mid=1
  reverb 0.3 0.8''',
'vio':'''voice vio
  osc saw unison=4 detune=11
  filter lp cut=2000 res=0.05 key=0.4
  filter hp cut=180
  amp 0.25 0.5 0.85 0.6
  pitch vib=5.3/0.09
  reverb 0.3 0.8''',
'high':'''voice high
  osc saw unison=4 detune=10
  filter lp cut=2600 res=0.05 key=0.3
  filter hp cut=250
  amp 0.09 0.4 0.85 0.4
  pitch vib=5.5/0.12 glide=0.05
  reverb 0.3 0.8''',
'ahh':'''voice ahh
  osc saw unison=5 detune=22
  noise 0.12 color=pink hp=900 lp=4000
  filter hp cut=640 res=0.45
  filter lp cut=1180 res=0.55
  amp 0.2 0.5 0.9 0.5
  pitch vib=4.7/0.13
  reverb 0.4 0.85''',
'low_choir':'''voice low_choir
  osc saw unison=5 detune=16
  osc sine level=0.5
  filter bp cut=520 res=0.4
  amp 0.16 0.5 0.9 0.45
  pitch vib=4.4/0.1
  reverb 0.35 0.85''',
'flute':'''voice flute
  osc sine
  osc tri level=0.3
  osc sine oct=1 level=0.14
  noise 0.1 color=pink hp=1200 lp=6000
  amp 0.07 0.25 0.85 0.22
  pitch vib=5/0.13 glide=0.04
  reverb 0.32 0.8''',
'horn':'''voice horn
  osc saw
  osc tri level=0.7
  filter lp cut=620 res=0.05 env=1.1 a=0.09 d=0.6 key=0.6
  amp 0.06 0.4 0.8 0.35
  pitch glide=0.03
  reverb 0.32 0.8''',
'brass':'''voice brass
  osc saw unison=3 detune=7
  filter lp cut=900 res=0.08 env=1.6 a=0.05 d=0.4 key=0.5
  amp 0.035 0.3 0.8 0.25
  reverb 0.25 0.75''',
'bass':'''voice bass
  osc sine
  osc tri level=0.6
  osc saw level=0.18
  filter lp cut=700 key=0.3
  amp 0.02 0.5 0.75 0.2''',
'pizz':'''voice pizz
  osc tri
  osc sine oct=1 level=0.3 decay=0.12
  noise 0.12 color=pink lp=1500 decay=0.02
  filter lp cut=900 env=1.5 d=0.15 key=0.4
  amp 0.003 0.45 0 0.2
  reverb 0.15 0.6''',
'acc':'''voice acc
  osc pulse pw=0.35 unison=2 detune=13
  osc tri oct=1 level=0.25
  filter lp cut=1500 res=0.05 key=0.5
  amp 0.05 0.3 0.8 0.14
  tremolo 5.6 0.12
  reverb 0.2 0.6''',
'clar':'''voice clar
  osc square level=0.7
  osc sine level=0.6
  noise 0.03 color=pink hp=1500 lp=5000
  filter lp cut=1300 res=0.05 key=0.6
  amp 0.04 0.3 0.8 0.14
  pitch vib=4.8/0.06 glide=0.025
  reverb 0.2 0.65''',
'guitar':'''voice guitar
  osc saw level=0.7
  osc tri
  filter lp cut=900 env=2 d=0.18 key=0.4
  amp 0.004 0.5 0 0.12
  reverb 0.15 0.6''',
'bells':'''voice bells
  osc sine
  osc sine oct=-1 level=0.5
  osc sine semi=3.1 level=0.2 decay=1.6
  osc sine semi=7.05 level=0.14 decay=1
  osc sine oct=1 level=0.5 decay=1.8
  osc sine semi=17.8 level=0.14 decay=0.7
  osc sine semi=24.3 level=0.12 decay=0.45
  noise 0.12 color=pink hp=500 lp=3000 decay=0.03
  amp 0.003 3.4 0 1.2
  tremolo 1.3 0.18
  reverb 0.4 0.9''',
'ripple':'''voice ripple
  osc tri
  osc sine oct=1 level=0.3 decay=0.3
  filter lp cut=1100 env=1 d=0.4 key=0.4
  amp 0.004 0.9 0 0.5
  chorus 0.6
  delay 3/8 0.4 0.3
  reverb 0.3 0.85''',
'glass':'''voice glass
  osc sine
  osc sine oct=1 level=0.2
  osc tri level=0.2
  noise 0.04 color=pink hp=800 lp=3000
  amp 0.3 0.5 0.85 0.7
  pitch vib=3.6/0.16 glide=0.14
  chorus 0.5
  reverb 0.42 0.9''',
'marimba':'''voice marimba
  osc sine
  osc sine oct=2 level=0.22 decay=0.09
  osc tri level=0.35 decay=0.3
  noise 0.1 color=pink hp=400 lp=2500 decay=0.02
  amp 0.002 0.8 0 0.35
  reverb 0.28 0.8''',
'pulse':'''voice pulse
  osc sine
  osc saw level=0.35
  filter lp cut=260 res=0.15 env=1.8 d=0.14 key=0.3
  amp 0.004 0.28 0.15 0.08''',
'knock':'''voice knock
  noise 1 color=pink
  filter bp cut=620 res=0.72
  amp 0.001 0.1 0 0.04
  reverb 0.35 0.85''',
'knock2':'''voice knock2
  noise 1 color=pink
  filter bp cut=930 res=0.75
  amp 0.001 0.08 0 0.04
  reverb 0.35 0.85''',
'pick':'''voice pick
  osc sine fixed=2090
  osc sine fixed=3310 level=0.6 decay=0.25
  osc sine fixed=5120 level=0.3 decay=0.12
  noise 0.5 color=white hp=2500 lp=9000 decay=0.015
  amp 0.001 0.5 0 0.2
  reverb 0.4 0.9''',
'deep':'''voice deep
  osc sine fixed=52
  osc sine fixed=81 level=0.4 decay=0.2
  noise 0.5 color=pink lp=700 decay=0.06
  pitch from=7 time=0.06
  amp 0.002 0.7 0 0.15
  reverb 0.25 0.85''',
'taiko':'''voice taiko
  osc sine fixed=66
  osc sine fixed=108 level=0.5 decay=0.22
  noise 0.9 color=pink lp=1600 hp=90 decay=0.05
  pitch from=6 time=0.05
  amp 0.001 0.6 0 0.12
  drive 0.15
  reverb 0.22 0.75''',
'tom':'''voice tom
  osc sine fixed=122
  osc sine fixed=196 level=0.4 decay=0.12
  noise 0.7 color=pink lp=2500 hp=150 decay=0.04
  pitch from=4 time=0.05
  amp 0.001 0.28 0 0.08
  reverb 0.2 0.7''',
'rattle':'''voice rattle
  noise 1 color=white hp=2200 lp=8000
  noise 0.7 color=pink lp=1800 hp=500 decay=0.04
  amp 0.001 0.07 0 0.03
  reverb 0.15 0.6''',
'frame':'''voice frame
  osc sine fixed=88
  noise 0.7 color=pink lp=1400 hp=120 decay=0.07
  pitch from=3 time=0.05
  amp 0.002 0.4 0 0.12
  reverb 0.25 0.8''',
'shake':'''voice shake
  noise 1 color=white hp=4000 lp=10000
  amp 0.02 0.07 0 0.04''',
'brush':'''voice brush
  noise 1 color=white hp=2500 lp=7500
  amp 0.012 0.1 0 0.05
  reverb 0.12 0.5''',
'air':'''voice air
  noise 1 color=pink
  filter bp cut=700 res=0.35
  amp 1.2 1 0.9 1.2
  tremolo 0.17 0.6
  reverb 0.2 0.8''',
'crash':'''voice crash
  noise 1 color=white hp=2800 lp=11000
  noise 0.6 color=pink hp=700 lp=3000 decay=0.5
  amp 0.004 2.2 0 0.8
  reverb 0.2 0.8''',
'organ':'''voice organ
  osc sine
  osc sine oct=1 level=0.6
  osc sine oct=2 level=0.3
  osc sine semi=19 level=0.2
  osc saw level=0.12 lp=2500
  amp 0.03 0.2 1 0.2
  reverb 0.35 0.9''',
}
M={}
def piece(name,head,parts,meant='',note='',lufs=-23.5):
    """parts: name:(voice, relative dB, bars). dB are targets for each part alone, the mix is measured and set."""
    M[name]=dict(head=head,parts=parts,note=note,lufs=lufs,meant=meant)
def source(name,vols,gain):
    m=M[name]; h=f'// Emberwick: {name}. {m["note"]}\n'
    if m['meant']: h+='meant '+m['meant']+'\n'
    h+='//NEXT//\n'+m['head'].strip()+f'\ngain {gain:.1f}\n'
    seen=[]
    for v,_,_ in m['parts'].values():
        if v not in seen: seen.append(v); h+=V[v]+'\n'
    for p,(v,_,b) in m['parts'].items():
        bars=b.strip().strip('|').split('|'); rows=[]
        for i in range(0,len(bars),4): rows.append('| '+' | '.join(x.strip() for x in bars[i:i+4])+' |')
        h+=f'part {p} voice={v} vol={vols[p]:.1f}\n'+''.join('  '+r+'\n' for r in rows)
    j=sum(len(b.strip().strip('|').split('|')) for _,_,b in list(m['parts'].values())[:1]); t=int(re.search(r'tempo (\d+)',m['head'])[1]); mt=re.search(r'meter (\d+)/(\d+)',m['head']); L=j*int(mt[1])*4/int(mt[2])*60/t
    m['len']=L; h=h.replace('//NEXT//',f'// next: {L:.4f}   (seconds from the start of this part to the start of the next; the rest of the file is ringing tail)'); n=int(L/.25+.5)
    n=int(L*10+.5); fade=[-.5,-1,-1.5,-2,-3,-4,-5,-6,-8,-10,-12,-15,-18,-22,-27,-33,-40,-50,-65,-80]
    h+='envelope hop=100ms   // the last notes ring on past the end, then fade before the 20 s limit\n'
    lv=[0]*(n+1)+fade+[-80]*6
    h+=''.join('~ '+' '.join(str(x) for x in lv[k:k+50])+'\n' for k in range(0,len(lv),50))
    return h
def solve(name):
    m=M[name]; vols={p:-6. for p in m['parts']}; gain=0.
    for it in range(3):
        j=hear(source(name,vols,gain),name)
        lv={x['part']:x['loudness_db'] for x in j['score']['parts']}
        top=m['ref'] if 'ref' in m else -26
        for p,(v,db,b) in m['parts'].items(): vols[p]=max(-60,min(24,vols[p]+(top+db)-lv[p]))
        gain=max(-60,min(24,gain+m['lufs']-j['facts']['loudness_lufs'])) if it else gain
    s=source(name,vols,gain); j=hear(s,name); 
    d=m['lufs']-j['facts']['loudness_lufs']
    if abs(d)>.3: gain+=d; s=source(name,vols,gain); j=hear(s,name)
    open(f'{OUT}/{name}.hum','w').write(s); return j
