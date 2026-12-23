"""Turns the numbers of the original Kingdom Fighters (Godot .tres files) into Luau tables.
python3 convert.py /path/to/kingdomfighters ../../../games/kingdom-fighters/scripts

Every resource becomes one table, only the values that differ from its class's defaults; the defaults come from the
original's .gd files. Units stay the original's (pixels, 60 ticks a second): scripts/db.luau reads them and
scripts/units.luau converts. Never edit the d_*.luau files by hand."""
import os, re, sys, json, collections
SRC, OUT = sys.argv[1], sys.argv[2]
MAX = 200*1024
IDENT = re.compile(r'^[A-Za-z_]\w*$')
KEYWORDS = set('and break do else elseif end false for function if in local nil not or repeat return then true until while continue'.split())

class Ref(str): pass                       # another resource file
class Raw(str): pass
class Tok:
    R = re.compile(r'\s*(?:(?P<str>[&^]?"(?:[^"\\]|\\.)*")|(?P<num>-?\d+\.?\d*(?:e-?\d+)?)|(?P<id>[A-Za-z_]\w*)|(?P<p>[\[\](){},:=]))', re.S)
    def __init__(s, t): s.t = t; s.i = 0; s.c = None; s.next()
    def next(s):
        m = Tok.R.match(s.t, s.i)
        if not m: s.c = (None, None); return
        s.i = m.end(); k = m.lastgroup; s.c = (k, m.group(k))
    def take(s, v=None):
        c = s.c
        if v is not None and c[1] != v: raise ValueError(f'want {v} got {c} near {s.t[max(0,s.i-60):s.i+20]!r}')
        s.next(); return c
def value(t, env):
    k, v = t.take()
    if k == 'str': return json.loads(v.lstrip('&^').replace('\n', '\\n').replace("\\'", "'"))
    if k == 'num': return float(v) if ('.' in v or 'e' in v) else int(v)
    if v == '[':
        a = []
        while t.c[1] != ']':
            a.append(value(t, env))
            if t.c[1] == ',': t.take()
        t.take(']'); return a
    if v == '{':
        d = {}
        while t.c[1] != '}':
            q = value(t, env); t.take(':'); d[q if not isinstance(q, (list, dict)) else json.dumps(q)] = value(t, env)
            if t.c[1] == ',': t.take()
        t.take('}'); return d
    if k == 'id':
        if v in ('true', 'false'): return v == 'true'
        if v == 'null': return None
        if t.c[1] == '[':                  # Array[Type](...), Dictionary[a, b](...)
            n = 0
            while 1:
                c = t.take()[1]; n += (c == '[')-(c == ']')
                if n == 0: break
        t.take('('); a = []
        while t.c[1] != ')':
            a.append(value(t, env))
            if t.c[1] == ',': t.take()
        t.take(')')
        if v == 'ExtResource': return env['ext'].get(a[0])
        if v == 'SubResource': return env['sub'].get(a[0])
        if v in ('Array', 'Dictionary'): return a[0] if a else []
        if v.startswith('Vector2') or v.startswith('Vector3'): return dict(zip('xyz', a))
        if v.startswith('Rect2'): return dict(zip('xywh', a))
        if v == 'Color': return '#'+''.join('%02x' % max(0, min(255, round(x*255))) for x in a[:3])
        if v.startswith('Packed'): return a
        return None
    raise ValueError((k, v))

SECT = re.compile(r'^\[(gd_resource|ext_resource|sub_resource|resource)\b([^\n]*)\]\s*$', re.M)
def parse(path):
    t = open(path, encoding='utf8').read(); ms = list(SECT.finditer(t)); env = dict(ext={}, sub={}); cls = None; res = None
    for i, m in enumerate(ms):
        at = dict(re.findall(r'(\w+)="([^"]*)"', m[2])); body = t[m.end():ms[i+1].start() if i+1 < len(ms) else len(t)]
        if m[1] == 'gd_resource': cls = at.get('script_class')
        elif m[1] == 'ext_resource': env['ext'][at['id']] = Ref(at['path']) if at.get('path', '').startswith('res://data/') else Raw(at.get('path', ''))
        else:
            d = {}; tk = Tok(body)
            while tk.c[0]:
                k = tk.take()[1]; tk.take('='); d[k] = value(tk, env)
            sc = d.pop('script', None)
            for k in [k for k, v in d.items() if isinstance(v, Raw)]: del d[k]
            d['_class'] = CLASS_OF.get(sc, None) or (cls if m[1] == 'resource' else None)
            if m[1] == 'sub_resource': env['sub'][at['id']] = d
            else: res = d
    return cls, res

CLASS_OF, DEFAULTS, ENUMS, PARENT = {}, {}, {}, {}
def classes():
    for r, _, fs in os.walk(f'{SRC}/scripts'):
        for f in fs:
            if not f.endswith('.gd'): continue
            t = open(f'{r}/{f}', encoding='utf8').read(); m = re.search(r'^class_name (\w+)', t, re.M)
            if not m: continue
            n = m[1]; CLASS_OF[Raw('res://'+os.path.relpath(f'{r}/{f}', SRC))] = n; p = re.search(r'^extends (\w+)', t, re.M); PARENT[n] = p and p[1]
            en = {}
            for e in re.finditer(r'^enum (\w+)\s*\{(.*?)\}', t, re.M | re.S):
                i = 0
                for x in re.sub(r'#[^\n]*', '', e[2]).split(','):
                    x = x.strip()
                    if not x: continue
                    if '=' in x: x, q = x.split('='); i = int(q, 0)
                    en[f'{e[1]}.{x.strip()}'] = i; i += 1
            ENUMS[n] = en
    for r, _, fs in os.walk(f'{SRC}/scripts'):
        for f in fs:
            if not f.endswith('.gd'): continue
            t = open(f'{r}/{f}', encoding='utf8').read(); m = re.search(r'^class_name (\w+)', t, re.M)
            if not m: continue
            n = m[1]; d = {}; consts = dict(re.findall(r'^const (\w+)(?:\s*:\s*\w+)?\s*:?=\s*([^\n#]+)', t, re.M))
            for e in re.finditer(r'^@export[\w]*(?:\([^)]*\))?\s+var (\w+)\s*(?::\s*([\w\[\], .]+?))?\s*(?::?=\s*(.+?))?\s*(?:#.*)?$', t, re.M):
                k, ty, v = e[1], (e[2] or '').strip(), (e[3] or '').strip()
                if ':=' in e[0] and not v: continue
                v = consts.get(v, v).strip()
                try:
                    if not v: x = {'int': 0, 'float': 0.0, 'bool': False, 'String': '', 'StringName': ''}.get(ty)
                    elif v in ENUMS[n]: x = ENUMS[n][v]
                    elif '.' in v and '.'.join(v.split('.')[1:]) in ENUMS.get(v.split('.')[0], {}): x = ENUMS[v.split('.')[0]]['.'.join(v.split('.')[1:])]
                    elif v in ('Vector2i.ZERO', 'Vector2.ZERO'): x = dict(x=0, y=0)
                    elif v in ('Color.WHITE',): x = '#ffffff'
                    else:
                        if v[0] in '[{' and v[-1] not in ']}':          # goes on over more lines
                            i = t.index(e[0]) + e[0].index(v); v = t[i:i+20000]
                        x = value(Tok(v), dict(ext={}, sub={}))
                except Exception as er: UNKNOWN.append(f'{n}.{k} = {v[:60]}'); continue
                if x not in (None, [], {}): d[k] = x
            DEFAULTS[n] = d
UNKNOWN = []

def lit(v):
    if v is True: return 'true'
    if v is False: return 'false'
    if v is None: return 'nil'
    if isinstance(v, Ref): return q('@'+v[len('res://data/'):].replace('.tres', ''))
    if isinstance(v, str): return q(v)
    if isinstance(v, float): return repr(round(v, 5)).rstrip('0').rstrip('.') or '0'
    if isinstance(v, int): return str(v)
    if isinstance(v, list): return '{'+','.join('false' if x is None else lit(x) for x in v)+'}'
    return '{'+','.join(key(k)+'='+lit(x) for k, x in v.items() if x is not None)+'}'
def q(s): return '"'+s.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n')+'"'
def key(k): return str(k) if isinstance(k, str) and IDENT.match(k) and k not in KEYWORDS else '['+(q(k) if isinstance(k, str) else lit(k))+']'
def slim(d):
    df = DEFAULTS.get(d.get('_class'), {})
    return {k: (slim(v) if isinstance(v, dict) and '_class' in v else [slim(x) if isinstance(x, dict) and '_class' in x else x for x in v] if isinstance(v, list) else v)
            for k, v in d.items() if k == '_class' or df.get(k, None) != v}

def main():
    classes(); groups = collections.OrderedDict(); bad = []
    for r, ds, fs in os.walk(f'{SRC}/data'):
        ds.sort()
        for f in sorted(fs):
            if not f.endswith('.tres'): continue
            rel = os.path.relpath(f'{r}/{f}', f'{SRC}/data')[:-5]
            if rel.split('/')[0] in SKIP or rel in SKIP: continue
            try: cls, d = parse(f'{r}/{f}')
            except Exception as e: bad.append((rel, str(e)[:160])); continue
            d['_class'] = d.get('_class') or cls; groups.setdefault(rel.split('/')[0] if '/' in rel else 'config', {})[rel] = slim(d)
    index = {}
    for f in os.listdir(OUT):
        if f.startswith('d_') and f.endswith('.luau'): os.remove(f'{OUT}/{f}')
    def write(name, items):
        part = []; size = 0; n = 0
        def flush():
            nonlocal part, size, n
            if not part: return
            fn = f'd_{name}' + (f'_{n}' if n else ''); n += 1
            open(f'{OUT}/{fn}.luau', 'w').write('-- world: none\n-- Made by sources/kingdom-fighters/data/convert.py. Do not edit.\nreturn {\n'+',\n'.join(part)+'\n}\n'); FILES.setdefault(name, []).append(fn); part = []; size = 0
        for k, v in items.items():
            s = f'[{q(k)}]={lit(v)}'
            if size+len(s) > MAX: flush()
            part.append(s); size += len(s)+2
        flush()
    FILES = {}
    for g, items in groups.items(): write(g, items)
    for f in sorted(os.listdir(f'{SRC}/data')):
        if f.endswith('.json') and f[:-5] not in SKIP:
            j = json.load(open(f'{SRC}/data/{f}')); write('j_'+f[:-5], j if isinstance(j, dict) else {'list': j})
    j = json.load(open(f'{SRC}/data/kingdom/npc_cast.json')); write('j_npc_cast', j if isinstance(j, dict) else {'list': j})
    used = {v.get('_class') for g in groups.values() for v in g.values()} | set(DEFAULTS)
    write('defaults', {k: v for k, v in DEFAULTS.items() if v})
    open(f'{OUT}/d_index.luau', 'w').write('-- world: none\n-- Made by sources/kingdom-fighters/data/convert.py. Do not edit.\nreturn '+lit(FILES)+'\n')
    print(len(groups), 'groups', sum(len(g) for g in groups.values()), 'resources;', sum(os.path.getsize(f'{OUT}/{f}') for f in os.listdir(OUT) if f.startswith('d_'))>>10, 'KB in', sum(len(f) for f in FILES.values()), 'files')
    print({k: len(v) for k, v in groups.items()})
    print('not read:', bad[:12], len(bad)); print('defaults not understood:', len(UNKNOWN), UNKNOWN[:40])
SKIP = {'audio', 'packs', 'build_info', 'hit_look_audit', 'boss_builds', 'form_gear', 'training_catalog'}
main()
