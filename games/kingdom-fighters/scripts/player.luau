-- world: none
-- A player's fighter: keys, mouse and pointer become presses, the sheet becomes a fighter, a body stands in for the engine's own figure
-- (which always looks where the camera looks).
--   Player.fighter(p) -> f or nil; Player.refresh(p) after the sheet changed (also makes the fighter once there is a character);
--   Player.lock(p, on): a menu is open, nothing is pressed; Player.body(p) the figure on which clothes and clips go.
--   Player.on_fall(fn): fn(p, f, killer) as a player falls, true when the mode takes care of it; else they rise by themselves after 3 s.
--   Player.rise(p, pos, percent): up again, whole unless percent says less. Player.auto(p, flags): Auto Combat (1 Combo, 2 Unique, 4 Specials, 8 Supers).
local U = require("units")
local DB = require("db")
local F = require("fight")
local Player = {}
local opt_cache = {}
local function opt(name)
    if opt_cache[name] == nil then
        local ok, m = pcall(require, name)
        opt_cache[name] = ok and type(m) == "table" and m or false
    end
    return opt_cache[name] or nil
end
local men, falls = {}, {}
local BUTTONS = {combo = true, unique = true, special1 = true, special2 = true, special3 = true, super = true, dodge = true}
local M, C, floor, min = U.PX, F.C, math.floor, math.min
local MOUSE_FOR, RISE = 5, 3

local function plain_spec(p)
    local a = DB.get("archetypes/barbarian")
    local s, w = a.starting_stats, DB.ref(a.weapons[1])
    local armor = {}
    for i, k in {"helm", "gloves", "chest", "pants"} do armor[k] = DB.ref(a.armor[i]) end
    return {team = "kingdom", name = (game.entity(p) or {}).name or "Fighter", level = 1, rank = 0, class = "barbarian", owner = p, stats = {strength = s[1], intelligence = s[2], dexterity = s[3], spirit = s[4], carry_weight = s[5], vitality = s[6] or 0},
        weapon = w, armor = armor, specials = a.starter_specials, supers = a.starter_supers, dodge = "@actions/dodge"}
end
local function spec_of(p)
    local S = opt("sheet")
    if S and S.spec then return S.spec(p) end
    return plain_spec(p)
end
local function dress(m)
    local Look, S = opt("look"), opt("sheet")
    if not Look or not Look.hero then return end
    local char = S and S.char and S.char(m.p)
    if not char then return end
    local ok, err = pcall(Look.hero, m.body, char)
    if not ok then game.log("Look.hero: " .. tostring(err)) end
end

function Player.fighter(p) local m = men[p] return m and m.f or nil end
function Player.body(p) local m = men[p] return m and m.body or nil end
function Player.refresh(p)
    local m = men[p]
    if not m then return nil end
    local ok, spec = pcall(spec_of, p)
    if not ok then game.log("no spec for a player: " .. tostring(spec)) return m.f end
    if not spec then return m.f end
    if spec.sheet and spec.sheet.auto then m.auto = spec.sheet.auto end
    if m.f and not m.f.gone then F.refit(m.f, spec)
    else
        local e = game.entity(p)
        if not e then return nil end
        m.body = m.body and game.entity(m.body) and m.body or game.spawn{kind = "hero", name = "", pos = e.pos, yaw = 90, rig = "human", props = {body_of = p}}
        game.hide(p)
        spec.body, spec.place = m.body, spec.place or m.place
        m.f = F.add(p, spec)
        m.f.yaw, m.f.shown_yaw = math.pi / 2, math.pi / 2
        m.f.menu = m.locked or nil
    end
    dress(m)
    return m.f
end
function Player.lock(p, on)
    local m = men[p]
    if not m then return end
    m.locked = on and true or false
    if m.f then
        m.f.menu = on and true or nil
        if on then
            table.clear(m.f.cast_hold)
            for b in m.f.down do m.f.down[b] = nil end
            m.f.guard_t = nil
        end
    end
end
function Player.auto(p, flags) local m = men[p] if m then m.auto = flags or 0 end end

-- ---- falling
function Player.on_fall(fn) table.insert(falls, fn) end
function Player.rise(p, pos, percent)
    local f = Player.fighter(p)
    if not f then return end
    if pos then F.warp(f, pos) end
    if f.dead then F.revive(f, percent or 100, C.revive_grace_ticks) if not percent then F.renew(f) f.safe = C.revive_grace_ticks end end
end
F.on("ko", function(f, killer)
    local p = f.player
    if not p then return end
    for _, fn in falls do
        local ok, yes = pcall(fn, p, f, killer)
        if not ok then game.log("on_fall: " .. tostring(yes)) elseif yes then return end
    end
    if f.tomb then return end
    game.after(RISE, function() if not f.gone and f.dead then Player.rise(p) end end)
end)

-- ---- aim
-- The way from the fighter to what the pointer is on, as long as the mouse is in use. It moves along with the fighter.
local function pointed(m)
    if not m.mouse or m.mouse < game.time() then return nil end
    return m.aim
end
local function aim_dir(m)
    local a = pointed(m)
    if a and a.x * a.x + a.z * a.z > 0.04 then return a end
    return m.f.stick
end
local function point(m, at)
    if at.on_screen and at.phase == "move" then return end
    local f = m.f
    if not f then return end
    local from, d = at.from, at.dir
    if not from or not d or d.y > -0.02 then return end
    -- Where the ray meets the floor the fighter stands on: a wall or a head in the way does not bend the aim.
    local k = (f.pos.y - from.y) / d.y
    m.aim = {x = from.x + d.x * k - f.pos.x, z = from.z + d.z * k - f.pos.z}
    m.mouse = game.time() + MOUSE_FOR
end
local function set_aim(m, slot)
    local f, a = m.f, pointed(m)
    f.free_aim = a ~= nil
    f.aim_point = a and {x = f.pos.x + a.x, z = f.pos.z + a.z} or nil
end

-- ---- Auto Combat (auto_combat.gd): it presses for the player when someone is in reach
local function heals(a) local p = DB.ref(a.projectile) return a.heal > 0 or p and p.heal_pulse > 0 or false end
local function heal_useful(f, a)
    local low = C.auto_heal_below_percent / 100
    if f.hp < f.max_hp * low then return true end
    local p = DB.ref(a.projectile)
    local radius = math.max(a.heal_radius, p and p.heal_pulse > 0 and p.radius or 0)
    if radius <= 0 then return false end
    return F.near(f.place, f.pos, radius, function(t) return t ~= f and not F.hostile(f, t) and t.hp < t.max_hp * low end) ~= nil
end
local function reach_of(f, a)
    local p, px = DB.ref(a.projectile), 0
    if p then
        if F.ground_cast(a) then px = p.spawn_distance
        elseif p.motion == 1 then px = p.orbit_radius + p.radius
        elseif p.motion == 2 then px = p.seek_range
        else px = p.spawn_distance + p.speed * p.lifetime / 60 + p.radius end
    else px = a.area_radius > 0 and a.area_radius or a.reach end
    px = (px + math.max(0, a.move_distance)) * f.size / 100
    return min(px > 0 and px or C.auto_support_range, C.auto_combat_range)
end
local function auto(m, f)
    local flags = m.auto
    local function on(bit) return floor(flags / bit) % 2 == 1 end
    if f.act and not (on(1) and f.act.slot == "combo") or f.stun or f.queued or next(f.cast_hold) or f.down.unique then return end
    local t, gap = F.nearest(f, C.auto_combat_range)
    local dir = t and {x = t.pos.x - f.pos.x, z = t.pos.z - f.pos.z} or nil
    local function cast(slot, need)
        local a = F.action_of(f, slot)
        if not a or not F.ready(f, slot, a) then return false end
        if heals(a) then if not heal_useful(f, a) then return false end
        elseif need or not t or gap > reach_of(f, a) then return false end
        f.hold_casts = false
        F.press(f, slot, pointed(m) or dir)
        f.hold_casts = true
        f.down[slot] = nil
        return true
    end
    if not f.act then
        if on(4) then for i = 1, 3 do if cast("special" .. i, true) then return end end end
        if not t then return end
        if on(8) and cast("super") then return end
        if on(4) then for i = 1, 3 do if cast("special" .. i) then return end end end
        if on(2) and (m.unique_at or 0) <= F.now and f.stamina * 100 > f.max_stamina * F.S.auto_unique_min_stamina_percent then
            local a = F.action_of(f, "unique")
            if a and gap <= reach_of(f, a) and F.start(f, a, {slot = "unique", dir = dir}) then m.unique_at = F.now + C.auto_unique_cooldown_ticks return end
        end
    end
    local a = on(1) and t and F.action_of(f, "combo")
    if a and gap <= reach_of(f, a) then F.press(f, "combo", dir) f.down.combo = nil end
end

-- ---- what main passes on
function Player.start()
    F.base_walk = game.movement().walk or 5.2
    game.on("pointer", function(p, at) local m = men[p] if m then point(m, at) end end)
end
function Player.join(p)
    men[p] = {p = p, auto = 0, place = "castle", locked = false}
    Player.refresh(p)
end
function Player.leave(p)
    local m = men[p]
    men[p] = nil
    if not m then return end
    if m.f then F.remove(m.f) end
    if m.body and game.entity(m.body) then game.remove(m.body) end
end
function Player.control(p, name, down)
    local m = men[p]
    if not m or not m.f or not BUTTONS[name] then return end
    local f = m.f
    if not down then set_aim(m) F.release(f, name, aim_dir(m)) return end
    if m.locked then return end
    set_aim(m)
    F.press(f, name, name == "dodge" and f.stick or aim_dir(m))
end
-- Names over the fighters as soon as there is more than one, in their family's color.
local function tags()
    local many = next(men, (next(men))) ~= nil
    for _, m in men do
        local f = m.f
        local name = many and f and not f.gone and f.name or nil
        local color = name and f.sheet and f.sheet.color or "#ECDFC4"
        local want = name and name .. color
        if m.body and m.tag ~= want then m.tag = want game.label(m.body, name, {color = color, size = 17, height = 2.4}) end
    end
end
function Player.tick()
    local Go = opt("go")
    if game.tick() % 30 == 0 then tags() end
    for p, m in men do
        local f = m.f
        if not f or f.gone then
            m.f = nil
            Player.refresh(p)
        else
            -- A mode names its own place; until it does the fighter is where the traveller is.
            local name = Go and Go.place(p)
            if name and name ~= m.place then
                if f.place == m.place then f.place = name end
                m.place = name
            end
            local act = f.act
            if not f.dead and not f.stun and not m.locked and not f.locked then
                local aiming = next(f.cast_hold) ~= nil
                if act and (F.casting(f) or act.a.kind == 1) or not act and aiming then
                    set_aim(m)
                    local d = aim_dir(m)
                    if d then F.turn(f, d) end
                end
                if m.auto ~= 0 then auto(m, f) end
            end
        end
    end
end
return Player
