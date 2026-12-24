Fight styles, 2026-12-24. C in the folder above was not good enough, so three stronger ones: ink, ember, volt (lightning).
The same cat, drawn differently: orange stripes, white socks, red collar with its tag, but spiky fur, open mouth, claws, slit eyes.

- `cat`, `wasp`, `slash`, `rock`.clay: the models (`project_look` smooth). `poses.json`: the held poses, joint by joint, and the cameras.
- `scene.luau`: puts them in an empty world for a picture.
- `ink`, `ember`, `volt`.wgsl: the light. Each stands in for `crates/voxel-render/shaders/smooth_light.wgsl` of engine 0.11.0 and
  paints the background too. The engine as released cannot do this (Rffsilva/Cubiq-Engine issue 179), so they are not in the game.
- Lighting for the pictures: exposure 1, contrast 1, saturation 1, bloom 0.25, no fog, no vignette.

What made the difference: a pose with a strong outline; light in two or three flat steps with one colour at the edge; a line that swells
and thins; the room replaced by a burst that starts where the blow lands; at most three colours a picture.
