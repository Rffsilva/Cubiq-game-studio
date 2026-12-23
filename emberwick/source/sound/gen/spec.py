import sys,numpy as np
from scipy.io import wavfile
from scipy.signal import stft
from PIL import Image,ImageDraw
def panel(n,w=420,h=230):
    sr,x=wavfile.read(f'/tmp/hs/{n}.wav'); x=x.astype(float); x=x[:,0] if x.ndim>1 else x
    x=x/(32768 if abs(x).max()>2 else 1)
    f,t,Z=stft(x,sr,nperseg=1024,noverlap=1024-max(64,len(x)//900)); D=20*np.log10(abs(Z)+1e-6)
    ys=np.geomspace(40,16000,170); idx=np.clip(np.searchsorted(f,ys),0,len(f)-1)
    G=np.clip((D[idx]+90)/75,0,1); im=Image.fromarray((G[::-1]*255).astype('uint8')).resize((w,170))
    im=Image.merge('RGB',[im.point(lambda v:min(255,int(v*1.4))),im.point(lambda v:max(0,int(v*1.6-150))),im.point(lambda v:int(90*(v/255)*(1-v/255)*4)+int(v*.2))])
    P=Image.new('RGB',(w,h),'black'); P.paste(im,(0,14)); d=ImageDraw.Draw(P); d.text((3,1),f'{n} {len(x)/sr:.2f}s pk{abs(x).max():.2f}',fill='white')
    k=len(x)//w; 
    for i in range(w):
        s=x[i*k:(i+1)*k]; d.line([(i,208-s.max()*20),(i,208-s.min()*20)],fill=(120,220,160))
    for fr in (100,1000,10000): y=14+170*(1-np.log(fr/40)/np.log(400)); d.line([(0,y),(6,y)],fill='cyan')
    return P
ns=sys.argv[2:]; c=4; R=-(-len(ns)//c); S=Image.new('RGB',(c*424,R*234),'gray')
for i,n in enumerate(ns): S.paste(panel(n),(i%c*424,i//c*234))
S.save(sys.argv[1])
