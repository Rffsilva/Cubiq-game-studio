-- world: none
-- Moves a party between places. A place is a module with enter(party, opts) and leave(p, why).
local Party = require("party")
local Go = {}
local places, at = {}, {}
local FADE, SETTLE = 0.35, 0.8
function Go.register(name, mod) places[name] = mod end
function Go.place(p) local a = at[p] if a then return a.name, a.opts end return nil end
function Go.mod(p) local a = at[p] return a and places[a.name] end
local function fade(p, dark) game.ui_set(p, "fade", dark and 1 or nil) end
function Go.to(p, name, opts)
    local mod = places[name]
    if not mod then return false end
    local party = Party.of(p)
    if party.leader ~= p and not (opts and opts.alone) then return false end
    local who = opts and opts.alone and {p} or table.clone(party.members)
    for _, m in who do fade(m, true) end
    game.after(FADE, function()
        local here = {}
        for _, m in who do
            if game.entity(m) then
                local old = at[m]
                if old and places[old.name] and places[old.name].leave then places[old.name].leave(m, "travel") end
                at[m] = {name = name, opts = opts or {}}
                table.insert(here, m)
            end
        end
        if #here > 0 then mod.enter({leader = here[1], members = here, size = #here}, opts or {}) end
        -- The place's sounds, figures and floor load behind the dark.
        game.after(SETTLE, function() for _, m in here do fade(m, false) end end)
    end)
    return true
end
function Go.home(p, why) return Go.to(p, "castle", {alone = true, why = why}) end
function Go.gone(p)
    local a = at[p]
    at[p] = nil
    if a and places[a.name] and places[a.name].leave then places[a.name].leave(p, "gone") end
end
return Go
