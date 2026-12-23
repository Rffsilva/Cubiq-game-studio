-- world: none
-- Up to four fighters who go out together.
local Party = {MAX = 4}
local of, invites = {}, {}
local function alone(p) of[p] = {leader = p, members = {p}, size = 1} return of[p] end
function Party.of(p) return of[p] or alone(p) end
function Party.leave(p)
    local g = Party.of(p)
    local i = table.find(g.members, p)
    if i then table.remove(g.members, i) end
    g.size = #g.members
    if g.leader == p then g.leader = g.members[1] end
    return alone(p)
end
function Party.join(p, other)
    local g = Party.of(other)
    if g.size >= Party.MAX or table.find(g.members, p) then return false end
    Party.leave(p)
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
    if i and i.till > game.time() and game.entity(i.from) then return i.from end
    invites[p] = nil
    return nil
end
function Party.accept(p)
    local from = Party.invited(p)
    invites[p] = nil
    return from ~= nil and Party.join(p, from)
end
function Party.gone(p) Party.leave(p) of[p] = nil invites[p] = nil end
return Party
