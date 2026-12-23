-- world: none
-- Orcs: soldiers, four Race Fighters, eight bosses with their guards, Gor'Thak's army and the things of their fights.
local G = require("look_goblin")
G.kin("orc", {
    clip = {
        blood_moon = "slam", blood_moon_2 = "swing_3", blood_moon_3 = "slam", blood_roar = "roar", war_cry = "roar", hurl_the_axe = "throw", savage_leap = "leap", whirling_axes = "spin",
        bone_volley = "throw", ghost_wail = "roar", ghost_walk = "roar", call_the_fallen = "cast_big", raise_the_fallen = "cast_big", raise_totems = "cast_big", raise_totems_again = "cast_big", bloodmoon_rite = "cast_big", totem_bolt = "cast",
        ram_charge = "charge", gate_charge = "charge", siege_gate = "block", breaching_slam = "slam", battle_horn = "roar", break_the_line = "roar",
        rally_cry = "roar", standard_stomp = "slam", drum_beat = "drum", skull_bolt = "cast", bladestorm = "spin", axe_toss = "throw", bloodfire = "cast", maw_roar = "roar",
    },
    swap = {orc_warchief = {function(f) return string.find(f.weapon.id, "fists", 1, true) ~= nil end, "orc_warchief_2"}},   -- bare hands until the axe is back
})
return {}
