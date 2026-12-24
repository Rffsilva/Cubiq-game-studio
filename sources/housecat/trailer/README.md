The trailer of 2026-12-24: 38 seconds, storybook at home, Ember in the fight with Ink on the big hits.

- `act.py`: poses in time, actors, paths and cameras of a shot, and its pictures. `home.py`, `fight.py`: the shots.
  `sounds.py`: what is heard when. `cut.py OUT.mp4`: the cut (small camera moves are made here, over held drawings).
- `fight.wgsl`: one light for the whole fight. The height of the sun picks the look (10 Ember, 30 Ink, 50 Ink turned over), its heading
  is the time, and the smallest figure (`clay/mark.clay`) is where the burst starts. That is how a script can switch it from drawing to drawing.
- `clay/`: the storybook cat (and with closed eyes) and him. The fight's models are in `../look/fight/`, the furniture comes from
  `../house/smooth.py` and `../house/cat_bed.clay`.
- Home is drawn 7 to 15 times a second, the fight 15 to 30. A drawing never moves at home; the camera does.

It needs a test engine: Cubiq 0.11.0 with the light of Rffsilva/Cubiq-Engine issue 179, which can also swap the light file
(`CUBIQ_SMOOTH_LIGHT`) and draw fewer frames a picture (`CUBIQ_FRAMES`). The released engine cannot draw this yet, so it is not the game.
Work files go to `$WORK`. The title is set in Lilita One (Open Font License), fetched from Google Fonts, not kept here.
