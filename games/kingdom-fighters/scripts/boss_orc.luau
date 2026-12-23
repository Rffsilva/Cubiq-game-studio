-- world: none
-- The orcs' yards (Brakka, Urzha, Gorrek and his twin, Hakka: orc_boss.gd) and their god Gor'Thak (gorthak_fight.gd).
local F = require("fight")
local Boss = require("boss")
local G = Boss.geo
local V, d2, within, ring, toward, line = G.V, G.d2, G.within, G.ring, G.toward, G.line
local ZERO = V(0, 0, 0)
local random = math.random
local K = {}

-- ---- Brakka: his banner makes every orc near it stronger; stand at its post three seconds to cut it down
local function banner_at(R) return ring(ZERO, R.post * 2 + 1, 8, 260) end
local function raise_banner(R)
    R.up, R.cut = true, 0
    R.banner = R:show("banner", banner_at(R), 30)
    R.banner_ring = R:show("cut_ring", banner_at(R), 150)
end
K.orc_brakka = {
    init = function(R) R.post = 0 raise_banner(R) end,
    summon = function(R, unit, n)
        for k = 0, n - 1 do if R:count(unit) < 6 then R:add(unit, ring(R:at(R.boss), k + R.tick % 7, 7, 100)) end end
        return true
    end,
    step = function(R, f)
        if not R.up then
            R.down -= 2
            if R.down <= 0 then
                R.post = (R.post + 2) % 4
                raise_banner(R)
                R:event("banner_up", banner_at(R), "Brakka's banner rises again at the far post.")
            end
            return
        end
        local at, held = banner_at(R), false
        if R:every(30) then
            for _, s in F.all(R.place) do if s.team == f.team and not s.dead and within(R:at(s), at, 380) then R:buff("brakka/rallied", s) end end
        end
        for _, p in R:people() do held = held or within(R:at(p), at, R:r(150)) end
        R.cut = held and R.cut + 2 or math.max(0, R.cut - 4)
        if held and R:every(20) then game.float_text(R:m(at), math.ceil((180 - R.cut) / 60) .. "", {color = "#ffd060", seconds = 0.4}) end
        if R.cut >= 180 then
            R.up, R.down = false, 600
            R:unshow(R.banner)
            R:unshow(R.banner_ring)
            R:mark(30, 600)
            R:event("banner_cut", at, "The banner falls! Brakka reels: hit him now.")
        end
    end,
}

-- ---- Urzha: the chant grows by the drums that stand; at its peak only a drum shelters you
K.orc_urzha = {
    init = function(R)
        R.drums, R.stacks, R.beat = {}, 0, 300
        for k = 0, 3 do local at = ring(ZERO, k, 4, 300) table.insert(R.drums, {f = R:add("war_drum", at), pos = at, hits = 0, up = true}) end
    end,
    step = function(R, f)
        local up = 0
        for _, d in R.drums do
            if d.up then
                local n = #R:hits_on(d.f)
                d.hits += n
                R.stacks = math.max(0, R.stacks - n)
                if d.hits >= 3 or not R:lives(d.f) then
                    d.up, d.out = false, 0
                    R:kill(d.f)
                    R:event("drum_broken", d.pos, "A war drum splits. The chant falters.")
                end
            else
                d.out += 2
                if d.out >= 1500 then d.up, d.hits, d.f = true, 0, R:add("war_drum", d.pos) R:event("drum_raised", d.pos) end
            end
            if d.up then up += 1 end
        end
        if R.slam then
            R.slam -= 2
            if R.slam <= 0 then
                for _, p in R:people() do
                    local safe = false
                    for _, d in R.drums do safe = safe or d.up and within(R:at(p), d.pos, R:r(150)) end
                    if not safe then R:hurt(p, 45) end
                end
                R.slam, R.stacks = nil, 0
                R:rest_boss(false)
                R:wait(60)
                R:event("chant_slam", R:at(f))
            end
            return
        end
        R.beat -= 2
        if R.beat <= 0 then
            R.beat = 300
            if up > 0 then R.stacks = math.min(6, R.stacks + math.max(1, up // 2)) R:event("chant_beat") end
        end
        if R.stacks > 0 and R:every(30) then R:buff("urzha/chant_" .. math.clamp((R.stacks + 1) // 2, 1, 3)) end
        if R.stacks >= 6 and #R:people() > 0 then
            R.slam = 120
            R:rest_boss(true, true)
            R:warn(ZERO, 520, 120)
            for _, d in R.drums do if d.up then R:show("light", d.pos, 150, 120) end end
            R:event("chant_slam_start", nil, "The chant peaks! Get to a drum!")
        end
    end,
}

-- ---- Gorrek and his twin: one life; the second must fall within five seconds of the first
K.orc_gorrek = {
    init = function(R) R.twin = R:add("orc_twin", V(150, 0, 0), {twin = true, boss = true, counts = true}) end,
    holds = function(R) return R.twin and not R.done end,
    step = function(R, f)
        if R.done then return end
        local a, b = f.dead, R.twin.dead or R.twin.gone
        if a and b then
            R.done = true
            R:event("bond_cut", nil, "Both brothers are down.")
        elseif a or b then
            local other = a and R.twin or f
            if not R.bond then
                R.bond = 300
                R:event("bond_start", nil, "One brother falls. Kill the other within five seconds!")
            end
            R.bond -= 2
            if R:every(30) then R:buff("gorrek/blood_bond", other) end
            if R.bond <= 0 then
                R.bond = nil
                local fallen = a and f or R.twin
                F.revive(fallen, 50)
                R:event("bond_revive", R:at(fallen), "The fallen brother gets up again!")
            end
        else R.bond = nil end
    end,
}

-- ---- Hakka: his rage is the Health his five escorts have lost
K.orc_hakka = {
    init = function(R)
        R.rage, R.escorts, R.full = 0, {}, 0
        for k = 0, 4 do
            local e = R:add("orc_escort", ring(ZERO, k, 5, 210), {counts = true})
            table.insert(R.escorts, e)
            R.full += e.max_hp
        end
    end,
    step = function(R, f)
        if not R:every(10) then return end
        local now = 0
        for _, e in R.escorts do if not e.dead and not e.gone then now += e.hp end end
        local rage = math.clamp((100 - now * 100 / R.full) * 5 // 100, 0, 5)
        if rage ~= R.rage then R.rage = rage R:event("rage") end
        if rage > 0 and R:every(30) then R:buff("hakka/rage_" .. rage) end
    end,
}

-- ---- Gor'Thak: nothing hurts him while his army stands in formation
local function edge(R, side)
    local r = R.half - 220
    local at = ({V(0, 0, -r), V(r, 0, 0), V(0, 0, r), V(-r, 0, 0)})[side + 1]
    return at, line(at, ZERO)
end
local function form(R, kind, unit, pos, d, offsets, breaks, lead)
    local fm = {kind = kind, members = {}, pos = pos, dir = d, state = "rest", timer = 0, hit = {}, breaks = breaks, offsets = offsets}
    local yaw = math.atan2(d.z, d.x)
    for k, o in offsets do table.insert(fm.members, R:add(k == 1 and lead or unit, pos + o, {yaw = yaw, variant = k})) end
    table.insert(R.forms, fm)
    R:event("formation_in", pos)
    return fm
end
local function row(d, n, gap)
    local out = {}
    for k = 0, n - 1 do table.insert(out, V(-d.z, 0, d.x) * ((k - (n - 1) // 2) * gap)) end
    return out
end
local function alive(R, fm) local n = 0 for _, m in fm.members do if R:lives(m) then n += 1 end end return n end
local function dissolve(R, fm)
    for _, m in fm.members do R:kill(m) end
    local i = table.find(R.forms, fm)
    if i then table.remove(R.forms, i) end
end
local function open(R, why) R.window = 600 R:event("window_open", nil, why) end
local function broken(R, fm, why) R:event("formation_broken", fm.pos) dissolve(R, fm) if why then open(R, why) end end
local function contact(R, fm, reach, percent, often)
    if often and not R:every(30) then return end
    for _, p in R:people() do
        if not often and fm.hit[p.id] then continue end
        for _, m in fm.members do
            if R:lives(m) and within(R:at(p), R:at(m), R:r(reach)) then R:hurt(p, percent) fm.hit[p.id] = true break end
        end
    end
end
local function due(R, every, max)
    R.spawn -= 2
    if R.spawn > 0 or #R.forms >= max then return false end
    R.spawn = every
    return true
end
local PHASE = {
    function(R, f) -- The Shield Wall
        if due(R, 600, 2) then
            local at, d = edge(R, random(0, 3))
            form(R, "wall", "orc_shieldbearer", at, d, row(d, 5, 100), 3)
        end
        for i = #R.forms, 1, -1 do
            local fm = R.forms[i]
            fm.pos += fm.dir * 2
            contact(R, fm, 70, 8, true)
            if 5 - alive(R, fm) >= 3 then broken(R, fm, "The wall breaks! The Maw is open: strike now.")
            elseif within(fm.pos, ZERO, 280) then
                R:heal(3)
                R:event("formation_locked", fm.pos, "The shields lock round Gor'Thak. He heals.")
                dissolve(R, fm)
            end
        end
    end,
    function(R) -- The Pike Square
        if due(R, 300, 1) then
            local offsets = {ZERO}
            for k = 0, 3 do table.insert(offsets, ring(ZERO, k * 2 + 1, 8, 120)) end
            form(R, "square", "orc_pikeman", edge(R, random(0, 3)), V(1, 0, 0), offsets, 1, "orc_standard")
        end
        for i = #R.forms, 1, -1 do
            local fm = R.forms[i]
            if not R:lives(fm.members[1]) then broken(R, fm, "The standard falls! The square breaks and the Maw opens.") continue end
            local prey = R:nearest(fm.pos)
            if prey then fm.pos = toward(fm.pos, R:at(prey), 2) end
            fm.timer += 2
            if fm.timer % 240 < 2 then
                for k = 2, #fm.offsets do
                    if not R:lives(fm.members[k]) then continue end
                    local from, out = fm.pos + fm.offsets[k], line(ZERO, fm.offsets[k])
                    for j = 1, 3 do R:strike("pike", from + out * (90 * j), 60 + (j - 1) * 6, 50, 10) end
                end
                R:event("pikes", fm.pos)
            end
            contact(R, fm, 60, 6, true)
        end
    end,
    function(R) -- The Siege Line
        if due(R, 180, 1) then
            local at, d = edge(R, random(0, 3))
            form(R, "battery", "orc_catapult", at, d, row(d, 3, 420), 3).timer = 300
        end
        for i = #R.forms, 1, -1 do
            local fm = R.forms[i]
            if alive(R, fm) == 0 then broken(R, fm, "The catapults are down! The Maw opens.") continue end
            fm.timer -= 2
            if fm.timer <= 0 then
                fm.timer = 300
                for _, m in fm.members do
                    local prey = R:lives(m) and R:nearest(R:at(m))
                    if prey then R:strike("boulder", R:at(prey), 90, 110, 14) end
                end
                R:event("boulders", fm.pos)
            end
        end
    end,
    function(R) -- The Wolf Charge
        if due(R, 240, 1) then
            local at, d = edge(R, random(0, 3))
            form(R, "charge", "orc_wolfrider", at, d, row(d, 5, 220), 3).timer = 480
        end
        for i = #R.forms, 1, -1 do
            local fm = R.forms[i]
            if 5 - alive(R, fm) >= 3 then broken(R, fm, "The riders scatter! The Maw opens.") continue end
            fm.timer -= 2
            if fm.state == "rest" and fm.timer <= 0 then
                fm.state, fm.timer, fm.hit = "aim", 90, {}
                for k, m in fm.members do
                    if R:lives(m) then
                        local from = fm.pos + fm.offsets[k]
                        R:warn_line(from, from + fm.dir * (R.half * 2 - 340), 60, 90)
                        m.yaw = math.atan2(fm.dir.z, fm.dir.x)
                    end
                end
                R:event("rider_aim", fm.pos)
            elseif fm.state == "aim" and fm.timer <= 0 then fm.state = "go"
            elseif fm.state == "go" then
                fm.pos += fm.dir * 16
                contact(R, fm, 60, 14, false)
                if not within(fm.pos, ZERO, R.half - 120) and fm.pos.x * fm.dir.x + fm.pos.z * fm.dir.z > 0 then
                    fm.state, fm.timer, fm.dir = "rest", 480, fm.dir * -1
                    R:event("rider_end", fm.pos)
                end
            end
        end
    end,
    function(R) -- The Red Tide
        if due(R, 1500, 1) then
            for side = 0, 3 do local at, d = edge(R, side) form(R, "tide", "orc_shieldbearer", at, d, row(d, 3, 150), 2) end
        end
        local broke = false
        for i = #R.forms, 1, -1 do
            local fm = R.forms[i]
            fm.pos += fm.dir * 2
            contact(R, fm, 70, 6, true)
            if 3 - alive(R, fm) >= 2 then broken(R, fm) broke = true end
        end
        if broke then open(R, "A wall of the tide breaks! The Maw opens.") return end
        for _, fm in R.forms do
            if within(fm.pos, ZERO, 320) then
                R:burst(ZERO, 520, 35)
                R:event("tide_crush", ZERO, "The Red Tide closes on Gor'Thak and crushes all near!")
                while #R.forms > 0 do dissolve(R, R.forms[1]) end
                R.spawn = 240
                return
            end
        end
    end}
K.orc_gorthak = {
    god = "gorthak",
    reset = function(R) R.forms, R.window = {}, 0 end,
    arm = function(R) R.spawn = 120 end,
    step = function(R, f)
        if R.window > 0 then
            R.window -= 2
            if R.window <= 0 then R:event("window_closed", nil, "The Maw closes.") end
            if R:every(30) then game.ring(f.id, 1.6, {color = "#ffe060", seconds = 0.6, size = 6}) end
        end
        f.foes.safe = R.window <= 0 or nil
        PHASE[R.phase](R, f)
        for _, fm in R.forms do for k, m in fm.members do if R:lives(m) then R:put(m, fm.pos + fm.offsets[k]) end end end
    end,
}
return K
