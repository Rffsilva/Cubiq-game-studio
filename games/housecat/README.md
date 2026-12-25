# Housecat

A game made with [Cubiq](https://github.com/Rffsilva/Cubiq-Engine), the voxel engine.

You are a house cat. You live with your human, who works for somebody odd. Catch flies, creep up on mice,
eat, push his mug off the table, and sleep where the sun is. This is the first chapter: ordinary days in the house.
A wasp is the worst that can happen to you here: then the room is gone, and it is a fight. The days go on for as long as you like, and the game saves by itself.

| Key | What it does |
|---|---|
| Mouse, W A S D | look, walk |
| Shift, Space | run, jump (a cat gets on nearly everything) |
| Right mouse, held | creep: a mouse hears a cat that runs |
| Left mouse | pounce on a fly or a mouse, or push what stands in reach |
| F | focus: everything but you slows down to a quarter. Uses food; F again ends it |
| C | zoomies: a dash that catches or knocks over all in its way. Uses food |
| E | what the game offers at that spot: eat, drink, scratch, rub against him, lie down beside him on the sofa, sleep |
| R | settle down anywhere; walk to get up |
| Q | meow. He knows what it means, most of all by an empty bowl |
| Esc | the menu: keys, what you have done so far, music, save and quit |

Two bars, health and food. What a cat can do that a cat cannot (F, C) runs on food: with an empty bar it stops until you
eat. Food is in the bowl, in flies, wasps and mice, and in the pieces of sausage lying about, new ones each morning. Rest heals.
With no health left you wake up in your own bed.

**The wasp.** It hangs there, its eye glints, it dives: jump (Space) out of its way. It is open for a moment: strike (left mouse).
Three hits, and the last blow comes by itself. C is a flurry that hits at any time, F slows the wasp down; both use food. A sting costs health.

Good to know:

- He has a day: he fills the bowl around seven and again before dinner, works in the study, and watches television from eight.
- A caught mouse can be eaten, or carried to him. He should have it.
- Three small things a day are listed at the top left. None of them has to be done.
- There are 18 favourite spots to find. Napping makes the day go faster; at night, curl up to sleep until morning.
- What is in the crate in his study?

It needs an engine newer than 0.12.0: the looks, the backdrops and the paws that reach came after it (Cubiq-Engine pull request 195 is the last piece).

## Working on it

From the top of this repository:

```sh
tools/cubiq play games/housecat       # play it from source
tools/cubiq check games/housecat      # the play tests
tools/cubiq edit games/housecat       # the editor
```

The house, cast, movements, sounds and screens are made from [sources/housecat](../../sources/housecat/README.md).
