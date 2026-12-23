"""Films the real game window without a screen or a fast computer: python3 film.py PROJECT_COPY OUT.mp4 SCENE ... (scenes below; all without a name).
The window runs on a virtual display with a slowed clock (slow.c), so a slow computer still records every frame. The copy gets a script that directs; never film the project itself."""
import json, os, shutil, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); SLOW = os.environ.get('SLOW', '0.08'); SIZE = os.environ.get('SIZE', '1280x720')
DIRECT = '''-- directs a film; never part of the game
local UI, S, F, Player, DB, R = require("ui"), require("sheet"), require("fight"), require("player"), require("db"), require("realm")
local fighting, mended, n = nil, nil, 0
local ORDER = {"special1", "special2", "special3"}
local function hero(p, class, level, name)
    if not S.char(p) then S.create(p, {name = name or "Ashgrove", class = class}) UI.begin(p) end
    local c = S.char(p) c.level = level S.recommend(p) S.changed(p) UI.close(p)
end
local function mighty(p) mended = p end
local function fight(p) fighting = p end
local LINES = {@@}
game.on("chat", function(p, text) local i = tonumber(string.match(text, "^/do (%d+)$")) if i then local ok, err = pcall(LINES[i], p) if not ok then game.log("film " .. i .. ": " .. tostring(err)) end end end)
game.on("tick", function()
    n += 1
    local f = fighting and Player.fighter(fighting)
    if f and mended and not f.dead then f.hp = math.max(f.hp, f.max_hp * .6) end      -- a film should not end early
    if not f or f.dead or n % 4 ~= 0 then return end
    f.mana, f.stamina = f.max_mana, f.max_stamina
    local s = require("survivor").hand and require("survivor").hand(fighting)
    if s then require("survivor").pick(fighting, 1) end
    local t = F.nearest(f, 12 * 25)
    if not t then return end
    local d = {x = t.pos.x - f.pos.x, y = 0, z = t.pos.z - f.pos.z}
    local far = math.sqrt(d.x * d.x + d.z * d.z)
    if n % 260 == 100 then f.sg = f.max_sg or f.sg F.press(f, "super", d) F.release(f, "super", d)
    elseif n % 64 == 0 then local b = ORDER[n // 64 % 3 + 1] F.press(f, b, d) F.release(f, b, d)
    elseif n % 88 == 0 then F.press(f, "unique", d) F.release(f, "unique", d)
    elseif far < 7 then F.press(f, "combo", d) F.release(f, "combo", d) end
end)
'''
# scene: seconds, [(second, what)]: a string is Luau (p is the player), a dict is a step of `cubiq play --replay`
W = lambda f, r: dict(walk=[f, r])
SCENES = {
 'castle': (15, [(0, 'hero(p, "crusader", 8)'), (3, W(1, 0)), (5.5, W(.6, -1)), (9, W(0, 1)), (12, W(-.4, .8)), (14.5, W(0, 0))]),
 'crypt': (24, [(0, 'hero(p, "barbarian", 6)'), (1, 'require("go").to(p, "dungeon", {theme = "crypt", floor = 2, seed = 7})'), (8, 'mighty(p) local r = require("dungeon").run(p) local f = Player.fighter(p) for i, s in r.rooms do if not s.cleared and i > 1 then local c = s.data.rect F.warp(f, {x = r.corner.x + (c.x + c.w / 2) * 1.6, y = 0, z = r.corner.z + (c.y + c.h / 2) * 1.6}) break end end fight(p)'), (14, W(.6, .3)), (15, W(0, 0))]),
 'land': (24, [(0, 'hero(p, "ranger", 9)'), (1, 'require("go").to(p, "lands", {land = "scrapmoor"})'), (7, 'mighty(p) local f = Player.fighter(p) local run = require("lands").run(p) local c = run.camps[1] F.warp(f, {x = c.x, y = game.ground(c.x, c.z + 7) + .1, z = c.z + 7}) fight(p)'), (9, W(1, 0)), (10, W(0, 0)), (17, W(.3, -.6)), (18, W(0, 0))]),
 'boss': (24, [(0, 'hero(p, "wizard", 30)'), (1, 'require("go").to(p, "dungeon", {theme = "dragons_roost", floor = 3, seed = 3})'), (8, 'mighty(p) local r = require("dungeon").run(p) local f = Player.fighter(p) local c = r.rooms[#r.rooms].data.rect F.warp(f, {x = r.corner.x + (c.x + c.w / 2) * 1.6, y = 0, z = r.corner.z + (c.y + c.h / 2 + 3) * 1.6}) fight(p)')]),
 'survivor': (22, [(0, 'hero(p, "monk", 20)'), (1, 'require("go").to(p, "survivor", {at = 700})'), (7, 'mighty(p) fight(p)'), (10, W(.7, .7)), (13, W(-.7, .5)), (17, W(0, 0))])
}
def lines(scene): return [w for _, w in SCENES[scene][1] if isinstance(w, str)]
def film(project, scene):
    secs, plan = SCENES[scene]; tmp = f'/tmp/kf-film/{scene}'; shutil.rmtree(tmp, ignore_errors=True); os.makedirs(tmp+'/home'); os.makedirs(tmp+'/rt', 0o700); shutil.rmtree(project+'/.voxel/play', ignore_errors=True)
    open(project+'/scripts/zz_film.luau', 'w').write(DIRECT.replace('@@', ',\n'.join('function(p) '+l+' end' for l in lines(scene)))); steps = []; k = 0
    for t, w in plan:
        if isinstance(w, str): k += 1; w = dict(say=[f'/do {k}'])
        steps.append(dict(t=4+t, **w))
    json.dump(steps+[dict(t=4+secs)], open(tmp+'/replay.json', 'w'))
    env = dict(os.environ, WGPU_BACKEND='vulkan', VK_ICD_FILENAMES='/usr/share/vulkan/icd.d/lvp_icd.json', XDG_RUNTIME_DIR=tmp+'/rt', HOME=tmp+'/home')
    lib = '/tmp/kf-film/slow.so'; subprocess.run(['cc', '-shared', '-fPIC', '-O2', '-o', lib, HERE+'/slow.c', '-ldl'], check=True); cubiq = os.environ.get('CUBIQ', os.path.expanduser('~/.voxel/bin/cubiq'))
    with open(tmp+'/log.txt', 'w') as log:
        subprocess.run(['xvfb-run', '-a', '-s', f'-screen 0 {SIZE}x24', 'env', 'LD_PRELOAD='+lib, 'SLOW='+SLOW, cubiq, 'play', project, '--mute', '--pool-scale', '0.35', '--no-dynres', '--replay', tmp+'/replay.json', '--record', tmp+'/rec', '--record-fps', '24'], env=env, stdout=log, stderr=log, timeout=int(os.environ.get('LIMIT', '570')))
    print(open(tmp+'/log.txt').read()[-1500:]); print(scene, len([f for f in os.listdir(tmp+'/rec') if f.endswith('.png')]), 'frames')
    os.remove(project+'/scripts/zz_film.luau')
# From which second a scene is worth showing: before it, the place still loads.
FROM = dict(castle=1, crypt=13.5, land=12.5, boss=13.5, survivor=12)
def join(scenes, out):
    parts = [a for s in scenes for a in ('-ss', str(FROM[s]), '-i', f'/tmp/kf-film/{s}/rec/video.mp4')]; n = len(scenes)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', *parts, '-filter_complex', ''.join(f'[{i}:v][{i}:a]' for i in range(n))+f'concat=n={n}:v=1:a=1[v][a]', '-map', '[v]', '-map', '[a]', '-c:v', 'libx264', '-crf', '21', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-movflags', '+faststart', out], check=True)
if __name__ == '__main__':
    scenes = sys.argv[3:] or list(SCENES)
    if not os.environ.get('JOIN'):                        # JOIN=1: only join what was filmed before
        for s in scenes: film(os.path.abspath(sys.argv[1]), s)
    join(scenes, sys.argv[2])
