-- world: none
-- The Dragon's Roost: pale stone laid with gold above a sea of cloud, teal banners, nests and the hoard.
local function set(...) local t = {} for _, k in {...} do t[k] = true end return t end
local GRAND = set("start", "chest", "mini_boss")
return {prefix = "dra_", base = -7.25, under = "dg_dra_cliff_b", cliff = true, sconce = "dra_sconce", fires = 0.7,
    light = {time = 9, sun_strength = 1.25, sun_colour = "#fff0d0", sky_colour = "#8fb0c8", horizon_colour = "#d8e4e8", ambient = 0.45, fog_m = 160, exposure = 0.8, bloom = 0.25, warmth = 0.02, vignette = 0.15},
    glow = "#ffc060", lamp = "#fff4dc",
    rugs = {start = "dra_rug_s", chest = "dra_rug", boss = "dra_rug", mini_boss = "dra_rug_s"},
    wall = {{"dra_banner", share = 0.5, rooms = GRAND}, {"dra_relief", share = 0.3}, {"dra_banner2", share = 0.22}},
    big = {{"dra_skull", w = 2, h = 3, share = 0.2}, {"dra_gold_1", w = 2, h = 2, share = 0.3}, {"dra_nest", w = 2, h = 2, share = 0.25}, {"dra_pillar", w = 1, h = 1, share = 0.25}},
    edge = {{"dra_gold_2", share = 0.12, rooms = set("chest", "mini_boss")}, {"dra_gold_2", share = 0.04}, {"dra_pillar_b", share = 0.05, high = true}, {"dra_nest", w = 2, share = 0.02}, {"candles", share = 0.12, rooms = set("rest")}, {"bone_pile", share = 0.03}},
    decals = {{"bone_pile", share = 0.03, rooms = set("trap")}, {"blood", share = 0.04, rooms = set("ambush", "chest")}, {"dra_puddle", share = 0.03}, {"dra_rubble", share = 0.035}, {"bones_1", share = 0.035}, {"bones_2", share = 0.03}},
    breakables = {"urn", "urn", "crate"}}
