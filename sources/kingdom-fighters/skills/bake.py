"""Turns the original's rules for baking Skill tree nodes into Skills (skill_upgrades.gd, 2600 lines of plain field
changes) into Luau: python3 bake.py /path/to/kingdomfighters ../../../games/kingdom-fighters/scripts/sk_bake.luau
Only what that file uses of GDScript is understood; anything else stops the script."""
import re, sys
SRC, OUT = sys.argv[1], sys.argv[2]
SKIP = {'plan', 'progress', 'capstones', 'numbers', 'max_level', 'data', 'from_fx', 'has_tree', 'nodes', 'status_for', 'bake_kit', '_sim_config', '_distinct_ids', 'budget_of', 'bake', 'styles', 'diff_lines', '_show', '_purpose_status'}

ENUM = {}
for cls, f in (('ActionData', 'action_data'), ('ProjectileData', 'projectile_data')):
    t = open(f'{SRC}/scripts/sim/{f}.gd', encoding='utf8').read()
    for e in re.finditer(r'^enum (\w+)\s*\{(.*?)\}', t, re.M | re.S):
        for i, x in enumerate(x.strip() for x in re.sub(r'#[^\n]*', '', e[2]).split(',') if x.strip()): ENUM[f'{cls}.{e[1]}.{x}'] = str(i)

TOK = re.compile(r'\s*(?:(?P<s>&?"(?:[^"\\]|\\.)*")|(?P<n>\d+\.\d+|\d+)|(?P<w>[A-Za-z_]\w*)|(?P<o>:=|==|!=|<=|>=|->|\+=|-=|\*=|/=|[-+*/%()\[\]{}.,:<>=]))')
def lex(t):
    out, i = [], 0
    while i < len(t.rstrip()):
        m = TOK.match(t, i)
        if not m: raise SyntaxError(t[i:i+60])
        out.append((m.lastgroup, m.group(m.lastgroup))); i = m.end()
    return out+[(None, None)]
FNS, CONSTS = set(), set()
class E:                                        # one expression: a small precedence climber
    def __init__(s, t): s.t = lex(t); s.i = 0
    def pk(s): return s.t[s.i][1]
    def nx(s): s.i += 1; return s.t[s.i-1]
    def eat(s, v):
        if s.pk() != v: raise SyntaxError(f'want {v} have {s.pk()} in {" ".join(str(x[1]) for x in s.t)}')
        s.i += 1
    def tern(s):
        a = s.orr()
        if s.pk() == 'if' and s.t[s.i][0] == 'w':
            s.nx(); c = s.orr(); s.eat('else'); b = s.tern(); return (f'(if {c[0]} then {a[0]} else {b[0]})', a[1])
        return a
    def orr(s):
        a = s.andd()
        while s.pk() in ('or',): s.nx(); b = s.andd(); a = (f'({a[0]} or {b[0]})', 0)
        return a
    def andd(s):
        a = s.nott()
        while s.pk() in ('and',): s.nx(); b = s.nott(); a = (f'({a[0]} and {b[0]})', 0)
        return a
    def nott(s):
        if s.pk() == 'not': s.nx(); return (f'(not {s.nott()[0]})', 0)
        return s.cmp()
    def cmp(s):
        a = s.add()
        while s.pk() in ('==', '!=', '<', '>', '<=', '>=', 'in', 'not', 'is'):
            o = s.nx()[1]
            if o == 'not': s.eat('in'); b = s.add(); a = (f'(not IN({a[0]}, {b[0]}))', 0); continue
            b = s.add()
            if o == 'is': a = (f'(type({a[0]}) == "{ {"bool": "boolean"}.get(b[0], "string")}")', 0); continue
            a = (f'IN({a[0]}, {b[0]})' if o == 'in' else f'({a[0]} {"~=" if o == "!=" else o} {b[0]})', 0)
        return a
    def add(s):
        a = s.mul()
        while s.pk() in ('+', '-'):
            o = s.nx()[1]; b = s.mul(); st = a[1] == 's' or b[1] == 's'
            a = (f'({a[0]} {".." if st else o} {b[0]})', 's' if st else 0)
        return a
    def mul(s):
        a = s.un()
        while s.pk() in ('*', '/', '%'):
            o = s.nx()[1]; b = s.un()
            if o == '%' and a[1] == 's': a = (f'string.format({a[0]}, {b[0][1:-1]})', 's'); continue
            a = (f'DIV({a[0]}, {b[0]})' if o == '/' else f'({a[0]} {o} {b[0]})', 0)
        return a
    def un(s):
        if s.pk() == '-': s.nx(); return (f'-{s.un()[0]}', 0)
        a = s.post()
        if s.pk() == 'as':                      # a cast says nothing here
            s.nx(); s.nx()
            while s.pk() == '.': s.nx(); s.nx()
        return a
    def args(s, end=')'):
        a = []
        while s.pk() != end:
            a.append(s.tern()[0])
            if s.pk() == ',': s.nx()
        s.eat(end); return a
    def post(s):
        k, v = s.nx(); ty = 0
        if k == 's': r, ty = v.lstrip('&'), 's'
        elif k == 'n': r = v
        elif v == '(':
            r, ty = s.tern(); s.eat(')'); r = f'({r})'
        elif v == '[': r = '{'+', '.join(s.args(']'))+'}'
        elif v == '{':
            kv = []
            while s.pk() != '}':
                a = s.tern()[0]; s.eat(':'); kv.append(f'[{a}] = {s.tern()[0]}')
                if s.pk() == ',': s.nx()
            s.eat('}'); r = '{'+', '.join(kv)+'}'
        elif k == 'w':
            r = {'null': 'nil', 'self': 'self'}.get(v, v)
            if v in ('ActionData', 'ProjectileData', 'BuffData', 'CombatSim', 'ResourceLoader', 'SkillPurposes'):
                p = v
                while s.pk() == '.': s.nx(); p += '.'+s.nx()[1]
                if p in ENUM: r = ENUM[p]
                elif p.endswith('.new'): s.eat('('); s.eat(')'); r = f'NEW("{p[:-4]}")'
                elif p == 'CombatSim.TICKS_PER_SECOND': r = '60'
                elif p == 'ResourceLoader.exists': s.eat('('); r = f'(LOAD({s.args()[0]}) ~= nil)'
                else: raise SyntaxError(p)
            elif s.pk() == '(':
                s.nx(); a = s.args()
                if v in FNS: r = f'B.{v}({", ".join(a)})'
                elif v == 'data': r = 'DATA'
                elif v == '_sim_config': r = 'CFG'
                else:
                    f = {'maxi': 'math.max', 'mini': 'math.min', 'int': 'INT', 'bool': 'BOOL', 'str': 'STR', 'StringName': 'STR', 'load': 'LOAD', 'nodes': 'B.nodes', 'max_level': 'B.max_level',  'has_tree': 'B.has_tree', '_distinct_ids': 'B._distinct_ids', 'is_instance': '', 'clampi': 'CLAMP', 'absi': 'math.abs', '_purpose_status': 'PURPOSE'}[v]
                    r = f'{f}({", ".join(a)})'
                if v in ('str', 'StringName'): ty = 's'
            elif v in CONSTS: r = f'B.{v}'; ty = 's' if v == 'STATUS_DIR' else 0
            elif v in ('prefix', 'status', 'dot', 'swap', 'part', 'tag', 'thorns', 'ally_buff', 'ally_status', 'core', 'first', 'last', 'ts', 'cs', 'link_status', 'self_status', 'id'): ty = 's'
        else: raise SyntaxError(str(v))
        while s.pk() in ('.', '['):
            if s.nx()[1] == '[': i = s.tern()[0]; s.eat(']'); r = f'AT({r}, {i})'; ty = 0; continue
            m = s.nx()[1]
            if s.pk() != '(': r = f'{r}.{m}'; ty = 0; continue
            s.nx(); a = s.args(); ty = 0
            if m == 'get': r = f'GET({r}, {", ".join(a)})'
            elif m == 'has': r = f'IN({a[0]}, {r})'
            elif m == 'duplicate': r = f'DUP({r})'
            elif m == 'append': r = f'table.insert({r}, {a[0]})'
            elif m == 'size': r = f'#{r}'
            elif m == 'is_empty': r = f'(next({r}) == nil)'
            elif m == 'begins_with': r = f'(string.sub({r}, 1, #{a[0]}) == {a[0]})'
            elif m == 'substr': r = f'string.sub({r}, {a[0]} + 1)'; ty = 's'
            elif m == 'split': r = f'string.split({r}, {a[0]})'
            elif m == 'set': r = f'SET({r}, {a[0]}, {a[1]})'
            elif m == 'is_form': r = f'({r}.form_moves ~= nil)'
            elif m == 'data_path': r = f'PATH({r})'
            else: raise SyntaxError('method '+m)
        return (r, ty)
def expr(t):
    e = E(t); r = e.tern()
    if e.pk() is not None: raise SyntaxError(f'left over {e.pk()} in {t}')
    return re.sub(r'^\((.*)\)$', lambda m: m[1] if balanced(m[1]) else m[0], r[0])
def balanced(t):
    n = 0
    for c in t:
        n += (c == '(')-(c == ')')
        if n < 0: return False
    return True
def index(t):
    if not t.endswith(']'): return None
    n = 0
    for i in range(len(t)-1, -1, -1):
        n += (t[i] == ']')-(t[i] == '[')
        if n == 0: return (0, t[:i], t[i+1:-1])
def strip(l):
    q = False
    for i, c in enumerate(l):
        if c == '"' and (i == 0 or l[i-1] != '\\'): q = not q
        elif c == '#' and not q: return l[:i]
    return l
lines = []; cur = ''; depth = 0
for l in open(f'{SRC}/scripts/game/skill_upgrades.gd', encoding='utf8'):
    l = strip(l.rstrip('\n')).rstrip()
    if not l.strip(): continue
    cur += (' '+l.strip()) if cur else l
    bare = re.sub(r'"(?:[^"\\]|\\.)*"', '', cur); depth = sum(bare.count(c) for c in '([{')-sum(bare.count(c) for c in ')]}')
    if cur.endswith('\\'): cur = cur[:-1]; continue
    if depth > 0: continue
    lines.append(cur); cur = ''
FNS |= {m[1] for l in lines for m in [re.match(r'static func (\w+)', l)] if m and m[1] not in SKIP}
CONSTS |= {m[1] for l in lines for m in [re.match(r'const (\w+)', l)] if m}
out = []; stack = []; skip = False; match = []
def close(n):
    while stack and stack[-1][0] >= n: out.append('\t'*stack[-1][0]+stack[-1][1]) if stack[-1][1] else None; stack.pop()
for l in lines:
    n = len(l)-len(l.lstrip('\t')); s = l.strip(); T = '\t'*n
    if n == 0:
        close(0); skip = False
        if m := re.match(r'const (\w+)\s*(?::\s*\w+\s*=|:=)\s*(.+)$', s):
            if m[1] not in ('PATH',): out.append(f'B.{m[1]} = {expr(m[2])}')
        elif m := re.match(r'static func (\w+)\((.*)\)\s*(?:->.*)?:$', s):
            if m[1] in SKIP or m[1] == 'numbers': skip = True; continue
            ps = [p.strip() for p in re.sub(r'\[[^\]]*\]', '', m[2]).split(',') if p.strip()]; names = [re.match(r'\w+', p)[0] for p in ps]
            out.append(f'function B.{m[1]}({", ".join(names)})'); stack.append((0, 'end'))
            for p in ps:
                if d := re.search(r':?=\s*(.+)$', p): q = re.match(r'\w+', p)[0]; out.append(f'\tif {q} == nil then {q} = {expr(d[1]) if d[1] else "{}"} end')
        continue
    if skip: continue
    if m := re.match(r'(elif (.+)|else):$', s):
        while stack[-1][0] > n: out.append('\t'*stack[-1][0]+stack[-1][1]); stack.pop()
        out.append(T+(f'elseif {expr(m[2])} then' if m[2] else 'else')); continue
    if match and n == match[-1][1]+1:
        while stack[-1][0] > n: out.append('\t'*stack[-1][0]+stack[-1][1]); stack.pop()
        if stack[-1][0] == n: stack.pop(); w = 'elseif'
        else: w = 'if'
        out.append(T+f'{w} {match[-1][0]} == {expr(s[:-1])} then'); stack.append((n, 'end')); continue
    close(n)
    while match and n <= match[-1][1]: match.pop()
    if s == 'pass': continue
    if m := re.match(r'match (.+):$', s): match.append((expr(m[1]), n)); continue
    if m := re.match(r'if (.+):$', s): out.append(T+f'if {expr(m[1])} then'); stack.append((n, 'end')); continue
    if m := re.match(r'while (.+):$', s): out.append(T+f'while {expr(m[1])} do'); stack.append((n, 'end')); continue
    if m := re.match(r'for (\w+)(?:\s*:\s*\w+)? in range\((.+)\):$', s):
        a = E(m[2]+')').args(); out.append(T+f'for {m[1]} = {a[0] if len(a) > 1 else 0}, {a[1] if len(a) > 1 else a[0]} {"+ 1" if len(a) > 2 else "- 1"}{", "+a[2] if len(a) > 2 else ""} do'); stack.append((n, 'end')); continue
    if m := re.match(r'for (\w+)(?:\s*:\s*\w+)? in (.+):$', s): out.append(T+f'for _, {m[1]} in EACH({expr(m[2])}) do'); stack.append((n, 'end')); continue
    if m := re.match(r'return(?: (.+))?$', s): out.append(T+('do return '+expr(m[1])+' end' if m[1] else 'do return end')); continue
    if s == 'break': out.append(T+'break'); continue
    if s == 'continue': out.append(T+'continue'); continue
    if m := re.match(r'var (\w+)\s*(?::\s*[\w\[\]]+\s*)?(?::?=\s*(.+))?$', s): out.append(T+f'local {m[1]} = {expr(m[2]) if m[2] else "nil"}'); continue
    if m := re.match(r'([\w.]+(?:\[.+?\])?(?:\.[\w.]+)?)\s+(\+=|-=|\*=|=)\s+(.+)$', s):
        q = index(m[1]); left = f'{expr(q[1])}[{expr(q[2])}]' if q else expr(m[1])
        out.append(T+f'{left} {m[2]} {expr(m[3])}'); continue
    out.append(T+expr(s))
close(0)
HEAD = '''-- world: none
-- Made by sources/kingdom-fighters/skills/bake.py from the original's skill_upgrades.gd. Do not edit.
-- Skills are copied with everything they refer to already looked up, so a baked Skill holds tables, never "@paths".
local DB = require("db")
local B = {}
local DATA = DB.json("skill_trees")
local CFG = DB.get("sim_config")
local live, metas = {}, {}
local function resolve(v)
	local out = table.clone(v)
	for k, x in v do
		if type(x) == "string" and string.sub(x, 1, 1) == "@" then out[k] = B.live(string.sub(x, 2))
		elseif type(x) == "table" and k ~= "form_moves" then out[k] = resolve(x) end
	end
	return setmetatable(out, getmetatable(v))
end
-- The resource at a path of the data with its references followed; the same table every time.
function B.live(path)
	local have = live[path]
	if have then return have end
	local v = DB.get(path)
	if type(v) ~= "table" then return nil end
	local out = setmetatable(table.clone(v), getmetatable(v))
	live[path] = out
	for k, x in v do
		if type(x) == "string" and string.sub(x, 1, 1) == "@" then out[k] = B.live(string.sub(x, 2))
		elseif type(x) == "table" then out[k] = resolve(x) end
	end
	out._path = path
	return out
end
local function LOAD(path) return B.live((string.gsub(string.gsub(path, "^res://data/", ""), "%.tres$", ""))) end
local SAMPLE = {ActionData = "specials/fireball", ProjectileData = "specials/fireball_projectile", BuffData = "statuses/burning"}
local function NEW(class) return setmetatable({_class = class}, getmetatable(DB.get(SAMPLE[class]))) end
local function DUP(x) return setmetatable(table.clone(x), getmetatable(x)) end
local function PATH(a) return a.baked_from or (a._path and "res://data/" .. a._path .. ".tres") or "" end
local function DIV(a, b) local q = a / b return q < 0 and math.ceil(q) or math.floor(q) end
local function GET(t, k, d) local v = t[k] if v == nil then return d end return v end
local function INT(v) if v == nil or v == false then return 0 elseif v == true then return 1 end return DIV(tonumber(v) or 0, 1) end
local function BOOL(v) return v ~= nil and v ~= false and v ~= 0 end
local function STR(v) return v == nil and "" or tostring(v) end
local function CLAMP(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function IN(x, t) if #t > 0 then return table.find(t, x) ~= nil end return t[x] ~= nil end
local function AT(t, k) if type(k) == "number" then return t[k < 0 and #t + 1 + k or k + 1] end return t[k] end
-- What GDScript goes through: a number's 0 to n - 1, a list's values, a dictionary's keys.
local function SET(t, k, v) t[k] = v end
local function EACH(x)
	local out = {}
	if type(x) == "number" then for k = 0, x - 1 do table.insert(out, k) end return out end
	if #x > 0 then return x end
	for k in x do table.insert(out, k) end
	return out
end
local function PURPOSE(a)
	local id = GET(DATA.purpose_status, GET(DB.json("skill_purposes").skills, PATH(a), ""), DATA.default_status)
	return B.live("statuses/" .. id)
end
function B.nodes(skill) local t = DATA.trees[PATH(skill)] return t and t.nodes or {} end
function B.has_tree(skill) return DATA.trees[PATH(skill)] ~= nil end
function B.max_level() return DATA.max_level end
function B.path(a) return PATH(a) end
function B.from_fx(skill, fx, picks)
	local copy = B._copy(skill, fx, true)
	copy.baked_from = PATH(skill)
	copy.baked_nodes = picks or {}
	copy.baked_fx = table.clone(fx)
	return copy
end
function B.bake(skill, picks)
	local fx = B.fx_of(skill, picks)
	if next(fx) == nil then return skill end
	return B.from_fx(skill, fx, picks)
end
'''
open(OUT, 'w').write(HEAD+'\n'.join(out)+'\nreturn B\n')
print(OUT, len(out), 'lines')
