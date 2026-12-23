-- world: none
-- The cards of a Survivor run level (survivor_cards.gd): empower a carried Skill on one axis of the star chart, a node of its
-- tree, a stat the character has, a boon, Magnet, Second Breath, an evolution. They change the run's copy of the fighter only.
local U = require("units")
local DB = require("db")
local Bake = require("sk_bake")
local K = require("training_kit")
local Cards = {}
Cards.__index = Cards
local C = DB.get("survivors/survivor_config")
local pct = function(v, p) return p == 0 and v or U.div(v * (100 + p) + 50, 100) end
local WEIGHTS = {empower = 7, upgrade = 3, stat = 3, magnet = 1, heal = 1, boon = 3, evolve = 2}
Cards.LABEL = {empower = "Empower", upgrade = "Skill upgrade", stat = "Training", boon = "Boon", evolve = "Evolution", magnet = "Magnet", heal = "Second Breath"}
local TRAINED = {
    {"strength", "Strength", "More damage from Melee, more max poise and poise damage"}, {"intelligence", "Intelligence", "More damage from Spells, a bigger Mana bar"},
    {"dexterity", "Agility", "More damage from Ranged, a bigger Stamina bar"}, {"spirit", "Spirit", "More damage and healing from Incantations, the Super gauge"},
    {"vitality", "Health", "More max Health"}}
local BOONS = {{id = "speed", name = "Fleet Foot", text = "+%d%% movement speed", step = C.speed_boon_percent}, {id = "area", name = "Broad Strokes", text = "+%d%% radius on every area attack", step = C.area_boon_percent},
    {id = "recovery", name = "Quickening", text = "+%d%% faster Mana refill and Super gauge gain", step = C.recovery_boon_percent}}
local EVOLVE = {damage = 50, range = 20, span = 20, cost = -20}
local EMPOWER = {
    {axis = "damage", name = "Power", fx = {damage = 15}, max = 5, text = "+15% damage"},
    {axis = "cast", name = "Haste", fx = {startup = -1, recovery = -2}, max = 4, text = "Starts 1 frame sooner, recovers 2 sooner"},
    {axis = "range", name = "Reach", fx = {range = 15}, max = 4, text = "+15% range: reach, shot speed, seek range"},
    {axis = "area", name = "Spread", fx = {span = 15}, max = 4, text = "+15% area and blast size"},
    {axis = "poise", name = "Breaker", fx = {poise = 1}, max = 2, text = "Breaks poise one step harder"},
    {axis = "duration", name = "Lingering", fx = {duration = 25}, max = 4, text = "+25% shots, zones and statuses last"},
    {axis = "knock", name = "Impact", fx = {knock = 30}, max = 4, text = "+30% knockback"},
    {axis = "cost", name = "Efficient", fx = {cost = -15}, max = 4, text = "Specials cost 15% less Mana, Supers 15% less gauge"},
    {axis = "heal", name = "Vital", fx = {heal = 20}, max = 4, text = "Heals 20% more"}}

local where
-- The Skill of the data behind what a fighter carries (it may come baked with its tree).
local function source(a)
    if type(a) == "string" then return Bake.live(string.sub(a, 1, 1) == "@" and string.sub(a, 2) or a) end
    if a.baked_from and a.baked_from ~= "" then return Bake.live((string.gsub(string.gsub(a.baked_from, "^res://data/", ""), "%.tres$", ""))) end
    if a._path then return a end
    if not where then
        where = {}
        for _, g in {"specials", "supers"} do for _, path in DB.list(g) do local v = DB.get(path) if type(v) == "table" and v._class == "ActionData" then where[v.id] = where[v.id] or path end end end
    end
    return where[a.id] and Bake.live(where[a.id]) or a
end

-- spec: the fighter as it stands in the castle. picks(skill) gives the tree nodes the character has taken.
function Cards.new(spec, class, picks)
    local t = setmetatable({spec = spec, class = class, stats = table.clone(spec.stats), carried = {}, supers = {}, empowered = {}, boons = {}, evolved = {}, trained = {}, picks = {}}, Cards)
    for id, n in (C.class_start_boons[class] or {}) do t.boons[id] = math.min(n, C.boon_max) end
    for k, a in spec.specials or {} do if a then t.carried[k] = source(a) end end
    for k, a in spec.supers or {} do if a then t.supers[k] = source(a) end end
    for _, list in {t.carried, t.supers} do for _, a in list do t.picks[Bake.path(a)] = table.clone(picks and picks(a) or Bake.effective(a, {}, Bake.level_for_character(spec.level))) end end
    return t
end
function Cards:fx(slot)
    local fx = {}
    for _, e in EMPOWER do for _ = 1, (self.empowered[slot] or {})[e.axis] or 0 do Bake.add_fx(fx, e.fx) end end
    return fx
end
function Cards:built(a)
    local path = Bake.path(a)
    local picks = self.picks[path] or {}
    local fx = Bake.fx_of(a, picks)
    Bake.add_fx(fx, self:fx(path))
    if self.evolved[path] then Bake.add_fx(fx, EVOLVE) end
    return next(fx) and Bake.from_fx(a, fx, picks) or a
end
local function extras(out, src, damage, span, depth)
    out.damage_percent = pct(src.damage_percent, damage)
    if span ~= 0 and out.area_radius == 0 and src.cone_percent >= 0 then out.cone_percent = pct(src.cone_percent ~= 0 and src.cone_percent or DB.get("sim_config").normal_cone_percent, span) end
    if out.next_action and src.next_action and depth < 4 then extras(out.next_action, src.next_action, damage, span, depth + 1) end
end
local function weapon_move(ref, fx)
    if not ref then return ref end
    local a = source(ref)
    local rest = table.clone(fx)
    rest.damage = nil
    local out = Bake._copy(a, rest, true, 0)
    out.baked_from = nil
    extras(out, a, fx.damage or 0, fx.span or 0, 0)
    return out
end
-- The fighter the run plays: a new spec for F.add or F.refit.
function Cards:build()
    local s = table.clone(self.spec)
    s.stats, s.specials, s.supers = table.clone(self.stats), {}, {}
    for k, a in self.carried do s.specials[k] = self:built(a) end
    for k, a in self.supers do s.supers[k] = self:built(a) end
    local combo, unique = self:fx("combo"), self:fx("unique")
    if next(combo) or next(unique) then
        local w = DB.copy(s.weapon)
        if next(combo) then for _, m in {"light_attack", "medium_attack", "heavy_attack"} do w[m] = weapon_move(w[m], combo) end end
        if next(unique) then w.unique = weapon_move(w.unique, unique) s.unique = w.unique end
        s.weapon = w
    end
    K.derive(s)
    s.speed = math.floor((self.spec.speed or 260) * (100 + C.speed_boon_percent * (self.boons.speed or 0)) / 100)
    s.run_area_percent = 100 + C.area_boon_percent * (self.boons.area or 0)
    s.run_recovery_percent = 100 + C.recovery_boon_percent * (self.boons.recovery or 0)
    s.baked = true
    return s
end

local function fits(a, axis)
    local p = a.projectile
    local attack = not a.no_hitbox and (a.damage > 0 or a.damage_percent > 0 or p ~= nil)
    if axis == "damage" then return attack
    elseif axis == "cast" then return true
    elseif axis == "range" then return a.reach > 0 or a.move_distance > 0 or (p ~= nil and p.motion ~= 1)
    elseif axis == "area" then return a.area_radius > 0 or a.half_width > 0 or (p ~= nil and p.radius > 0)
    elseif axis == "poise" then return attack and a.poise < 4
    elseif axis == "duration" then return a.hit_status ~= nil or (p ~= nil and p.lifetime > 0)
    elseif axis == "knock" then return a.push_distance > 0
    elseif axis == "cost" then return a.mana_cost > 0 or a.is_gauge_move
    elseif axis == "heal" then return a.heal > 0 end
    return false
end
local STAT_OF = {requires_strength = "strength", requires_intelligence = "intelligence", requires_dexterity = "dexterity", requires_spirit = "spirit"}
function Cards:can_evolve(a)
    local path, n = Bake.path(a), 0
    if self.evolved[path] then return false end
    for _, k in self.empowered[path] or {} do n += k end
    if n < C.evolve_empower_cards then return false end
    local needs = false
    for field, stat in STAT_OF do
        if a[field] > 0 then
            needs = true
            if self.trained[stat] then return true end
        end
    end
    return not needs and next(self.trained) ~= nil
end
local function weapon_cards(self, out, slot, label, moves)
    if #moves == 0 then return end
    local taken = self.empowered[slot] or {}
    for _, e in EMPOWER do
        if e.axis ~= "cost" and e.axis ~= "heal" and (taken[e.axis] or 0) < e.max then
            local ok = false
            for _, m in moves do ok = ok or fits(m, e.axis) or (e.axis == "area" and m.area_radius == 0 and m.cone_percent >= 0) end
            if ok then table.insert(out, {kind = "empower", key = slot .. ":" .. e.axis, slot = slot, axis = e.axis, title = label .. ": " .. e.name, text = e.text, icon = "cards/axis_" .. e.axis}) end
        end
    end
end
function Cards:candidates(magnets, health)
    local out, w = {}, self.spec.weapon
    if w then
        local combo = {}
        for _, m in {"light_attack", "medium_attack", "heavy_attack"} do if w[m] then table.insert(combo, source(w[m])) end end
        weapon_cards(self, out, "combo", "Combo", combo)
        if w.unique then weapon_cards(self, out, "unique", "Unique", {source(w.unique)}) end
    end
    local skills = {}
    for _, list in {self.carried, self.supers} do for _, a in list do table.insert(skills, a) end end
    for _, a in skills do
        local path = Bake.path(a)
        local taken = self.empowered[path] or {}
        for _, e in EMPOWER do
            if (taken[e.axis] or 0) < e.max and fits(a, e.axis) then
                table.insert(out, {kind = "empower", key = path .. ":" .. e.axis, slot = path, axis = e.axis, skill = a.id, title = a.display_name .. ": " .. e.name, text = e.text, icon = "cards/axis_" .. e.axis})
            end
        end
        local open = Bake.choices(a, self.picks[path] or {})
        if #open == 0 then
            if Bake.has_tree(a) and self:can_evolve(a) then
                table.insert(out, {kind = "evolve", key = "evolve:" .. path, slot = path, skill = a.id, title = "Evolve " .. a.display_name, icon = "cards/mark_evolve",
                    text = string.format("+%d%% damage, +%d%% range, +%d%% area, %d%% Mana or gauge cost", EVOLVE.damage, EVOLVE.range, EVOLVE.span, EVOLVE.cost)})
            end
        else
            for k = 1, math.min(2, #open) do
                local n = Bake.node(a, open[k])
                table.insert(out, {kind = "upgrade", key = path, slot = path, node = open[k], skill = a.id, title = a.display_name .. ": " .. (n.name or open[k]), text = n.text or "", icon = n.icon})
            end
        end
    end
    for _, s in TRAINED do
        if (self.stats[s[1]] or 0) > 0 then table.insert(out, {kind = "stat", key = "stat" .. s[1], stat = s[1], title = "+" .. C.stat_points .. " " .. s[2], text = s[3], icon = s[1] == "vitality" and "cards/stat_health" or "stats/" .. s[1]}) end
    end
    for _, b in BOONS do
        if (self.boons[b.id] or 0) < C.boon_max then table.insert(out, {kind = "boon", key = "boon:" .. b.id, boon = b.id, title = b.name, text = string.format(b.text, b.step), icon = "cards/boon_" .. b.id}) end
    end
    if magnets < 5 then table.insert(out, {kind = "magnet", key = "magnet", title = "Magnet", text = string.format("Soul shards fly to you from %g m farther.", C.magnet_step_px / 40), icon = "cards/magnet"}) end
    if health < 70 then table.insert(out, {kind = "heal", key = "heal", title = "Second Breath", text = "Heal " .. C.heal_percent .. "% of your max Health.", icon = "items/potion_health"}) end
    return out
end
-- Three different cards: a kind by its weight first, then one of its cards. `health`: percent of the max.
function Cards:draw(magnets, health)
    local pool, out = self:candidates(magnets, health), {}
    while #out < C.cards and #pool > 0 do
        local kinds, total = {}, 0
        for _, c in pool do if not table.find(kinds, c.kind) then table.insert(kinds, c.kind) total += WEIGHTS[c.kind] end end
        local roll, kind = math.random(0, total - 1), kinds[1]
        for _, k in kinds do
            roll -= WEIGHTS[k]
            if roll < 0 then kind = k break end
        end
        local of = {}
        for _, c in pool do if c.kind == kind then table.insert(of, c) end end
        local card = of[math.random(#of)]
        card.label = Cards.LABEL[card.kind]
        table.insert(out, card)
        local rest = {}
        for _, c in pool do if c.key ~= card.key then table.insert(rest, c) end end
        pool = rest
    end
    return out
end
-- Takes a card; true when the fighter must be built again.
function Cards:apply(card)
    local kind = card.kind
    if kind == "empower" then
        self.empowered[card.slot] = self.empowered[card.slot] or {}
        self.empowered[card.slot][card.axis] = (self.empowered[card.slot][card.axis] or 0) + 1
    elseif kind == "upgrade" then
        self.picks[card.slot] = self.picks[card.slot] or {}
        table.insert(self.picks[card.slot], card.node)
    elseif kind == "stat" then
        self.stats[card.stat] += C.stat_points
        self.trained[card.stat] = (self.trained[card.stat] or 0) + 1
    elseif kind == "boon" then self.boons[card.boon] = (self.boons[card.boon] or 0) + 1
    elseif kind == "evolve" then self.evolved[card.slot] = true
    else return false end
    return true
end
return Cards
