-- world: none
-- The realm map of one Kingdom (realm_state.gd): 36 territories, held by the Kingdom or by their race. `m` is the
-- Kingdom's `territories` table, plain and saved as it is; `at` counts seconds of the Kingdom's own clock.
local C = require("realm_rules")
local L, div = C.realm, C.div
local M = {}
local HOUR, DAY = 3600, 86400

function M.new()
    return {held = {}, chest = {}, chest_at = {}, attacking = -1, attack_at = 0, news = {}, tracks = {}, hold = {}, hold_at = {}, taken_at = {},
        goods_at = {}, governors = {}, raid = false, raid_day = -1, raid_seed = 0, owed = {}}
end
function M.fill(m) for k, v in M.new() do if m[k] == nil then m[k] = v end end return m end
function M.is_held(m, id) return table.find(m.held, id) ~= nil end
function M.track(m, id, track)
    local t = m.tracks[id]
    return t and t[track] or 0
end
local function set_track(m, id, track, level)
    m.tracks[id] = m.tracks[id] or {yield = 0, fort = 0, garrison = 0}
    m.tracks[id][track] = math.max(level, 0)
end
M.set_track = set_track
function M.pay(m, id) return C.pay_with(id, M.track(m, id, "yield"), m.governors[id] ~= nil) end
function M.pay_per_hour(m) local n = 0 for _, id in m.held do n += M.pay(m, id) end return n end
function M.waiting(m) local n, cap = 0, 0 for _, id in m.held do n += m.chest[id] or 0 cap += C.pay_of(id) * L.chest_hours end return n, cap end
function M.defence(m, id) return C.defence(M.track(m, id, "fort"), M.track(m, id, "garrison"), m.governors[id] ~= nil) end
function M.is_border(m, id)
    if not M.is_held(m, id) then return false end
    for _, n in C.land(id).neighbours do if not M.is_held(m, n) then return true end end
    return false
end
function M.holds_itself(m, id) return M.defence(m, id) >= C.strength(C.land(id).threat) end
local function log(m, kind, id, gold, at, n, track)
    table.insert(m.news, {kind = kind, territory = id, gold = gold, at = at, n = n or 0, track = track or ""})
    while #m.news > L.news_lines do table.remove(m.news, 1) end
end
M.log = log

local function fill(m, at) -- the chests, whole gold only
    for _, id in m.held do
        local last, pay = m.chest_at[id] or at, M.pay(m, id)
        if at > last and pay > 0 then
            local cap, gold, whole = pay * L.chest_hours, m.chest[id] or 0, div(pay * (at - last), HOUR)
            if gold + whole >= cap then
                gold = math.max(gold, cap)
                m.chest_at[id] = at
            else
                gold += whole
                m.chest_at[id] = last + div(whole * HOUR, pay)
            end
            m.chest[id] = gold
        end
    end
end
local function hold_to(m, id, at)
    local days = div(at - (m.hold_at[id] or at), DAY)
    if days > 0 then
        m.hold[id] = math.min((m.hold[id] or L.hold_start) + L.hold_per_day * days, L.hold_max)
        m.hold_at[id] += days * DAY
    end
end
local function accrue(m, at)
    for _, id in m.held do
        local lv, last = M.track(m, id, "yield"), m.goods_at[id] or at
        if lv <= 0 then
            m.goods_at[id] = math.max(last, at)
        else
            local hours = div(at - last, HOUR)
            if hours > 0 then
                m.goods_at[id] = last + hours * HOUR
                for g, n in C.yield_goods(id, lv) do m.owed[g] = (m.owed[g] or 0) + n * hours end
            end
        end
    end
end
-- A repeatable number from the seed and a day (below 2^31, so it stays exact).
local function mix(seed, day)
    local x = bit32.bxor((seed * 48271 + day * 69621 + 12345) % 2147483647, 0x5bd1e995)
    x = bit32.bxor(x, bit32.rshift(x, 13))
    x = (x % 2097152 * 1597 + 51749) % 2147483647
    return bit32.bxor(x, bit32.rshift(x, 11))
end
local function announce(m, day, at)
    m.raid_day = day
    local pool = {}
    for _, id in m.held do if M.is_border(m, id) and (m.taken_at[id] or 0) <= at - L.raid_grace_hours * HOUR then table.insert(pool, id) end end
    if #pool == 0 then return end
    local target, from = pool[mix(m.raid_seed, day + 7919) % #pool + 1], -1
    for _, n in C.land(target).neighbours do
        if not M.is_held(m, n) and (from < 0 or C.land(n).threat > C.land(from).threat) then from = n end
    end
    -- As hard as the land itself was to take: every land touches a capital.
    local threat = C.land(target).threat
    m.raid = {territory = target, from = from, threat = threat, strength = C.strength(threat), announced_at = at, lands_at = at + L.raid_notice_hours * HOUR, begun_at = -1}
    log(m, "raid", target, 0, at, threat)
end
local function lose(m, id, at)
    table.remove(m.held, table.find(m.held, id))
    for _, t in C.TRACKS do if m.tracks[id] then set_track(m, id, t, M.track(m, id, t) - 1) end end
    for _, k in {"chest", "chest_at", "hold", "hold_at", "taken_at", "goods_at", "governors"} do m[k][id] = nil end
    log(m, "land_lost", id, 0, at)
end
-- Settles the raid in the air. `played`: true or false for a fought defence, nil when nobody rode out.
local function resolve(m, at, played)
    local id, begun = m.raid.territory, m.raid.begun_at >= 0
    accrue(m, at)
    if not M.is_held(m, id) or (not begun and not M.is_border(m, id)) then
        log(m, "called_off", id, 0, at)
        m.raid = false
        return
    end
    hold_to(m, id, at)
    local beaten = played
    if played == nil then beaten = not begun and M.defence(m, id) >= m.raid.strength end
    m.raid = false
    if beaten then
        m.hold[id] = math.min((m.hold[id] or 0) + L.hold_beaten, L.hold_max)
        log(m, "beaten", id, 0, at, m.hold[id])
        return
    end
    fill(m, at)
    local gone = div(m.chest[id] or 0, 2)
    m.chest[id] = (m.chest[id] or 0) - gone
    m.hold[id] = math.max((m.hold[id] or 0) - L.hold_lost, 0)
    log(m, "lost_raid", id, gone, at, m.hold[id])
    if m.hold[id] <= 0 then lose(m, id, at) end
end
function M.settle(m, at)
    if #m.held == 0 then
        m.raid = false
        m.raid_day = math.max(m.raid_day, div(at, DAY))
        return
    end
    for _ = 1, 1000 do
        local due
        if m.raid then due = m.raid.begun_at < 0 and m.raid.lands_at or m.raid.begun_at + L.defence_timeout
        else due = (m.raid_day + 1) * DAY + mix(m.raid_seed, m.raid_day + 1) % (L.raid_window_hours * HOUR) end
        if due > at then break end
        if m.raid then resolve(m, due, if m.raid.begun_at >= 0 then false else nil) else announce(m, m.raid_day + 1, due) end
        if #m.held == 0 then break end
    end
    for _, id in m.held do hold_to(m, id, at) end
    accrue(m, at)
    fill(m, at)
end

local function reaches(m, id)
    if table.find(L.home_touches, id) then return true end
    for _, n in C.land(id).neighbours do if M.is_held(m, n) then return true end end
    return false
end
-- "" or own, attacking, not_adjacent, limit
function M.can_attack(m, id, keep)
    if not C.land(id) then return "not_adjacent" end
    if M.is_held(m, id) then return "own" end
    if m.attacking >= 0 then return "attacking" end
    if not reaches(m, id) then return "not_adjacent" end
    if #m.held >= C.land_limit(keep) then return "limit" end
    return ""
end
M.WHY = {own = "The Kingdom holds this land already.", attacking = "One attack at a time.", not_adjacent = "It touches neither the castle nor land you hold.",
    limit = "The Kingdom holds as much land as its Keep allows.", not_held = "The Kingdom does not hold this land.", max = "It is at its highest level.",
    keep = "The Keep must grow first.", gold = "The treasury holds too little gold.", goods = "The stores hold too few goods.", taken = "It has a governor.",
    busy = "They govern elsewhere.", not_sworn = "Only a sworn fighter can govern.", none = "It has no governor.", not_yours = "Another member posted this governor."}
function M.begin_attack(m, id, keep, at)
    local why = M.can_attack(m, id, keep)
    if why == "" then m.attacking, m.attack_at = id, at end
    return why
end
function M.end_attack(m, won, at)
    local id = m.attacking
    if id < 0 then return end
    m.attacking, m.attack_at = -1, 0
    if won and not M.is_held(m, id) then
        table.insert(m.held, id)
        m.chest[id], m.chest_at[id], m.hold[id], m.hold_at[id], m.taken_at[id], m.goods_at[id] = 0, at, L.hold_start, at, at, at
        if m.raid_seed == 0 then m.raid_seed = at % 1000003 * 31 + id + 1 end
        if m.raid_day < 0 or #m.held == 1 then m.raid_day = math.max(m.raid_day, div(at, DAY)) end
        log(m, "taken", id, 0, at)
    end
    return id
end
function M.expire(m, at) if m.attacking >= 0 and at - m.attack_at >= L.attack_timeout then M.end_attack(m, false, at) end end
function M.collect(m, at)
    M.settle(m, at)
    local n = M.waiting(m)
    for _, id in m.held do m.chest[id] = 0 end
    if n > 0 then log(m, "collected", -1, n, at) end
    return n
end
-- The outpost's kit for a played defence, or nil when there is no raid to meet.
function M.begin_defence(m, at)
    local r = m.raid
    if not r or r.begun_at >= 0 or r.lands_at <= at then return nil end
    r.begun_at = at
    local kit = C.raid_kit(r.threat, C.race_of(r.from))
    kit.territory, kit.fort, kit.garrison, kit.lands_at = r.territory, M.track(m, r.territory, "fort"), C.garrison(M.track(m, r.territory, "garrison")), r.lands_at
    kit.governor = m.governors[r.territory]
    return kit
end
function M.end_defence(m, won, at)
    if not m.raid or m.raid.begun_at < 0 then return nil end
    local id = m.raid.territory
    resolve(m, at, won)
    return id, not M.is_held(m, id)
end

-- The Steward's one best thing to do on the map (realm_advice.gd)
local function price(cost)
    local out = {}
    if (cost.gold or 0) > 0 then table.insert(out, cost.gold .. " gold") end
    for _, g in C.GOODS do if (cost[g] or 0) > 0 then table.insert(out, cost[g] .. " " .. g) end end
    return table.concat(out, ", ")
end
M.price_text = price
function M.upgrade_problem(m, id, track, keep, stores)
    if not M.is_held(m, id) then return "not_held" end
    local nxt = M.track(m, id, track) + 1
    if nxt > L.max_track_level then return "max" elseif nxt > math.max(keep, 1) then return "keep" end
    local cost = C.track_cost(track, nxt)
    if (cost.gold or 0) > stores.gold then return "gold" end
    for _, g in C.GOODS do if (cost[g] or 0) > stores[g] then return "goods" end end
    return ""
end
function M.advice(m, keep, stores, at)
    local r = m.raid
    if r and r.begun_at < 0 and r.lands_at > at and M.is_held(m, r.territory) and M.defence(m, r.territory) < r.strength then
        return {kind = "defend", territory = r.territory, line = "A raid lands on " .. C.where(r.territory) .. " in " .. C.time_text(r.lands_at - at) .. " and its walls will not hold.", button = "Defend"}
    end
    local gold, cap = M.waiting(m)
    if cap > 0 and gold * 2 > cap then return {kind = "collect", territory = -1, line = gold .. " gold waits in the chests.", button = "Collect"} end
    local weak, low = nil, math.huge
    for _, id in m.held do
        if M.is_border(m, id) and not M.holds_itself(m, id) then
            local ratio = M.defence(m, id) / C.strength(C.land(id).threat)
            if ratio < low or (ratio == low and id < weak) then weak, low = id, ratio end
        end
    end
    local saving
    if weak then
        local pick, best = nil, 0
        for _, track in {"fort", "garrison"} do
            if M.upgrade_problem(m, weak, track, keep, stores) == "" then
                local score = (track == "fort" and L.defence_per_fort or L.defence_per_garrison) / C.track_cost(track, M.track(m, weak, track) + 1).gold
                if score > best then pick, best = track, score end
            end
        end
        if pick then
            local level = M.track(m, weak, pick) + 1
            return {kind = pick, track = pick, territory = weak, line = string.format("%s cannot hold itself. Raise its %s to %d: %s.", C.where(weak), C.title(pick), level, price(C.track_cost(pick, level))), button = "Raise " .. C.title(pick)}
        end
        saving = C.where(weak) .. " cannot hold itself, and its walls cost more than the Kingdom has or the Keep allows."
    end
    local yid, gain = nil, 0
    for _, id in m.held do
        if M.upgrade_problem(m, id, "yield", keep, stores) == "" then
            local lv, gov = M.track(m, id, "yield"), m.governors[id] ~= nil
            local more = C.pay_with(id, lv + 1, gov) - C.pay_with(id, lv, gov)
            if more > gain or (more == gain and yid and id < yid) then yid, gain = id, more end
        end
    end
    if yid then
        local level = M.track(m, yid, "yield") + 1
        return {kind = "yield", track = "yield", territory = yid, line = string.format("Raise Yield at %s to %d: %d gold more an hour for %s.", C.where(yid), level, gain, price(C.track_cost("yield", level))), button = "Raise Yield"}
    end
    if saving then return {kind = "save", territory = weak, line = saving, button = "Open card"} end
    if #m.held < C.land_limit(keep) then
        local easy
        for id = 0, #L.territories - 1 do
            if M.can_attack(m, id, keep) == "" and (not easy or C.land(id).threat < C.land(easy).threat) then easy = id end
        end
        if easy then return {kind = "attack", territory = easy, line = "Take " .. C.where(easy) .. ": the easiest land within reach.", button = "Open card"} end
    end
    return {kind = "none", territory = -1, line = "The realm is in order.", button = ""}
end
return M
