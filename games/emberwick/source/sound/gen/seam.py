import os,json,re,glob,numpy as np
from scipy.io import wavfile
g={}
for p in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','m_*.hum'))):
    n=p.split('/')[-1][:-4]; t=open(p).read(); q=re.search(r'// next: ([\d.]+)',t)
    if not q: print('no next',n); continue
    g.setdefault(n[:-2],[]).append((n,float(q[1])))
for k,ps in g.items():
    out=np.zeros(48000*100); t=0; seams=[]
    for n,L in ps+ps[:1]:
        sr,x=wavfile.read(f'/tmp/hs/{n}.wav'); x=x[:,0].astype(float); x/=32768 if abs(x).max()>2 else 1
        i=int(t*sr); out[i:i+len(x)]+=x; seams.append(t); t+=L
    rms=lambda a,b:20*np.log10(np.sqrt(np.mean(out[int(a*sr):int(b*sr)]**2))+1e-9)
    print(k,'total %.1f s'%(t-ps[0][1]),'peak %.2f'%abs(out).max(),' '.join('%.0f>%.0f>%.0f'%(rms(s-1,s),rms(s,s+.5),rms(s+.5,s+2)) for s in seams[1:]),'dB around seams')
