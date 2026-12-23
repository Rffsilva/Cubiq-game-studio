"""Turns the original's recorded answers (next/test/golden/gear.json.gz) into modules for the test copy: write(KF, scripts_folder)."""
import glob, gzip, json, os, re
from quests import lua
KEYS = 'strength intelligence dexterity spirit carry_weight vitality'.split()
short = lambda s: re.sub(r'^.*/|\.tres$', '', s) if s else False
def value(v):
    if isinstance(v, dict) and set(v) == {'f'}: v = float(v['f'])
    return int(v) if isinstance(v, float) and v == int(v) else v
def char(d):
    """A saved character of the original as ours."""
    s = d['set_skills']; skills = {short(x): 0 for x in d['specials']+d['supers']}; skills.update({short(k): value(v) for k, v in d['skill_xp'].items() if short(k) in skills})
    return dict(name=d['name'], class_=d['archetype'], level=d['level'], picked=d['picked_level'], points=dict(zip(KEYS, d['stats'])), gear=[short(x) for x in d['weapons'][:1]+d['armor']], skills=skills, starter={short(x): True for x in d['starter']},
        specials=[short(s[0]), short(s[1]), short(s[3])], super=short(s[2]), tally={k[7:]: value(v) for k, v in d['quest_flags'].items() if k.startswith('skillq:')}, new=value(d['quest_flags'].get('book_new', 0)))
TAKE = {'visible_themes': lambda r: [t['id'] for t in r], 'closest': lambda r: [r['theme']['id'], short(r['step']['skill']), value(r['have'])] if r else [], 'learn_earned': lambda r: [short(x) for x in r], 'empty_slots': len, 'fix': value}
SAME = 'tracker_line score preferred_cut upgrades wearable is_better summary add add_share spread rows'.split()
def write(kf, folder):
    d = json.load(gzip.open(kf+'/next/test/golden/gear.json.gz')); now = {f'sheet:{i}': x for i, x in enumerate(d['pool'])}; chars, calls, seen = [], [], {}
    weights = {}
    for f in glob.glob(kf+'/data/archetypes/*.tres'):
        m = re.search(r'recommended_stats = \w+\((?:\[)?([\d, ]+)', open(f).read())
        if m: weights.setdefault(tuple(int(x) for x in m[1].split(',')), short(f))
    def ref(x):
        c = char(x); k = json.dumps(c, sort_keys=True)
        if k not in seen: chars.append(c); seen[k] = len(chars)
        return seen[k]
    for c, r, st in zip(d['calls'], d['rets'], d['states']):
        m, a = c['m'], c['a']; before = now.get(a[0]) if a and isinstance(a[0], str) else None
        # Ours always has a Skill set of its own, and never asks about no piece at all.
        skip = m in ('upgrades', 'wearable') and not a[-1] or m in ('learn_earned', 'empty_slots', 'fix', 'summary') and not before['skills_chosen']
        if (m in TAKE or m in SAME) and not skip:
            want = TAKE[m](r) if m in TAKE else [dict(label=x['label'], value=value(x['value'])) for x in r] if m == 'rows' else value(r) if not isinstance(r, list) else r
            args = [short(x[5:]) if isinstance(x, str) and x.startswith('item:') else x['ints'] if isinstance(x, dict) and 'ints' in x else value(x) for x in a[1:] if x not in ('rules', 'cfg')]
            if m == 'rows': before = d['pool'][int(a[0][6:])]
            if m in ('score', 'is_better'): args = [short(x[5:]) if x and x.startswith('item:') else x or '' for x in a]
            if m == 'spread':
                w = weights.get(tuple(a[2]['ints']))
                if not w: continue
                args = [w, a[0]['ints'], a[1]]
            after = ref(st[a[0]]) if a and isinstance(a[0], str) and a[0] in st and m in ('learn_earned', 'add', 'add_share', 'fix') else False
            calls.append(dict(m=m, char=ref(before) if before else False, a=args, want=want, after=after, items=[x[9 if x[5:9] == 'res:' else 5:].replace('//data/', '')[:-5] for x in a if isinstance(x, str) and x.startswith('item:')]))
        for k, v in st.items():
            if k.startswith('sheet:'): now[k] = v
    n = 0; size = 200_000
    def out(name, rows):
        parts, part = [], []
        for r in rows:
            t = re.sub(r'\bclass_ =', 'class =', lua(r))
            if sum(map(len, part))+len(t) > size: parts.append(part); part = []
            part.append(t)
        for i, q in enumerate(parts+[part]): open(f'{folder}/sheet_golden_{name}{i+1}.luau', 'w').write('-- world: none\nreturn {'+',\n'.join(q)+'}\n')
        return len(parts)+1
    a, b = out('char', chars), out('call', calls); open(folder+'/sheet_golden.luau', 'w').write(f'-- world: none\nlocal function all(name, n) local out = {{}} for i = 1, n do for _, x in require(name .. i) do table.insert(out, x) end end return out end\nreturn {{chars = all("sheet_golden_char", {a}), calls = all("sheet_golden_call", {b})}}\n')
    return len(calls)
def data_json(kf, folder):
    """The original's .tres files as the JSON its client reads."""
    import importlib.util, sys
    import contextlib, io
    argv = sys.argv; sys.argv = ['', kf, folder]; spec = importlib.util.spec_from_file_location('convert', os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', 'convert.py')); c = importlib.util.module_from_spec(spec)
    with contextlib.redirect_stdout(io.StringIO()): spec.loader.exec_module(c)
    sys.argv = argv; c.classes()
    def j(v):
        if isinstance(v, c.Ref): return {'$ref': str(v)}
        if isinstance(v, list): return [j(x) for x in v]
        if isinstance(v, dict):
            if '_class' in v: return {('$class' if k == '_class' else k): j(x) for k, x in v.items()}
            if set(v) == {'x', 'y'}: return {'$v2i': [v['x'], v['y']]}
            return {str(k): j(x) for k, x in v.items()}
        return v
    for f in glob.glob(kf+'/data/**/*.tres', recursive=True):
        rel = os.path.relpath(f, kf); cls, res = c.parse(f)
        if not res: continue
        os.makedirs(os.path.dirname(f'{folder}/{rel}'), exist_ok=True); json.dump({**j(res), '$class': res.get('_class') or cls, '$path': 'res://'+rel}, open(f'{folder}/{rel}.json', 'w'))
def write_chests(kf, folder):
    """400 rolls of the original's own code; needs bun."""
    import shutil, subprocess, tempfile
    if not shutil.which('bun'): return 0
    with tempfile.TemporaryDirectory() as t:
        data_json(kf, t); rows = json.loads(subprocess.check_output(['bun', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'chests.ts'), os.path.abspath(kf), t]))
    parts = [rows[i:i+200] for i in range(0, len(rows), 200)]
    for i, q in enumerate(parts): open(f'{folder}/sheet_golden_chest{i+1}.luau', 'w').write('-- world: none\nreturn {'+',\n'.join(re.sub(r'\bclass_ =', 'class =', lua(x)) for x in q)+'}\n')
    return len(rows)
