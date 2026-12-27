-- A tamed wolf, and whatever a class skill calls: it follows its owner and
-- fights what threatens them. Props: owner, damage (9), every (0.9 s),
-- range (1.9; further than 3 it shoots `shot`, with effect `fx`), ends (the
-- game time it leaves), summoned (it goes for what its owner strikes first,
-- and also works on the practice dummies).
-- world: none
local sound = require("sound")
local kit = require("kit/core")
local moves = require("moves")
local health = require("kit/health")
local combat = require("combat")
local walk = require("walk")
local Wolf = {}

local FOES = combat.FOES -- all that a player can fight, so a new foe is never forgotten here
local WIDE = { boss = 2.4, treant = 1.2, nest = 0.9, bramble_root = 0.6 } -- from their middle to their skin

local function wanted(id)
    local f = id and game.entity(id)
    if f and not game.hidden(id) and health.get(id) ~= 0 then
        return f
    end
    return nil
end

-- What the owner fights, or else the nearest foe.
local function find_prey(self, owner, o)
    local reach = if self.summoned then 20 else 12
    if self.summoned then
        local m = combat.of(owner)
        local f = m.target and game.time() - m.seen < 8 and wanted(m.target)
        if f and (FOES[f.kind] or f.kind == "animal") and kit.dist(f.pos, o.pos) < 28 then
            return f
        end
    end
    local dummy
    for _, id in game.near(o.pos, reach) do
        local f = wanted(id)
        if f and FOES[f.kind] then
            if f.kind ~= "dummy" then
                return f
            end
            dummy = dummy or f
        end
    end
    return if self.summoned then dummy else nil
end

-- No short way there on foot (a ditch, a wall, water): it climbs out of the ground beside its prey.
local function stuck(self, e, prey, far)
    if not self.summoned then
        return false
    end
    if self.near_id ~= prey.id or far < (self.near or 1e9) - 0.4 then
        self.near_id, self.near, self.near_at = prey.id, far, game.time()
        return false
    end
    if game.time() - self.near_at < 1.6 then
        return false
    end
    self.near_id = nil
    local wide = (WIDE[prey.kind] or 0) + 1.3
    for k = 0, 7 do
        local a = k * math.pi / 4
        local spot = combat.beyond(prey.pos, { x = math.cos(a), y = 0, z = math.sin(a) }, wide)
        if spot and kit.dist(spot, prey.pos) >= wide - 0.6 then
            game.effect("poof", e.pos)
            halt(self)
            game.move(self.id, spot)
            game.effect("poof", spot)
            return true
        end
    end
    return false
end

local function halt(self)
    walk.halt(self.walker)
    if self.after then
        game.stop(self.id)
        self.after = nil
    end
end

-- Over open land by walk.luau, which climbs whole blocks (the engine's own
-- walkers go a long way round a step of one); in caves by the engine.
local function go(self, e, to, near)
    local from_y = walk.height(math.floor(e.pos.x), math.floor(e.pos.z))
    local to_y = walk.height(math.floor(to.pos.x), math.floor(to.pos.z))
    if from_y and to_y and math.abs(from_y - e.pos.y) < 1.5 and math.abs(to_y - to.pos.y) < 4 then
        if self.after then
            game.stop(self.id)
            self.after = nil
        end
        walk.go(self.walker, e, to.pos, near, 6.2, 1300)
    elseif self.after ~= to.id or not game.walking(self.id) then
        walk.halt(self.walker)
        self.after = to.id -- (asked again each time, it would never get going)
        pcall(game.follow, self.id, to.id, near, { run = true, later = true })
    end
end

local function think(self)
    local e = game.entity(self.id)
    local owner = game.prop(self.id, "owner")
    local o = owner and game.entity(owner)
    if not e or not o or o.props.above then -- (above their town: wait here)
        return
    end
    if self.ends and game.time() > self.ends then
        game.effect("poof", e.pos)
        game.remove(self.id)
        return
    end
    local prey = find_prey(self, owner, o)
    if prey then
        local far = kit.dist(prey.pos, e.pos) - (WIDE[prey.kind] or 0)
        if far < self.range and (not self.shot or game.can_see(self.id, prey.id)) then
            local dx, dz = prey.pos.x - e.pos.x, prey.pos.z - e.pos.z
            halt(self)
            game.move(self.id, e.pos, math.deg(math.atan2(dz, dx)))
            moves.foe(self.id, if self.shot and e.rig == "skeleton" then "shoot" else "attack")
            if self.shot then
                local from = { x = e.pos.x, y = e.pos.y + 0.9, z = e.pos.z }
                game.shoot({ from = from, dir = { x = dx, y = prey.pos.y + 0.8 - from.y, z = dz }, speed = 22, owner = self.id, damage = 0, radius = 0.35, model = self.shot, effect = self.fx, sound = "" })
            end
            if game.random() < 0.3 then
                sound.at(if self.shot then "impish" elseif e.rig == "skeleton" then "rattler_voice" else "wolf_growl", e.pos, 0.2)
            end
            local id, harm = prey.id, self.damage
            game.after(0.25, function() -- when the bite or the bolt gets there
                if game.entity(id) then
                    game.damage(id, harm, owner)
                end
            end)
        elseif not stuck(self, e, prey, far) then
            go(self, e, prey, math.min(self.range * 0.7, 1.3) + (WIDE[prey.kind] or 0))
        end
        self.hunting = true
    elseif kit.dist(o.pos, e.pos) > 28 then
        halt(self)
        game.move(self.id, { x = o.pos.x, y = o.pos.y + 0.1, z = o.pos.z })
        self.hunting = true
    else
        self.near_id = nil
        if kit.dist(o.pos, e.pos) > 3.5 then
            go(self, e, o, 2.2)
        elseif self.hunting then
            halt(self)
        end
        self.hunting = false
    end
end

function Wolf.init(self)
    self.walker = { id = self.id }
    self.damage = kit.prop(self.id, "damage", 9)
    self.range = kit.prop(self.id, "range", 1.9)
    self.shot = game.prop(self.id, "shot")
    self.fx = kit.prop(self.id, "fx", "sparks")
    self.ends = game.prop(self.id, "ends")
    self.summoned = game.prop(self.id, "summoned")
    self.timer = game.every(kit.prop(self.id, "every", 0.9), function()
        think(self)
    end)
end

function Wolf.removed(self)
    walk.halt(self.walker)
    game.cancel(self.timer)
end

return Wolf
