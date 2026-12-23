-- world: none
-- The skeletons' yards (the Hollow Choir, Knell, Sir Marrow-and-Wren, the Bone Cartographer: barrow_boss.gd) and
-- their god Morwen, the Hollow Queen (morwen_fight.gd).
local DB = require("db")
local F = require("fight")
local Boss = require("boss")
local G = Boss.geo
local V, within, ring, line, dir = G.V, G.within, G.ring, G.line, G.dir
local ZERO = V(0, 0, 0)
local random = math.random
local K = {}

-- ---- the Hollow Choir: a hit of another kind than the song's is sung back
local SONGS = {{1, "Melee", "#ff7050"}, {4, "Ranged", "#90e060"}, {2, "Magic", "#70a0ff"}, {3, "Holy", "#ffe080"}}
local FLAGS = {"melee", "magic", "holy", "ranged"}
local function sung(h, kind)
    if h.a.required_class > 0 then return h.a.required_class == kind end
    return h.src ~= nil and h.src.weapon[FLAGS[kind]] == true
end
K.skeleton_choir = {
    init = function(R)
        R.order = {}
        for k = 1, 4 do table.insert(R.order, random(k), k) end
        R.song, R.beat = 0, 0
    end,
    step = function(R, f)
        R.beat -= 2
        if R.beat <= 0 then
            R.song = R.song % 4 + 1
            R.beat = R:low(35) and 420 or 600
            local s = SONGS[R.order[R.song]]
            R:event("song", nil, "The skulls sing of " .. s[2] .. ".")
            game.label(f.id, "Song: " .. s[2], {color = s[3]})
            for k = 0, 3 do R:unshow(R.skulls and R.skulls[k]) end
            R.skulls = {}
            for k = 0, 3 do R.skulls[k] = R:show(k == R.order[R.song] - 1 and "skull_lit" or "skull", ring(ZERO, k, 4, 300), 40) end
        elseif R.beat == 90 then R:event("song_warn") end
        for _, h in R:hits_on(f) do
            if not sung(h, SONGS[R.order[R.song]][1]) then
                R:heal_flat(h.damage * 0.85)
                R:event("wrong_note", R:at(f))
            end
        end
    end,
}

-- ---- Knell: open graves; three hits fill one, else a Champion climbs out when its bell rings
K.skeleton_knell = {
    init = function(R) R.dig, R.graves = 420, {} end,
    step = function(R, f)
        R.dig -= 2
        local ps = R:people()
        if R.dig <= 0 then
            R.dig = R:low(35) and 300 or 420
            if #R.graves < 4 and #ps > 0 then
                local at = R:at(ps[random(#ps)]) + V(random(-125, 125), 0, random(-125, 125))
                if not within(at, ZERO, R.radius - 90) then at = ring(ZERO, random(0, 7), 8, 250) end
                table.insert(R.graves, {f = R:add("open_grave", at), pos = at, hits = 0, ticks = 480})
                R:event("grave_dug", at)
            end
        end
        for i = #R.graves, 1, -1 do
            local g = R.graves[i]
            g.hits += #R:hits_on(g.f)
            g.ticks -= 2
            local filled = g.hits >= 3 or not R:lives(g.f)
            if filled or g.ticks <= 0 then
                table.remove(R.graves, i)
                R:kill(g.f)
                R:event(filled and "grave_filled" or "grave_bell", g.pos)
                if not filled and R:count("champion") < 4 then R:add("champion", g.pos) end
            end
        end
    end,
}

-- ---- Sir Marrow-and-Wren: the same kind of attack twice, after a pause, is parried and answered
local function kind_of(h)
    if not h.a then return end
    if h.a.is_gauge_move then return "Super" elseif h.a.is_special then return "Special" end
    local slot = h.act and h.act.slot
    if slot == "unique" then return "Unique" end
    if slot then return "Combo" end
end
K.skeleton_marrow = {
    init = function(R) R.kinds = {} end,
    step = function(R, f)
        for _, h in R:hits_on(f) do
            local kind = h.src and kind_of(h)
            if not kind then continue end
            local last = R.kinds[h.src.id]
            R.kinds[h.src.id] = {kind, R.tick}
            game.label(f.id, "Reads: " .. kind, {color = "#e0e0ff"})
            if last and last[1] == kind and R.tick - last[2] > 50 then
                R:heal_flat(h.damage)
                R:hurt(h.src, 14)
                R:event("riposte", R:at(h.src), "Riposte! He has read that one: change your attack.")
            end
        end
    end,
}

-- ---- the Bone Cartographer: the floor is a map of 5 x 5 tiles, the inked ones burn
local PATTERN = {
    [0] = function(x, y) return (x + y) % 2 == 0 end, function(x, y) return (x + y) % 2 == 1 end, function(_, y) return y % 2 == 1 end, function(x) return x % 2 == 1 end,
    function(x, y) return x == 0 or y == 0 or x == 4 or y == 4 end, function(x, y) return x == 2 or y == 2 end, function(x, y) return x == y or x + y == 4 end}
local function inked(n, x, y) return x >= 0 and y >= 0 and x < 5 and y < 5 and not (x == 2 and y == 2) and PATTERN[n](x, y) end
local function paint(R)
    for _, id in R.tiles or {} do R:unshow(id) end
    R.tiles = {}
    for x = 0, 4 do for y = 0, 4 do
        if inked(R.pattern, x, y) then table.insert(R.tiles, R:show("ink", V((x - 2) * 150, 0, (y - 2) * 150), 75, nil, 0, true)) end
    end end
end
K.skeleton_cartographer = {
    init = function(R) R.pattern, R.next, R.beat = 0, 1, 300 paint(R) end,
    step = function(R, f)
        R.beat -= 2
        if R.beat == 70 then
            R:event("ink_warn")
            for x = 0, 4 do for y = 0, 4 do
                if inked(R.next, x, y) and not inked(R.pattern, x, y) then R:show("ink_next", V((x - 2) * 150, 0, (y - 2) * 150), 75, 70, 0, true) end
            end end
        elseif R.beat <= 0 then
            R.pattern = R.next
            R.next = (R.pattern + random(1, 6)) % 7
            R.beat = R:low(50) and 220 or 300
            paint(R)
            R:event("ink_flip")
        end
        if R:every(30) then
            for _, p in R:people() do
                local at = R:at(p)
                if inked(R.pattern, (at.x + 375) // 150, (at.z + 375) // 150) then R:hurt(p, 4) end
            end
        end
    end,
}

-- ---- Morwen, the Hollow Queen
-- The hand of the clock turns an hour and lays its line of blows, `hands` of them half a turn apart.
local function clock(R, hands)
    if not R:every(150, 0, R.pt) then return end
    R.hours += 1
    R.hand += 6.28319 / 12
    for h = 0, hands - 1 do
        local d = dir(R.hand + h * 3.14159)
        for j = 0, 5 do R:strike("hand", d * (170 * (j + 1)), 70 + j * 5, 100, 14) end
    end
    R:event("hour")
end
local function lanterns(R)
    local n = R.phase == 3 and 3 or 1
    local r, px = R.phase == 3 and 650 or 390, R.phase == 3 and 280 or 360
    for k = 0, n - 1 do
        local at = dir(R.pt / 2400 * 6.28319 + k * 6.28319 / n) * r
        local l = R.lanterns[k + 1]
        if not l then l = {id = R:show("light", at, px)} R.lanterns[k + 1] = l end
        l.pos = at
        R:move_thing(l.id, at)
    end
    if not R:every(20, 0, R.pt) then return end
    for _, p in R:people() do
        local lit = false
        for _, l in R.lanterns do lit = lit or within(R:at(p), l.pos, R:r(px)) end
        if not lit then
            R:status(p, "slowed")
            if R:every(60, 0, R.pt) then R:hurt(p, 6) end
        end
    end
end
local function raise(R, at) R:add("champion", at) R:event("court_raised", at) end
local PHASE = {
    function(R) clock(R, 1) end,
    function(R, f)
        R.court -= 2
        if R.court <= 0 then
            R.court = 600
            for k = 0, 1 do
                if R:count("champion") < 6 then raise(R, ring(ZERO, (R.hours + k * 3 + random(0, 7)) % 8, 8, 480)) R.hours += 1 end
            end
        end
        if R:count("champion") > 0 then
            for _, h in R:hits_on(f) do R:heal_flat(h.damage * 0.9) R:event("bones_turn", R:at(f)) end
        end
    end,
    lanterns,
    function(R)
        if not R:every(100, 0, R.pt) then return end
        local n, half = math.min(9, 4 + R.pt // 1200), R.half - 150
        for _, p in R:people() do R:strike("rain", R:at(p), 60, 95, 14) n -= 1 end
        for _ = 1, n do R:strike("rain", V(random(-half, half), 0, random(-half, half) * 0.6), 60, 95, 14) end
        R:event("rain")
    end,
    function(R)
        R:shrink()
        clock(R, 2)
        lanterns(R)
        if R:every(1200, 600, R.pt) and R:count("champion") < 6 then raise(R, ring(ZERO, R.hours % 8, 8, 480)) end
    end}
K.skeleton_morwen = {
    god = "morwen",
    reset = function(R) R.lanterns, R.hours, R.court, R.hand = {}, 0, 60, random() * 6.28 end,
    arm = function(R) if R.phase == 3 or R.phase == 5 then R:show("dark", ZERO, R.radius * 1.2, nil, 0, true) end end,
    step = function(R, f) PHASE[R.phase](R, f) end,
}
return K
