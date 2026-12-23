-- Test only: bakes every Skill of every tree with each capstone and with every node, and logs what fails.
local DB = require("db")
local B = require("sk_bake")
local T = {}
function T.run()
    local trees = DB.json("skill_trees").trees
    local n, bad = 0, 0
    for path, tree in trees do
        local skill = B.live((string.gsub(string.gsub(path, "^res://data/", ""), "%.tres$", "")))
        if not skill then game.log("no data for " .. path) continue end
        local plain, caps = {}, {}
        for _, node in tree.nodes do
            if node.capstone then table.insert(caps, node.id) else for _ = 1, node.ranks or 1 do table.insert(plain, node.id) end end
        end
        local sets = {plain}
        for _, c in caps do table.insert(sets, {c}) local all = table.clone(plain) table.insert(all, c) table.insert(sets, all) end
        for _, picks in sets do
            coroutine.yield()
            n += 1
            local ok, err = pcall(function()
                local fx = B.fx_of(skill, picks)
                local a = B.from_fx(skill, fx, picks)
                assert(a.id == skill.id)
                B.effective(skill, {}, 20)
            end)
            if not ok then bad += 1 if bad < 60 then game.log(path .. " " .. table.concat(picks, ",") .. ": " .. tostring(err)) end end
        end
    end
    game.log("bakes " .. n .. ", failed " .. bad)
end
local co = coroutine.create(T.run)
-- One bake a resume; stops for this tick when half the script time is gone.
function T.tick()
    local n = 0
    while coroutine.status(co) ~= "dead" and n < 25 do
        n += 1
        local ok, err = coroutine.resume(co)
        if not ok then game.log(tostring(err)) end
    end
end
return T
