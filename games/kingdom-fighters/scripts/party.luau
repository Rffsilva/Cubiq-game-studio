-- world: none
-- Up to four fighters who go out together.
local Party = {MAX = 4}
local of, invites = {}, {}
local function alone(p) of[p] = {leader = p, members = {p}, size = 1} return of[p] end
local function name(p)
    local ok, S = pcall(require, "sheet")
    local c = ok and S.char and S.char(p)
    return c and c.name or (game.entity(p) or {}).name or "A fighter"
end
local function tell(p, text, kind)
    local ok, UI = pcall(require, "ui")
    if ok and UI.toast and game.entity(p) then UI.toast(p, text, kind) end
end
function Party.of(p) return of[p] or alone(p) end
function Party.leave(p)
    local g = Party.of(p)
    local i = table.find(g.members, p)
    if i then table.remove(g.members, i) end
    g.size = #g.members
    local led = g.leader == p
    if led then g.leader = g.members[1] end
    for _, m in g.members do tell(m, name(p) .. " left the party." .. (led and (g.leader == m and " You lead now." or " " .. name(g.leader) .. " leads now.") or "")) end
    return alone(p)
end
-- The leader sends somebody away.
function Party.kick(p, other)
    local g = Party.of(p)
    if g.leader ~= p or p == other or not table.find(g.members, other) then return false end
    Party.leave(other)
    tell(other, "The leader sent you out of the party.", "bad")
    return true
end
function Party.join(p, other)
    local g = Party.of(other)
    if g.size >= Party.MAX or table.find(g.members, p) then return false end
    Party.leave(p)
    for _, m in g.members do tell(m, name(p) .. " joined the party.", "good") end
    table.insert(g.members, p)
    g.size = #g.members
    of[p] = g
    return true
end
function Party.invite(p, other)
    invites[other] = {from = p, till = game.time() + 60}
    local ok, quests = pcall(require, "quests")
    if ok and quests.bump then quests.bump(p, "friend_link", 1) end
end
function Party.invited(p)
    local i = invites[p]
    if i and i.till > game.time() and game.entity(i.from) and not table.find(Party.of(p).members, i.from) then return i.from end
    invites[p] = nil
    return nil
end
function Party.accept(p)
    local from = Party.invited(p)
    invites[p] = nil
    return from ~= nil and Party.join(p, from)
end
function Party.decline(p)
    local from = Party.invited(p)
    invites[p] = nil
    if from then tell(from, name(p) .. " stays behind for now.") end
end
function Party.gone(p) Party.leave(p) of[p] = nil invites[p] = nil end
return Party
