-- The self test of this part (test.py puts it into a copy of the game; never shipped): "b1 clips", "b1 fight", "b1 line RACE", "b1 clear".
local DB, F, Foes, Look, Boss = require("db"), require("fight"), require("foes"), require("look"), require("boss")
local UNITS = {
    goblin = {"grunt", "champion", "elite", "goblin_warlord", "goblin_hexmaster", "goblin_bomb_king", "goblin_fenwick", "goblin_mazka", "goblin_snaggle", "goblin_gutrot", "goblin_skrabba", "hex_acolyte", "bomb_larva", "piglet", "skrabba_hand", "ritual_fire", "offering_cart", "gold_plate"},
    skeleton = {"grunt", "champion", "elite", "skeleton_bone_king", "skeleton_lich", "skeleton_grave_knight", "skeleton_choir", "skeleton_knell", "skeleton_marrow", "skeleton_cartographer", "skeleton_morwen", "lich_thrall", "open_grave"},
    orc = {"grunt", "champion", "elite", "orc_warchief", "orc_bonecaller", "orc_siegebreaker", "orc_brakka", "orc_urzha", "orc_gorrek", "orc_twin", "orc_hakka", "orc_gorthak", "orc_guard", "orc_escort", "orc_shieldbearer", "orc_pikeman", "orc_standard", "orc_wolfrider", "orc_catapult", "spirit_totem", "war_drum"},
}
local function say(s) game.log("B1 " .. s) end
local C = {x = 200, y = 0, z = 1500}
local function actions(f)
    local out, seen = {}, {}
    local function add(a) a = DB.ref(a) if type(a) == "table" and a.id and a.startup and not seen[a.id] then seen[a.id] = true table.insert(out, a) end end
    for _, w in {f.weapon or false, DB.ref(f.foes.unit.unarmed_weapon) or false} do if w then for _, k in {"light_attack", "medium_attack", "heavy_attack", "unique"} do add(w[k]) end end end
    for _, l in {f.specials or {}, f.supers or {}, f.foes.unit.specials or {}} do for _, a in l do add(a) end end
    for _, p in f.foes.unit.phases or {} do add(DB.ref(p).action) end
    add(f.foes.unit.rise_action)
    return out
end
-- One unit every two ticks: a tick has 50 ms for everybody.
local wait = 0
local function clips(race)
    local list = {}
    for _, u in UNITS[race] do table.insert(list, {unit = u}) end
    table.insert(list, {unit = "grunt", archer = true})
    for _, r in Foes.roster(race) do table.insert(list, {unit = "fighter", fighter = r}) end
    for _, o in list do
        wait += 0.1
        game.after(wait, function()
        local ok, f = pcall(Foes.spawn, {race = race, unit = o.unit, archer = o.archer, fighter = o.fighter, level = 20, pos = C, place = "b1", loot = false})
        if not ok then say("ERROR " .. o.unit .. ": " .. tostring(f)) return end
        local e = Look.of(f.id)
        local words = {}
        for _, a in actions(f) do
            local c = e.mod.clip(f, a)
            local there = c and (e.clips[c] or e.clips[c .. "_w"])
            table.insert(words, a.id .. "=" .. tostring(c) .. (c and not there and " MISSING" or ""))
        end
        say(race .. " " .. (o.fighter or o.unit) .. " -> " .. tostring(e.rig) .. " x" .. tostring(e.scale) .. ": " .. table.concat(words, " "))
        Foes.clear("b1")
        end)
    end
end
-- What a boss holds follows the fight: the axe thrown and caught again, the shield gone for good.
local function fight()
    for i, t in {{"orc", "orc_warchief", "bosses/warchief/hurl_the_axe"}, {"skeleton", "skeleton_grave_knight", "bosses/grave_knight/shield_toss"}} do game.after(i / 5, function()
        local c = {x = 200 + i * 40, y = 0, z = 1500}
        local f = Foes.boss{race = t[1], unit = t[2], level = 10, pos = c, place = "b1" .. i, loot = false, arena = {pos = c, radius = 13}}
        local rigs, last = {}, nil
        if i == 2 then f.boss_phase = 1 end
        F.start(f, DB.get(t[3]), {dir = {x = 1, y = 0, z = 0}, free = true, force = true})
        for k = 1, 90 do game.after(k / 10, function()
            local e = Look.of(f.id)
            if e and e.rig ~= last then last = e.rig table.insert(rigs, string.format("%.1f %s x%s", k / 10, last, tostring(e.scale))) end
            if k == 90 then say("fight " .. table.concat(rigs, ", ")) Foes.clear("b1" .. i) end
        end) end
    end) end
end
local standing = {}
local function clear() for _, id in standing do Look.forget(id) game.remove(id) end standing = {} end
local function line(race)
    wait = 0
    local rows = {{}, {}, {}, {}}
    for _, u in UNITS[race] do
        local d = DB.by_id("units", u)
        local soldier = u == "grunt" or u == "champion" or u == "elite"
        local s = d.size_percent or 100
        table.insert(soldier and rows[1] or s >= 280 and rows[4] or d.category == 2 and rows[3] or rows[2], {u, s})
    end
    table.insert(rows[1], 2, {"grunt_bow", 85})
    for _, r in Foes.roster(race) do table.insert(rows[1], {string.match(r, "[^/]+$"), 110}) end
    local big = race == "goblin" and 0.8 or race == "orc" and 1.1 or 1
    for i, row in rows do
        local w = 0
        for _, u in row do u[3] = (0.7 + u[2] / 100 * 1.25) * big w += u[3] end
        local x = -w / 2
        for _, u in row do
            local at = {x = C.x - x - u[3] / 2, y = 0, z = C.z + ({0, 3, 7, 12.5})[i]}
            wait += 0.1
            game.after(wait, function()
                local id = game.spawn{kind = "foe", name = "", pos = at, yaw = -55}
                table.insert(standing, id)
                Look.foe(id, race, u[1], 0, 1)
            end)
            x += u[3]
        end
    end
end
game.on("chat", function(p, text)
    local w = string.split(text, " ")
    if w[1] ~= "b1" then return end
    if w[2] == "clips" then for _, r in {"goblin", "skeleton", "orc"} do clips(r) end game.after(wait + 0.1, function() say("done") end) elseif w[2] == "fight" then fight() elseif w[2] == "clear" then clear() else line(w[3]) end
    return true
end)
return {}
