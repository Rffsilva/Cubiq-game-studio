The second trailer of 2026-12-24 (the first one was sent back: hands and paws missed what they should touch, limbs cut through things): 38 seconds, storybook at home, Ember in the fight with Ink on the big hits.

- `act.py`: poses in time, actors, paths and cameras of a shot, and its pictures. `home.py`, `fight.py`: the shots.
  `sounds.py`: what is heard when. `cut.py OUT.mp4`: the cut (small camera moves are made here, over held drawings).
- `fight.wgsl`: one light for the whole fight. The height of the sun picks the look (10 Ember, 30 Ink, 50 Ink turned over), its heading
  is the time, and the smallest figure (`clay/mark.clay`) is where the burst starts. That is how a script can switch it from drawing to drawing.
- **Before anything is filmed**: `check.py home|fight SHOT` works out every pose without the engine (`fk.py`) and lists which part goes how
  deep into what, and when. Hands and paws are not placed by eye: `poses.py` bends a limb until its tip is on the target. `mk3.py` and
  `mkhim3.py` (feeding), `mk4.py` (the mug), `mk5.py` (the sofa), `mk8.py` (cleaning the paw), `mkst.py` (the blow) write the poses into the
  `.json` files. In the fight, `touch()` moves the wasp until the claw is on it at every blow (`touch.json`).
  Then look at test pictures of every shot, from more than one side, at full size.
- `clay/`: `rest` is the cat lying down, as a body of its own (bent legs of the standing one break); `cat_fight` the fight cat. Also the storybook cat (and with closed eyes), him, bowl, mug and mat. The wasp is in `../look/fight/`, the furniture comes from
  `../house/smooth.py` and `../house/cat_bed.clay`.
- Home is drawn 10 to 15 times a second, the fight 15 to 30. A drawing never moves at home; the camera does.

It needs a test engine: Cubiq 0.11.0 with the light of Rffsilva/Cubiq-Engine issue 179, which can also swap the light file
(`CUBIQ_SMOOTH_LIGHT`) and draw fewer frames a picture (`CUBIQ_FRAMES`). The released engine cannot draw this yet, so it is not the game.
Work files go to `$WORK`. The title is set in Lilita One (Open Font License), fetched from Google Fonts, not kept here.
