# Emberwick: the design every builder follows

A story adventure for one player, 30 to 45 minutes. Third person, night,
painterly voxels: deep blue-teal dark, warm amber light. The dark is what
the player fights; light is what they win. Every lamp lit makes the island
a little brighter; after each flame the sky moves from midnight toward dawn,
and the ending is a sunrise.

**Story.** The great light of Emberwick has burned for 300 years. Tonight the
Moth King came and drank it. The old keeper, Maren, climbed up and did not
come down. You are Wick, the apprentice: blown off the tower, washed up on
the beach with your lamplighter's pole (a staff with a lantern on its end).
Its three true flames were carried off into the dark places of the island.
Bring them home, open the keepers' gate, climb, and light the lamp.

**The three flames** (each a power, each opens the next place)
1. **Tide flame** (blue, #58c8ff), in the drowned village Low Wick: turns
   water to ice you can run on, for a while. Boss: the Drowned Bellringer.
2. **Blast flame** (orange-red, #ff6a2a), in Rootdeep mine: a thrown fire bomb
   that breaks `cracked_rock`. Boss: Old Cinder, a coal golem.
3. **Gale flame** (green-white, #a8ffd0), on the Windspire cliffs: glide, and
   ride the updrafts. Boss: the Vane, a giant iron weathercock come alive.
Then the lighthouse uses all three, and on its top waits the **Moth King**.

**The black water.** At night the sea and the lagoon belong to the dark:
swimming hurts and after 3 seconds throws you back to the last dry ground.
So water is a wall until you can freeze it.

## Scale and rules for building

- One voxel is 1/16 m. Hero 1.75 m tall, radius 0.3. Walks up steps of 0.5 m,
  jumps 1.35 m high and about 3.5 m far when running. Doors at least 1.3 x 2.4 m,
  corridors 2.5 m wide or more, ceilings 3 m or more (the camera floats
  3.8 m behind the hero): arenas and rooms you fight in at least 14 m across
  and 6 m high.
- The sea and the lagoon have their surface at y = 0. The world outside what we
  build is endless water below y = 0. The ground is solid down to y = -16.
- `land/terrain.py` holds the map: places, roads, `ground(x, z)`. **Never
  change it**; ask the lead. Yaw in degrees: 0 = +x (east), 90 = +z (south),
  180 = west, 270 = north.
- Paint with `lib/canvas.py`: `Brush` boxes and numpy formulas, `World.put`.
  `AIR` cuts holes into the hill or the ground (tunnels, cellars).
- `cracked_rock` (material name exactly that) is what bombs break. `ice_melt`
  is what the game uses for ice: never use it yourself.
- Water in a building or cave: the material `water` (liquid) at any height.
- Real things are never one flat colour: mix 3 to 5 close colours by noise,
  put dirt and moss low down, wear on edges, snow nowhere. Break up big flat
  walls with beams, stones, windows, buttresses, ivy, ropes, boxes, barrels.
  Curves, leaning, broken edges: a hand-made look, never a box with a roof.
- Light: `glow` materials light what is around them. Warm lamps and windows
  (`lamp_glow`, `window_glow`) mean safe. Teal (`gloom_glow`) means danger.
- Lamps the player lights must be **unlit** in the world: do not put them in
  yourself, list them in places (kind `lamp`); the game stands them there.

## Shared materials (same name, same colour everywhere)

    grass_a #3d5c3a  grass_b #46683f  grass_c #35523a  grass_d #547548
    dirt_a #5b4937   dirt_b #6a5641   path_a #857058   path_b #937d62  path_c #766350
    sand_a #b7a37c   sand_b #a8956f   sand_c #c4b28c
    rock_a #636a70   rock_b #555c63   rock_c #727980   rock_d #4a5158  rock_moss #51624a
    stone_a #7d8184  stone_b #6e7377  stone_c #8b8e8e  stone_gap #3c4146
    wood_a #6d4f38   wood_b #5d432f   wood_c #7c5c42   wood_dark #35281f wood_wet #42382f
    plaster_a #cfc3a8 plaster_b #bfb296  thatch_a #9b8350 thatch_b #87713f
    slate_a #46525e  slate_b #526070  slate_c #3b4650
    iron #34383d (metal)  rust #7a4630  brass #b08a45 (metal, rough .35)
    rope #b8a27a     canvas_red #8f3a30  canvas_blue #3b5a78  canvas_cream #d8cbaa
    leaf_a #2f5138   leaf_b #3b6342   leaf_c #274533   bark_a #4b3b30  bark_b #594738
    window_glow #ffb765 glow .55      lamp_glow #ffcf86 glow .95
    gloom_glow #3be0c8 glow .6        crystal_blue #6fd0ff glow .5
    cracked_rock #8a6a52              water (built in)

Get them from `lib/mats.py` (`from mats import *`). Add your own beside them.

## Places: what each part hands over

Every land module `land/<part>.py` has `build(w)` (paints into the canvas) and
`PLACES`, a list of dicts the game turns into things:
`dict(kind=..., name=..., pos=(x, y, z), yaw=..., **more)`, y = the floor.

Kinds: `lamp` (a lamp to light; also the checkpoint: 5 to 8 a zone, always one
right before a boss and near every hard part), `chest` (`item`: glimmers,
heart, page, oil), `enemy` (`what`: gloomling, spitter, husk; groups of 2 to 4,
more later in the zone), `boss_arena` (centre, `radius`), `flame` (the pedestal
where the flame waits, behind or after the boss), `brazier` (lit by any flame
bolt, `group` = which door it opens), `door` (`group`, `size`, `model` hint:
the game stands a solid door there and lifts it when all braziers of the group
burn), `updraft` (`radius`, `top` = height it carries to), `glimmers` (floating
lights to collect, 3 to 8 as a trail that shows the way), `sign` (`text`),
`npc` (`who`), `sound` (`what`: wind, water, fire, drips, creak...; `radius`),
`fall_back` (a trigger: `size`, `to`: where someone who falls in comes back),
`view` (a camera that shows the place at its best: `pos`, `look`), `prop`
(`model`, for things that move).

The places must make a level: a clear way in, something to see from far away,
2 or 3 small lessons with the zone's power before a hard use of it, one or two
hidden corners with a chest, a way back that is quicker than the way in.

## The parts

| part | bounds (x0, z0, x1, z1) | what |
|---|---|---|
| nature | everywhere | the ground itself, sea bed, beaches, trees, bushes, grass, rocks, roads (lead) |
| village | -60, 60, 45, 150 | Wickhaven: 9 or 10 crooked cottages, inn, bakery, smithy, chapel, square with a fountain, harbour with piers and boats, mill; the beach and wreck where it starts (-36, 124) |
| lowwick | -152, -45, -52, 62 | the drowned village in the lagoon |
| mine | 60, -28, 152, 70 | Rootdeep: the way in at (78, 22) facing west, tunnels and halls inside the hill (y -14 to 24) |
| cliffs | 28, -150, 152, -48 | Windspire: the rockfall at (46, -54), rope bridges, spires up to y 62, the ruined windmill, the Vane's arena on top |
| tower | -45, -165, 45, -62 | the keepers' gate (0, -76), great stair, keepers' yard and garden, the lighthouse (0, -122): inside climb and the lamp room arena on top |

## The cast (cast/)

Clay models (`cast/clay/<name>.clay`) and Kata or key-by-key clips. All face +x.
The game plays clips by name; `idle walk run jump fall` play by themselves.
Everything must read as a silhouette at night: lighter rims, glowing eyes or lamps.

| rig | who | height | clips besides idle, walk, run |
|---|---|---|---|
| wick | the hero, 16, in a too-big oilskin coat, scarf, messy hair, carrying the lamplighter's pole (1.7 m staff, hook and glowing lantern at its end) in the right hand | 1.75 | sprint jump fall swing_1 swing_2 slam cast throw dodge hurt dead glide light (reaches the pole up to a lamp) rest cheer |
| maren | the old keeper, white braid, keeper's coat | 1.7 | sit talk |
| bram | old fisherman, pipe, yellow hat | 1.75 | talk |
| etta | round baker, apron | 1.6 | talk |
| hob | broad smith, leather apron, hammer | 1.85 | talk hammer |
| oda | tall thin chapel sister, dark robe, candle | 1.8 | talk |
| pip | child of 8, oversized boots | 1.2 | talk wave |
| tam | miner, helmet with a dead lamp, limping | 1.7 | talk sit |
| soot | Pip's black cat, green eyes | 0.35 | sit |
| gloomling | small hunched creature of soot and moth fuzz, two teal eyes, long claws | 0.95 | attack hurt dead spawn (rises out of the ground) |
| spitter | a stalk-legged moth grub that rears up and spits teal fire | 1.5 | attack hurt dead spawn |
| husk | a drowned lamplighter: heavy, barnacles, chain and lamp dragging | 2.1 | attack (slow overhead) sweep hurt dead spawn |
| moth | a hand-sized dust moth of the swarm, wings beat | 0.5 | (idle = flying) |
| bellringer | boss 1: giant drowned man with a church bell for a head or on a chain as a flail | 4 | slam sweep toll stuck (feet frozen) hurt dead |
| cinder | boss 2: hulking golem of coal and mine timbers, fire in its cracks, stone plates that can come off (parts `plate_1` to `plate_3`) | 4.5 | punch stomp throw roar open (plates off, core shows) dead |
| vane | boss 3: iron weathercock, rust and brass, arrow tail, one leg a broken pole | 4.2 | peck gust leap stunned dead |
| mothking | last boss: pale crowned moth, fur mantle, eye spots like lamps on the wings, 9 m across | 4.5 | (idle = hovering) dive dust shriek stunned (on the ground) dead |

An attack clip shows a clear wind-up of 0.35 s or more (0.6 s or more for bosses),
and carries an `event ... hit` at the moment it lands. `cast/clips.json` lists for each
rig and clip: length, hit times, looping.

## Sound (sound/)

Hum sources, one file each, `sound/<name>.hum`; loops end where they begin.
Effects: swing_1 swing_2 slam hit_gloom hurt_wick lamp_light brazier_light bolt_ember
bolt_tide freeze ice_crack bomb_throw boom rock_break gust glide dodge glimmer chest_open
heart_up page_found ui_ok ui_move door_open gloomling_voice gloomling_die spit husk_groan
husk_slam bell_toll bell_slam cinder_roar cinder_step cinder_crack vane_screech vane_stomp
vane_flap moth_wing moth_shriek moth_dust flame_won checkpoint quest_done low_health
cat_meow black_water anvil claw rise husk_step bell_step hit_rock hit_iron dark_closes
cat_purr. Sounds heard often have more takes, `<name>_1`, `<name>_2`...: the engine plays them in
turn. A sound that belongs to a movement waits `U.SEEN` (0.1 s), as figures are drawn that much
late. Loops (2 to 12 s): sea wind fire drips tower_creak glide_wind moth_hover. Music, seamless
loops of 30 s or more where the engine allows, else as long as it does: m_night (title and
beach: lonely, music-box and low strings), m_village (small, warm, a waltz), m_lowwick (drowned
bells, slow), m_mine (low pulse, knocks), m_cliffs (open fifths, flute, wind), m_tower (climbing,
growing), m_boss (driving, 6/8), m_mothking (the biggest: choir, the main theme turned dark),
m_dawn (the main theme, whole and bright). All share one theme: a rising 5-note call.
