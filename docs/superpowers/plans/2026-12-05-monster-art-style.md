# Monster Art Style Toggle Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let the monsters be drawn cel-shaded (default), as early-NES pixel art, or as voxel, chosen by a picture-only picker the kids can use.

**Architecture:** Cel art stays the single source of truth. Pixel and voxel are *post-processes* of the existing cel textures: shrink to a coarse grid, snap to a small palette, scale back up blocky (pixel), then extrude each filled cell into a little cube on the silhouette parts (voxel). The converted textures keep the original point size, so `MonsterNode` and every sprite size stay unchanged. The style is a `GameState` property saved in `dd-monsterstyle` and read when a monster is built.

**Tech Stack:** Swift, SpriteKit + SwiftUI, Core Graphics, XCTest, mise tasks (`mise run build`, `mise run test`).

**Spec:** `docs/superpowers/specs/2026-12-05-monster-art-style-design.md`

## Global Constraints

- All art drawn in code (Core Graphics -> `SKTexture`); no PNG sprites.
- Comment generously: doc comment on every new function, say *why* (owner is learning). Tricky maths gets a sentence.
- `cel` must stay byte-for-byte today's code path (`MonsterStyle.cel` returns the input texture untouched).
- UserDefaults key is exactly `dd-monsterstyle`; default is cel-shaded; unknown or missing value falls back to cel.
- Style applies when a monster is built (next room / next Play), never mid-fight.
- Picker needs no reading: pictures only, each with an `.accessibilityLabel`, touch targets at least 60 pt.
- Design rules 1-6 in AGENTS.md still hold (no fail state, shapes distinguishable not only by colour, Reduce Motion respected).
- Palette colours come from `Palette` / the monster's `Tone`; don't hard-code new colours in scene code.
- Project file is generated: new files in `DungeonDots/` and `DungeonDotsTests/` are picked up by `mise run gen`; never edit the `.xcodeproj`.
- Repo profile is conservative: **do not commit or push**. Each task ends with a "Checkpoint" step that reports changed files; commit only if the user asks.
- Beads: track with `bd` (prefix `dd-`), not markdown TODOs.

## Review Focus

- Every `MonsterSpec` (all 6, plus the boss crown/"King" variant) converts without a crash or empty texture in every style.
- A saved `dd-monsterstyle` with garbage or a removed case must fall back to cel, not crash.
- Converted textures keep the exact point size of the cel original (sprites, eye crop mask and flash overlay depend on it).
- Pixel output has no anti-aliased in-between colours or half-transparent edges (that is what makes it read as NES).
- The white hit-flash overlay, damage plasters/tears/stars and the sticker book all follow the chosen style, and the sticker cache doesn't serve a stale style.

---

## File Structure

- Create `DungeonDots/MonsterStyle.swift` — `MonsterStyle` enum (pure: raw value, labels, load/save helpers) and the style-to-texture entry point `MonsterStyle.apply`.
- Create `DungeonDots/PixelArt.swift` — `PixelArt.convert` (shrink, palette snap, hard alpha, blocky upscale) and `PixelArt.palette(for:)`.
- Create `DungeonDots/VoxelArt.swift` — `VoxelArt.extrude` (cube faces on a pixel texture). Added in the spike task.
- Create `DungeonDots/MonsterStylePicker.swift` — SwiftUI picker plus a thumbnail helper.
- Modify `DungeonDots/GameState.swift`, `Monster.swift` (`body`, `MonsterNode.init`), `GameScene.swift:372`, `StickerBookView.swift`, `DungeonDotsApp.swift` (`CardView`), `AGENTS.md`.
- Create tests: `DungeonDotsTests/MonsterStyleTests.swift`, `PixelArtTests.swift`, `VoxelArtTests.swift`.

---

### Task 1: `MonsterStyle` and its saved setting

**Files:**
- Create: `DungeonDots/MonsterStyle.swift`
- Modify: `DungeonDots/GameState.swift` (add property near `music`, key near the other keys, load in `init`)
- Test: `DungeonDotsTests/MonsterStyleTests.swift`

**Interfaces:**
- Produces:
  - `enum MonsterStyle: String, CaseIterable { case cel, pixel, voxel }`
  - `static func MonsterStyle.load(_ defaults: UserDefaults = .standard) -> MonsterStyle`
  - `func MonsterStyle.save(_ defaults: UserDefaults = .standard)`
  - `var MonsterStyle.accessibilityName: String` ("Cartoon", "Pixels", "Blocks")
  - `GameState.monsterStyle: MonsterStyle` (saved on `didSet`)

- [ ] **Step 0: Create the bead.** `bd create --title="Monster art style toggle (cel / pixel / voxel)" --description="Post-process cel textures into NES pixel and voxel looks; picture-only picker; saved in dd-monsterstyle. Spec: docs/superpowers/specs/2026-12-05-monster-art-style-design.md" --type=feature --priority=2`, then `bd update <id> --claim`.

- [ ] **Step 1: Write the failing tests** in `MonsterStyleTests.swift`, using a throwaway suite (`UserDefaults(suiteName: "test-\(UUID())")!`):
  - `testDefaultIsCel`: empty defaults -> `.cel`.
  - `testRoundTrip`: for each case, `save` then `load` returns it.
  - `testUnknownValueFallsBackToCel`: set `"dd-monsterstyle"` to `"hologram"` -> `.cel`.
  - `testEveryStyleHasAnAccessibilityName`: non-empty and all three distinct.

- [ ] **Step 2: Run** `mise run test`. Expected: build FAIL, `MonsterStyle` not defined.

- [ ] **Step 3: Implement `MonsterStyle`** in `MonsterStyle.swift` with the interface above. Key constant `static let defaultsKey = "dd-monsterstyle"`. Then add `var monsterStyle: MonsterStyle { didSet { monsterStyle.save() } }` to `GameState` and set it from `MonsterStyle.load()` in `init` (before `self` is used, like the other properties).

- [ ] **Step 4: Run** `mise run test`. Expected: the four new tests PASS, existing tests still PASS.

- [ ] **Step 5: Checkpoint.** Report changed files; do not commit.

---

### Task 2: Pixel conversion

**Files:**
- Create: `DungeonDots/PixelArt.swift`
- Test: `DungeonDotsTests/PixelArtTests.swift`

**Interfaces:**
- Consumes: `Art.texture(_:_:)`, `Palette.ink`, `Tone`, `MonsterSpec`.
- Produces:
  - `enum PixelArt` with `static let cell: CGFloat = MonsterArt.S / 20` (one fat pixel = 5 design units, so the body is about 40 pixels wide).
  - `static func palette(for spec: MonsterSpec) -> [UIColor]`
  - `static func convert(_ tex: SKTexture, palette: [UIColor]) -> SKTexture` — returns a texture with the **same `size()`** as `tex`, `filteringMode = .nearest`.

- [ ] **Step 1: Write the failing tests** in `PixelArtTests.swift`. Build the input with `Art.texture(CGSize(width: 100, height: 100))` drawing an ink-outlined smooth ellipse with a gradient-ish soft edge. Add a test helper `pixels(of: SKTexture) -> (w, h, [UInt8])` reading RGBA via `cgImage()`. Tests:
  - `testSizeIsPreserved`: `convert(tex, palette: p).size() == tex.size()`.
  - `testOnlyPaletteColoursAndBinaryAlpha`: every pixel has alpha 0 or 255, and every opaque pixel's RGB matches a palette colour within 2/255.
  - `testOutputIsBlocky`: every `cell`-point-wide block of pixels (use the image's own scale to turn points into pixels) is one flat colour.
  - `testPaletteIncludesToneInkAndWhite`: for `MonsterSpec.all[0]`, `palette(for:)` contains its `tone.dark/base/light`, `Palette.ink` and white, and has at most 16 colours.
  - `testEverySpecConverts`: for each `MonsterSpec.all`, `convert(MonsterArt.body(spec), palette: palette(for: spec))` has non-zero size and at least one opaque pixel.

- [ ] **Step 2: Run** `mise run test`. Expected: FAIL, `PixelArt` not defined.

- [ ] **Step 3: Implement `PixelArt.convert`.** Approach: draw `tex.cgImage()` into a bitmap of `size / cell` pixels with `interpolationQuality = .high` (this *averages* each cell, which keeps thin outlines from vanishing), then for each pixel set alpha to 0 if averaged alpha < 0.5 else 255 and replace RGB with the nearest palette colour (plain RGB distance, un-premultiply first), then redraw that small bitmap into an `Art.texture`-style context of the original point size with `interpolationQuality = .none` so each pixel becomes a hard square. Implement `palette(for:)` as: the tone triple, `Palette.ink`, white, the iris trio (`m.iris`, `.scaled(0.55)`, `.tinted(0.45)`), blush pink pair (`0xff7aa2`, `0xd63c64`), horn tone colours when `m.horns`, and the plaster colours used by `MonsterArt.bandage`; cap 16.

- [ ] **Step 4: Run** `mise run test`. Expected: all `PixelArtTests` PASS.

- [ ] **Step 5: Checkpoint.** Report changed files; do not commit.

---

### Task 3: Route every monster texture through the style

**Files:**
- Modify: `DungeonDots/MonsterStyle.swift` (add `apply`), `DungeonDots/Monster.swift` (`MonsterArt.body`, `MonsterNode.init` lines ~599-680, hurt layer lines ~819-854), `DungeonDots/GameScene.swift:372`
- Test: `DungeonDotsTests/MonsterStyleTests.swift` (extend)

**Interfaces:**
- Consumes: `PixelArt.convert/palette` (Task 2), `GameState.monsterStyle` (Task 1).
- Produces:
  - `func MonsterStyle.apply(_ tex: SKTexture, spec: MonsterSpec, part: String) -> SKTexture` — `.cel` returns `tex` itself; `.pixel` converts with `PixelArt.palette(for: spec)`; results cached in a static dictionary keyed `"\(spec.name)|\(rawValue)|\(part)"`. `.voxel` returns the pixel result for now (Task 5 refines it).
  - `MonsterArt.body(_ m: MonsterSpec, style: MonsterStyle = .cel) -> SKTexture` — for `.pixel`/`.voxel` draws with `Material.flat` (same as `classicArt`), because NES sprites can't carry gel/fur/scale detail and it keeps the palette small. This is a deliberate call.
  - `MonsterNode.init(spec: MonsterSpec, style: MonsterStyle = .cel)`.

- [ ] **Step 1: Write failing tests** (extend `MonsterStyleTests`):
  - `testCelApplyIsIdentity`: `MonsterStyle.cel.apply(tex, spec:, part:)` returns a texture with identical size and the same object.
  - `testPixelApplyKeepsSize`: for every spec and part name `"body"`, size equals the cel size.
  - `testMonsterNodeBuildsInEveryStyle`: `MonsterNode(spec:style:)` for each spec x style builds, and `calculateAccumulatedFrame().width > 0`.
  - `testPixelBodyIsFlatMaterial`: for `MonsterSpec.all[0]` (jelly), the pixel body texture uses fewer distinct opaque colours than the cel body texture.

- [ ] **Step 2: Run** `mise run test`. Expected: FAIL (missing `apply`, `init(spec:style:)`).

- [ ] **Step 3: Implement.** In `MonsterNode.init` add a local `func tex(_ t: SKTexture, _ part: String) -> SKTexture { style.apply(t, spec: spec, part: part) }` and wrap every `SKSpriteNode(texture:)` listed below with it. Parts: `shadow`, `sweat`, `face`, `hitFace`, `worried` (stored), `flashOverlay`/body (use `MonsterArt.body(spec, style: style)`), `wing`, `ahoge`, `crown`, per-eye `eyeWhite` (also the crop mask), `iris`, `lash`, and in the hurt code: `star` (`Art.starTexture`), `tear`, `bandage`. Store `style` on the node so the hurt-layer code can use it. In `GameScene` line ~372 pass `style: state.monsterStyle`.

- [ ] **Step 4: Run** `mise run test`, then `mise run build`. Expected: tests PASS, build has no new warnings.

- [ ] **Step 5: Look at it.** Temporarily launch with the style forced via defaults: `xcrun simctl spawn booted defaults write dev.greyhoundforty.DungeonDots dd-monsterstyle pixel`, run `mise run sim`, and screenshot room 1, room 4 (boss with crown) and a damaged monster (`DD_HP=0.45`). Check eye gaze, blink, hit flash and plasters still work. Fix palette gaps (stray off-colour pixels) in `PixelArt.palette(for:)`.

- [ ] **Step 6: Checkpoint.** Report changed files; do not commit.

---

### Task 4: Picture-only picker, sticker book and docs

**Files:**
- Create: `DungeonDots/MonsterStylePicker.swift`
- Modify: `DungeonDots/DungeonDotsApp.swift` (`CardView`, below the Play button), `DungeonDots/StickerBookView.swift` (`StickerArt`), `AGENTS.md`
- Test: `DungeonDotsTests/MonsterStyleTests.swift` (extend)

**Interfaces:**
- Consumes: `GameState.monsterStyle`, `MonsterNode(spec:style:)`.
- Produces:
  - `struct MonsterStylePicker: View { @Bindable var state: GameState }` — three big buttons, each showing the same monster (`MonsterSpec.all[0]`, Gloop) in one style, selected one has an ink ring; each has `.accessibilityLabel(style.accessibilityName)` and `.accessibilityAddTraits(.isSelected)` when chosen; minimum 60x60 pt.
  - `enum StyleThumb { static func image(spec: MonsterSpec, style: MonsterStyle) -> UIImage? }` (photo of the puppet via `SKView().texture(from:)`, cached by spec name + style).
  - `StickerArt.image(for: Int, style: MonsterStyle)`, with the cache keyed by `(id, style)`.

- [ ] **Step 1: Write failing tests:** `testThumbnailExistsForEveryStyle` (non-nil image, non-zero size, for all three styles) and `testStickerCacheIsPerStyle` (monster sticker image for `.cel` and `.pixel` are different `UIImage` instances with different pixel data).

- [ ] **Step 2: Run** `mise run test`. Expected: FAIL.

- [ ] **Step 3: Implement** the picker and thumbnail helper; show the picker in `CardView` under the Play button (only that card is the start screen). Update `StickerBookView` call sites to pass `state.monsterStyle`. Changing the picker does not rebuild a live monster (applies on Play).

- [ ] **Step 4: Run** `mise run test` and `mise run build`. Expected: PASS, no new warnings. Screenshot the start card in iPad portrait, iPad landscape and iPhone portrait; confirm the picker fits and VoiceOver labels exist.

- [ ] **Step 5: Docs.** In `AGENTS.md`: add `MonsterStyle.swift`, `PixelArt.swift`, `VoxelArt.swift`, `MonsterStylePicker.swift` to the architecture block, `dd-monsterstyle` to the saved-keys line, and a "Monster art styles (cel / pixel / voxel)" row to Version gaps (native yes, web no).

- [ ] **Step 6: Checkpoint.** Report changed files; do not commit.

---

### Task 5: Voxel spike (time-boxed; the user judges it by eye)

**Files:**
- Create: `DungeonDots/VoxelArt.swift`
- Modify: `DungeonDots/MonsterStyle.swift` (`apply` routes silhouette parts to voxel)
- Test: `DungeonDotsTests/VoxelArtTests.swift`

**Interfaces:**
- Consumes: `PixelArt.convert`, `PixelArt.cell`.
- Produces: `VoxelArt.extrude(_ pixelTex: SKTexture, cell: CGFloat, depth: CGFloat) -> SKTexture` — same `size()` as input. Each opaque cell gets a lighter top face where the cell above is transparent and a darker right face where the cell to its right is transparent, drawn up and to the right by `depth` points (an oblique projection, so the front faces stay exactly where the eyes and face overlays expect them). Top/side shades are derived from the cell's own colour (`tinted`/`scaled`), keeping to flat tones.

- [ ] **Step 1: Write failing tests:** `testSizeIsPreserved`; `testExtrusionAddsOpaquePixelsOutsideTheOriginalSilhouette` (opaque count after > before); `testFrontFacesAreUnchanged` (every opaque pixel of the input is the same colour in the output); `testEverySpecExtrudes` for all `MonsterSpec.all`.

- [ ] **Step 2: Run** `mise run test`. Expected: FAIL.

- [ ] **Step 3: Implement `VoxelArt.extrude`**, then in `MonsterStyle.apply` send parts `body`, `wing`, `ahoge`, `crown` through pixel convert then `extrude(depth: PixelArt.cell * 0.6)`; every other part stays plain pixel (the face is a flat overlay on the front faces). Use a `depth` that keeps cubes inside the 3S texture frame; if it clips, reduce it rather than growing the frame.

- [ ] **Step 4: Run** `mise run test` and `mise run build`. Expected: PASS.

- [ ] **Step 5: Show the user.** Screenshot all 6 monsters x 3 styles (contact sheet) plus a boss with crown and damage stages; ask whether the flat face on blocks looks acceptable or whether to try the SceneKit fallback for voxel only (spec approach C).

- [ ] **Step 6: Close out.** `bd close <id>` once the user accepts; report changed files and suggested commit command; do not commit.
