-- world: none
-- Skeletons: soldiers, four Race Fighters, eight bosses, the graves and skulls of their fights.
local G = require("look_goblin")
G.kin("skeleton", {
    clip = {
        rise_again = "rise", grave_slam = "slam", bone_toss = "throw", bone_roar = "roar", bone_spires = "slam",
        soul_orb = "cast", soul_bolt = "cast", grave_circle = "cast_big", raise_thralls = "cast_big", soul_storm = "cast_big",
        shield_wall = "block", shield_bash = "swing_1", shield_toss = "throw", grave_charge = "charge", dread_rend = "swing_2",
        choir_heavy = "roar", dirge = "cast_big", high_note = "cast", toll = "slam", grave_clod = "throw",
        marrow_heavy = "leap", marrow_lunge = "charge", flourish = "spin", ink_blot = "cast", legend_sweep = "cast_big", grave_wail = "roar",
    },
    swap = {skeleton_grave_knight = {function(f) return (f.boss_phase or 0) > 0 end, "skeleton_grave_knight_2"}},   -- the shield flies off with the first phase
})
return {}
