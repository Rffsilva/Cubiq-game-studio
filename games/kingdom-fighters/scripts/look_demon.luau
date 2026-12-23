-- world: none
-- Demons: soldiers, four Race Fighters, eight bosses, the anvils and ash doubles of their fights.
local T = require("look_troll")
T.beasts("demon", {
    hides = {""}, words = T.WORDS,
    clip = {
        anvil_fireball = "cast", fire_wave = "throw", forge_anvils = "stomp", lava_flood = "stomp", lava_tiles = "stomp", molten_slam = "slam", molten_vent = "slam", summon_imps = "call", unbound = "roar", unbound_vent = "slam",
        chain_lash = "lash", twin_chains = "lash", twin_chains_second = "lash", hellfire_slam = "slam", wardens_whistle = "call", executioners_verdict = "stomp", verdict_for_all = "stomp", unchain_the_pit = "roar",
        ash_bolt = "cast", cinder_ring = "ring", call_the_cinders = "call", ash_doubles = "call", ashfall = "cast_big", ashen_ascension = "roar", vexara_light = "cast", vexara_medium = "ring", vexara_heavy = "cast_big",
        axel_medium = "spin", sparks = "stomp", slag_lob = "lob", brimstone_heavy = "cast_big", magma_lob = "lob", pyre_ring = "ring",
        cinderwick_heavy = "lunge", brand = "throw", interest = "ring", sentence = "cast", contempt = "stomp", zul_heavy = "slam", crown_fire = "cast_big",
    },
})
return {}
