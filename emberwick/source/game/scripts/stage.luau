-- The mood: which light and which music belong where the player is.
-- world: none
local U = require("util")
local S = require("state")
local L = {boss = nil, list = {}}
-- one night, from midnight to the edge of morning: the flames won move it on
L.SKY = {
    [0] = {sun_heading = 300, sun_height = 38, sun_strength = 2.7, sun_colour = "#a9c8ee", ambient = 2.8, ambient_colour = "#7391b6", sky_colour = "#0b1830", horizon_colour = "#22384f", ground_colour = "#3f4a50", exposure = 1.18, fog_m = 620, glow = 3.0},
    [1] = {sun_heading = 304, sun_height = 34, sun_strength = 2.7, sun_colour = "#afc3f0", ambient = 2.9, ambient_colour = "#7a8dbf", sky_colour = "#101d3c", horizon_colour = "#33476a", ground_colour = "#434a56", exposure = 1.18, fog_m = 660, glow = 2.9},
    [2] = {sun_heading = 308, sun_height = 30, sun_strength = 2.7, sun_colour = "#bbbff0", ambient = 3.0, ambient_colour = "#8489c6", sky_colour = "#182249", horizon_colour = "#565a86", ground_colour = "#474a5a", exposure = 1.17, fog_m = 700, glow = 2.8},
    [3] = {sun_heading = 312, sun_height = 26, sun_strength = 2.7, sun_colour = "#cdb9ec", ambient = 3.1, ambient_colour = "#9187c4", sky_colour = "#222b58", horizon_colour = "#7f6a94", ground_colour = "#4c4a5c", exposure = 1.16, fog_m = 760, glow = 2.6},
    [4] = {sun_heading = 20, sun_height = 9, sun_strength = 3.6, sun_colour = "#ffb27a", ambient = 3.1, ambient_colour = "#a59cc8", sky_colour = "#5a72b0", horizon_colour = "#f6ad80", ground_colour = "#5a5560", exposure = 1.1, fog_m = 1100, glow = 2},
}
L.PLACE = {   -- what changes in one place
    mine = {fog_m = 2500, ambient = 5, ambient_colour = "#8f97a8", glow = 5, exposure = 1.35, sun_strength = 0.2},
    mothking = {sky_colour = "#160f2c", horizon_colour = "#3d2a5e", ambient_colour = "#8c80bf", fog_m = 420},
}
local COMMON = {time = 0, contrast = 1.05, bloom = 0.5, saturation = 1.08, vignette = 0.24, fog_height = 30, fog_base = 0}
function L.zone(pos)
    local x, y, z = pos.x, pos.y, pos.z
    if x > 80 and x < 145 and z > -26 and z < 66 and y < 15.5 and (y < 10 or x > 83) then return "mine" end
    if x > 57 and z > -26 and z < 66 then return "mine_yard" end
    if x < -52 and z > -50 and z < 66 then return "lowwick" end
    if x > 30 and z < -46 then return "cliffs" end
    if math.abs(x) < 46 and z < -62 then return "tower" end
    if math.abs(x) < 58 and z > 62 then return S.is("q_lamp") and (pos.x > -30 or pos.z < 108) and "village" or "beach" end
    return "road"
end
local MUSIC = {village = "m_village", beach = "m_night", road = "m_night", lowwick = "m_lowwick", mine = "m_mine", mine_yard = "m_mine", cliffs = "m_cliffs", tower = "m_tower"}
local function rgb(c) return tonumber(string.sub(c, 2, 3), 16), tonumber(string.sub(c, 4, 5), 16), tonumber(string.sub(c, 6, 7), 16) end
local function blend(a, b, t)
    local out = {}
    for k, v in b do
        local u = a[k]
        if type(v) == "number" and type(u) == "number" then out[k] = u + (v - u) * t
        elseif type(v) == "string" and u then
            local r1, g1, b1 = rgb(u)
            local r2, g2, b2 = rgb(v)
            out[k] = string.format("#%02x%02x%02x", r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t)
        else out[k] = v end
    end
    return out
end
local function mood(zone)
    local m = {}
    for k, v in COMMON do m[k] = v end
    for k, v in L.SKY[S.is("q_dawn") and 4 or S.count_flames()] do m[k] = v end
    for k, v in L.PLACE[L.boss == "m_mothking" and "mothking" or zone] or {} do m[k] = v end
    return m
end
L.mood = mood
function L.join(p) L.list[p] = {now = mood("beach")} game.set_lighting(L.list[p].now, p) end
function L.leave(p) L.list[p] = nil end
local NAMES = {village = {"Wickhaven", "Where the windows still try"}, lowwick = {"Low Wick", "The village under the water"}, mine = {"Rootdeep", "Down where the coal remembers fire"}, cliffs = {"Windspire", "The mountain with its coat open"}, tower = {"The Keepers' Headland", "Three hundred years of light"}}
game.every(0.5, function()
    for p, l in L.list do
        local e = game.entity(p)
        if e then
            local zone = L.zone(e.pos)
            if zone ~= l.zone then
                if NAMES[zone] and S.started and not S.busy and not L.boss and (l.named or {})[zone] == nil then
                    l.named = l.named or {}
                    l.named[zone] = true
                    U.say(p, "banner", NAMES[zone][1], 4.5) U.say(p, "banner_sub", NAMES[zone][2], 4.5)
                end
                l.zone = zone
            end
            local want = zone .. S.count_flames() .. tostring(S.is("q_dawn")) .. tostring(L.boss)
            if want ~= l.want then l.want = want l.from, l.to, l.t = l.now, mood(zone), 0 end
            if l.to then
                l.t += (zone == "mine" and 0.34 or 0.15)
                l.now = blend(l.from, l.to, math.min(1, l.t))
                if l.t >= 1 then l.to = nil end
                game.set_lighting(l.now, p)
            end
            -- music
            local tune = L.boss or (S.is("q_dawn") and "m_dawn") or MUSIC[zone]
            if L.silent then tune = nil end
            if tune ~= l.tune then l.tune = tune game.loop_to(p, "music", tune, {volume = 0.75, fade = L.boss and 0.6 or 2.5}) end
        end
    end
end)
return L
