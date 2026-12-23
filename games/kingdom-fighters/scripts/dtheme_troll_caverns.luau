-- world: none
-- The Troll Caverns: wet grey stone over a dark lake, moss, giant mushrooms and glowing crystal.
local function set(...) local t = {} for _, k in {...} do t[k] = true end return t end
return {prefix = "trl_", base = -0.625, sconce = "trl_sconce", fires = 0.55,
    light = {time = 21, sun_strength = 1, sun_colour = "#a0d0cc", sky_colour = "#2c5058", horizon_colour = "#244048", ambient = 1.25, fog_m = 80, exposure = 1.7, bloom = 0.4, warmth = -0.1, vignette = 0.3},
    glow = "#70f0c8", lamp = "#e0fff0",
    rugs = {start = "trl_rug_s", chest = "trl_rug", boss = "trl_rug"},
    wall = {{"trl_vines", share = 0.5}, {"trl_banner", share = 0.12}},
    big = {{"trl_shroom_1", w = 1, h = 1, share = 0.35}, {"trl_stalag_1", w = 1, h = 1, share = 0.25}, {"trl_crystal_v", w = 1, h = 1, share = 0.15}, {"trl_cauldron", w = 2, h = 2, share = 0.2}},
    edge = {{"trl_stalag_1", share = 0.06, high = true}, {"trl_stalag_2", share = 0.09}, {"trl_stalag_3", share = 0.09}, {"trl_shroom_2", share = 0.08}, {"trl_crystal", share = 0.04}, {"trl_crystal_v", share = 0.025}, {"bone_pile", share = 0.03}},
    decals = {{"bone_pile", share = 0.03, rooms = set("trap")}, {"trl_shrooms", share = 0.14, rooms = set("rest", "start")}, {"trl_shrooms", share = 0.03}, {"trl_puddle", share = 0.06}, {"trl_rubble", share = 0.05}, {"bones_1", share = 0.025}, {"bones_2", share = 0.02}},
    breakables = {"urn", "barrel", "crate"}}
