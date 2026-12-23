import subprocess,json,re,os,sys
from concurrent.futures import ThreadPoolExecutor
HUM=os.environ.get('HUM','hum')   # the engine's `hum` example: cargo build --release -p voxel-audio --example hum
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
def hear(src,name,wav=True):
    p=f'/tmp/hs/{name}.hum'; open(p,'w').write(src)
    r=subprocess.run([HUM,p]+([f'/tmp/hs/{name}.wav'] if wav else []),capture_output=True,text=True)
    if r.returncode: raise RuntimeError(name+': '+r.stderr[-900:])
    return json.loads(r.stdout)
def show(n,j,v=0):
    s=j['scores'];f=j['facts']
    print(f"{n:16}{s['overall']:5} cl{s['clean']} ba{s['balance']} ha{s['harmony']} rh{s['rhythm']} in{s['interest']} | {f['seconds']:.2f}s int{f['loudness_lufs']:.1f} max{f['loudest_lufs']:.1f}")
    for p in j['problems']: print('     ',p['severity'],p['kind'],p['what'][:420 if v else 230])
