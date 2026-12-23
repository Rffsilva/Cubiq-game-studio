-- world: none
-- The Graveyard: a mossy yard behind an iron fence, graves, lanterns and moonlight.
local function set(...) local t = {} for _, k in {...} do t[k] = true end return t end
return {prefix = "grv_", base = -0.5, fence = true, sconce = "grv_sconce", fires = 0.45,
    light = {time = 22, sun_strength = 1.7, sun_colour = "#c4cce0", sky_colour = "#2c4656", horizon_colour = "#3c5660", ambient = 1.1, fog_m = 110, exposure = 1.7, bloom = 0.3, warmth = -0.03, vignette = 0.25},
    glow = "#b0e870", lamp = "#d8ecff",
    rugs = {chest = "grv_rug", boss = "grv_rug", mini_boss = "grv_rug_s"},
    wall = {{"grv_vines", share = 0.4}, {"grv_banner", share = 0.12}},
    big = {{"grv_tree", w = 1, h = 1, share = 0.4}, {"grv_angel", w = 1, h = 1, share = 0.3}, {"grv_open", w = 2, h = 2, share = 0.2}},
    edge = {{"grv_grave_1", share = 0.2}, {"grv_grave_2", share = 0.15}, {"grv_grave_3", share = 0.15}, {"grv_angel", share = 0.02, high = true}, {"candles", share = 0.15, rooms = set("rest")}, {"grv_lantern", share = 0.03, high = true}, {"grv_shrooms", share = 0.05}},
    decals = {{"bone_pile", share = 0.03, rooms = set("trap")}, {"blood", share = 0.05, rooms = set("ambush")}, {"grv_flowers", share = 0.18, rooms = set("rest", "start")}, {"grv_flowers", share = 0.04}, {"grv_shrooms", share = 0.03}, {"bones_1", share = 0.025}, {"bones_2", share = 0.02}, {"grv_puddle", share = 0.025}, {"grv_rubble", share = 0.02}},
    breakables = {"urn", "urn", "crate"}}
