-- world: none
-- The Warcamp: an orc camp behind sharpened stakes, packed earth, red banners, tents and bonfires.
local function set(...) local t = {} for _, k in {...} do t[k] = true end return t end
local GRAND = set("start", "chest", "mini_boss")
return {prefix = "war_", base = -0.5, sconce = "war_sconce", fires = 0.6,
    light = {time = 17.2, sun_strength = 1.6, sun_colour = "#ffb070", sky_colour = "#8a6070", horizon_colour = "#d08858", ambient = 0.8, fog_m = 120, exposure = 1.5, bloom = 0.25, warmth = 0.18, vignette = 0.2},
    glow = "#ff8a38", lamp = "#ffe0b8",
    rugs = {start = "war_rug_s", chest = "war_rug", boss = "war_rug", mini_boss = "war_rug_s"},
    wall = {{"war_banner", share = 0.55, rooms = GRAND}, {"war_shield", share = 0.3}, {"war_banner2", share = 0.25}},
    big = {{"war_tent", w = 3, h = 3, share = 0.45}, {"war_bonfire", w = 2, h = 2, share = 0.25}, {"war_logs", w = 2, h = 1, share = 0.3}},
    edge = {{"war_rack", w = 2, share = 0.07}, {"war_drum", share = 0.05}, {"war_skull", share = 0.06, high = true}, {"war_logs", w = 2, share = 0.04}, {"candles", share = 0.1, rooms = set("rest")}, {"bone_pile", share = 0.03}},
    decals = {{"bone_pile", share = 0.03, rooms = set("trap")}, {"blood", share = 0.05, rooms = set("ambush", "chest", "combat")}, {"bones_1", share = 0.03}, {"bones_2", share = 0.02}, {"war_rubble", share = 0.035}, {"war_puddle", share = 0.04}},
    breakables = {"barrel", "crate", "crate", "barrel", "urn"}}
