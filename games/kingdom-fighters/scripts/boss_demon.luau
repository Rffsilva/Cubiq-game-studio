-- world: none
-- The demons' yards (Cinderwick, Lady Brimstone, the Ashen Magistrate, Forgeborn Axel: demon_boss.gd) and their god
-- Zul'Vahar, whose phases are clauses (zul_vahar_fight.gd, clause_rules.gd).
local F = require("fight")
local Boss = require("boss")
local G = Boss.geo
local V, within, ring, toward, seg2, dir = G.V, G.within, G.ring, G.toward, G.seg2, G.dir
local ZERO = V(0, 0, 0)
local random = math.random
local K = {}

local LINES = {
    dodge = "Clause: no dodging. Parry it, or walk out of it.",
    attack = "Silence in court: lower your weapons.",
    defend = "No sanctuary: put your guard down.",
    still = "Stand still. The court is deciding.",
    heal = "Clause: no healing. Nothing mends."}
local function dodging(p) return p.act ~= nil and p.act.a.kind == 2 end
local function broken(R, p, rule, moved)
    local was = R.dodged[p.id]
    if rule == "dodge" then return dodging(p) and not was
    elseif rule == "attack" then return p.act ~= nil and (p.act.a.kind or 0) == 0
    elseif rule == "defend" then return p.act ~= nil and p.act.a.kind == 1 or p.blocking == true
    elseif rule == "still" then return moved end
    return false
end
local function remember(R) for _, p in R:people() do R.dodged[p.id] = dodging(p) end end

-- ---- Cinderwick: a contract on one of you, eight blows in ten seconds or it falls due
local function stronger(R)
    R.power = math.min(3, R.power + 1)
    R:heal(4)
    R:buff("cinderwick/debt_" .. R.power)
end
K.demon_cinderwick = {
    init = function(R) R.timer, R.power, R.named = 840, 0, 0 end,
    step = function(R, f)
        if R.power > 0 and R:every(30) then R:buff("cinderwick/debt_" .. R.power) end
        local who = R.who
        if not who then
            R.timer -= 2
            local ps = R:people()
            if R.timer <= 0 and #ps > 0 then
                R.who, R.paid, R.left = ps[R.named % #ps + 1], 0, 600
                R.named += 1
                R:event("contract_named", R:at(R.who), "Cinderwick names a contract! Land 8 blows on him in 10 seconds, or it falls due.")
            end
            return
        end
        R.left -= 2
        local function done(name, text) R.who, R.timer = nil, 840 game.label(f.id, nil) R:event(name, nil, text) end
        if who.dead or who.gone then stronger(R) done("contract_lost", "The contract is lost. Cinderwick grows stronger.") return end
        for _, h in R:hits_on(f) do if h.src == who then R.paid += 1 end end
        if R:every(60, 0, R.left) then
            R:hurt(who, 1)
            game.ring(who.id, 1, {color = "#ff9030", seconds = 1, size = 5})
            game.label(f.id, ("Contract %d/8, %d s"):format(R.paid, R.left // 60), {color = "#ff9030"})
        end
        if R.paid >= 8 then R:mark(30, 300) done("contract_paid", "Paid in full! Cinderwick is exposed.")
        elseif R.left <= 0 then R:hurt(who, 25) stronger(R) done("contract_due", "The contract falls due. Cinderwick grows stronger.") end
    end,
}

-- ---- Lady Brimstone: the yard floods, two of four islands stay dry
K.demon_brimstone = {
    init = function(R)
        R.timer, R.tide, R.islands = 480, "ebb", {}
        local a = random() * 0.78
        for k = 0, 3 do
            local at = dir(a + k * 1.5708) * 330
            table.insert(R.islands, {pos = at, id = R:show("island", at, 105)})
        end
    end,
    step = function(R, f)
        R.timer -= 2
        if R.tide == "ebb" and R.timer <= 0 then
            local pick
            repeat
                local a, b = random(4), random(3)
                if b >= a then b += 1 end
                pick = {math.min(a, b), math.max(a, b)}
            until not R.dry or pick[1] ~= R.dry[1] or pick[2] ~= R.dry[2]
            R.dry, R.tide, R.timer = pick, "warn", 150
            for _, k in pick do R:show("light", R.islands[k].pos, 105, 480) end
            R:event("tide_warn", nil, "The floor glows! Run to a lit island.")
        elseif R.tide == "warn" and R.timer <= 0 then
            R.tide, R.timer = "flood", 330
            R:show("fire_floor", ZERO, R.radius, 330, 0, true)
            R:event("tide_flood", nil, "The tide floods the yard!")
        elseif R.tide == "flood" then
            if R:every(30, 0, R.timer) then
                for _, p in R:people() do
                    local dry = false
                    for _, k in R.dry do dry = dry or within(R:at(p), R.islands[k].pos, R:r(105)) end
                    if not dry then R:hurt(p, 6) end
                end
            end
            if R.timer <= 0 then R.tide, R.timer = "ebb", R:low(40) and 300 or 480 R:event("tide_ebb") end
        end
    end,
}

-- ---- the Ashen Magistrate: a verdict to keep for three seconds; a court that keeps it exposes him
local RULES = {"still", "attack", "defend"}
K.demon_magistrate = {
    init = function(R) R.timer, R.state, R.read, R.last, R.dodged = 720, "idle", 0, {}, {} end,
    step = function(R, f)
        R.timer -= 2
        if R.state == "idle" then
            if R.timer > 0 or #R:people() == 0 then return end
            R.rule = RULES[(R.read + random(0, 2)) % 3 + 1]
            R.read += 1
            R.state, R.timer, R.guilty = "warn", 60, {}
            R:event("verdict_read", nil, LINES[R.rule])
        elseif R.state == "warn" then
            if R.timer <= 0 then R.state, R.timer = "hold", R:low(50) and 240 or 180 for _, p in R:people() do R.last[p.id] = R:at(p) end end
        else
            for _, p in R:people() do
                local at = R:at(p)
                local moved = R.last[p.id] and not within(at, R.last[p.id], 6)
                R.last[p.id] = at
                if not R.guilty[p.id] and broken(R, p, R.rule, moved) then
                    R.guilty[p.id] = true
                    R:hurt(p, 14)
                    R:event("verdict_guilty", at)
                end
            end
            if R.timer <= 0 then
                if next(R.guilty) == nil then R:mark(30, 300) R:event("verdict_overruled", nil, "Overruled! The Magistrate is exposed.") end
                R.state, R.timer = "idle", 720
            end
        end
    end,
}

-- ---- Forgeborn Axel: when the anvil rings, six blows open his armor
K.demon_axel = {
    init = function(R) R.timer, R.armor, R.blows = 480, "cold", 0 end,
    step = function(R, f)
        R.timer -= 2
        if R.armor == "cold" then
            if R:every(30) then R:buff(R.doubled and "axel/cold_armor_2" or "axel/cold_armor") end
            if R.timer <= 0 then
                R.armor, R.timer, R.blows = "glow", 150, 0
                F.unbuff(f, "cold_armor")
                F.unbuff(f, "cold_armor_2")
                game.ring(f.id, 1.5, {color = "#ffb030", seconds = 2.5, size = 8})
                R:event("anvil_rings", nil, "The anvil rings! Strike him now: 6 blows reforge his armor.")
            end
        elseif R.armor == "glow" then
            R.blows += #R:hits_on(f)
            if R.timer > 0 then return end
            if R.blows >= 6 then
                R.armor, R.timer, R.doubled = "open", 300, false
                R:mark(35, 300)
                R:event("reforged", nil, "Reforged! His armor is open.")
            else
                R.armor, R.timer, R.doubled = "cold", 480, true
                R:event("armor_doubled", nil, "Too few blows: his armor comes back twice as hard.")
            end
        elseif R.timer <= 0 then R.armor, R.timer = "cold", 480 end
    end,
}

-- ---- Zul'Vahar, the Ember Crown
local function breach(R, p, rule) R:hurt(p, R.god.breach_percent) R:event("clause_broken", R:at(p)) end
local function no_healing(R)
    for _, p in R:people() do
        local last = R.health[p.id] or p.hp
        if p.hp > last then p.hp = last end
        R.health[p.id] = p.hp
    end
end
local function lanes(R, g)
    if R:every(g.lanes_every, 2, R.pt) then
        local span, flat, gap = R.half, random() < 0.5, random() - 0.5
        gap *= span
        for k = 0, g.lanes_per_wave - 1 do
            local o = -span + (k * 2 + 1) * span / g.lanes_per_wave
            if math.abs(o - gap) < 260 then o += o <= gap and 520 or -520 end
            o = math.clamp(o, -span + g.lane_half, span - g.lane_half)
            table.insert(R.lanes, {at = o, flat = flat, ticks = g.lane_telegraph})
            local w = math.sqrt(span * span - o * o)
            R:warn_line(flat and V(-w, 0, o) or V(o, 0, -w), flat and V(w, 0, o) or V(o, 0, w), g.lane_half, g.lane_telegraph)
        end
        R:event("lanes")
    end
    R:expire(R.lanes, function(l)
        for _, p in R:people() do
            local at = R:at(p)
            if math.abs((l.flat and at.z or at.x) - l.at) <= R:r(g.lane_half) then R:hurt(p, g.lane_percent) end
        end
        R:event("lane_struck", l.flat and V(0, 0, l.at) or V(l.at, 0, 0))
    end)
end
local function clock(R, g, hands, faster)
    local turn = g.turn_ticks
    if faster then turn = turn * 100 / (100 + g.turn_speedup_percent * math.min(R.pt, g.phase_2_ticks) / g.phase_2_ticks) end
    R.clock += 6.28319 * 2 / turn
    local cold = R.pt < g.hand_grace
    for h = 0, hands - 1 do
        local tip = dir(R.clock + 6.28319 * h / hands) * g.hand_len_px
        if R.cold ~= cold then R:unshow(R.hands[h]) R.hands[h] = nil end
        R.hands[h] = R:bar(R.hands[h], cold and "hand_cold" or "hand_fire", ZERO, tip)
        if not cold then
            for _, p in R:people() do
                if (R.burnt[p.id] or 0) <= R.pt and seg2(R:at(p), ZERO, tip) <= R:r(g.hand_half_px) ^ 2 then
                    R.burnt[p.id] = R.pt + g.hand_rehit
                    R:hurt(p, g.burn_percent)
                    R:event("hand_burn", R:at(p))
                end
            end
        end
    end
    R.cold = cold
end
local function collectors(R, g, cap)
    if R:every(g.collector_every, 2, R.pt) and #R.takers < cap then
        local from = ring(ZERO, (R.taken + #R.takers + R.pt // g.collector_every) % 8, 8, R.half - 150)
        table.insert(R.takers, {f = R:add("collector", from), pos = from})
        R:event("collector_in", from, "A collector comes for the weakest of you!")
    end
    for i = #R.takers, 1, -1 do
        local c = R.takers[i]
        if not R:lives(c.f) then table.remove(R.takers, i) R:event("collector_broken", c.pos) continue end
        local prey
        for _, p in R:people() do if not prey or p.hp / p.max_hp < prey.hp / prey.max_hp then prey = p end end
        if not prey then continue end
        c.pos = toward(c.pos, R:at(prey), g.collector_speed * 2)
        R:put(c.f, c.pos)
        if within(c.pos, R:at(prey), g.collector_grab_px) then
            R:hurt(prey, g.collector_percent)
            R:heal(g.collector_heal_percent)
            R.taken += 1
            R:event("collected", c.pos)
            R:kill(c.f)
            table.remove(R.takers, i)
        end
    end
end
local JUDGE = {"dodge", "heal", "defend", "attack"}
local PHASE = {
    function(R, f, g)
        lanes(R, g)
        for _, p in R:people() do if broken(R, p, "dodge") then breach(R, p) end end
        remember(R)
    end,
    function(R, f, g) clock(R, g, g.clock_hands, true) end,
    function(R, f, g) no_healing(R) collectors(R, g, g.collector_max) end,
    function(R, f, g)
        local feeding = 0
        for _, py in R.pylons do
            if py.cut > 0 then
                py.cut -= 2
                if py.cut <= 0 then R:unshow(py.id) py.id = R:show("pylon", py.pos, 40) end
                continue
            end
            feeding += 1
            local held = false
            for _, p in R:people() do held = held or within(R:at(p), py.pos, R:r(g.pylon_cut_px)) end
            py.touch = held and py.touch + 2 or 0
            if py.touch >= g.pylon_hold then
                py.cut, py.touch = g.pylon_cut_ticks, 0
                R:unshow(py.id)
                py.id = R:show("pylon_cut", py.pos, 40)
                R:event("pylon_cut", py.pos, "A pylon is cut.")
            elseif R:every(30) then game.beam(R:up(py.pos, 1.5), R:up(R:at(f), 1.5), {color = "#ff7020", size = 6, seconds = 0.55}) end
        end
        R:heal_flat(f.max_hp * g.pylon_heal_ppm * feeding / 1e6 / 30)
    end,
    function(R, f, g)
        clock(R, g, g.final_hands, false)
        collectors(R, g, g.final_collector_max)
        R.left -= 2
        if R.state == "idle" then
            if R.left > 0 then return end
            R.rule = JUDGE[R.read % 4 + 1]
            R.read += 1
            R.state, R.left, R.breached = "warn", g.rule_warn, {}
            R:event("rule_read", nil, LINES[R.rule])
        elseif R.state == "warn" then
            remember(R)
            for _, p in R:people() do R.health[p.id] = p.hp end
            if R.left <= 0 then R.state, R.left = "hold", R.rule == "attack" and g.rule_hold_short or g.rule_hold end
        else
            if R.rule == "heal" then no_healing(R)
            else
                for _, p in R:people() do if not R.breached[p.id] and broken(R, p, R.rule) then R.breached[p.id] = true breach(R, p) end end
                remember(R)
            end
            if R.left <= 0 then R.state, R.left = "idle", g.rule_every end
        end
    end}
K.demon_zulvahar = {
    god = "zul_vahar",
    reset = function(R)
        R.lanes, R.hands, R.burnt, R.takers, R.taken, R.health, R.dodged, R.breached, R.pylons = {}, {}, {}, {}, 0, {}, {}, {}, {}
        R.clock, R.cold, R.state, R.read, R.left = random() * 6.28, nil, "idle", 0, R.god.rule_every
    end,
    arm = function(R)
        if R.phase ~= 4 then return end
        for k = 0, R.god.pylons - 1 do
            local at = ring(ZERO, k, R.god.pylons, R.god.pylon_ring_px)
            R:show("cut_ring", at, R.god.pylon_cut_px)
            table.insert(R.pylons, {pos = at, cut = 0, touch = 0, id = R:show("pylon", at, 40)})
        end
    end,
    step = function(R, f) PHASE[R.phase](R, f, R.god) end,
    finished = function(R) return R.phase < 5 and R.pt >= R.god["phase_" .. R.phase .. "_ticks"] end,
}
return K
