"""cut.py OUT.mp4: the trailer: pictures from film/, small camera moves over held drawings, and its sound"""
import sys,os,glob,wave,subprocess,math; import numpy as np; from PIL import Image,ImageDraw,ImageFont
HERE=os.path.dirname(os.path.abspath(__file__))
WORK=os.environ.get('WORK','/tmp/housecat-trailer'); os.chdir(WORK); FPS=30; SR=48000; W,H=1280,720; S=WORK+'/snd/assets/sounds/'
# shot, seconds, from which second, zoom from-to, where the zoom looks (0..1)
SEQ=[('h1',3.2,0,1.0,1.10,(.75,.75)),('h2',2.8,0,1.0,1.05,(.45,.5)),('h3',3.2,0,1.06,1.0,(.5,.5)),('h4',4.0,0,1.0,1.08,(.4,.3)),('h5',3.2,0,1.0,1.07,(.55,.5)),('h6',2.0,0,1.0,1.04,(.6,.4)),('h7',1.6,0,1.0,1.22,(.5,.4)),
     ('f1',1.5,0,1,1,0),('f2',1.5,0,1,1,0),('f3',1.2,0,1,1,0),('f4',1.5,0,1,1,0),('f5',1.2,0,1,1,0),('f6',.95,0,1,1,0),('f7',1.2,0,1,1,0),('f8',1.7,0,1,1,0),('h8',4.0,0,1.0,1.06,(.4,.5)),('title',3.2,0,1,1,0)]
T0={}; t=0
for n,d,*_ in SEQ: T0[n]=t; t+=round(d*FPS)/FPS
END=t; print('length',round(END,2),{k:round(v,2) for k,v in T0.items()})
def shots(n): return {int(os.path.basename(f)[:-4]):f for f in glob.glob(f'film/{n}/*.jpg')}
def title(i,cache={}):
    if 'bg' not in cache:
        a=Image.open(sorted(shots('h2').values())[-1]).convert('RGB').resize((W,H),Image.LANCZOS); b=Image.open(shots('f1')[26]).convert('RGB').resize((W,H),Image.LANCZOS)
        a=a.transform((W,H),Image.AFFINE,(1,0,120,0,1,0)); b=b.transform((W,H),Image.AFFINE,(1,0,-250,0,1,0))
        m=Image.new('L',(W*2,H*2),0); ImageDraw.Draw(m).polygon([(W*2*.56,0),(W*2,0),(W*2,H*2),(W*2*.44,H*2)],fill=255); m=m.resize((W,H),Image.LANCZOS); a.paste(b,(0,0),m); d=ImageDraw.Draw(a); d.line([(W*.56,-9),(W*.44,H+9)],fill='#fff6e2',width=14); cache['bg']=a
        q=Image.new('RGBA',(W,H)); d=ImageDraw.Draw(q); d.text((W/2,H*.80),'HOUSECAT',font=ImageFont.truetype('font/title.ttf',170),fill='#fff6e2',anchor='mm',stroke_width=16,stroke_fill='#2a1a1c'); cache['t']=q
    k=min(1,i/5); z=1.6-.6*(1-(1-k)**3) if i<5 else 1; im=cache['bg'].copy()
    if i>=8:
        k=min(1,(i-8)/4); z=1.5-.5*k; q=cache['t']; w,h=int(W/z),int(H/z); q=q.crop((int((W-w)/2),int(H*.80-h*.80),int((W-w)/2)+w,int(H*.80-h*.80)+h)).resize((W,H),Image.BILINEAR) if z>1 else q; im.paste(q,(0,0),q)
    return im
CURVE=[min(255,int(255*(v/255)**1.12*k)) for k in (1.0,.85,.68) for v in range(256)]
def EVENING(im): return im.point(CURVE)
def pictures(pipe):
    for n,d,a,z0,z1,c in SEQ:
        N=round(d*FPS); fr=shots(n) if n!='title' else {}; last=None; ks=sorted(fr)
        for i in range(N):
            if n=='title': im=title(i)
            else:
                k=max([q for q in ks if q<=i+round(a*FPS)] or ks[:1]); 
                if k!=last: src=Image.open(fr[k]).convert('RGB'); last=k
                im=src; u=i/max(1,N-1); u=u*u*(3-2*u); z=z0+(z1-z0)*u; w,h=W/z,H/z
                if n[0]=='h': x,y=(W-w)*c[0],(H-h)*c[1]; im=im.resize((W,H),Image.BICUBIC,box=(x,y,x+w,y+h))
            if n=='f8' and i>=N-9: im=Image.blend(im,Image.new('RGB',(W,H),'white'),(i-N+10)/9)
            if n=='h8' and i<14: im=Image.blend(im,Image.new('RGB',(W,H),'white'),1-(i+1)/15)
            if n=='h1' and i<8: im=Image.blend(Image.new('RGB',(W,H),'#fff6e2'),im,(i+1)/9)
            if n=='h5': im=EVENING(im)
            if n=='h5' and i<6: im=Image.blend(Image.new('RGB',(W,H),'#2a1a1c'),im,(i+1)/7)
            if n=='title' and i>N-10: im=Image.blend(im,Image.new('RGB',(W,H),'#120c10'),(i-N+10)/10)
            pipe.write(im.tobytes())
# ---------------------------------------------------------------- sound
def load(n):
    w=wave.open(S+n+'.wav'); a=np.frombuffer(w.readframes(w.getnframes()),np.int16).astype(np.float32)/32768; a=a.reshape(-1,w.getnchannels()); a=a[:,:2] if a.shape[1]>1 else np.repeat(a,2,1); r=w.getframerate()
    return a if r==SR else np.stack([np.interp(np.arange(0,len(a),r/SR),np.arange(len(a)),a[:,c]) for c in (0,1)],1).astype(np.float32)
N=int(END*SR); mix=np.zeros((N,2),np.float32); B=(.10,.24,.38,.52,.64,.76,.86,.96)
def put(n,t,v=1,pan=0,rate=1):
    a=load(n); a=a if rate==1 else np.stack([np.interp(np.arange(0,len(a),rate),np.arange(len(a)),a[:,c]) for c in (0,1)],1).astype(np.float32); i=int(t*SR)
    if i>=N: return
    a=a[:N-i]*v; mix[i:i+len(a)]+=a*np.array([min(1,1-pan),min(1,1+pan)],np.float32)
def bed(n,a,b,v,fi=.05,fo=.05,start=0):
    """a sound that goes on from a to b"""
    s=load(n); i,j=int(a*SR),min(N,int(b*SR)); k=(np.arange(j-i)+int(start*SR))%len(s); e=np.minimum(1,np.minimum(np.arange(j-i)/max(1,fi*SR),(j-i-np.arange(j-i))/max(1,fo*SR)))[:,None].astype(np.float32); vv=v if not isinstance(v,tuple) else np.linspace(v[0],v[1],j-i,dtype=np.float32)[:,None]; mix[i:j]+=s[k]*e*vv
G=T0; D=dict((n,d) for n,d,*_ in SEQ); smash=G['h4']+2.98
exec(open(os.path.join(HERE,'sounds.py')).read())
def limit(m,drive):
    m=m*drive; pk=np.abs(m).max(1); w=int(.004*SR); q=np.pad(pk,(w,w)); f=np.lib.stride_tricks.sliding_window_view(q,2*w+1)[:,::1].max(1); red=np.minimum(1,.89/np.maximum(f,1e-6)); c=np.convolve(np.pad(red,(w//2,w//2),'edge'),np.ones(w//2*2+1)/(w//2*2+1),'valid')[:len(m)]; print('limited',round(float((red<.99).mean()),3)); return np.clip(m*c[:,None],-.95,.95)
lv=np.full(N,HOMEUP,np.float32); lv[int((G['f1']-.03)*SR):int((G['h8']+.05)*SR)]=1; lv=np.convolve(np.pad(lv,(480,479),'edge'),np.ones(960)/960,'valid')[:N]; mix*=lv[:,None].astype(np.float32)
# the fight: less rumble, more bite, so that it does not go muddy
i,j=int((G['f1']-.03)*SR),int((G['h8']+.5)*SR); q=np.fft.rfft(mix[i:j],axis=0); f=np.fft.rfftfreq(j-i,1/SR); g=np.interp(np.log2(np.maximum(f,20)),np.log2([20,60,110,220,1200,2500,7000,14000,24000]),[.3,.5,.55,.8,1.1,1.5,1.5,1.2,1.0]); mix[i:j]=np.fft.irfft(q*g[:,None],j-i,axis=0)
mix=limit(mix,DRIVE); w=wave.open('trailer.wav','w'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix*32767).astype(np.int16).tobytes()); w.close()
for n in G: a=mix[int(G[n]*SR):int((G[n]+D[n])*SR)]; print(n,round(20*math.log10(np.sqrt((a**2).mean())+1e-9),1),end='  ')
print()
if 'sound' not in sys.argv:
    p=subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r',str(FPS),'-i','-','-i','trailer.wav','-c:v','libx264','-crf','19','-preset','medium','-pix_fmt','yuv420p','-af','aresample=192000,alimiter=limit=0.7:level=false:attack=2:release=40,aresample=48000','-c:a','aac','-b:a','320k','-shortest','-movflags','+faststart',sys.argv[1]],stdin=subprocess.PIPE); pictures(p.stdin); p.stdin.close(); p.wait()
