-- A held moment of a fight, for looking at fight styles.
local function put(name, x, y, z, yaw, clip, scale)
    local id = game.spawn { kind = name, name = name, pos = { x = x, y = y, z = z }, rig = name, model = name, yaw = yaw, scale = scale }
    if clip then game.play(id, clip) end
end
game.on("join", function()
    put("cat", 0, 10, 0, 0, "strike")
    put("wasp", 2.7, 10.5, -0.9, 205, "hurt")
    put("slash", 2.15, 9.7, 0.15, 25)
    for i = 1, 9 do
        local a = i * 2.4
        put("rock", 1.2 + math.cos(a) * (1.8 + i * 0.22), 11 + math.sin(a) * (1.3 + i * 0.12), -1.6 + math.sin(i * 5.1) * 1.8, i * 70, nil, 0.4 + (i % 3) * 0.3)
    end
end)
