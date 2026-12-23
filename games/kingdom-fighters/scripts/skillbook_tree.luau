-- world: none
-- Skills and their trees by the short id ("fireball"): what they ask for, whether a hand can use them, levels, which nodes are paid for.
-- `char` is a character of sheet.luau. Pure: changes a character at most, never saves.
local DB = require("db")
local U = require("units")
local Rules = require("sheet_rules")
local Bake = require("sk_bake")
local T = {MAX_LEVEL = Bake.max_level(), Bake = Bake}
local REQ = {strength = "requires_strength", intelligence = "requires_intelligence", dexterity = "requires_dexterity", spirit = "requires_spirit"}

local path_of
local function index()
    path_of = {}
    for _, group in {"supers", "specials"} do
        for _, path in DB.list(group) do
            if DB.get(path)._class == "ActionData" then path_of[string.match(path, "([^/]+)$")] = path end
        end
    end
end
-- Any way to name a Skill ("fireball", "specials/fireball", "@...", "res://data/....tres", the action itself) -> its path and short id.
function T.path(x)
    if not path_of then index() end
    if type(x) == "table" then x = x._path or x.baked_from or x.id end
    if type(x) ~= "string" then return nil end
    local id = string.match((string.gsub(x, "%.tres$", "")), "([^/@]+)$")
    return id and path_of[id], id
end
function T.id(x) local path, id = T.path(x) return path and id end
function T.data(x) local path = T.path(x) return path and DB.get(path) end
-- The action with everything it refers to looked up, as sk_bake and the fight want it.
function T.live(x) local path = T.path(x) return path and Bake.live(path) end
function T.is_super(x) local a = T.data(x) return a ~= nil and not a.is_special end
function T.name(x) local a = T.data(x) return a and a.display_name or tostring(x) end

-- {stat = points}: a quarter of the written points, at least 3; a form asks for all of them.
local needs = {}
function T.requirements(x)
    local id = T.id(x)
    if not id then return {} end
    if needs[id] then return needs[id] end
    local a, out = T.data(id), {}
    local buff = DB.ref(a.self_buff)
    local form = buff ~= nil and buff.form_moves ~= nil
    local cfg = DB.json("skill_trees")
    for stat, field in REQ do
        local points = a[field] or 0
        for _, part in {DB.ref(a.part2) or false, DB.ref(a.trail_action) or false} do
            if part then points = math.max(points, part[field] or 0) end
        end
        if points > 0 then out[stat] = form and points or math.max(U.div(points, cfg.base_divisor), cfg.base_min) end
    end
    needs[id] = out
    return out
end
function T.is_body(x) local a = T.data(x) return a ~= nil and not a.trophy and next(T.requirements(x)) == nil end
-- Starter Skills are the character's whatever the stats say.
function T.meets(char, x)
    local id = T.id(x)
    if char.starter[id] then return true end
    for stat, need in T.requirements(id) do if (char.points[stat] or 0) < need then return false end end
    return true
end
function T.fits_hand(x, weapon)
    local a = T.data(x)
    local class = a.required_class or 0
    return class == 0 or weapon ~= nil and Rules.has_type(weapon, class)
end
function T.usable(char, x, weapon) return T.meets(char, x) and T.fits_hand(x, weapon) end
function T.why_not(char, x, weapon)
    if not T.meets(char, x) then
        local miss = {}
        for _, stat in Rules.SCHOOLS do
            local need = T.requirements(x)[stat]
            if need and char.points[stat] < need then table.insert(miss, Rules.NAMES[stat] .. " " .. need .. " (you have " .. char.points[stat] .. ")") end
        end
        return "Locked: needs " .. table.concat(miss, ", ")
    end
    if not T.fits_hand(x, weapon) then return "Locked: needs a " .. Rules.CLASS_NAMES[T.data(x).required_class] .. " weapon in hand" end
    return ""
end
function T.has_tree(x) local a = T.live(x) return a ~= nil and Bake.has_tree(a) end

function T.level(char, x) return Bake.level_of(char.skills[T.id(x)] or 0) end
function T.points_left(char, x)
    local id = T.id(x)
    return math.max(Bake.points_at(T.level(char, id)) - #(char.trees[id] or {}), 0)
end
-- Adds experience; returns how many levels came.
function T.add_xp(char, id, n)
    if n <= 0 or char.skills[id] == nil then return 0 end
    local before = Bake.level_of(char.skills[id])
    char.skills[id] = math.min(char.skills[id] + n, Bake.xp_at(T.MAX_LEVEL))
    return Bake.level_of(char.skills[id]) - before
end
local function pick_one(char, id, node)
    local picks = char.trees[id] or {}
    char.trees[id] = picks
    if not table.find(picks, node) then table.insert(char.tree_log, id .. "|" .. node) end
    table.insert(picks, node)
end
-- Takes a node with the nodes it hangs from; a capstone fills up with the default nodes first. "" or why not.
function T.pick(char, x, node_id)
    local id = T.id(x)
    local a = T.live(id)
    if not a or char.skills[id] == nil then return "Not learned yet: see the Quests tab." end
    local picks = char.trees[id] or {}
    local node = Bake.node(a, node_id)
    if not node.id then return "That Skill has no such node." end
    if Bake.rank_of(picks, node_id) >= node.ranks then return node.name .. " is already taken." end
    if Bake.is_capstone(node) and Bake.capstone_taken(a, picks) then return "A Skill has one capstone. Reset the tree to take another." end
    if T.points_left(char, id) <= 0 then return "No points left: this Skill levels by use." end
    local chain, held, n = {}, table.clone(picks), node
    while n.parent and n.parent ~= "" do
        if Bake.rank_of(picks, n.parent) == 0 then table.insert(chain, 1, n.parent) end
        n = Bake.node(a, n.parent)
    end
    for _, link in chain do table.insert(held, link) end
    if Bake.is_capstone(node) then
        for _, d in Bake.default_picks(a) do
            if #held >= Bake.capstone_points() then break end
            if table.find(Bake.choices(a, held), d) then table.insert(held, d) table.insert(chain, d) end
        end
        if #held < Bake.capstone_points() then return "A capstone opens after " .. Bake.capstone_points() .. " points in the nodes." end
    end
    if #chain + 1 > T.points_left(char, id) then
        return Bake.is_capstone(node) and "A capstone opens after " .. Bake.capstone_points() .. " points in the nodes." or "Not enough points for the nodes above it."
    end
    table.insert(chain, node_id)
    local so_far = table.clone(picks)
    for _, link in chain do
        if not table.find(Bake.choices(a, so_far), link) then return "That node excludes one you have. Reset the tree to take it." end
        table.insert(so_far, link)
    end
    for _, link in chain do pick_one(char, id, link) end
    return ""
end
function T.reset(char, x)
    local id = x and T.id(x)
    if not id then char.trees = {} char.tree_log = {} return end
    char.trees[id] = nil
    local log = {}
    for _, e in char.tree_log do if string.sub(e, 1, #id + 1) ~= id .. "|" then table.insert(log, e) end end
    char.tree_log = log
end

-- The combat stats pay for nodes across the worn Skills, first come first paid: {[id] = {picks, off, all, level}}.
function T.plan(char, kit)
    local all, order, seen = {}, {}, {}
    local function want(id, node)
        local key = id .. "|" .. node
        if not seen[key] then seen[key] = true table.insert(order, key) end
    end
    local kept = {}
    for _, id in kit do
        if id and T.has_tree(id) then
            all[id] = Bake.effective(T.live(id), char.trees[id] or {}, T.level(char, id))
            table.insert(kept, id)
        end
    end
    for _, e in char.tree_log do
        local id, node = string.match(e, "^(.-)|(.+)$")
        if id and all[id] and table.find(all[id], node) then want(id, node) end
    end
    for _, id in kept do for _, node in all[id] do want(id, node) end end
    local p = char.points
    local paid = Bake.nodes_paid(p.strength + p.intelligence + p.dexterity + p.spirit)
    local on = {}
    for i, key in order do on[key] = i <= paid end
    local out = {}
    for id, nodes in all do
        local picks, off = {}, {}
        for _, node in nodes do
            if on[id .. "|" .. node] then table.insert(picks, node)
            elseif not table.find(off, node) then table.insert(off, node) end
        end
        out[id] = {picks = picks, off = off, all = nodes, level = T.level(char, id)}
    end
    return out, paid, #order
end

-- The numbers a Skill's page shows, in order: {{label, value text}}.
function T.numbers(a)
    local out = {}
    local function row(k, v) table.insert(out, {k, tostring(v)}) end
    if a.required_class == 1 or a.required_class == 4 then
        if a.damage_percent > 0 and not a.no_hitbox then row("Damage % of weapon", a.damage_percent) end
    elseif a.damage > 0 then row("Base damage", a.damage) end
    if a.heal > 0 then row("Heal", a.heal) end
    if a.cooldown_ticks > 0 then row("Cooldown (s)", U.div(a.cooldown_ticks, 60)) end
    if a.area_radius > 0 then row("Area", a.area_radius) end
    if a.reach > 0 then row("Reach", a.reach) end
    local shot, status, buff = DB.ref(a.projectile), DB.ref(a.hit_status), DB.ref(a.self_buff)
    if shot then row("Shot speed", shot.speed) end
    if (a.invulnerable_frames or 0) > 0 then row("Invulnerable", a.invulnerable_frames) end
    if status then row(status.display_name .. " lasts", string.format("%.1f s", status.duration / 60)) end
    if buff then row("Buff lasts", string.format("%.1f s", buff.duration / 60)) end
    if (a.move_distance or 0) > 0 then row("Moves", a.move_distance) end
    return out
end
local PURPOSES = DB.json("skill_purposes")
function T.purpose(x)
    local p = PURPOSES.purposes[PURPOSES.skills["res://data/" .. (T.path(x) or "") .. ".tres"] or ""]
    return p and p.name or "", p and p.text or ""
end
function T.chart(x) return DB.json("skill_charts")["res://data/" .. (T.path(x) or "") .. ".tres"] or {} end
return T
