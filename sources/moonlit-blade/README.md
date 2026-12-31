# Moonlit Blade, how the moves are made

Every move is a Kata file in `games/moonlit-blade/assets/motions/`. `moves.py`
turns the ones in the anime style into the clips of the eleven fighters:

```sh
sources/moonlit-blade/moves.py              # all of them, about half a minute
sources/moonlit-blade/moves.py wind_3 hurt  # only these
```

It needs Python with numpy and the Cubiq engine (it looks where `tools/cubiq`
looks). For each move and each body it

1. lets the engine write the clip (`motion_write`), and prints the engine's
   verdict on it;
2. takes the way out of the clip: the game moves the fighter, so walls stop them;
3. puts the sword in the hand and lets robe, sleeves and ponytail hang, drag and
   swing after the body;
4. writes the clip into `assets/rigs/*.toml`, and when it hits, when it travels
   and where the blade is 30 times a second into `scripts/moves.luau`. The game
   cuts with those.

The older walks, idles and bows are not in the anime style and keep the clips
they have. What the engine wrote is kept in `workshop/moonlit-moves`.

Akari (`fire_*`) and Toru (`storm_*`) come from the engine team's film, see
[fighters](fighters/README.md). Their first blows and Toru's special are cut out
of the film's own Kata; Toru has no blade, so his fists and feet are his path.

The people themselves are `games/moonlit-blade/assets/people/*.json`.
