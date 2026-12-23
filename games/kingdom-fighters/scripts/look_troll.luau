-- world: none
-- Trolls: soldiers in four hides, four Race Fighters, eight bosses. Also what trolls, demons and dragonkin share:
-- their models are made at their true size and hold their own weapons, so `beasts` only picks the rig and the clip.
local Look = require("look")
local F
-- o.hides: the soldiers' looks by variant ("" is the plain one); o.clip: action id -> clip; o.words: {word in the id, clip}
local function beasts(race, o)
    local function clip(f, a)
        local c = o.clip[a.id]
        if c then return c end
        if a.is_special or a.super_cost > 0 then
            for _, w in o.words or {} do if string.find(a.id, w[1], 1, true) then return w[2] end end
        elseif a.projectile or f.weapon and f.weapon.ranged and not f.weapon.melee then
            return Look.has(f.id, "shoot_w") and "shoot" or string.find(a.id, "kniv", 1, true) and "throw" or "cast"
        end
        local tail = string.match(a.id, "_(%a+)$")
        return tail == "light" and "swing_1" or tail == "medium" and "swing_2" or tail == "heavy" and "swing_3" or nil
    end
    Look.race(race, {
        own_weapon = true, whole = true, clip = clip, hits = {leap = 0.55, spin = 0.5},
        dress = function(id, unit, variant)
            local name = string.sub(unit, 1, #race + 1) == race .. "_" and unit or race .. "_" .. unit
            local hide = type(variant) == "string" and variant or o.hides[(tonumber(variant) or 0) // 2 % #o.hides + 1]       -- odd grunts are archers (foes)
            if unit == "grunt" then
                F = F or require("fight")
                local f = F.of(id)
                if f and f.weapon and f.weapon.archer then name = name .. "_bow" hide = "" end
            end
            return Look.rig(id, hide ~= "" and name .. "_" .. hide or name, name, unit) and 1 or nil
        end,
    })
end
-- Skills of the Race Fighters, by a word in their names.
local WORDS = {{"spin", "spin"}, {"whirl", "spin"}, {"cyclone", "spin"}, {"charge", "leap"}, {"drop", "leap"}, {"leap", "leap"}, {"slam", "slam"}, {"quake", "slam"},
    {"cracker", "swing_3"}, {"fist", "swing_3"}, {"cleave", "swing_3"}, {"shove", "swing_1"}, {"throw", "throw"}, {"roar", "roar"}, {"cry", "roar"}, {"volley", "shoot"}, {"arrow", "shoot"}, {"shot", "shoot"}}
beasts("troll", {
    hides = {"", "bog", "frost", "mountain"}, words = WORDS,
    clip = {
        mogrash_avalanche = "slam", boulder_throw = "throw", call_of_the_deep = "call", ground_pound = "slam", rockfall = "stomp",
        bog_flood = "stomp", bog_spit = "breath", mire_pound = "slam", rot_frenzy = "roar", rot_frenzy_walk = "roar", submerge = "leap", swamp_call = "call",
        frost_pound = "slam", glacier_call = "call", ice_boulder = "throw", ice_spikes = "stomp", whiteout = "roar", whiteout_shatter = "slam",
        root_slam = "slam", spore_puff = "breath", rock_hurl = "throw", shoulder_charge = "charge", grease_slop = "lob", stir_the_pot = "spin",
        cavern_roar = "roar", rubble_spit = "breath", mountain_slam = "slam", rubble_breath = "breath",
    },
})
return {beasts = beasts, WORDS = WORDS}
