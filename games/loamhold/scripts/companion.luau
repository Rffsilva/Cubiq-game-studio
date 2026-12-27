-- A tamed wolf, and whatever a class skill calls: it follows its owner and
-- fights what threatens them. Props: owner, damage (9), every (0.9 s),
-- range (1.9; further than 3 it shoots `shot`, with effect `fx`), ends (the
-- game time it leaves), summoned (it also works on the practice dummies).
-- world: none
local sound = require("sound")
local kit = require("kit/core")
local moves = require("moves")
local Wolf = {}

local FOES = { gloomling = true, rattler = true, puffcap = true, warden = true }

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
    local prey
    for _, id in game.near(o.pos, if self.summoned then 16 else 12) do
        local f = game.entity(id)
        if f and (FOES[f.kind] or (self.summoned and f.kind == "dummy")) then
            prey = f
            break
        end
    end
    if prey then
        if kit.dist(prey.pos, e.pos) < self.range and (not self.shot or game.can_see(self.id, prey.id)) then
            local dx, dz = prey.pos.x - e.pos.x, prey.pos.z - e.pos.z
            game.stop(self.id)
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
        else
            pcall(game.follow, self.id, prey.id, 1, { run = true })
        end
        self.hunting = true
    elseif kit.dist(o.pos, e.pos) > 28 then
        game.move(self.id, { x = o.pos.x, y = o.pos.y + 0.1, z = o.pos.z })
        self.hunting = true
    elseif self.hunting or not game.walking(self.id) then
        self.hunting = false
        if kit.dist(o.pos, e.pos) > 3.5 then
            pcall(game.follow, self.id, owner, 2.2, { run = true })
        end
    end
end

function Wolf.init(self)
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
    game.cancel(self.timer)
end

return Wolf
