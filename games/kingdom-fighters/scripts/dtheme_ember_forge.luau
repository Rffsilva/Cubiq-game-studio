-- world: none
-- The Ember Forge: black iron halls over a lake of lava, furnaces, chains and molten metal.
local function set(...) local t = {} for _, k in {...} do t[k] = true end return t end
local GRAND = set("start", "chest", "mini_boss")
return {prefix = "emb_", base = -1.5, under = "dg_emb_basalt_a", sconce = "emb_sconce", fires = 0.8, turn_floor = false,
    light = {time = 21, sun_strength = 0.9, sun_colour = "#ffa888", sky_colour = "#74443a", horizon_colour = "#7a3a28", ambient = 1.4, fog_m = 100, exposure = 1.5, bloom = 0.45, warmth = 0.15, vignette = 0.3},
    glow = "#c85a24", lamp = "#ffe6c8",
    rugs = {start = "emb_rug_s", chest = "emb_rug", boss = "emb_rug"},
    wall = {{"emb_banner", share = 0.45, rooms = GRAND}, {"emb_chains", share = 0.35}, {"emb_gear", share = 0.25}, {"emb_banner", share = 0.08}},
    big = {{"emb_furnace", w = 3, h = 2, share = 0.45}, {"emb_crucible", w = 2, h = 2, share = 0.35}},
    edge = {{"emb_anvil", w = 2, share = 0.07}, {"emb_crucible", w = 2, share = 0.03}, {"emb_ingots", w = 2, share = 0.05}, {"candles", share = 0.1, rooms = set("rest")}, {"bone_pile", share = 0.03}},
    decals = {{"bone_pile", share = 0.03, rooms = set("trap")}, {"blood", share = 0.04, rooms = set("ambush", "chest")}, {"emb_crack", share = 0.05}, {"emb_rubble", share = 0.045}, {"emb_puddle", share = 0.03}, {"bones_1", share = 0.02}, {"bones_2", share = 0.015}},
    breakables = {"crate", "barrel", "urn"}}
