"""Talks to `cubiq mcp` over stdio: m = Mcp('/path/to/project'); m.call('tool_name', {...})."""
import json, subprocess, os, sys, shutil, tempfile, base64, io, fcntl, time
CUBIQ = os.environ.get('CUBIQ') or shutil.which('cubiq') or os.path.expanduser('~/.voxel/bin/cubiq'); TMP = tempfile.gettempdir()
ENV = dict(os.environ, WGPU_BACKEND='vulkan') if sys.platform.startswith('linux') else dict(os.environ)
class Mcp:
    def __init__(s, project=None, slots=4):
        # several builders share this machine: at most `slots` engines run at once, the rest wait their turn
        s.slot = None
        while s.slot is None:
            for q in range(slots):
                f = open(f'{TMP}/mcp-slot-{q}', 'w')
                try: fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB); s.slot = f; break
                except OSError: f.close()
            else: time.sleep(1)
        s.err = f'{TMP}/mcp-{os.getpid()}.err'
        a = [CUBIQ, 'mcp', '--pool-scale', os.environ.get('KF_POOL', '0.25')]+(['--project', project] if project else [])
        s.p = subprocess.Popen(a, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(s.err, 'w'), text=True, env=ENV, bufsize=1)
        s.n = 0
        s.rpc('initialize', dict(protocolVersion='2025-06-18', capabilities={}, clientInfo=dict(name='kingdom-fighters', version='1')))
        s.p.stdin.write(json.dumps(dict(jsonrpc='2.0', method='notifications/initialized'))+'\n'); s.p.stdin.flush()
    def rpc(s, m, p):
        s.n += 1; s.p.stdin.write(json.dumps(dict(jsonrpc='2.0', id=s.n, method=m, params=p))+'\n'); s.p.stdin.flush()
        while 1:
            l = s.p.stdout.readline()
            if not l: raise SystemExit('mcp ended: '+open(s.err).read()[-3000:])
            r = json.loads(l)
            if r.get('id') == s.n:
                if 'error' in r: raise RuntimeError(json.dumps(r['error'])[:3000])
                return r['result']
    def raw(s, tool, args=None): return s.rpc('tools/call', dict(name=tool, arguments=args or {}))
    def call(s, tool, args=None, fail=True, **k):
        r = s.raw(tool, dict(args or {}, **k)); t = '\n'.join(c.get('text', '') for c in r.get('content', []) if c.get('type') == 'text')
        if r.get('isError'):
            if fail: raise RuntimeError(f'{tool}: {t[:4000]}')
            return None
        return r.get('structuredContent') or t
    def picture(s, tool, args, out):
        """Save the picture a tool answers with."""
        r = s.raw(tool, args); im = [c for c in r['content'] if c['type'] == 'image']
        if not im: raise RuntimeError(r['content'][0].get('text', '')[:2000])
        from PIL import Image
        Image.open(io.BytesIO(base64.b64decode(im[0]['data']))).convert('RGB').save(out, quality=90); return r.get('structuredContent')
    def close(s): s.p.stdin.close(); s.p.wait(60); s.slot.close()
