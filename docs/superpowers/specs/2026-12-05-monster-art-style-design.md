# Monster art style toggle — design

## Intent
Let the monsters be drawn in one of three styles: **cel-shaded** (today, default),
**pixel art** (early NES) and **voxel**. It is partly an experiment the owner wants to play
with and partly a choice for the kids, so the picker must work without reading.

## Goals
- A kid-facing, picture-only picker (three thumbnails of the same monster, one per style).
- Choice saved in `dd-monsterstyle` (UserDefaults, via `GameState`); default is cel-shaded.
- Applies from the next monster that appears, never mid-fight. The sticker book uses the current style too.
- All art still drawn in code (Core Graphics -> `SKTexture`); no PNG sprites.

## Non-goals / anti-goals
- No change to treasures, board, dungeon walls or the light-puzzle layer.
- No hand-drawn per-monster pixel grids and no SceneKit/3D (rejected, see Approaches).
- No new fail state, no reading required, no scary looks. Reduce Motion rules unchanged.
- Web version is not ported; add a row under "Version gaps" in AGENTS.md.

## Approaches considered
- **A. Style parameter on `MonsterArt` (chosen).** Textures are generated per style; `MonsterNode` puppet, animation, hit flash untouched.
- B. Hand-authored pixel grids per monster: truest NES look but 3 drawings per monster, rejected for cost.
- C. Real 3D voxel via SceneKit: best look, but breaks the code-drawn convention and eye tracking/blink don't map. Kept as a fallback for voxel only if A's flat face looks bad.

## Design
- `MonsterStyle` enum (`cel`, `pixel`, `voxel`) lives in `Monster.swift` (or its own pure file) and is passed to the `MonsterArt` texture functions (`body`, `face`, `worriedFace`, `hitFace`, `wing`, `ahoge`, eye parts, `bandage`). `cel` is the existing code path, byte-for-byte.
- **Pixel:** render the cel art into a small low-res context (about 32-40 px across the body), snap colours to the monster's `Tone` (dark / base / light) plus ink, then set `filteringMode = .nearest` so the scene scales it up crisp. Eyes keep separate layers so gaze and blink still work, with chunky pixel versions. Damage plasters and tears get the same treatment.
- **Voxel (time-boxed spike after pixel):** sample `bodyPath` into a voxel grid with an inflated depth profile, draw shaded isometric cubes (3 flat tones per cube: top / left / right, matching the `Tone` rule). Face stays a flat overlay.
- **Toggle:** `GameState.monsterStyle` with `didSet` saving, like `music`. `GameScene.startLevel()` reads it when building the `MonsterNode`. Texture caching keyed by (spec name, style) so switching is cheap.
- **Picker UI:** SwiftUI, picture-only, three buttons showing the same monster in each style, with an `.accessibilityLabel` per button. Placement: reachable from the title screen (kid-facing, no parent gate).

## Verification
`mise run build` clean; `mise run test` with a small test that each style yields non-empty textures for every `MonsterSpec`; screenshots of all 6 monsters x 3 styles (incl. a boss with crown and damage stages); check iPad portrait/landscape and iPhone; confirm design rules 1-6 still hold (shapes distinguishable, Reduce Motion respected).

## Left to the builder
Exact pixel resolution and palette snapping method, voxel grid size and depth profile, and where on the title screen the picker sits.
