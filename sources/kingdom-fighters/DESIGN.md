# Kingdom Fighters in Cubiq: the contract every builder follows

The original is Ricardo's own game (Godot, 2D isometric; the folder of a clone is given in the environment variable `KF`).
We rebuild the **whole** game in Cubiq: same rules, numbers, names, places, people; now in 3D voxels seen from above.
Where this file is silent, the original decides: its `docs/design/*.md` (the newest dated note wins; never build from
`docs/design/archive/`), then `scripts/sim/*.gd` and `scripts/game/*.gd`, then `next/src/` (the newer web client; wins for
courtyard, quests, menus). Grep them, never read big ones whole. **Open and parked**: we open every system, parked ones too.
Not rebuilt: accounts, servers, rollback, touch controls (Cubiq brings its own multiplayer: everybody on one server is one Kingdom).

## Rules of the workshop
- Work only in the files you own (table below). Need something from another part? Use its API as written here; if it is missing,
  call it anyway behind `if X.fn then`, and tell its owner's need in your final report. Never edit `d_*.luau` (made by `data/convert.py`).
- **No git commands that change anything** (no add, commit, checkout, stash). The lead commits.
- Never run an engine on `games/kingdom-fighters` itself: one program at a time can hold a project. `test/copy.sh NAME` gives you
  your own copy in `/tmp/kf/NAME` (run it again to refresh it from the game: files newer in the game win). Python: `lib/mcp.py`
  (`Mcp(project)`), `test/pt.py` (`Play`). The machine has 4 cores and no GPU: at most one engine of yours at a time, close it when done,
  small pictures (640x360), short tests. Read text answers, look at pictures sparingly but do look before you call a thing good.
- Anything made through engine tools (models, rigs, effects, sounds, world, materials) must come from a script of yours with a function
  `build(m)` (m = an `Mcp`) in your `sources/kingdom-fighters/<part>/build.py`, able to run again and again on any copy. Try it on your
  copy; the lead runs all of them on the real game, one after the other. Scripts (`.luau`) and screens (`.toml`) you write straight into the game.
- A project has 3840 material ids, never reused: at most ~150 new materials a part, shared by name. Prefix yours with your part's letters.
- Scripts: at most 256 KB a file, 50 ms per tick for ALL scripts together, 64 MB memory. Budget: fight + AI 25 ms with 40 fighters.
  First line of every library: `-- world: none`. Only `main.luau` starts by itself.
- Player-facing words: the original's names and wording. No borrowed art, sound or text; the original's sounds and music are Ricardo's own and may be used.
- Comments: short, say why. Plain, dense code; no dead code, no TODO left behind: say in your report what is not built.
- First get a small working version in place quickly (others need your API), then deepen.

## Scale
40 original pixels = 1 metre (`U.PX`); the original's 60 ticks a second are the game's 30 (`U.t(ticks60)` gives game ticks, `U.s` seconds).
Fighter: 1.75 m tall, body radius 25 px = 0.6 m. x east, z south, y up. Angles in the original's 8 directions become free angles.
World `kingdom`: flat ground at y = 0, everything in one world, places far apart:

| Place | Where (x, z) |
|---|---|
| Courtyard (castle, all its stops, the great hall, the tiltyard with the Duel Pit) | centre (0, 0), within 110 m |
| Training Room, Tutorial floor | centre (0, 400), within 40 m |
| Survivor field | centre (400, 0), half 60 m |
| Siege field (Battles, realm raids) | centre (-500, 0), within 120 m |
| Land i = 1..6 (scrapmoor, barrowfields, warcamp, deepmoss, ember_marches, cinderspine) | centre (600 * i, 1200), half 100 m |
| Its god's arena | centre (600 * i, 1500), radius about 20 m |
| Dungeon floors, built while playing, slot s = 1..8 (one a party) | corner (300 * s, -900), about 140 x 90 m |

## Camera and controls (main.luau sets them)
From above: third person, distance 13, pitch -52, yaw fixed so that north is up the screen; free pointer; the fighter faces the pointer when attacking
with the mouse, the walking direction otherwise. No jumping. Open tops: no roof over a place where you play, and walls on the south side of
a room at most 1.2 m high so nothing hides a fighter.
Keys: WASD walk; left mouse or J Combo; right mouse or K Unique (held: Block with a shield); Q, E, F Specials 1 to 3; R or I Super; Space Dodge;
X, P or Enter Interact; Tab or C character; B bag... M map; T battle orders; Esc the game's own menu (`own_menu = true`, in every `game.set_keys`).

## Scripts and who owns them
Every module returns a table; `main.luau` loads the list below with `pcall(require, ...)`, so a missing one only switches its part off.
A module may have `start()`, `tick(dt)` (30 a second), `join(p)`, `leave(p)`, `action(p, which, aim, eye)`, `control(p, name, down)`,
`click(p, id, screen, button, shift)`: main calls them.

| Part (folder in sources/) | Scripts | Job |
|---|---|---|
| lead | main, db, units, store, go, party | skeleton, data, saving, moving between places, parties |
| fight | fight, statuses, shots, player | combat core, the player's controls into the fight |
| skills | skills_fx, uniques, sk_<class> | Skill trees applied to actions, capstones and class rules of the ten classes, weapon Uniques, gear cuts and boss uniques in the fight |
| foes | foes, ai, boss, boss_<race> | monsters: spawning by race, unit, rank, level; AI; every dungeon boss, field boss and god with its mechanics |
| dungeon | dungeon, dgen, dtheme_* | the six dungeons and the Deep: generator, building floors, rooms, traps, chests, exit |
| lands | lands, land_* + the lands' world | the six Open World lands and arenas, camps, patrols, chests, waypoints, gods' doors |
| castle | castle, realm, trades, npcs + the courtyard's world | courtyard, NPC stops, Kingdom state, buildings, estate, passive tree, treasury, trades, realm map |
| sheet | sheet, gear, loot, skillbook, quests | characters, stats, levels, gear, loot, Skill quests and trees (the choosing), quests |
| ui | ui, hud, menu_* + assets/ui | HUD, every menu, the Esc menu, map, title and character maker |
| modes | survivor, battle, duel, training, tutorial + their fields | Survivor mode, sieges, Duel Pit, Training Room, Tutorial |
| heroes | look, look_hero + rigs, weapons, motions | people: ten classes, NPCs, weapons, every human movement; `look` for all |
| beasts1, beasts2 | look_goblin, look_skeleton, look_orc / look_troll, look_demon, look_dragonkin + rigs | monsters and bosses of three races each |
| sound | sound + assets/sounds, music | cues and music from the original's own audio |
| effects | fx + assets/effects | what every Skill, hit, zone and telegraph looks like |

## APIs (p = player entity id, f = fighter table)
**db**: `DB.get("specials/fireball")` -> the resource, defaults filled in through a metatable; a reference inside data is a string `"@path"` and
`DB.ref(v)` follows it (also takes a table and returns it). `DB.list("units")` -> paths. `DB.json("quests")`. `DB.by_id("weapons", id)`. Values are read-only: `DB.copy(a, {changes})` for a changed one (same metatable).
An empty list or missing resource in the original is `nil`: write `for _, v in x.specials or {}`.
**units**: `U.PX`, `U.m(px)`, `U.t(ticks60)`, `U.s(ticks60)`, `U.dir(yaw_rad)`, `U.dist(a, b)`, `U.lerp`.
**store**: `Store.load(p, key)` -> table or nil; `Store.save(p, key, table)`: plain tables, cut into the 300 letter values of `game.set_data`; written at most once every 5 s. `Store.shared(key)` / `Store.save_shared(key, t)`: the Kingdom's (kept in every member's save with a counter, the newest wins).
**go**: `Go.register(name, mod)` with `mod.enter(party, opts)`, `mod.leave(p, why)`; `Go.to(p, name, opts)` takes the whole party (from the courtyard the leader decides), fades, moves, plays the music; `Go.place(p)` -> name, opts; `Go.home(p, why)` to the courtyard.
**party**: `Party.of(p)` -> {leader, members, size}; `invite`, `join`, `leave`. At most 4.

**fight** (`F`): one registry of fighters; only fighters with the same `place` meet.
- `F.add(id, spec)` -> f; `F.of(id)`; `F.remove(f)`; `F.all(place)`.
  spec: `{team, place, name, level, rank (0 Normal 1 Champion 2 Elite 3 Boss), race, unit, hp, mana, stamina, speed (px/s), radius (px), dmg (percent), weapon (WeaponData),
  stats = {strength, intelligence, dexterity, spirit, vitality, ...}, armor = {...}, specials = {}, supers = {}, unique, ai, owner, sheet}`. Teams: "kingdom", "wild", "pit1".. ; `F.hostile(a, b)`.
- f fields everyone may read: `id, team, place, name, level, rank, race, unit, boss, pos (updated each tick), yaw (radians), hp, max_hp, mana, max_mana, stamina, max_stamina,
  sg (Super gauge, 0..300), poise, barrier, act = {a (ActionData), t (ticks60 since start), phase = "startup"|"active"|"recovery", slot, dir, target}, buffs = {[id] = {b, left, by}}, dead, target, form`.
  Modules hang their own data under `f.<module>`.
- `F.press(f, button, dir?)`, `F.release(f, button, dir?)`: "combo", "unique", "dodge", "special1".."special3", "super". `F.walk(f, dx, dz, speed_share)` for AI. `F.start(f, action, {dir, target, free})` starts any action now. `F.cancel(f)`.
- `F.hit(src, target, action, {percent, dir, no_push, ...})` a hit by the rules; `F.hurt(target, amount, src, {kind, true_damage})`; `F.heal(target, amount, src)`; `F.buff(target, buff, src, {ticks})`, `F.unbuff(target, id)`, `F.stun(target, ticks60)`, `F.push(target, dir, px, ticks60)`.
- `F.shot(src, action, projectile, pos, dir, opts)` -> projectile or lying zone; `F.zones(place)`. `F.telegraph(place, shape, ticks60, opts)`: shape `{kind="circle"|"box"|"cone"|"ring", pos, dir, radius, reach, half}`. `F.wall(place, a, b, thick_px, ticks60)`.
- `F.near(place, pos, px, function(f) -> bool)`; `F.nearest`.
- Hooks: `F.on(event, fn)`: `start(f, act)`, `active(f, act)`, `finish(f, act)`, `before_hit(h)` (h = {src, target, a, damage, poise, status...}, change it, `h.cancel = true`), `hit(h)`, `block(h)`, `heal(target, n, src)`, `buff(target, buff, src)`, `unbuff`, `stun`, `cast(f, act)`, `interrupted(f, act)`, `shot(s)`, `shot_end(s, why)`, `ko(f, killer)`, `revive(f)`, `add(f)`, `gone(f)`.
- What an action plays: `F.prepare(f, slot, action)` -> action is the hook `skills_fx` fills (trees, cuts); fight calls it when a slot starts and caches by f.kit_version.
**statuses / shots**: fight's own helpers. **player**: `Player.fighter(p)`, `Player.refresh(p)` (sheet changed), `Player.lock(p, on)` (menu open).

**foes**: `Foes.spawn{race, unit = "grunt"|"champion"|"elite"|"skeleton_lich"|..., level, pos, place, party = size, variant, fighter = "race_fighters/..."}` -> f. `Foes.boss{...}` the same with `on_phase`, `arena = {pos, radius}`. `Foes.pack(race, level, list, pos, place)`.
**sheet** (`S`): `S.account(p)` {family, characters, active, wallet, armory...}; `S.char(p)` the active character {name, class, level, xp, points = {...}, gear = {weapon, helm, gloves, chest, pants}, skills, specials = {3}, super, trees, looks};
`S.spec(p)` -> the spec for `F.add`; `S.xp(p, n)`, `S.gold(p, n)`, `S.jewels(p, id, n)`; `S.create(p, {name, class, looks})`; `S.changed(p)`.
**gear**: `Gear.roll{slot, tier, rarity, level, class, ...}`, `Gear.name(item)`, `Gear.lines(item)`, `Gear.equip(p, item_uid)`, `Gear.upgrade`, `Gear.best(p)`.
**loot**: `Loot.kill(p, f)`, `Loot.chest(p, {source, level, ...})` -> list of drops (already given), `Loot.table_for(...)`; follows docs/design/loot-drops.md.
**skillbook**: `Book.known(p)`, `Book.equip(p, slot, id)`, `Book.use(p, id, n)` (levels by use), `Book.tree(p, id)`, `Book.pick(p, id, node)`.
**quests**: `Q.bump(p, counter, n, detail)`: every module reports what happened (`"kill"`, `"boss"`, `"floor_cleared"`, `"stop_used"`, `"built"`, ...); names from next/src/modes/quests.ts. `Q.tracked(p)`, `Q.log(p)`, `Q.claim(p, id)`.
**realm** (`R`): `R.state()` (shared: gold, renown, level, goods, buildings, queue, passives, territories, army, deeds), `R.add(p, {renown=, gold=, food=, timber=, stone=})`, `R.has(passive)`, `R.perk(name)` -> number, `R.order(p, building)`.
**ui**: `UI.register(name, {screen, open(p, args), click(p, id, button, shift), close(p)})`, `UI.open(p, name, args)`, `UI.close(p)`, `UI.is_open(p)`, `UI.toast(p, text, kind)`, `UI.ask(p, title, text, choices, fn)`, `UI.interact(p, text or nil)` (the "X: Talk" line), `UI.guide(p, pos or nil, text)`. `Hud.boss(p, f or nil)`, `Hud.set(p, key, value)`. Menus of all parts are built by ui: the other parts only offer functions and data.
**look**: `Look.hero(id, char)`, `Look.npc(id, name)`, `Look.foe(id, race, unit, variant, scale)`, `Look.anim(f, act or "hurt"|"stun"|"ko"|"idle")` (fight's events drive it; look_<race> modules register with `Look.race(race, mod)`, mod.dress(id, unit, variant) and mod.clip(f, action) -> clip name). Rig names: `hero_<class>`, `npc_<name>`, `<race>_<unit>`. Weapon models `w_<family>_<tier>` put on with `game.attach`.
  Every fighting rig has the clips: idle, walk, run, swing_1, swing_2, swing_3 (light, medium, heavy), cast, cast_big, shoot, throw, block, dodge, leap, spin, slam, roar, stun, ko. An action's clip is stretched to its frames.
**fx**: `Fx.action(f, act)`, `Fx.hit(h)`, `Fx.shot(s)`, `Fx.zone(s)`, `Fx.telegraph(t)`, `Fx.at(name, pos, dir)`; reads the original's element of each Skill (art/style/effects.tres). At most 256 marks and 16 lights exist: spend them well.
**sound**: `Snd.cue(name, pos or p)`, `Snd.music(p, track)`, `Snd.place(p, ambience)`.

## Added when the parts came together
- `camera.luau` owns the view (`Cam.usual / free / back / far`): it climbs over what stands in the way. Nobody else calls `game.set_camera`, except after `Cam.free(p)`.
- Rigs are read lazily by `rig_reader.luau`, one a tick; `Look.rig` answers at once and the figure is dressed when its rig is read. `Look.want("rig", ...)` asks for rigs before a place opens. `look_rigs.luau` (made by `lib/slim.py`, the last step of `build.py`) lists rigs and clips: run slim.py after baking a rig.
- A script that overruns 50 ms three times in ten seconds is stopped, and everything runs from `main`: spread work, check `game.time_left()`.
- `game.clock()` counts milliseconds, `game.time()` seconds.
- Out in a land M opens that land's own map (`map_<land>`): screen by `ui/land_maps.py` from `lands/layout.py`, picture `ld_map_<land>_1..9` by `lands/build.py` (`LANDS=none` builds only colours and pictures), filled in `menu_gates.luau` from `Lands.map(p)`.
- `Cam.wide(p, metres)` steps the camera back before a field boss or a god; 0 brings it back.
- The first `game.path` over ground nobody has searched costs up to 0.1 ms a square: keep `max_nodes` small.
- A place whose `enter` answers `true` lifts the dark (`game.ui_set(p, "fade", nil)`) itself when it stands (the dungeon does).
- What hangs on dungeon walls lies flush in them and lights hang above 1.8 m: anything that sticks out at body height catches whoever walks along the wall.
