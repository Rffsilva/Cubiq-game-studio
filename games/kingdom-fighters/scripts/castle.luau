-- world: none
-- The courtyard: where everybody starts and comes home to. Its buildings, stores, banners and trophies show the Kingdom.
local C = require("realm_rules")
local R = require("realm")
local L = require("castle_layout")
local Go = require("go")
local Npcs = require("npcs")
local Castle = {}
local mods = {}
local function mod(name)
    if mods[name] == nil then local ok, m = pcall(require, name) mods[name] = ok and type(m) == "table" and m or false end
    return mods[name] or nil
end
local function call(name, fn, ...)
    local m = mod(name)
    if m and m[fn] then
        local ok, a, b = pcall(m[fn], ...)
        if ok then return a, b end
        game.log("castle " .. name .. "." .. fn .. ": " .. tostring(a))
    end
    return nil
end
local here, dry = {}, {}                        -- player -> true; player -> where they last stood out of the water
local shown, queue = {}, {}                     -- slot -> model standing there; slots to change

-- What stands in the slots ------------------------------------------------------------------------------------------------
local function stage(level) return level <= 0 and 0 or level < 4 and 1 or level < 8 and 2 or 3 end
local function fill(have, room) return have <= 0 and 0 or math.min(4, 1 + math.floor(3 * have / math.max(room, 1))) end
local LANDS = {scrapmoor = 1, barrowfields = 2, warcamp = 3, deepmoss = 4, ember_marches = 5, cinderspine = 6}
local HORNED = {"horn", "maw", "bull", "beast", "toad", "wyrm", "drake"}
local function trophy(d)
    if d.kind == "god" then return "mark" elseif d.kind == "deep" then return "depth" end
    for _, h in HORNED do if string.find(string.lower(tostring(d.what)), h, 1, true) then return "horns" end end
    return "skull"
end
local function wanted()
    local s = R.state()
    local out, room = {}, require("realm_state").storage(s)
    local keep, gate = stage(s.buildings.keep or 0), stage(s.buildings.walls or 0)
    out.keep_w, out.keep_e, out.gate_w, out.gate_e = "cs_keep_" .. keep, "cs_keep_" .. keep, "cs_gate_" .. gate, "cs_gate_" .. gate
    for _, b in {"watchtower", "barracks", "storehouse", "farm", "lumber_camp", "quarry"} do out[b] = "cs_" .. b .. "_" .. stage(s.buildings[b] or 0) end
    for i = 1, 6 do
        local e = s.estate[i]
        out["plot" .. i] = e and "cs_out_" .. e.id .. "_" .. (e.level < 3 and 1 or e.level < 5 and 2 or 3) or require("realm_state").estate_problem(s, i, "mill") == "" and "cs_plot_empty" or i <= 2 and "cs_plot_empty" or "cs_plot_closed"
    end
    for _, g in C.GOODS do out["pile_" .. g] = "cs_pile_" .. g .. "_" .. fill(s.goods[g] or 0, room) end
    local fished = 1e9
    for _, r in s.work do if r.session and r.session.yard == "work_pond" then fished = math.min(fished, R.now() - r.session.last) end end
    out.fish = "cs_fish_" .. (fished < 3600 and 4 or fished < 21600 and 3 or fished < 86400 and 2 or fished < 259200 and 1 or 0)
    out.kits = "cs_kits_" .. fill(s.siege_kits, C.trade.siege_kit_cap)
    out.steel = s.tempered > 0 and "cs_steel_" .. fill(s.tempered, C.trade.tempered_cap) or false
    out.feast = "cs_feast_" .. fill(#s.feasts, C.trade.table_max)
    local towns = require("realm_state").towns(s)
    out.crates = towns > 0 and "cs_crates_" .. math.min(towns, 4) or false
    out.order = #s.queue > 0 and "cs_order_1" or false
    out.board = "cs_board_" .. math.min(4, #s.deeds)
    local army = 0
    for _, n in s.army do army += n end
    out.muster = "cs_muster_" .. (army > 60 and 4 or army > 30 and 3 or army > 10 and 2 or army > 0 and 1 or 0)
    local n = {}
    for _, id in s.territories.held do local i = LANDS[C.land(id).land] if i then n[i] = (n[i] or 0) + 1 end end
    for i = 1, 6 do out["banner" .. i] = n[i] and "cs_banner_" .. i .. "_" .. (n[i] >= 6 and 6 or n[i] >= 3 and 3 or 1) or "cs_banner_none" end
    local std = "cs_standard_" .. 1 + math.min(3, s.level // 10)
    out.standard_w, out.standard_e = std, std
    local k = 0
    for i = #s.deeds, 1, -1 do
        local d = s.deeds[i]
        if k < 6 and (d.kind == "boss" or d.kind == "god" or d.kind == "deep") then k += 1 out["trophy" .. k] = "cs_trophy_" .. trophy(d) end
    end
    for i = k + 1, 6 do out["trophy" .. i] = "cs_trophy_none" end
    return out
end
local function look_again()
    for slot, name in wanted() do if shown[slot] ~= name then queue[slot] = name end end
end
local function build_next()
    local n = 0
    for slot, name in queue do
        queue[slot] = nil
        local s, first = L.slots[slot], shown[slot] == nil
        shown[slot] = name
        game.box({x = s.x - s.w / 2, y = 0, z = s.z - s.d / 2}, {x = s.x + s.w / 2, y = s.h, z = s.z + s.d / 2}, nil)
        if name then
            local ok, err = pcall(game.stamp, name, {x = s.x, y = 0, z = s.z})
            if not ok then game.log("castle: " .. name .. ": " .. tostring(err)) end
        end
        if not first and #game.players() > 0 then
            for q = -1, 1 do game.effect("dust", {x = s.x + q * s.w / 3, y = 0.5, z = s.z + s.d / 2}, {x = 0, y = 1, z = 0}) end
            if string.find(name or "", "keep") or string.find(name or "", "barracks") then call("sound", "cue", "castle_build", {x = s.x, y = 1, z = s.z}) end
        end
        n += 1
        if n >= 4 then return end
    end
end
Castle.shown = shown

-- Coming and going ----------------------------------------------------------------------------------------------------------
local function clear_of(p)                      -- a free place near the spawn, so that a party does not stand in one spot
    local i = 0
    for q in here do if q ~= p then i += 1 end end
    local a = i * 2.4
    return {x = L.spawn.x + (i > 0 and math.cos(a) * 1.4 or 0), y = 0.1, z = L.spawn.z + (i > 0 and math.sin(a) * 1.4 or 0)}
end
function Castle.enter(party, opts)
    for _, p in party.members do
        here[p] = true
        local at = L.spawn
        local e = opts.at and L.spots[opts.at]
        local pos = e and {x = e.x, y = 0.1, z = e.z} or clear_of(p)
        local f = call("player", "fighter", p)
        if f then
            call("fight", "enter", f, "castle", pos)
            call("fight", "renew", f)               -- home heals
        else game.move(p, pos, -90) end
        call("sound", "place", p, "courtyard")
        call("quests", "bump", p, "castle_home", 1)
    end
end
function Castle.leave(p)
    here[p], dry[p] = nil, nil
    call("trades", "stop", p)
    call("ui", "interact", p, nil)
end
function Castle.is_here(p) return here[p] == true end
function Castle.start()
    Go.register("castle", Castle)
    R.on_change(look_again)
    look_again()
    Npcs.sign("work_farm", function(p) return call("trades", "plate", p, "work_farm") end)
    for _, id in C.YARDS do Npcs.sign(id, function(p) return call("trades", "plate", p, id) end) end
    Npcs.sign("storehouse", function()
        local s, room = R.state(), C.commas(require("realm_state").storage(R.state()))
        return "food " .. C.commas(s.goods.food or 0) .. ", timber " .. C.commas(s.goods.timber or 0) .. ", stone " .. C.commas(s.goods.stone or 0) .. " of " .. room
    end)
    for _, id in {"barracks", "farm", "lumber_camp", "quarry"} do Npcs.sign(id, function() return "level " .. R.building(id) end) end
    for i = 1, 6 do Npcs.sign("plot" .. i, function() local e = R.state().estate[i] return e and C.title(e.id) .. ", level " .. e.level or "free ground" end) end
    Npcs.sign("table", function() local q = R.state().queue return #q == 0 and "no order is being built" or C.title(q[1].id) .. ", " .. C.time_text(q[1].stop - R.now()) .. " left" end)
    Npcs.sign("throne", function(p) return require("realm_state").reward_waiting(R.state(), R.member(p)) and "a reward waits" or "Kingdom level " .. R.level() end)
    Npcs.sign("feast", function() local n = #R.state().feasts return n == 0 and "the table is empty" or n .. (n == 1 and " feast is set" or " feasts are set") end)
    Npcs.sign("board", function() local d = R.state().deeds return d[#d] and R.deed_text(d[#d]) or "no deeds yet" end)
    Npcs.handle("feast", function(p) R.eat(p) return true end)
    Npcs.handle("stands", function(p) call("duel", "watch", p) return mod("duel") ~= nil and mod("duel").watch ~= nil end)
    for i = 0, 1 do Npcs.handle("duel" .. i, function(p) return mod("duel") ~= nil and mod("duel").mark ~= nil and call("duel", "mark", p, i) ~= false end) end
end
function Castle.kingdom_changed() look_again() end
function Castle.join(p)
    -- The front door (ui) sends new players here; without it they come straight in.
    local UI = mod("ui")
    if not (UI and UI.has and UI.has("title")) then Go.to(p, "castle", {alone = true}) end
end
-- The banks of the pond and the moat are steep: who falls in climbs out where they last stood dry.
local beat = 0
local function out_of_water()
    for p in here do
        local e, m = game.entity(p), game.motion(p)
        if e and m and Go.place(p) == "castle" then
            local d = dry[p] or {}
            dry[p] = d
            if e.pos.y > -0.2 then
                d.wet = nil
                if m.on_ground then d.old, d.new = d.new or e.pos, e.pos end
            else
                d.wet = (d.wet or 0) + 1
                if d.wet >= 3 and d.old then
                    d.wet = nil
                    local f, pos = call("player", "fighter", p), {x = d.old.x, y = d.old.y + 0.05, z = d.old.z}
                    if f then call("fight", "warp", f, pos) else game.move(p, pos) end
                end
            end
        end
    end
end
local slow = 0
function Castle.tick(dt)
    beat += 1
    if beat % 12 == 0 then out_of_water() end
    if next(queue) then build_next() end
    slow += dt
    if slow >= 30 then slow = 0 look_again() end   -- the pond's fish grow old without a change
    for p in here do
        local e = game.entity(p)
        if e and (e.pos.y < -2 or e.pos.y > 20 or math.abs(e.pos.x) > 112 or math.abs(e.pos.z) > 112) and Go.place(p) == "castle" then
            local f, pos = call("player", "fighter", p), {x = L.spawn.x, y = 0.1, z = L.spawn.z}
            if f then call("fight", "warp", f, pos) else game.move(p, pos, -90) end
        end
    end
end
return Castle
