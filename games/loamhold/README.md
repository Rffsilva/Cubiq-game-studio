# Loamhold

A game made with [Cubiq](https://github.com/Rffsilva/Cubiq-Engine), the voxel engine.

A survival game in a world of whole blocks: mine, craft, build, farm, go
down for ore, and get home before dark.

| Key | What it does |
|---|---|
| W A S D, Space, Shift | Walk, jump, run |
| Left click (hold) | Mine, or hit |
| Right click (hold) | Place, open, eat, draw the bow, put on armour |
| E | Inventory and crafting (Shift+click moves a stack quickly) |
| 1 to 9, wheel | Pick what to hold |
| Q | Drop one |
| R | The special move of the suit you wear |
| Esc | The pause menu: the keys, settings, main menu, save and quit |
| F3 | The developer menu |

## Worlds and characters

The game opens on its main menu. **Play** goes on with your last world, or
makes the first one. **New world** lets you choose:

- a name and, if you like, a seed (the same seed gives the same land)
- the land: The Overland, Deepwood, High Crags, Sunreach (desert) or Frostmark (snow)
- how hard it is: Peaceful, Normal or Hard
- your character: Wayfarer, Smith, Ranger, Scholar, Sailor, Gardener, Tinker
  or Minstrel. Each looks different and brings a small gift; after that they
  can all do the same things.

You can keep six worlds. Each has its own land, bag, day and quests. A game
saved before 0.15 is there as "My first world". When friends play with you,
everyone is in the same world.

Settings has the sound (master volume, music, effects, sounds of nature), the
view (your own eyes or from behind), field of view, brightness, colour and the
tips. From behind, everything you hit, mine, place or cast goes where the
crosshair is, and each player's settings are their own.

### Play online

**Play online** on the main menu goes into one shared world on our server,
open all the time and from anywhere (from the day the server is running).
Type the password if it has one. The world is apart from your own worlds.

### Play with friends

1. One of you opens **Play with friends** (main menu, or Esc), types a password
   or leaves it empty, and clicks **Let friends join**. A short game number shows.
2. The others open **Play with friends**, type that number (and the password, if
   there is one) and click **Join**. The game remembers both for the next time.

**Open every time I play** does step 1 by itself. Everyone needs the same version
and the same network, such as the same Wi-Fi. Over the internet, the host's router
must forward UDP port 7800, and friends type the host's public address in place of the number.

## What to do first

Three quests are open from the start: **The journey** (tools, from a first log
to the Warden), **Your own town** and **The oath** (class weapons, the trial,
bosses, dead cities). The line at the top left follows you: with a class
weapon, a sword or a bow in the hand it is about fighting, near your town or
with the Town center in the hand it is about the town, else about the journey.

## Reading a fight

Every blow is seen coming. Rattlers draw their bow, and its point lights up
before they let go; gloomlings crouch before they jump; the Warden heaves his
hammer over his head. Step away and it misses. When you are hit the edge of
the screen on that side turns red. Your own hits show their number, knock
small creatures back a step and show their health at the top.

What lies on the ground has a thin light over it, says its name when you are
near, and comes to you when you are close, unless your bag is full.

## Developer menu

F3, or the button in the pause menu. It is for trying things quickly: switch
on no damage, flying, free crafting or no waiting between skills; take any
item; go to any lair, city, ruin or kind of land; set the time and weather;
wake a boss or call creatures; put on any suit; and see the numbers. What you
switch on goes off when you leave the world. What you take stays.

## Your own town

Every player carries a **Town center** (slot 9; more can be made from planks,
a log and stone). Right click open ground with it. Three villagers put the
hall up in about 14 seconds. Go in and press E at the map table: you rise
above the town with the mouse free, and run it from there. The first time a
list of the keys shows; F1 or "All keys" brings it back.

| | |
|---|---|
| Left click | Choose a person (twice: everyone like them in view) or a building; on open ground: nobody |
| Pull a box with the left button | Choose everyone in it (soldiers and villagers together: the soldiers) |
| Shift + click or box | Add people, or take them out |
| Right click | Send them: a tree, berry bush, boulder or gold to gather, a building to work on or mend, a farm, a raider to fight, or just there, in rows |
| Right click, with a hall or barracks chosen | Where its new people go |
| W A S D, arrows, the edge of the screen, the middle button | Move the view |
| Wheel, Q, R | Change its height, turn it left and right |
| Ctrl (or Cmd) + 1 to 9 | Make a group; 1 to 9 chooses it, twice goes there |
| . (dot) | The next villager with nothing to do |
| F / G | All soldiers / all villagers |
| Space / H | Go to those chosen / to the town center |
| Z X C V B N M J K L | The slots at the bottom, from the left: build, hire, stop... |
| Delete, wait 2 seconds, Delete | Tear the chosen building down (or click its button twice) |
| Esc | Cancel what you are placing, then choose nobody, then back to the table |
| E | Back to the table |

What you are about to build shows as an outline under the mouse: green where
it may stand, red where it may not (the panel says why). Shift puts down more
than one. Pull a wall from where it starts to where it ends. A ring round
someone chosen is green, yellow or red by their health.

Villagers have a tool for each kind of work and carry their load on their
back. They carry 10 at a time to the town center or the nearest storehouse.
Food, wood, stone and gold pay for people and buildings. Build: house (room
for 5 people), farm (food that never runs out, 2 farmers), storehouse,
barracks (war villagers), archery range (archer villagers), stone walls, gates
(they shut when raiders are near) and watchtowers (they shoot by themselves).
From the second night on raiders come for the town: they go for your people
and break walls and buildings. Soldiers fight by themselves; "Guard me" makes
them come along when you leave the table. At the town center you can also
store what you carry, or take supplies out. A town holds 30 people and is
there again when you come back.

## Biome bosses

Five lairs stand around the world, each in its own kind of land (the game
asks the world where its plains, forest, mountains, desert and tundra are). The top-right line points to the nearest lair you
have not beaten. Right click the altar in the middle to wake its boss. They
are made for four players: one to hold the boss (a warrior, paladin, death
knight, demon hunter, druid or monk weapon draws its eye), one to heal, two
to hit hard.

| Boss | Lair | What to watch for |
|---|---|---|
| The Harrow King | Plains, north-east | Furrows ripping through the floor; crows on one player (spread out); scarecrows at half health |
| Mother Bramblehart | Forest, north-west | Roots hold a player: break them; saplings grow into treants if left; thorns late on |
| Cragmaw | Mountains, south | Boulders fall: when the ground shakes, hide behind one away from it |
| The Sand Tyrant | Desert shore, south-east | Venom builds up (a heal clears it); it burrows and bursts up under you; scarabs |
| Rimewarden | Tundra, south-west | Frost creeps into whoever stands still alone: keep moving or huddle; blizzards: huddle together |
| The Loam Heart | Far north | The last one: every trick above. Wakes only for someone who beat the other five |

Rings on the ground warn where a blow lands; those blows go straight
through armour, so step out. In a lair a fall costs nothing: your things stay
with you, run back. If everyone is down for six seconds the boss goes home
and heals. After five minutes (seven for the Loam Heart) it rages and hits
three times as hard. Beating one gives everyone there its trophy the first
time (a crown, mantle, greaves or treads that turn blows aside, Rimefang, and
Loamsong from the Loam Heart), and gold, starstone and glowshards every time.

In a world other than the first, the lairs and cities stand elsewhere: the
top-right line shows the way.

## The dead cities

Five towns, one in each kind of land, each 96 m across and full of the dead.
The top right of the screen points to the nearest one you have not freed.

| City | Where | What it is |
|---|---|---|
| Harrowgate | plains | a timber-framed market town with a church |
| Rootholm | forest | cabins and platforms in giant trees, joined by bridges |
| Cinderforge | mountains | a foundry town of brick, iron and chimneys |
| Sunspire | desert | a walled town of clay, domes and spires |
| Frostport | tundra | a frozen downtown of glass towers |

- **The dead** stand about until they see or hear you; then they come from all
  sides, up stairs and over walls, and break through what they cannot walk
  round. Walkers are slow, runners are not, spitters keep their distance, and
  brutes break walls. More of them run at night.
- **Four nests** in each city send out more as long as there is noise. Destroy
  all four and the city is free: gold, breach charges and, the first time,
  starstone. After about 25 minutes the dead return.
- **Everything there breaks.** Every class can knock walls down with some of its
  skills (the mage's meteor takes most of a house). So can the suits' slams, a
  giant Morel, powder kegs, the *Wrecker's maul* and *breach charges*. Take away
  what a building stands on and the rest comes down, on whoever is under it.
- The cities stand whole again the next time you start the game; what you built
  in them yourself stays.

| New thing | Made of |
|---|---|
| Wrecker's maul | 5 ingots, 2 sticks |
| Breach charge (2) | 4 coal, 3 gloom, 1 sand, 1 ingot |

`scripts/city.luau` keeps the cities and how they break, `city_styles.luau`
draws them, `zombies.luau` is how the dead think.

## What others see

Other players see what you hold in your hand and the armour you wear:
helmet, chestplate, leggings and boots in hide, iron or star, and the boss
trophies (the Harrow Crown, Bramble Mantle, Crag Greaves and Dune Treads).
A suit covers your armour; an animal shape hides both.

## Suits

Twelve suits, each another way to get around. Press E and click one in the
row at the top; click it again to take it off. Falls never hurt in a suit, and
tools, blocks and class weapons work as before. Point at a suit to read it.

| Suit | Space | R |
|---|---|---|
| Cinderwing | In the air: take off; W flies where you look, Shift faster, Space climbs, twice: engine off | Afterburner |
| Threadneedle | Hold in the air: swing from a thread. Hold at a wall: climb | Slingshot |
| Morel | Jumps as big as you are | Small (through one-block gaps), giant (through trees), your own size |
| Anvilgale | Let go of the maul and leap on | Throw the maul and be dragged behind it; again: slam |
| Marshleap | Hold and let go: a leap of up to 80 m. Hold at a wall: cling | In the air: belly flop |
| Harebell | Higher jump. Hold Shift: ever faster, over water and up walls | Full speed at once |
| Lamplighter | In the air: flicker forward, three times | Throw the lamp; again: be where it is |
| Rimewalker | Hold in the air: slide on ice where you look | A pillar of ice |
| Moldwarp | Underground: burst out | Dive into the ground and swim; Shift faster |
| Kitewright | In the air: wings. Dive for speed, pull up to climb | A gust from below |
| Jackspring | In the air: three more jumps, or a kick off a wall. Hold: bounce higher | In the air: stomp and bounce |
| Linesman | Let go of the line and fly on | Shoot a line up to 80 m and ride it |

## Class weapons

With bare hands, tools or blocks the game plays as above. The Hall of Oaths
(the top-right text says where) has thirteen weapons, free to take with a
right click. While you hold one:

| Key | What it does |
|---|---|
| 1 to 5 | The five skills of its class |
| Left click (hold) | Its plain strike |
| Wheel, or 6 to 9 | Hold something else |
| E | The inventory shows the skills: point at one to read it |

The practice dummies cannot die; the bell calls three waves of creatures.

| Class | Weapon | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|---|
| Warrior | Oathcleaver | Rending Blow | Charge | Steel Cyclone | Iron Stance | Last Word |
| Paladin | Dawnhammer | Sunstrike | Verdict | Hallowed Ground | Mending Light | Dawnward |
| Hunter | Farwind | Deadeye Shot | Fan of Arrows | Frost Snare | Leap Away | Call of the Wild |
| Rogue | Quiet Twins | Twin Fangs | Shadowstep | Vanish | Smoke Bomb | Storm of Knives |
| Priest | Vesper | Whispered Pain | Renewal | Word of Warding | Night Terror | Starfire Lance |
| Shaman | Skybreaker | Forked Lightning | Molten Burst | Spring Totem | Earthshaker | Spirit Wolf |
| Mage | Everprism | Fireball | Frost Ring | Blink | Frost Barrier | Falling Star |
| Warlock | Hollow Lantern | Creeping Blight | Ruin Bolt | Drink Life | Bind Imp | Night Gate |
| Monk | Stillwater | Hundred Palms | Tumble | Low Sweep | Mountain Tea | Skyward Kick |
| Druid | Elderbough | Moonfall | Grasping Roots | Regrowth | Bear Shape | Cat Shape |
| Demon Hunter | Duskfangs | Glaive Toss | Ember Rush | Searing Gaze | Torn Wings | Inner Demon |
| Death Knight | Gravetide | Grave Strike | Cold Grasp | Defiled Ground | Raise the Fallen | Bone Ward |
| Evoker | Emberheart | Living Flame | Dragonbreath | Deep Flight | Verdant Bloom | Wing Buffet |

## Sounds

Every sound is written in Hum, the engine's audio language: the source sits
next to each sound as `assets/sounds/<name>.hum`, and `sound_write` renders it
again after a change. Every class skill (`sk_<class>_<1-5>`), boss (`roar_*`),
creature, movement suit, footstep and block has its own, and the land has a voice
too (`amb_*`: birds, crickets, wind, waves, caves). Four short pieces of music
(`music_*`) play in the menu, now and then by day and by night, and in boss fights.

## Bodies and moves

People, animals, items, tools, suits, bosses, class weapons and armour are written in Clay, the
engine's modelling language (`assets/clay/<name>.clay`; `model_write` builds them
again). They have knees and elbows, and armour comes in pieces that bend with
them (`a_*` models; `scripts/gear_fit.luau` says where each sits). How they move
is written in Kata and kept as clips in `assets/rigs/`. `scripts/moves.luau`
plays them: a clip ending in `_go` is the same move on running legs. Needs
engine 0.16 or newer.

| Do this | Command |
|---|---|
| Play it | `../../tools/cubiq play .` |
| Build it by hand (the editor) | `../../tools/cubiq edit .` |
| Build it with Claude | open Claude Code in this folder (see `CLAUDE.md`) |
| Make a Mac app for players | `../../tools/cubiq package .` (the app lands in `dist/`) |
| Also make a Windows build | `../../tools/cubiq package . --platform mac,windows` |
| Host a multiplayer game | `../../tools/cubiq serve . --port 7800` |

`tools/cubiq` finds the engine, or says how to install it.
