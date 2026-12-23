-- world: none
-- Skill trees and class rules in the fight. F.prepare turns a Skill into the one its owner has chosen (tree, level, both parts of a hybrid);
-- the rest hands what happens in the fight to the class rules (sk_<class>, sk_common, uniques), which listen through sk_kit.
local DB = require("db")
local F = require("fight")
local B = require("sk_bake")
local K = require("sk_kit")
local M = {}
require("sk_common")
for _, class in {"barbarian", "wizard", "ranger", "cleric", "gladiator", "crusader", "druid", "assassin", "scholar", "monk"} do require("sk_" .. class) end
local Uniques = require("uniques")

-- ---- what a slot plays
local by_id
-- The path of a Skill that has a tree.
local function path_of(a)
    if a._path then return a._path end
    if not by_id then
        by_id = {}
        for path in DB.json("skill_trees").trees do
            path = string.gsub(string.gsub(path, "^res://data/", ""), "%.tres$", "")
            local s = DB.get(path)
            if s then by_id[s.id] = path end
        end
    end
    return a.id and by_id[a.id]
end
local whole = setmetatable({}, {__mode = "k"})
-- An action with everything it refers to looked up: the class rules read it as tables.
local function live(a)
    local path = path_of(a)
    if path then return B.live(path) end
    local out = whole[a]
    if not out then
        out = setmetatable(table.clone(a), getmetatable(a))
        whole[a] = out
        for k, v in a do if type(v) == "string" and string.sub(v, 1, 1) == "@" then out[k] = B.live(string.sub(v, 2)) end end
    end
    return out
end
M.live = live
local function picks_of(f, a)
    local plan = f.sheet and f.sheet.plan
    if plan then
        local mine = plan[a.id] or plan[a._path]
        return mine and mine.picks or {}
    end
    return B.effective(a, {}, B.level_for_character(f.skill_level or f.level))
end
function F.prepare(f, slot, a)
    if a.baked_from then return a end
    a = live(a)
    if a._path and B.has_tree(a) and (a.is_special or a.super_cost > 0) then a = B.bake(a, picks_of(f, a)) end
    -- The blows that come ever quicker keep their own time.
    if a.rehit_ramp > 0 then a = DB.copy(a, {rehit_interval = 0, sk_beat = a.rehit_interval}) end
    return a
end

-- ---- what happens, passed on
F.on("add", function(f) K.each("add", f) M.fit(f) end)
F.on("refit", function(f) K.each("add", f) M.fit(f) end)
function M.fit(f)
    local n = f.dodge and f.weapon and Uniques.dodge_percent(f, f.dodge) or 100
    F.mod(f, "dodge_distance", "uniques", n ~= 100 and n / 100 or nil)
end
F.on("start", function(f, act) K.each("start", f, act.a, act) end)
F.on("active", function(f, act) K.each("active", f, act.a, act) end)
F.on("step", function(f, act, lo, hi) K.each("during", f, act.a, act, lo, hi) end)
local function landed(f, act)
    if act.touched_down then return end
    act.touched_down = true
    K.each("landed", f, act.a, act)
end
F.on("landed", function(f, act) if act and act.a then landed(f, act) end end)
F.on("step", function(f, act, lo)
    local a = act.a
    if a.move_frames > 0 and lo >= a.move_start + a.move_frames then landed(f, act) end
end)
F.on("finish", function(f, act, why)
    local a = act.a
    -- A movement that lasts to the very end of its action still ends.
    if (why == "done" or why == "next") and a.move_frames > 0 then landed(f, act) end
    K.each("ended", f, a, act)
end)
F.on("channel", function(f, act) K.each("pulse", f, act.a) end)
F.on("loosed", function(f, a, out, act) K.each("loosed", f, a, out, act) end)
F.on("shot", function(s) K.each("shot", s) end)
F.on("shot_end", function(s, why) if why ~= "gone" and why ~= "cleared" and why ~= "owner" then K.each("shot_end", s, why) end end)
F.on("zone", function(s) K.each("zone_heal", s) end)
F.on("mark", function(t, src, percent) if src then K.each("marked", src, t, percent) end end)
F.on("buff", function(t, b, src) if src and src ~= t and F.hostile(src, t) then K.each("status", src, t, b, t.buffs[b.id]) end end)

-- A Unique that is held: its beats strike while time stands still.
F.on("hold", function(f, act, n)
    local a = act.a
    if K.any("hold", f, a, act, n) then return true end
    if a.sig_hold_max <= 0 or act.let_go then return false end
    if a.sig_charge or a.sig_verse_max > 0 then if act.fired or act.t + n < a.startup then return false end
    elseif not act.fired or act.t <= a.startup then return false end
    if not K.any("held", f, a, act, f.down.unique or f.down.block or false) then act.let_go = true return false end
    if act.beat_now then
        act.beat_now = nil
        act.struck = {}
        if F.has_hitbox(a) then F.sweep(f, act) end
        if a.projectile and f.act == act then F.loose(f, a, act.dir, act) end
    end
    return true
end)
F.on("veto", function(f, slot, a) return slot == "block" and f.sk and (f.sk.guard_down or 0) > K.now or K.any("forbid", f, a) end)
do
    local mana, area = F.mana_cost, F.area_of
    function F.mana_cost(f, a)
        local n = mana(f, a)
        if n <= 0 then return n end
        if type(a) == "string" and string.sub(a, 1, 1) ~= "@" then a = F.action_of(f, a) else a = DB.ref(a) end
        return a and n * (1 - K.sum("cost", f, a) / 100) or n
    end
    function F.area_of(f, a) return area(f, a) + Uniques.radius(f, a) / 40 end
end
-- Pressed again: the second part costs no cooldown, so it does not wait for the slot.
local function again(f, slot, a, dir)
    local until_ = K.now + F.C.skill_queue_frames
    local function go()
        if K.now > until_ or f.dead then return true end
        if f.act and f.act.phase ~= "recovery" or f.stun or f.locked then return false end
        local cost = F.mana_cost(f, a)
        if f.mana < cost then return true end
        f.mana -= cost
        F.start(f, a, {slot = slot, dir = dir or K.stick(f), free = true})
        return true
    end
    if not go() then K.job(F.C.skill_queue_frames, 2, go) end
end
F.on("press", function(a, f, slot, dir)
    local r = a and K.first("press", f, slot, a)
    if not r then return nil end
    if slot == "unique" or slot == "combo" then return r end
    again(f, slot, r, dir)
    return false
end)

-- ---- hits
local function names(t)
    local had = {}
    for id in t.buffs do had[id] = true end
    return had
end
F.on("before_hit", function(h)
    local f, t = h.src, h.target
    h.had = names(t)
    if not h.hostile then return end
    if K.any("wards", h) then
        h.cancel, h.blocked = true, true
        if h.shot then F.end_shot(h.shot, "blocked") end
        F.emit("block", h)
        return
    end
    if F.guarding(t) then
        local hole = K.first("guard_break", f)
        if hole then
            F.drop_act(t, "broken")
            K.of(t).guard_down = K.now + hole.down
            F.emit("guard_broken", t, f)
            h.damage *= hole.through / 100
            h.no_poise = true
        else
            F.mod(t, "block_cost", "free", K.any("free_block", t) and 0 or nil)
        end
    end
    h.more += K.sum("more", h)
    h.damage *= K.product("factor", h) * K.product("taken", h)
    h.poise *= K.product("poise", h)
    h.push = (h.opts.push or h.push) + K.sum("push_px", f, h.a)
    if K.any("fell", h) then h.bonus = math.max(h.bonus, t.hp + t.barrier + 1) end
end)
local function after(h)
    K.each("hit", h)
    if h.interrupted then K.each("broke_cast", h.src, h.a) end
    K.each("struck", h)
    K.each("hurt", h.target, h.damage, h.src)
end
F.on("hit", function(h)
    if not h.hostile then return end
    K.of(h.target).last_blow = {by = h.src, a = h.a}
    if h.no_chain then K.quiet(after, h) else after(h) end
end)
F.on("block", function(h) K.each("block", h) end)
F.on("hurt", function(t, n, src) K.of(t).last_blow = src and {by = src} or nil K.each("hurt", t, n, src) end)
F.on("before_heal", function(h) if h.src and h.src ~= nil then h.amount *= 1 + K.sum("mend", h.src) / 100 end end)
F.on("heal", function(t, n, src, h) if src and h then K.each("healed", src, t, n, t.hp - n, h.over) end end)

-- The fall wipes Marks and states: what the class rules ask about them is kept until they have answered.
F.on("before_ko", function(t)
    local percent = K.first("save", t)
    if percent then t.hp = math.max(1, t.max_hp * percent / 100) return true end
    local s = K.of(t)
    s.fall = {mark = t.mark, buffs = table.clone(t.buffs), had = names(t)}
    return false
end)
F.on("ko", function(t, by)
    local s = K.of(t)
    local fall, blow = s.fall or {had = {}}, s.last_blow
    local buffs = t.buffs
    t.mark, t.buffs = fall.mark, fall.buffs or buffs
    K.each("kill", t, by, blow and blow.by == by and blow.a or nil, fall.had)
    t.mark, t.buffs = nil, buffs
    t.sk = {risen = s.risen}
end)

local beat = 0
function M.tick()
    K.tick()
    beat += 1
    local places = {}
    for _, f in F.all() do
        places[f.place] = true
        K.each("tick", f)
        if beat % 30 == 0 then K.each("second", f) end
    end
    for place in places do
        local zones = F.zones(place)
        if #zones > 0 then K.each("zones", place, table.clone(zones)) end
    end
end
return M
