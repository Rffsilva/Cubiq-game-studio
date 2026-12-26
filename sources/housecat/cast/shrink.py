"""Smooth models with smaller pictures.  python3 shrink.py PROJECT [names,comma]

The engine bakes 2048x3072 pictures for a tree and a bowl of kibble alike. Nobody sees that on a fly, so everything
but the cat and the human gets pictures of at most 512 wide. Run by build.py; running it again changes nothing."""
import sys, os, io, glob, json, struct
from PIL import Image

KEEP, WIDE = ('cat', 'him'), 512

def shrink(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]
    j, blob = json.loads(b[20:20+n]), b[28+n:]
    pictures, out, changed = {i['bufferView'] for i in j['images']}, bytearray(), False
    for k, v in enumerate(j['bufferViews']):
        d = blob[v.get('byteOffset', 0):][:v['byteLength']]
        if k in pictures:
            im = Image.open(io.BytesIO(d))
            if im.width > WIDE:
                f = io.BytesIO(); im.resize((WIDE, im.height*WIDE//im.width), Image.BOX if im.width % WIDE == 0 else Image.LANCZOS).save(f, 'PNG'); d, changed = f.getvalue(), True
        out += b'\0' * (-len(out) % 4)
        v['byteOffset'], v['byteLength'] = len(out), len(d); out += d
    if not changed: return
    out += b'\0' * (-len(out) % 4); j['buffers'][0]['byteLength'] = len(out)
    t = json.dumps(j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 28+len(t)+len(out)) + struct.pack('<I4s', len(t), b'JSON') + t + struct.pack('<I4s', len(out), b'BIN\0') + out)

def run(project, only=None):
    for f in sorted(glob.glob(project+'/assets/clay/*.glb')):
        n = os.path.basename(f)[:-4]
        if n not in KEEP and (not only or n in only): shrink(f)

if __name__ == '__main__': run(sys.argv[1], sys.argv[2].split(',') if len(sys.argv) > 2 else None)
