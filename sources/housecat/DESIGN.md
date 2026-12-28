# Housecat: the plan

Working title. The studio owner's idea, 2026-12-24. Lines marked (P) are Claude's proposals, not decided by him.

## The whole game

You are a house cat. You nap, eat, hunt flies and mice and love your human, who
works for a weird organization. One day he is gone: taken. You go out into the
city to find him. The more you find, the stronger you get. It turns out aliens
run the organization, so you fight lab experiments and monsters, and end with
godly powers: still an ordinary cat, who can level a city with one big blast.

It is an RPG. The joke and the heart are the same: whatever you become, you stay a cat.

| Chapter | What | State |
|---|---|---|
| 1. The house | A normal cat's normal days. Hunt, eat, chill. Small odd things about his work | this first part |
| 2. Taken | One evening he is gone; the way out of the house | later |
| 3. The city | Streets, other cats, first powers, lab experiments | later |
| 4. The organization | The lab, the aliens | later |
| 5. God | The city-breaking blast, bringing him home | later |

It may move to a repository of its own: `games/housecat` and `sources/housecat` hold everything.

## Style: relaxed life, anime fights

Decided by the studio owner, 2026-12-24, with One Punch Man as the picture: everyday life is very relaxed, and then fights
are very intense and very animated. The engine is being extended for this; build the big fights on that, not on
workarounds. What it asks of us (P): the cat stays bored and ordinary until the blow; clear wind-ups, held impact moments, speed
lines, huge reactions of the world; then back to licking a paw.

## Health, food and powers

Decided by the studio owner, 2026-12-24; a pillar of the whole game: go around, eat, live the cat life.

- Two bars: **health** and **food**.
- **Focus**: a cat's reflexes. Everything around slows down, so you react faster.
- Focus and every special attack use food. Empty: none of them works until you find something to eat.
- Numbers and details (P): the world goes at a quarter; focus 5 food a second, zoomies 12 a dash; the dash, the wasp and the sausage are kept by the owner (2026-12-24); bowl up to 13 a second, sausage 20,
  mouse 30, wasp 12, fly 5; plain hunger 0.08 a second. No health left: you wake up in your bed with half.
- (P) The first special attack is **zoomies**, a dash. Later ones follow the same rule, up to the blast that levels a city.

## Chapter 1: the house

- **You**: an orange tabby. Walk, run, leap onto furniture, creep, pounce, meow, curl up.
- **Him**: "your human". Has a day: wakes, fills your bowl, coffee, works in the study,
  lunch, dinner, television, bed. Can be rubbed against, sat with, woken, and given presents.
- **Prey**: flies (in the air and on walls: leap) and mice (come out of holes, hear you run: creep, then pounce).
- **The wasp** (P): the one thing that hurts, so that health and focus mean something in the house. It stops, buzzes, and then it is a duel in the fight look: jump out of the way of its dive, strike while it is open, three hits, one last blow. C (12 food) hits at any time, F (5 food a second) slows it to 0.35; a sting costs 14 health.
- **Food**: full at breakfast and dinner. Pieces of sausage lie about, and he drops some at the table (P).
- **Chilling**: real sunbeams through the windows, his lap, the box, the cat bed, the sill. Resting heals.
- **Mischief**: things on edges can be pushed off and break. He sighs (P).
- **Today's list**: three small cat things a day, never required (P).
- **Hints of what comes** (P): the lanyard of the "Bureau of Quiet Skies", a crate in the study that hums at night,
  a call he takes in a low voice, a light over the garden. The days go on for ever; nothing is taken from you yet.

## Choices

- The house is built at **4 times real size**: the world's blocks are 6.25 cm, so to a cat they look like 1.5 cm.
  A cat 25 cm at the shoulder is 1 m here, he is 7.1 m, a room is 20 m long. A later city can use another scale
  (`game.set_movement{scale = ...}` changes the cat, not the models).
- Third person camera, low, just over the cat's back.
- Art, movement and sound are our own: Clay, Kata, Hum, and `house/` (NumPy) for the house.
