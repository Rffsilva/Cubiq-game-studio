-- world: none
-- Goblins: soldiers, four Race Fighters, seven bosses and the things of their fights. Also what goblins, skeletons
-- and orcs share: their models are made at their true size and hold their own weapons, so `kin` only picks rig and clip.
local Look = require("look")
-- Skills, Enders and Uniques of the Race Fighters, by a word in their names; the first that fits.
local WORDS = {{"spin", "spin"}, {"whirl", "spin"}, {"storm_lotus", "spin"}, {"harvest", "spin"}, {"lotus", "spin"}, {"crescent", "spin"}, {"flurry", "spin"},
    {"rush", "charge"}, {"charge", "charge"}, {"raging", "charge"}, {"lunge", "charge"}, {"stampede", "charge"}, {"crusade", "charge"}, {"drop", "leap"}, {"vault", "leap"}, {"descent", "leap"}, {"assault", "leap"},
    {"roar", "roar"}, {"unyielding", "roar"}, {"unbreakable", "roar"}, {"avatar", "roar"}, {"champion", "roar"}, {"rampage", "roar"}, {"frenzy", "roar"}, {"titan_of", "roar"}, {"imperator", "roar"}, {"decree", "roar"},
    {"slam", "slam"}, {"quake", "slam"}, {"render", "slam"}, {"crush", "slam"}, {"hammer", "slam"}, {"smite", "swing_3"}, {"cleave", "swing_3"}, {"headsman", "swing_3"}, {"reaver", "swing_2"}, {"hook", "swing_2"}, {"strike", "swing_2"},
    {"net_", "throw"}, {"kick", "throw"}, {"caltrop", "throw"}, {"javelin", "throw"}, {"spears", "throw"}, {"wire", "throw"}, {"knife", "throw"}, {"sash", "swing_1"}, {"shove", "swing_1"}, {"impale", "swing_1"}, {"nova", "cast_big"}, {"_volley", "cast_big"}, {"ender_shot", "cast_big"}, {"_ender", "swing_3"}, {"_unique", "swing_3"}}
local BLOW = {light = "swing_1", medium = "swing_2", heavy = "swing_3"}
-- o.clip: action id -> clip; o.swap: unit -> {test(f), the rig it changes to}, for bosses that lose what they hold
local function kin(race, o)
    local F
    local function body(f)
        local s, e = o.swap and o.swap[f.unit], Look.of(f.id)
        if not s or not e then return end
        local want = s[1](f) and s[2] or f.unit
        if e.rig ~= want then Look.rig(f.id, want) end
    end
    local function clip(f, a)
        local e = Look.of(f.id)
        if not e then return nil end
        if not a.projectile then body(f) end    -- what is about to be thrown is still in the hand
        local c = o.clip[a.id]
        if c then return c end
        if string.find(e.rig, "_bow", 1, true) or string.find(e.rig, "longshot", 1, true) then return "shoot" end
        c = BLOW[string.match(a.id, "_(%a+)$")]
        if c then return c end
        for _, w in WORDS do if string.find(a.id, w[1], 1, true) then return w[2] end end
        return a.super_cost > 0 and "cast_big" or a.is_special and "cast" or nil
    end
    Look.race(race, {
        -- roar and rise are whole clips: a roar's blow is 0.8 s in, getting up starts at once.
        own_weapon = true, clip = clip, hits = {roar = 0.8, rise = 99, block = 0.1},
        dress = function(id, unit, variant)
            if not F then
                F = require("fight")
                if o.swap then F.on("finish", body) end
            end
            local own = string.sub(unit, 1, #race + 1) == race .. "_" and unit or race .. "_" .. unit
            local bow
            if unit == "grunt" then
                local f = F.of(id)
                bow = f and f.weapon and f.weapon.archer
            end
            if not Look.rig(id, bow and own .. "_bow" or own, own, unit) then return nil end
            return type(variant) ~= "string" and 1 or nil     -- a townsman comes with a size of their own
        end,
    })
end
kin("goblin", {clip = {
    skull_crusher = "swing_3", warlords_charge = "charge", war_drum = "drum", bloodied_roar = "roar",
    hex_bolt = "cast", curse_bolt = "cast", curse_circle = "cast_big", call_acolytes = "cast_big", frenzied_hex = "roar",
    bomb_lob = "throw", bomb_line = "throw", bomb_line_2 = "throw", bomb_line_3 = "throw", chain_blast = "spin", light_the_fuse = "roar",
    gear_lob = "throw", net_shot = "throw", wind_up = "drum", ember_bolt = "cast", flame_ring = "cast_big", fire_fury = "roar", mazka_heavy = "cast",
    mud_spit = "throw", squeal = "roar", snaggle_heavy = "leap", gravy_splash = "throw", bellow = "roar", bellow_move = "roar", mud_glob = "throw", skrabba_heavy = "slam",
}})
return {kin = kin}
