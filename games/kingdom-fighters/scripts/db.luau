-- world: none
-- The original's data. A file of it is read the first time something in it is asked for.
local DB = {}
local index = require("d_index")
local defaults = require("d_defaults")
local groups, metas, ids = {}, {}, {}

local function meta(class)
    local m = metas[class]
    if not m then
        m = {__index = defaults[class] or {}}
        metas[class] = m
    end
    return m
end
local function dress(t)
    if t._class then setmetatable(t, meta(t._class)) end
    for _, v in t do if type(v) == "table" and getmetatable(v) == nil then dress(v) end end
    return t
end
local function group(name)
    local g = groups[name]
    if g then return g end
    g = {}
    for _, file in index[name] or {} do
        for path, v in require(file) do g[path] = type(v) == "table" and dress(v) or v end
    end
    groups[name] = g
    return g
end

-- The big files are read one by one in the first seconds, so that no fight stops for one (a boss's kit takes 11 ms).
local SOON = {"units", "bosses", "specials", "supers", "weapons", "races", "statuses", "weapon_moves", "armor", "uniques", "loot", "world"}
function DB.warm()
    if #SOON > 0 and game.time_left() > 38 then
        local name = table.remove(SOON, 1)
        if index[name] and not groups[name] then group(name) end
    end
    return #SOON > 0
end
function DB.get(path)
    local g = string.match(path, "^([^/]+)/") or "config"
    return group(g)[path]
end
-- A reference in the data ("@specials/fireball") or the thing itself.
function DB.ref(v)
    if type(v) == "string" and string.sub(v, 1, 1) == "@" then return DB.get(string.sub(v, 2)) end
    if type(v) == "table" then return v end
    return nil
end
function DB.refs(list)
    local out = {}
    for _, v in list or {} do local r = DB.ref(v) if r then table.insert(out, r) end end
    return out
end
function DB.list(name)
    local out = {}
    for path in group(name) do table.insert(out, path) end
    table.sort(out)
    return out
end
function DB.json(name) return group("j_" .. name) end
function DB.by_id(name, id)
    local m = ids[name]
    if not m then
        m = {}
        -- Moves share ids with nothing, so the first by path wins the same way every time.
        for _, path in DB.list(name) do
            local v = group(name)[path]
            if type(v) == "table" and v.id and v.id ~= "" and not m[v.id] then m[v.id] = v end
        end
        ids[name] = m
    end
    return m[id]
end
function DB.copy(a, changes)
    local c = table.clone(a)
    for k, v in changes or {} do c[k] = v end
    return setmetatable(c, getmetatable(a))
end
return DB
