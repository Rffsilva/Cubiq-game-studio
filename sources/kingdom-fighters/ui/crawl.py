"""Opens every menu and presses every button once: python3 crawl.py PROJECT fresh|rich [menu ...]. Prints script errors and texts that do not fit."""
import os, sys; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE+'/../test', HERE+'/../lib']
from pt import Play
import preview, see
FRESH = 'require("sheet").create(p,{name="Ashgrove",class="wizard"})'
RICH = FRESH+''' local S=require("sheet") local c=S.char(p) c.level=30 S.gold(p,1254000) for k=0,4 do S.jewels(p,k,7) end
 for _,id in {"crypt","graveyard","warcamp","troll_caverns","ember_forge","dragons_roost"} do c.floors[id]=3 end c.deep_best=4 c.deep_open=5 c.flags.world_boss_snaggle=1 c.flags.world_boss_mazka=1 c.flags.survivors_best_seconds=700
 local G,R=require("gear"),require("loot_roll") for i=1,46 do local it=R.gamble("wizard",i%5,3+i//2,i*977,(S.stats(p)),0) if it then G.give(p,it,i%4>0) end end
 for id in c.skills do c.skills[id]=60000 end local K=require("realm") local st=K.state() K.add(p,{gold=60000,renown=900000}) for id in st.buildings do st.buildings[id]=4 end K.add(p,{food=9000,timber=9000,stone=9000}) K.swear(p) S.changed(p)'''
MENUS = 'title fighters creator menu settings party character trainer armory skillbook skill_quests weapon_master blacksmith gambler quests helper trades timeline bounties throne buildings steward estate great_tree roll week map bank bank_gear deeds army dungeons deep lands survive glossary duel training tutorial orders result death cards'.split()
ARGS = {'result': '{title="Floor cleared", won=true, lines={"The Crypt, floor 1","412 XP, a level"}, loot={{kind="gold",n=431,text="+431 gold"},{kind="jewel",id=1,n=2,name="Jewel of Chance"}}, buttons={{id="next",text="Next floor"},{id="home",text="Back to the castle"}}, done=function() end}',
        'cards': '{title="Run level 3", cards={{title="Fireball",label="Skill",text="A ball of fire.",skill="fireball",kind="empower"},{title="Health",label="Stat",text="+12% Health",icon="cards/stat_health",kind="stat"}}, pick=function() end}'}
SKIP = {'m_quit', 'close'}
def main(project, kind, menus):
    lua = [RICH if kind == 'rich' else FRESH]+[f'require("ui").close(p) if not require("ui").open(p, "{m}", {ARGS.get(m, "nil")}) then game.log("no menu {m}") end' for m in menus]+['if (require("go").place(p) or "castle") ~= "castle" then require("ui").close(p) require("go").home(p, "test") end']
    see.write(project, lua); P = Play(project, quiet=True); bad = set(); presses = 0; seen = []
    def state():
        b = P.state()['bots'][0]; b['buttons'] = [x['id'] if isinstance(x, dict) else x for x in b.get('buttons') or []]; return b
    def look(where):
        b = state(); key = (b['screen'], tuple(sorted(b['screen_values'])))
        for x in [x for size in ((1280, 720), (1920, 1080)) for x in preview.picture(b['screen'], b['screen_values'], None, size)] if key not in seen else []:
            if (b['screen'], x) not in bad: bad.add((b['screen'], x)); print('LOOK', where, b['screen'], x, flush=True)
        seen.append(key); return b
    def log(r, where):
        for k in ('log', 'errors'):
            for l in r.get(k) or []:
                l = str(l)
                if "no prefab named '" in l and "named 'i_" not in l: continue      # the other parts' things: this copy has only the icons
                if any(w in l for w in ('menu ', 'step:', 'runtime error', 'no menu', 'ui.', 'hud.')) and l not in bad: bad.add(l); print('LOG', where, l[:400], flush=True)
    P.log = lambda r: log(r, now[0]); now = ['start']
    try:
        P.step(40); P.say('/run 1', 5)
        for i, m in enumerate(menus):
            now[0] = m; P.say(f'/run {i+2}', 4); b = look(m); todo = [x for x in b['buttons'] if x not in SKIP]
            if m == 'title': todo = todo[:-1]      # the last one quits
            print(m, len(todo), 'buttons', flush=True)
            # Of a wall of tiles a few tell the story.
            tiles = [x for x in todo if x[0] == 't' and x[1:].isdigit()]; todo = [x for x in todo if x not in tiles[3:-1]]
            for x in todo:
                now[0] = f'{m}+{x}'; P.say(f'/run {len(menus)+2}', 2); P.say(f'/run {i+2}', 3); b = state()
                if x not in b['buttons']: continue
                P.step(3, click=x); presses += 1; look(now[0])
        print('pressed', presses, 'buttons in', len(menus), 'menus', kind)
    finally: P.close()
if __name__ == '__main__': main(os.path.abspath(sys.argv[1]), sys.argv[2], sys.argv[3:] or MENUS)
