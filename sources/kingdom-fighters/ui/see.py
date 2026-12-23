"""Opens menus in a running copy and draws them: python3 see.py PROJECT OUTFOLDER step ...
A step: "menu" or "menu:tab1" (opened by the test script's chat line), "+id" clicks an element, "=lua" runs a line of Luau (p is the player)."""
import json, os, sys; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE+'/../test', HERE+'/../lib']
from pt import Play
import preview
TEST = '''-- A test's door: chat "/lua ..." runs a line, "/open name" opens a menu.
local UI = require("ui")
game.on("chat", function(p, text)
    local open = string.match(text, "^/open (.+)$")
    if open then UI.close(p) if not UI.open(p, open) then game.log("no menu " .. open) end return end
    local n = string.match(text, "^/run (%d+)$")
    if n then local fn = require("zz_ui_steps")[tonumber(n)] local ok, err = pcall(fn, p) if not ok then game.log("step: " .. tostring(err)) end end
end)
'''
def write(project, lua):
    open(project+'/scripts/zz_ui_test.luau', 'w').write(TEST)
    open(project+'/scripts/zz_ui_steps.luau', 'w').write('-- world: none\nlocal UI = require("ui")\nreturn {'+',\n'.join('function(p) '+l+' end' for l in lua)+'}\n')
def main(project, out, steps):
    os.makedirs(out, exist_ok=True); lua = [s[1:] for s in steps if s[0] == '=']
    write(project, lua)
    P = Play(project, quiet=True); n = 0; k = 0; tested = {}
    try:
        P.step(30)
        for s in steps:
            if s[0] == '=': k += 1; P.say(f'/run {k}', 3); continue
            if s[0] == '+':
                try: P.step(4, click=s[1:])
                except RuntimeError as e: print('no click', s, str(e)[60:200])
            elif s[0] == '~': P.step(int(s[1:]))
            else: P.say('/open '+s, 6)
            if s[0] == '~': continue
            b = P.state()['bots'][0]; n += 1; name = f"{n:02d}_{s.strip('+')}"; bad = preview.picture(b['screen'], b['screen_values'], f'{out}/{name}.jpg', SIZE)
            print(name, b['screen'], 'values', len(b['screen_values']), bad[:12], flush=True); tested[name] = b
    finally: P.close()
    return tested
SIZE = tuple(int(v) for v in os.environ.get('SIZE', '1280x720').split('x'))
if __name__ == '__main__': main(os.path.abspath(sys.argv[1]), sys.argv[2], sys.argv[3:])
