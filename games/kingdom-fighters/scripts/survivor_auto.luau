-- world: none
-- Auto combat (auto_combat.gd): the Specials, the Unique and the Combo go off by themselves at the nearest opponent they reach.
-- The Super, Dodge, a shield's Block and walking stay in the player's hands.
local DB = require("db")
local Auto = {cost = 0}
local CFG = DB.get("sim_config")
local ref = DB.ref
local SLOT = {"special1", "special2", "special3"}
local function gap(f, t)
    local x, z = t.pos.x - f.pos.x, t.pos.z - f.pos.z
    return math.sqrt(x * x + z * z) * 40 - f.radius - t.radius
end
-- How far a move reaches, edge to edge in pixels; a move with no reach of its own (a buff) goes off when somebody comes near.
local reaches = setmetatable({}, {__mode = "k"})
local function reach(a)
    if reaches[a] then return reaches[a] end
    local px, p = 0, ref(a.projectile)
    if p then
        if p.motion == 1 then px = p.orbit_radius + p.radius
        elseif p.motion == 2 then px = p.seek_range
        elseif p.speed == 0 then px = p.spawn_distance + p.radius
        else px = p.spawn_distance + p.speed * p.lifetime / 60 + p.radius end
    elseif a.area_radius > 0 then px = a.area_radius
    else px = a.reach end
    if a.move_distance > 0 then px += a.move_distance end
    if px <= 0 then px = CFG.auto_support_range end
    px = math.min(px, CFG.auto_combat_range)
    reaches[a] = px
    return px
end
Auto.reach = reach
local function heals(a) local p = ref(a.projectile) return a.heal > 0 or (p ~= nil and p.heal_pulse > 0) end
local function heal_useful(F, f, a)
    local below = CFG.auto_heal_below_percent
    if f.hp * 100 < f.max_hp * below then return true end
    local p, r = ref(a.projectile), a.heal_radius
    if p and p.heal_pulse > 0 then r = math.max(r, p.radius) end
    if r <= 0 then return false end
    for _, t in F.all(f.place) do
        if t ~= f and not t.dead and not F.hostile(f, t) and gap(f, t) <= r and t.hp * 100 < t.max_hp * below then return true end
    end
    return false
end
-- What the kit starts by itself lets the legs go on, a little slower.
local function fire(F, f, slot, dir)
    local before = f.act
    F.press(f, slot, dir)
    F.release(f, slot, dir)
    if f.act and f.act ~= before and f.act.a.move_distance == 0 then f.act.walk = .7 end
end
function Auto.play(f, F, o)
    -- A Combo that swings goes on into its next hit; everything else waits until the hands are free.
    local chain = f.act and f.act.slot == "combo" and not f.queued and F.next_combo(f)
    if not chain and not F.free(f) then return end
    f.auto_at = (f.auto_at or 0) - 1
    if f.auto_at > 0 then return end
    f.auto_at = 2
    for k = 1, chain and 0 or 3 do
        local a = ref(f.specials and f.specials[k])
        if a and heals(a) and F.ready(f, SLOT[k], a) and heal_useful(F, f, a) then fire(F, f, SLOT[k]) return end
    end
    local t, g
    for _, e in F.all(f.place) do
        if not e.dead and F.hostile(f, e) then
            local d = gap(f, e)
            if d <= CFG.auto_combat_range and (not g or d < g) then t, g = e, d end
        end
    end
    if not t then return end
    local x, z = t.pos.x - f.pos.x, t.pos.z - f.pos.z
    local d = math.max(math.sqrt(x * x + z * z), 0.01)
    local dir = {x = x / d, y = 0, z = z / d}
    if not chain and not (o and o.combo_only) then
        for k = 1, 3 do
            local a = ref(f.specials and f.specials[k])
            if a and not heals(a) and g <= reach(a) and F.ready(f, SLOT[k], a) then fire(F, f, SLOT[k], dir) return end
        end
        local w = f.weapon
        local u = ref(f.unique) or w and ref(w.unique)
        if u and g <= reach(u) and (f.stamina or 0) * 100 > (f.max_stamina or 1) * 50 and F.ready(f, "unique", u) then
            fire(F, f, "unique", dir)
            return
        end
    end
    local c = f.weapon and ref(f.weapon.light_attack)
    if c and g <= reach(c) then fire(F, f, "combo", dir) end
end
return Auto
