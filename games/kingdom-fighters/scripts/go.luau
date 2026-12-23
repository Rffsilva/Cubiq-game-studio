-- world: none
-- Moves a party between places. A place is a module with enter(party, opts) and leave(p, why).
local Party = require("party")
local Go = {}
local places, at = {}, {}
local FADE, SETTLE = 0.35, 0.8
function Go.register(name, mod) places[name] = mod end
function Go.place(p) local a = at[p] if a then return a.name, a.opts end return nil end
function Go.mod(p) local a = at[p] return a and places[a.name] end
local function ui(fn, ...) local ok, UI = pcall(require, "ui") if ok and UI[fn] then UI[fn](...) end end
local function tell(p, text, kind) ui("toast", p, text, kind) end
local function fade(p, dark) game.ui_set(p, "fade", dark and 1 or nil) end
function Go.to(p, name, opts)
    local mod = places[name]
    if not mod then return false end
    local party = Party.of(p)
    if party.leader ~= p and not (opts and opts.alone) then return false end
    local who = {p}
    if not (opts and opts.alone) then
        -- Who is home or beside the leader goes along; a friend busy elsewhere is not torn away and may follow.
        local from = at[p] and at[p].name
        for _, m in party.members do
            local a = at[m]
            if m ~= p and a and (a.name == "castle" or a.name == from) then table.insert(who, m)
            elseif m ~= p and game.entity(m) then tell(m, "Your party has set out. Esc, Party: go to them.") end
        end
    end
    for _, m in who do fade(m, true) end
    game.after(FADE, function()
        local here = {}
        local friend = opts and opts.follow
        if friend and (not at[friend] or at[friend].name ~= name or mod.open(friend) ~= "") then
            fade(p, false)
            tell(p, "Your friend has moved on.", "bad")
            return
        end
        for _, m in who do
            if game.entity(m) then
                local old = at[m]
                ui("close", m)
                if old and places[old.name] and places[old.name].leave then places[old.name].leave(m, "travel") end
                at[m] = {name = name, opts = opts or {}}
                table.insert(here, m)
            end
        end
        -- A place that still has to be built answers true and lifts the dark itself.
        if #here > 0 and mod.enter({leader = here[1], members = here, size = #here}, opts or {}) == true then return end
        -- The place's sounds, figures and floor load behind the dark.
        game.after(SETTLE, function() for _, m in here do fade(m, false) end end)
    end)
    return true
end
function Go.can_follow(friend) local mod = Go.mod(friend) return mod ~= nil and (mod.open ~= nil or at[friend].name == "castle") end
-- To where a friend is right now: a place that takes latecomers answers open(friend) with "" or why not.
function Go.follow(p, friend)
    local a = at[friend]
    local mod = a and places[a.name]
    if a and at[p] and a.name == "castle" and at[p].name ~= "castle" then return Go.home(p, "party") and "" end
    if not mod or not mod.open then return "Nobody can follow there." end
    local why = mod.open(friend)
    if why ~= "" then return why end
    local opts = table.clone(a.opts)
    opts.alone, opts.follow = true, friend
    return Go.to(p, a.name, opts) and "" or "The way is shut."
end
function Go.home(p, why) return Go.to(p, "castle", {alone = true, why = why}) end
function Go.gone(p)
    local a = at[p]
    at[p] = nil
    if a and places[a.name] and places[a.name].leave then places[a.name].leave(p, "gone") end
end
return Go
