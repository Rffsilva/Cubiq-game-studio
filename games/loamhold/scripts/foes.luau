-- How foes strike: every blow is seen coming. A clip winds up, and only when
-- it lands does anything get hurt, if the one it was meant for is still there.
-- world: none
local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local npc = require("kit/npc")
local combat = require("combat")
local moves = require("moves")
local flair = require("flair")
local M = {}

-- The bow in the left hand, the sword in the right (assets/clay/tl_*).
local GRIP = { 180, -75, -180 }
function M.arm(id, what)
    if not id then
        return
    elseif what ~= "sword" then
        game.attach(id, "hand_l", "tl_" .. what, { offset = { x = 0.03, y = -0.02, z = 0 }, turn = { 180, -50, -180 } })
    else
        game.attach(id, "hand_r", "tl_" .. what, { offset = { x = 0.05, y = -0.01, z = 0 }, turn = GRIP })
    end
end

local function stunned(id)
    local s = combat.status(id)
    return s ~= nil and math.max(s.stun, s.fear) > game.time()
end
M.stunned = stunned

-- Play `clip` on a foe or a friend; `land` runs when its blow lands, unless it
-- was stunned or beaten first.
function M.blow(id, clip, seconds, delay, land)
    moves.foe(id, clip, seconds)
    game.after(delay, function()
        local e = game.entity(id)
        if e and not stunned(id) then
            land(e)
        end
    end)
end

-- Does what was struck at still stand within reach?
function M.still(e, prey, reach)
    local o = game.entity(prey)
    if not o or health.is_dead(prey) then
        return nil
    end
    local dx, dz = o.pos.x - e.pos.x, o.pos.z - e.pos.z
    return if dx * dx + dz * dz <= reach * reach and math.abs(o.pos.y - e.pos.y) < 2 then o else nil
end

---------------------------------------------------------------- bows

M.DRAW, M.SHOT = 0.92, 1.35 -- the "shoot" clip of a skeleton: when the arrow leaves, how long it is

-- Draw, let everyone see and hear it, and let go at where the prey is then.
function M.draw(id, prey, how)
    local e = game.entity(id)
    sound.at("bow_draw", e.pos, 0.35)
    game.after(0.3, function()
        if game.entity(id) and not stunned(id) then
            M.arm(id, "bonebow_drawn") -- an arrow on the string, its point alight
        end
    end)
    game.after(0.45, function()
        if game.entity(id) and not stunned(id) then
            game.flare("lh_glint", id, { part = "hand_l" })
        end
    end)
    game.after(M.DRAW, function()
        if game.entity(id) then
            M.arm(id, "bonebow")
        end
    end)
    M.blow(id, "shoot", M.SHOT, M.DRAW, function(now)
        local o = game.entity(prey)
        if not o or health.is_dead(prey) then
            return
        end
        local from = { x = now.pos.x, y = now.pos.y + 1.4, z = now.pos.z }
        local dx, dz = o.pos.x - from.x, o.pos.z - from.z
        local d = math.sqrt(dx * dx + dz * dz)
        local t = d / how.speed
        game.move(id, now.pos, math.deg(math.atan2(dz, dx)))
        game.shoot({
            from = from, dir = { x = dx, y = o.pos.y + 1 - from.y + 0.5 * how.gravity * t * t, z = dz }, speed = how.speed, gravity = how.gravity,
            owner = id, damage = how.damage, model = "p_arrow", effect = "hit", sound = "", life = 4,
        })
        sound.at(how.sound or "rattler_shot", from, 0.35)
    end)
end

---------------------------------------------------------------- those that walk by the kit

local next_blow = {} -- foe -> when it may strike again

local function busy(id)
    return (game.prop(id, "busy_until") or 0) > game.time()
end

-- Hold still for a blow (the kit's walkers leave a busy foe alone).
local function hold(id, seconds)
    game.set_prop(id, "busy_until", game.time() + seconds)
    game.stop(id)
end

local function turn_to(e, pos)
    game.move(e.id, e.pos, math.deg(math.atan2(pos.z - e.pos.z, pos.x - e.pos.x)))
end

local function rattler(id, now)
    local prey = npc.target(id)
    local o = prey and game.entity(prey)
    local e = game.entity(id)
    if not o or health.is_dead(prey) or kit.dist(o.pos, e.pos) > 13 or not game.can_see(id, prey) then
        return
    end
    next_blow[id] = now + 3 + game.random() * 0.6
    hold(id, 1.2)
    turn_to(e, o.pos)
    M.draw(id, prey, { speed = 20, gravity = 4, damage = game.prop(id, "damage") or 7 })
end

-- kind -> how far it reaches, when its blow lands, how long it stands for it, seconds between blows
local MELEE = {
    gloomling = { reach = 1.7, lands = 0.35, stands = 0.6, every = 1.5, clip = 0.6, sound = "slime_squish" },
    warden = { reach = 2.4, lands = 0.58, stands = 1, every = 1.9, clip = 1, play = "heave", sound = "whoosh", shake = 0.9 },
    -- (two that help a boss)
    scarecrow = { reach = 1.9, lands = 0.34, stands = 0.7, every = 1.5, clip = 0.95, sound = "whoosh" },
    treant = { reach = 2.3, lands = 0.36, stands = 0.9, every = 1.5, clip = 0.95, sound = "whoosh", shake = 0.5 },
}

local function melee(id, now, k)
    local e = game.entity(id)
    local best, prey = k.reach, nil
    for _, q in kit.players() do
        local dx, dz = q.pos.x - e.pos.x, q.pos.z - e.pos.z
        local d = math.sqrt(dx * dx + dz * dz)
        if d < best and math.abs(q.pos.y - e.pos.y) < 1.6 and not health.is_dead(q.id) and not game.prop(q.id, "hidden") then
            best, prey = d, q
        end
    end
    if not prey then
        return
    end
    next_blow[id] = now + k.every
    hold(id, k.stands)
    turn_to(e, prey.pos)
    sound.at(k.sound, e.pos, 0.3)
    M.blow(id, k.play or "attack", k.clip, k.lands, function(at)
        if M.still(at, prey.id, k.reach + 0.35) then
            game.damage(prey.id, game.prop(id, "damage") or 6, id)
            if k.shake then
                game.shake(prey.id, k.shake, 0.35)
            end
        end
    end)
end

game.every(0.1, function()
    local now = game.time()
    for kind, k in MELEE do
        for _, id in game.entities(kind) do
            -- (those of a boss fight still strike by touch, their reach is not 0)
            if now >= (next_blow[id] or 0) and game.prop(id, "reach") == 0 and not game.prop(id, "raid") and not busy(id) then
                melee(id, now, k)
            end
        end
    end
    for _, id in game.entities("rattler") do
        if now >= (next_blow[id] or 0) and not game.prop(id, "raid") and not busy(id) then
            rattler(id, now)
        end
    end
end)

game.every(30, function()
    for id in next_blow do
        if not game.entity(id) then
            next_blow[id] = nil
        end
    end
end)

---------------------------------------------------------------- struck, and beaten

local FALLS = { rattler = true, gloomling = true, warden = true }
local lying = 0

kit.on("damage", function(id, _, by, left)
    if by and left > 0 and not kit.is_player(id) then
        moves.flinch(id)
    end
end)

kit.on("death", function(id)
    local e = game.entity(id)
    if not e or not FALLS[e.kind] or lying >= 16 then
        return
    end
    local body = game.spawn({ kind = "corpse", pos = e.pos, yaw = e.yaw, rig = e.rig, scale = e.scale })
    if not body then
        return
    end
    lying += 1
    if e.kind == "rattler" then
        M.arm(body, "bonebow")
    end
    pcall(game.play, body, "die")
    game.after(2.4, function()
        lying -= 1
        if game.entity(body) then
            flair.effect("poof", e.pos)
            game.remove(body)
        end
    end)
end)

return M
