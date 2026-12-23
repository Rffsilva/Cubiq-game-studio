-- world: none
-- Dragonkin: soldiers in three scales, four Race Fighters, eight bosses with wings that beat, their eggs, rods and crystals.
local T = require("look_troll")
T.beasts("dragonkin", {
    hides = {"", "ember", "frost"}, words = T.WORDS,
    clip = {
        dragonstorm = "call", dragonstorm_rising = "takeoff", take_flight = "takeoff", wyrmfall = "land", fire_breath = "breath", fire_cross = "call", tail_sweep = "tail", wing_gust = "buffet",
        clutch = "call", drake_roar = "roar", ember_breath = "breath", ember_floor = "stomp", inferno = "roar", wing_buffet = "buffet",
        deep_winter = "roar", winter_roar = "roar", frost_beam = "breath", frost_breath = "breath", frost_crystals = "stomp", ice_shards = "throw", raise_crystals = "call", raise_more_crystals = "call",
        gale_cry = "buffet", skaldrake_heavy = "leap", ember_spit = "breath", brood_call = "call", scale_hex = "cast", ossuun_heavy = "cast_big", glacial_stomp = "stomp", vael_heavy = "slam", rime_shard = "throw",
        dawn_breath = "breath", skyfall_ring = "ring", aurelion_heavy = "slam", wyrmling_nip = "swing_1",
    },
})
return {}
