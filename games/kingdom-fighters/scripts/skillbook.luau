-- world: none
-- The Skill book: what a character knows, wears and grows. Skills level by use and are earned by Skill quests (rules in skillbook_quests, trees in skillbook_tree).
-- It listens to the fight by itself: hits, kills, casts, guards and heals of every player's fighter count while they are out (not in the courtyard or in training).
--
-- Book.known(p) -> {[id] = experience}      Book.equip(p, slot 1..3 or "super" (or 4), id or nil) -> "" or why not      Book.use(p, id, n): experience
-- Book.tree(p, id) -> {id, name, level, points = {spent, earned}, nodes = {{id, parent, name, text, icon, kind = "plain" | "capstone", rank, ranks, open, locked, default, style}}}
-- Book.pick(p, id, node) -> "" or why not      Book.reset(p, id or nil for all)      Book.picks(p, id) -> the nodes that count now, those the default build adds included
-- Book.quests(p) -> {{id (of the Skill it teaches), theme, family, name, text, have, need, progress}} the next step of every theme in sight
-- Book.tracker(p) -> one line for the Skill quest nearest to done      Book.learn(p, silent) -> ids learned now      Book.fillable(p), Book.fill(p): empty slots a learned Skill could take
-- Book.page(p) -> {slots = {{slot, name, super, skill}}, learned = {skills}, tracker}; a skill = {id, name, super, slot (name) or nil, purpose, purpose_text, level, xp (0..1), points = {spent, earned}, mana, bars, cast, rows, text, why}
-- Book.deed(p, counter, n): what other parts count: "floors", "floors_clean", "duel_wins"
local DB = require("db")
local U = require("units")
local Rules = require("sheet_rules")
local Tree = require("skillbook_tree")
local Quests = require("skillbook_quests")
local Items = require("gear_items")
local S = require("sheet")
local Book = {}
local Bake = Tree.Bake
local SLOTS = {"Special 1", "Special 2", "Special 3", "Super"}

function Book.known(p) return S.char(p) and S.char(p).skills or {} end
local function held(char, i) if i == 4 then return char.super or nil end return char.specials[i] or nil end
local function set(char, i, id) if i == 4 then char.super = id or false else char.specials[i] = id or false end end
local function weapon_of(char) return Items.bake(char.gear.weapon) or DB.get("weapons/fists/fists") end

-- Wearing ---------------------------------------------------------------------------------------------------------------------------
function Book.equip(p, slot, x)
    local char = S.char(p)
    local i = slot == "super" and 4 or type(slot) == "string" and tonumber(string.match(slot, "%d$")) or slot
    local id = x and Tree.id(x)
    if x then
        if not id or char.skills[id] == nil then return "Not learned yet: see the Quests tab." end
        if Tree.is_super(id) ~= (i == 4) then return i == 4 and "That slot takes a Super." or "That slot takes a Special." end
        local why = Tree.why_not(char, id, weapon_of(char))
        if why ~= "" then return why end
        for k = 1, 3 do if k ~= i and char.specials[k] == id then char.specials[k] = char.specials[i] or false end end
    end
    set(char, i, id)
    S.changed(p)
    return ""
end
-- Slots that hold nothing useful and what would go in: {[slot] = id}.
local function plan(char)
    local weapon, taken, open, out = weapon_of(char), {}, {}, {}
    for i = 1, 4 do
        local id = held(char, i)
        if id and Tree.usable(char, id, weapon) then taken[id] = true else table.insert(open, i) end
    end
    if #open == 0 then return out end
    local known = {}
    for id in char.skills do if Tree.path(id) and Tree.usable(char, id, weapon) then table.insert(known, id) end end
    table.sort(known, function(a, b) return char.skills[a] == char.skills[b] and a < b or char.skills[a] > char.skills[b] end)
    for _, i in open do
        for _, id in known do
            if not taken[id] and Tree.is_super(id) == (i == 4) then taken[id] = true out[i] = id break end
        end
    end
    return out
end
function Book.fillable(p) local n = 0 for _ in plan(S.char(p)) do n += 1 end return n end
function Book.fill(p)
    local char, n = S.char(p), 0
    for i, id in plan(char) do set(char, i, id) n += 1 end
    if n > 0 then S.changed(p) end
    return n
end

-- Trees -----------------------------------------------------------------------------------------------------------------------------
function Book.pick(p, x, node)
    local why = Tree.pick(S.char(p), x, node)
    if why == "" then S.changed(p) S.call("sound", "cue", "tree_pick", p) end
    return why
end
function Book.reset(p, x) Tree.reset(S.char(p), x) S.changed(p) return "" end
function Book.picks(p, x)
    local char, id = S.char(p), Tree.id(x)
    return id and char.skills[id] ~= nil and Tree.has_tree(id) and Bake.effective(Tree.live(id), char.trees[id] or {}, Tree.level(char, id)) or nil
end
local function style_name(char, id)
    for _, s in DB.json("skill_trees").styles[char.class] or {} do if s.id == id then return s.name end end
    return ""
end
function Book.tree(p, x)
    local char, id = S.char(p), Tree.id(x)
    if not id then return nil end
    local a, picks, nodes = Tree.live(id), char.trees[id] or {}, {}
    local open = Bake.choices(a, picks)
    for _, n in Bake.nodes(a) do
        local cap, rank, parent = Bake.is_capstone(n), Bake.rank_of(picks, n.id), n.parent or ""
        local can = table.find(open, n.id) ~= nil
        table.insert(nodes, {id = n.id, parent = parent, name = n.name, text = n.text, icon = n.icon or "", kind = cap and "capstone" or "plain", rank = rank, ranks = n.ranks or 1, open = can,
            locked = not can and rank == 0 and parent ~= "" and Bake.rank_of(picks, parent) == 0, default = cap and Bake.default_capstone(a) == n.id or nil, style = cap and style_name(char, n.style) or nil})
    end
    return {id = id, name = Tree.name(id), level = Tree.level(char, id), points = {#picks, Bake.points_at(Tree.level(char, id))}, nodes = nodes}
end
Book.page_tree = Book.tree

local function skill_page(char, id, weapon)
    local a = Tree.live(id)
    local level = Tree.level(char, id)
    local baked = Tree.has_tree(id) and Bake.bake(a, Bake.effective(a, char.trees[id] or {}, level)) or a
    local name, text = Tree.purpose(id)
    local at
    for i = 1, 4 do if held(char, i) == id then at = SLOTS[i] end end
    local from = Bake.xp_at(level)
    local need = level < Tree.MAX_LEVEL and Bake.xp_at(level + 1) - from or 0
    return {id = id, name = a.display_name, super = Tree.is_super(id), slot = at, purpose = name, purpose_text = text, level = level, xp = need > 0 and (char.skills[id] - from) / need or 1, points = {#(char.trees[id] or {}), Bake.points_at(level)},
        mana = baked.mana_cost, bars = baked.super_cost, cast = string.format("%.1f s", baked.startup / 60), rows = Tree.numbers(baked), text = a.description, why = Tree.why_not(char, id, weapon)}
end
function Book.page(p)
    local char = S.char(p)
    if not char then return nil end
    local slots, learned, weapon = {}, {}, weapon_of(char)
    for i = 1, 4 do local id = held(char, i) slots[i] = {slot = i, name = SLOTS[i], super = i == 4, skill = id and skill_page(char, id, weapon) or nil} end
    for id in char.skills do if Tree.path(id) then table.insert(learned, skill_page(char, id, weapon)) end end
    table.sort(learned, function(x, y) if x.super ~= y.super then return y.super end return x.name < y.name end)
    return {slots = slots, learned = learned, tracker = Quests.tracker_line(char)}
end

-- Skill quests --------------------------------------------------------------------------------------------------------------------------
function Book.quests(p)
    local char, out = S.char(p), {}
    if not char then return out end
    for _, t in Quests.visible(char) do
        local step = Quests.next_step(char, t)
        if step then
            local have, need = Quests.goal(char, t, step)
            table.insert(out, {id = Quests.skill_of(step), theme = t.id, family = t.family, name = Tree.name(step.skill), text = Quests.text(char, t, step), have = have, need = need, progress = Quests.progress_text(char, t, step)})
        end
    end
    return out
end
function Book.tracker(p) return S.char(p) and Quests.tracker_line(S.char(p)) or "" end
function Book.learn(p, silent)
    local char = S.char(p)
    if not char then return {} end
    local learned, mark = Quests.learn(char)
    if #learned == 0 then return learned end
    if mark and (char.flags.book_seen or 0) == 0 then char.flags.book_new = 1 end
    S.changed(p)
    if not silent then
        local names = {}
        for _, id in learned do table.insert(names, Tree.name(id)) end
        S.toast(p, "Learned: " .. table.concat(names, ", ") .. " (see the Skill book)", "skill")
        S.call("sound", "cue", "skill_learned", p)
        S.call("quests", "tip", p, "skill_book")
    end
    return learned
end

-- What a fighter does out there --------------------------------------------------------------------------------------------------------
local NEVER = {castle = true, training = true, tutorial = true, duel = true, title = true}
local SHARE, FULL = {survivor = 25}, {survivor_minutes = true, duel_wins = true, floors = true, floors_clean = true}
local LOW, BACK, FAR, MULTI, EVERY = 0.25, 0.5, 200, 3, 3
local TYPES = {"hits_melee", "hits_magic", "hits_holy", "hits_ranged"}    -- by weapon class 1 to 4
local runs = {}      -- p -> what is counted but not yet written, and what this run has seen
local F, Go
local function run_of(p)
    local place, opts = Go.place(p)
    if not place or NEVER[place] then runs[p] = nil return nil end
    local r = runs[p]
    if not r or r.place ~= place or r.opts ~= opts then
        r = {p = p, place = place, opts = opts, share = SHARE[place] or 100, counts = {}, run = {}, xp = {}, last = {}, multi = {}, alive = 0, next = game.time() + EVERY, cast = 0, kills = {}, best = 0, seen = {}}
        runs[p] = r
    end
    return r
end
local function count(r, counter, n)
    if n <= 0 then return end
    r.counts[counter] = (r.counts[counter] or 0) + n
    r.run[counter] = (r.run[counter] or 0) + n
end
-- The run of the player who steers this fighter, or nil.
local function mine(f)
    local p = f and f.player
    return p and S.char(p) and run_of(p) or nil
end
-- Which Skill of the fighter an action belongs to: a Skill's later stages and trails are the Skill too.
local function skill_of(f, a)
    if f.sk_version ~= f.kit_version or not f.sk_stages then
        f.sk_version = f.kit_version
        f.sk_stages, f.sk_enders = {}, {}
        local spec = f.spec or f
        for _, list in {spec.specials or {}, spec.supers or {}} do
            for _, s in list do
                local stage, n = s and DB.ref(s) or nil, 0
                while stage and n < 6 do
                    f.sk_stages[stage.id] = s
                    local trail = DB.ref(stage.trail_action)
                    if trail then f.sk_stages[trail.id] = s end
                    if DB.ref(stage.projectile) and DB.ref(stage.projectile).familiar then f.sk_stages["familiar " .. s.id] = true end
                    stage, n = DB.ref(stage.next_action), n + 1
                end
            end
        end
        local w = F.weapon and F.weapon(f) or f.weapon
        local stage, n = w and DB.ref(w.heavy_attack), 0
        while stage and n < 6 do f.sk_enders[stage.id] = true stage, n = DB.ref(stage.next_action), n + 1 end
    end
    return f.sk_stages[a.id]
end
local function count_hit(r, f, skill)
    if skill then
        count(r, TYPES[skill.required_class] or "hits_bare", 1)
        if f.sk_stages["familiar " .. skill.id] then count(r, "familiar_hits", 1) end
        return
    end
    local w, typed = f.weapon, false
    if w and w.id ~= "fists" then
        for class, counter in TYPES do if Rules.has_type(w, class) then count(r, counter, 1) typed = true end end
    end
    if not typed then count(r, "hits_bare", 1) end
end
local function add_xp(r, skill, n)
    if n >= 1 and Tree.has_tree(skill) then local id = Tree.id(skill) r.xp[id] = (r.xp[id] or 0) + math.floor(n) end
end
local function sturdy(t) return not t.boss and (not t.unit_data or t.unit_data.category == 1 or (t.rank or 0) >= 1) end
local function on_hit(h)
    local t, f, a = h.target, h.src, h.a
    local hurt = mine(t)
    if hurt and f ~= t then
        count(hurt, "hits_taken", 1)
        if t.act and (t.act.a.hyperarmor_percent or 0) > 0 then count(hurt, "armored_hits", 1) end
    end
    local r = mine(f)
    if not r or not h.hostile then return end
    local skill = skill_of(f, a)
    count_hit(r, f, skill)
    if skill then
        add_xp(r, skill, h.damage)
        count(r, "use:" .. skill.id, 1)
        if skill.is_special then count(r, "special_hits", 1) end
    end
    if t.mark then count(r, "mark_hits", 1) end
    if U.dist(f.pos, t.pos) / U.PX - (f.radius or 0) - (t.radius or 0) >= FAR then count(r, "far_hits", 1) end
    local serial = h.act and h.act.serial or F.now
    local chain = f.sk_enders[a.id] or false
    if chain and r.chain ~= serial then r.chain = serial count(r, "chains", 1) end
    if h.stunned and sturdy(t) then count(r, "poise_breaks", 1) end
    if h.status and h.status ~= true then count(r, "status_" .. h.status.id, 1) end
    -- One move that finds three or more counts once.
    local m = r.multi
    if m.id ~= a.id or m.serial ~= serial then m.id, m.serial, m.n, m.hit = a.id, serial, 0, {} end
    if not m.hit[t] then
        m.hit[t] = true
        m.n += 1
        if m.n == MULTI then count(r, "multi_hits", 1) end
    end
    r.last[t] = {super = skill ~= nil and not skill.is_special, chain = chain, cast = r.cast}
end
local function on_ko(t)
    if t.player then local r = mine(t) if r then r.fell = true end end
    for p, r in runs do
        local f = F.of(p)
        if f and f ~= t and f.place == t.place and F.hostile(f, t) and not (t.foes and (t.foes.helper or t.foes.put_away)) then
            local race, elite = t.race, t.boss ~= true and (t.rank == 1 or t.rank == 2)
            count(r, "kills", 1)
            if elite then count(r, "kills_elite", 1) end
            if type(race) == "string" and race ~= "human" then
                count(r, "kills_" .. race, 1)
                if elite then count(r, "kills_elite_" .. race, 1) end
            end
            if t.boss then count(r, "boss_" .. tostring(t.unit), 1) end
            local last = r.last[t]
            if last and last.super then
                count(r, "super_kills", 1)
                r.kills[last.cast] = (r.kills[last.cast] or 0) + 1
                r.best = math.max(r.best, r.kills[last.cast])
            end
            if last and last.chain then count(r, "chain_kills", 1) end
        end
        r.last[t] = nil
    end
end
local function on_start(f, act)
    local r = mine(f)
    if not r then return end
    local a = act.a
    local skill = skill_of(f, a)
    if not skill or skill.id ~= a.id then return end
    if skill.is_special then count(r, "specials_cast", 1) else count(r, "supers_used", 1) r.cast += 1 end
    count(r, "cast:" .. a.id, 1)
end
local function guard(counter) return function(x, src)
    local t = x.target or x
    local r = mine(t)
    if r and (x.src or src) ~= t then count(r, counter, 1) end
end end
local function on_heal(t, n, src, h)
    if n < 1 then return end
    local r = mine(src or t)
    if not r then return end
    count(r, "healed", math.floor(n))
    local a = h and h.a
    local skill = a and src and skill_of(src, a)
    if skill then add_xp(r, skill, n) end
end
local function share_of(r, counter) return (FULL[counter] or string.match(counter, "^boss_") or string.match(counter, "^seen_")) and 100 or r.share end
local NO_BEST = {"^use:", "^cast:", "^boss_", "^seen_", "^kills_"}
local function best_of(counter) for _, m in NO_BEST do if string.match(counter, m) then return false end end return true end
-- Writes what was counted into the character: Skill levels, counters, bests of the run, new Skills.
local function write(r)
    local char = S.char(r.p)
    if not char or next(r.counts) == nil and next(r.xp) == nil then return end
    local ups = {}
    for id, n in r.xp do
        if Tree.add_xp(char, id, U.div(n * r.share, 100)) > 0 then table.insert(ups, Tree.name(id) .. " " .. Tree.level(char, id)) end
    end
    r.xp = {}
    for counter, n in r.counts do
        Quests.add_share(char, counter, n, share_of(r, counter))
        if best_of(counter) then
            local best = U.div(r.run[counter] * share_of(r, counter), 100)
            if best > (char.tally["best:" .. counter] or 0) then char.tally["best:" .. counter] = best end
        end
    end
    r.counts = {}
    if r.best > (char.tally["best:super_cast_kills"] or 0) then char.tally["best:super_cast_kills"] = r.best end
    S.touch(r.p)
    if #ups > 0 then
        S.changed(r.p)
        S.toast(r.p, "Skill levels: " .. table.concat(ups, ", "), "skill")
        S.call("sound", "cue", "skill_level", r.p)
    end
    Book.learn(r.p)
end
function Book.deed(p, counter, n)
    local char = S.char(p)
    if not char then return end
    Quests.add(char, counter, n or 1)
    local r = runs[p]
    if r then
        r.run[counter] = (r.run[counter] or 0) + (n or 1)
        char.tally["best:" .. counter] = math.max(char.tally["best:" .. counter] or 0, r.run[counter])
    end
    S.touch(p)
    Book.learn(p)
end
-- A floor done; clean when the fighter never went down on it.
function Book.floor(p)
    local r = runs[p]
    Book.deed(p, "floors", 1)
    if not (r and r.fell) then Book.deed(p, "floors_clean", 1) end
end
function Book.use(p, x, n)
    local char, id = S.char(p), Tree.id(x)
    local ups = id and Tree.add_xp(char, id, n) or 0
    if ups > 0 then S.changed(p) else S.touch(p) end
    return ups
end

function Book.start()
    local ok, m = pcall(require, "fight")
    if not ok or type(m) ~= "table" or not m.on then return end
    F, Go = m, require("go")
    F.on("hit", on_hit)
    F.on("ko", on_ko)
    F.on("start", on_start)
    F.on("block", guard("guards"))
    F.on("block", guard("parries"))    -- a Block answers the quests that were written for the old parry
    F.on("evade", guard("evades"))
    F.on("heal", on_heal)
end
local at = 0
function Book.tick(dt)
    if not F then return end
    at += dt
    if at < 0.25 then return end
    local passed, now = at, game.time()
    at = 0
    for _, p in game.players() do
        local f = F.of(p)
        local old = runs[p]
        local r = f and S.char(p) and run_of(p) or nil
        if old and old ~= r then write(old) end
        if r then
            if not f.dead then
                r.alive += passed
                if r.place == "survivor" and r.alive >= 60 then r.alive -= 60 count(r, "survivor_minutes", 1) end
                if f.hp < f.max_hp * LOW then r.low = true
                elseif r.low and f.hp >= f.max_hp * BACK then r.low = false count(r, "comebacks", 1) end
            else r.low = false end
            for _, t in F.all(f.place) do
                if t.boss and t.unit and not r.seen[t.unit] and F.hostile(f, t) then r.seen[t.unit] = true count(r, "seen_" .. t.unit, 1) end
            end
            if now >= r.next then r.next = now + EVERY write(r) end
        end
    end
end
-- Called by the sheet before it saves for the last time.
function Book.flush(p) if runs[p] then write(runs[p]) runs[p] = nil end end
return Book
