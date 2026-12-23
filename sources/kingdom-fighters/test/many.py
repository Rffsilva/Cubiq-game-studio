"""Several players at once: M(project, bots, [lua lines]) then m.run(bot, i) runs line i as that bot (p is the player, P(name) another one), m.click(bot, id), m.step(n, bot={input})."""
import os, sys, json, time; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE+'/../ui', HERE+'/../lib']
from pt import Play
import preview
LUA = '''-- a test's door, never part of the game
local UI, Go, Party, S, F, Player, R = require("ui"), require("go"), require("party"), require("sheet"), require("fight"), require("player"), require("realm")
local Q, Store = require("quests"), require("store")
local function P(name) for _, q in game.players() do if game.entity(q).name == name then return q end end end
local function log(...) local t = {} for i, v in {...} do t[i] = tostring(v) end game.log("> " .. table.concat(t, " ")) end
local function hero(p, class, level) S.create(p, {name = "Hero " .. game.entity(p).name, class = class or "cleric"}) UI.begin(p) if level then local c = S.char(p) c.level = level S.recommend(p) S.changed(p) end end
local function at(p) local f = Player.fighter(p) return string.format("%s at %s%s %s hp %d/%d x %.0f z %.0f lock %s ui %s team %s", game.entity(p).name, tostring(Go.place(p)), f and f.place ~= Go.place(p) and "(" .. tostring(f.place) .. ")" or "", f and f.dead and "DEAD" or "", f and f.hp or -1, f and f.max_hp or -1, f and f.pos.x or 0, f and f.pos.z or 0, tostring(f and (f.menu or f.locked) or false), tostring(UI.name(p)), f and f.team or "") end
local function all() for _, q in game.players() do log(at(q), "party", table.concat(Party.of(q).members, ","), "led by", Party.of(q).leader) end end
local LINES = {@@}
game.on("chat", function(p, text) local n = tonumber(string.match(text, "^/do (%d+)$")) if n then local ok, err = pcall(LINES[n], p) if not ok then log("BROKEN", n, err) end end end)
'''
class M(Play):
    def __init__(s, project, bots, lines=(), keep=False):
        from mcp import Mcp
        open(project+'/scripts/zz_many.luau', 'w').write(LUA.replace("@@", ',\n'.join('function(p) '+l+' end' for l in lines))); s.lines = list(lines); s.all = []
        s.m = Mcp(project); s.bot = bots[0]; s.bots = bots; s.ims = []; s.pos = [0, 0, 0]; s.m.call('world_open', name='kingdom'); s.log(s.m.call('play_start', dict(bots=bots))); s.go(10); time.sleep(2.2); s.go(20)
    def log(s, r):
        for k in ('log', 'errors'):
            for l in r.get(k) or []:
                t = l if isinstance(l, str) else json.dumps(l); s.all.append(t); print('  ', t[:400], flush=True)
    def go(s, n, **inputs):
        r = s.m.call('play_step', dict(ticks=n, inputs=[dict(bot=b, **i) for b, i in inputs.items()])); s.log(r); return r
    def run(s, bot, line, n=3): s.go(n, **{bot: dict(chat=f'/do {s.lines.index(line)+1}')})
    def click(s, bot, id, n=4): s.go(n, **{bot: dict(click=id)})
    def screen(s, bot, out=None):
        b = next(b for b in s.m.call('play_state')['bots'] if b.get('name', b.get('bot')) == bot)
        if out: print(out, b['screen'], preview.picture(b['screen'], b['screen_values'], out, (960, 540))[:8])
        return b
    def view(s, out, bot=None, cam=None): s.bot = bot or s.bots[0]; return Play.view(s, out, 640, 360, cam)
