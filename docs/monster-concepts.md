# Monster concept art (dd-dog)

On 2026-12-05 `tools/gateway-example/concepts.ts` made six reference images (Gloop, Rocky and Boo, each in a soft
3D "toy" style and a "cel" style) through AI Gateway with `bytedance/seedream-4.0`, about 0.18 USD in all. They are
**references only**: the game draws all its art in code, so nothing was added to the repo (the images carry an
"AI generated" watermark and are in the git-ignored `build/concepts/`). To make them again:

```sh
cd tools/gateway-example && npm ci && npm run concepts   # needs AI_GATEWAY_API_KEY in ../../.env.local
```

## Which style

The **cel** versions win. They already match the game's look (thick ink outline, flat tones, a hard white highlight),
and the toy versions would need a different art pipeline. The current code-drawn monsters (`MonsterArt`) already have the
material details the concepts show: Gloop's bubbles and meniscus, Rocky's cracks, moss and crystals, Boo's glow.

## What the concepts do that the game doesn't yet

- **Gloop:** a wide, scalloped skirt where the jelly pools on the floor, instead of a flat bottom with one drip.
- **Rocky:** a lumpy boulder (not a squarish block) with little arms and feet, and bolder cracks.
- **Boo:** tiny arm nubs at the sides and a body that tapers into the hem, with the glow strongest at the bottom.

These are silhouette changes, not new materials. They were done afterwards (`dd-37r`), on both the native app and the web
prototype: Gloop is `MonsterSpec.Shape.slime` (a scalloped skirt, replacing the single drip), Rocky's body is a lumpy loop of
points (`bodyPath(.rock)`) with stubby arms and feet and an extra low crack, and Boo is bell-shaped with arm nubs and a glow
pooled at the hem. The stone marks are clipped to the boulder so they stay inside its outline.
