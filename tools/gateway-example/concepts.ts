// Generate reference concept art for monster redesigns through Vercel AI Gateway.
//
// These images are only *references*: the game draws all its art in code
// (Core Graphics / SpriteKit), so approved concepts get translated into MonsterArt
// paths by hand. Output goes to build/concepts/ (git-ignored).
//
// Run:  npm run concepts      (uses AI_GATEWAY_API_KEY from ../../.env.local)
import { generateImage } from 'ai';
import { mkdir, writeFile } from 'node:fs/promises';

// Free-tier accounts can't use the FLUX or Muse models; seedream-4.0 worked in the probe.
const MODEL = 'bytedance/seedream-4.0';
const OUT = new URL('../../build/concepts/', import.meta.url);

// Shared guardrails: this is for a 5-year-old, so keep everything friendly.
const BASE =
  "Character design for a kids' puzzle game (ages 5-10), full body centered, cute and approachable, never scary, no text.";

// Two style directions per monster: soft 3D toy vs. cel-shaded-with-material-detail.
const STYLE = {
  toy: 'Soft 3D vinyl-toy / clay animation style, soft rim light, warm torch-lit dungeon stone wall softly blurred behind.',
  cel: 'Stylized cel-shaded illustration, thick dark ink outline, three flat tones plus a hard white highlight, dark torch-lit dungeon backdrop.',
} as const;

const MONSTERS = {
  gloop:
    'A friendly green slime monster named Gloop: dome-shaped glossy translucent jelly body, tiny bubbles inside, big shiny expressive eyes, gentle smile, rosy cheeks.',
  rocky:
    'A friendly rock golem named Rocky: rounded boulder body of grey-tan stone with hairline cracks, a little moss and tiny glowing crystals, big shiny friendly eyes, gentle smile, rosy cheeks.',
  boo: 'A friendly little ghost named Boo: pale blue-white body with a wavy scalloped hem, soft translucent edges and faint inner glow, big sparkling eyes, gentle smile, pink blush cheeks.',
} as const;

await mkdir(OUT, { recursive: true });

for (const [name, desc] of Object.entries(MONSTERS)) {
  for (const [style, styleText] of Object.entries(STYLE)) {
    const { image } = await generateImage({
      model: MODEL,
      prompt: `${BASE} ${desc} ${styleText}`,
      size: '1024x1024',
    });
    const file = new URL(`${name}-${style}.png`, OUT);
    await writeFile(file, image.uint8Array);
    console.log(`wrote build/concepts/${name}-${style}.png`);
  }
}
