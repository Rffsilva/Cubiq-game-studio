-- Who looks like what. Every character, creature and boss is named here and nowhere
-- else: to swap the voxel models for others, change the rig names (and, if the new
-- clips have other names or timings, the clip tables below).
-- world: none
local C = {}

-- the hero: what the player plays, and when each move lands (seconds)
C.hero = {
    rig = "wick",
    lantern = {part = "lantern_r", model = "pole_lantern_%s", offset = {-0.043, 0.004, -0.002}, turn = {0, 0, -100.2}},
    swings = {
        {clip = "swing_1", len = 0.60, hit = 0.30, damage = 14, reach = 1.5, radius = 1.55, sound = "swing_1"},
        {clip = "swing_2", len = 0.60, hit = 0.28, damage = 14, reach = 1.5, radius = 1.55, sound = "swing_2"},
        {clip = "slam", len = 0.80, hit = 0.49, damage = 28, reach = 1.7, radius = 2.1, sound = "slam", heavy = true},
    },
    cast = {clip = "cast", len = 0.40, hit = 0.19},
    throw = {clip = "throw", len = 0.50, hit = 0.26},
    light = {clip = "light", len = 1.3, hit = 0.68},
    dodge = {clip = "dodge", len = 0.50},
}

C.people = {
    bram = {rig = "bram", name = "Bram"}, etta = {rig = "etta", name = "Etta"}, hob = {rig = "hob", name = "Hob", idle = "hammer",
        -- when his hammer lands in the clip and how hard, and where the iron lies: ahead of his feet and above them
        work = {len = 5.2, hits = {{0.75, 1}, {1.65, 0.85}, {2.55, 1}, {3.13, 0.5}}, sound = "anvil", spark = "hit_spark", ahead = 0.84, up = 1.05}},
    oda = {rig = "oda", name = "Sister Oda"}, pip = {rig = "pip", name = "Pip"}, tam = {rig = "tam", name = "Tam", idle = "sit"},
    maren = {rig = "maren", name = "Maren", idle = "sit"}, soot = {rig = "soot", name = "Soot", idle = "sit"},
}

-- creatures of the dark: the clip that attacks, when it hits, how they move
C.foes = {
    gloomling = {rig = "gloomling", name = "gloomling", hp = 34, height = 0.95, width = 0.6, walk = 1.1, run = 3.7, sight = 13, near = 1.5,
        attacks = {{clip = "attack", len = 1.12, hit = 0.55, damage = 9, reach = 1.0, radius = 1.0, lunge = 3.4, sound = "claw"}}, wait = {1.0, 2.0},
        spawn = 1.5, dead = 1.4, hurt = 0.42, drops = 2, voice = "gloomling_voice", die = "gloomling_die"},
    spitter = {rig = "spitter", name = "spitter", hp = 46, height = 1.5, width = 0.7, walk = 1.0, run = 2.2, sight = 18, near = 11, far = 4.5,
        attacks = {{clip = "attack", len = 1.25, hit = 0.65, damage = 11, shot = true}}, wait = {1.6, 2.8},
        spawn = 1.6, dead = 1.6, hurt = 0.45, drops = 3, voice = "gloomling_voice", die = "gloomling_die"},
    husk = {rig = "husk", name = "husk", hp = 130, height = 2.1, width = 0.9, walk = 0.9, run = 1.9, sight = 14, near = 2.5, heavy = true,
        attacks = {
            {clip = "attack", len = 2.35, hit = 1.13, damage = 24, reach = 1.9, radius = 1.5, sound = "husk_slam", ring = true},
            {clip = "sweep", len = 1.75, hit = 0.78, damage = 17, reach = 1.2, radius = 2.1, sound = "swing_1"}}, wait = {1.0, 1.8},
        spawn = 2.4, dead = 2.5, hurt = 0.6, drops = 7, voice = "husk_groan", die = "husk_groan",
        steps = {sound = "husk_step", volume = 0.6, walk = {len = 1.4, pace = 0.61, down = {0.1, 0.5}}, run = {len = 0.92, pace = 1.4, down = {0.1, 0.5}}}},
    moth = {rig = "moth", name = "dust moth", hp = 10, height = 0.5, width = 0.5, walk = 2.4, run = 4.2, sight = 30, near = 1.1, flies = 1.2,
        attacks = {{clip = "run", len = 0.5, hit = 0.25, damage = 5, reach = 0.6, radius = 0.9}}, wait = {0.8, 1.6},
        spawn = 0.1, dead = 0.9, hurt = 0.1, drops = 1, voice = "moth_wing", die = "moth_wing"},
}

-- hit: what a blow on it sounds like; steps: when a foot comes down in its walk and run (share of the clip)
C.bosses = {
    bellringer = {rig = "bellringer", name = "THE DROWNED BELLRINGER", height = 4, width = 1.8, walk = 1.4, run = 2.9, hit = "hit_gloom",
        steps = {sound = "bell_step", volume = 0.7, walk = {len = 2.0, pace = 0.8, down = {0.1, 0.5}}, run = {len = 1.36, pace = 1.65, down = {0.1, 0.55}}}},
    cinder = {rig = "cinder", name = "OLD CINDER", height = 4.5, width = 2.2, walk = 1.2, run = 2.7, hit = "hit_rock",
        steps = {sound = "cinder_step", volume = 0.4, walk = {len = 1.7, pace = 0.75, down = {0.15, 0.6}}, run = {len = 1.1, pace = 1.62, down = {0.15, 0.55}}}},
    vane = {rig = "vane", name = "THE VANE", height = 4.2, width = 1.8, walk = 1.9, run = 4.4, hit = "hit_iron",
        steps = {sound = "vane_stomp", volume = 0.3, walk = {len = 1.1, pace = 0.94, down = {0, 0.55}}, run = {len = 0.66, pace = 2.58, down = {0, 0.5}}}},
    mothking = {rig = "mothking", name = "THE MOTH KING", height = 4.5, width = 2.4, walk = 3, run = 6, hit = "hit_gloom", hover = "moth_hover"},
}
return C
