-- world: none
-- The Crypt: goblin catacombs of cold violet stone, torchlit and ragged.
local function set(...) local t = {} for _, k in {...} do t[k] = true end return t end
local GRAND = set("start", "chest", "mini_boss")
return {prefix = "cry_", base = -0.5, sconce = "cry_sconce", fires = 0.7,
    light = {time = 21, sun_strength = 0.9, sun_colour = "#b0a8c8", sky_colour = "#524a68", horizon_colour = "#3a3248", ambient = 1.5, fog_m = 90, exposure = 1.7, bloom = 0.35, warmth = 0.05, vignette = 0.3},
    glow = "#ff9038", lamp = "#fff0d6",
    rugs = {start = "cry_rug_s", chest = "cry_rug", boss = "cry_rug", mini_boss = "cry_rug_s"},
    wall = {{"cry_banner", share = 0.5, rooms = GRAND}, {"cry_chains", share = 0.4, rooms = set("trap", "ambush")}, {"cry_skulls", share = 0.35}, {"cry_banner2", share = 0.2}, {"cry_chains", share = 0.15}},
    big = {{"cry_tomb", w = 2, h = 2, share = 0.35}, {"cry_tomb_open", w = 2, h = 2, share = 0.2}, {"cry_pillar", w = 1, h = 1, share = 0.25}},
    edge = {{"cry_coffin", share = 0.09, high = true}, {"cry_pillar_b", share = 0.05, high = true}, {"cry_tomb", w = 2, share = 0.03}, {"candles", share = 0.14, rooms = set("rest", "start", "chest")}, {"candles", share = 0.04}, {"bone_pile", share = 0.05}},
    decals = {{"bone_pile", share = 0.03, rooms = set("trap")}, {"blood", share = 0.06, rooms = set("ambush", "chest")}, {"cry_rubble", share = 0.035}, {"bones_1", share = 0.025}, {"bones_2", share = 0.025}, {"cry_puddle", share = 0.03}},
    breakables = {"urn", "urn", "barrel", "crate"}}
