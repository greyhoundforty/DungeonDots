# Roadmap — Dungeon Dots

Readable snapshot of the plan. **The live source of truth is beads** (`bd list`, `bd ready`).
Each item shows its bead ID (`dd-…`). If this file and `bd` disagree, trust `bd` and update this file.

Ordered by priority. Each item has a short "done when" so it's clear when to tick it off.
Keep `AGENTS.md` design rules in mind: no fail state, no reading required, never stuck.

## Now: make it solid

- [ ] **Playtest on the iPad** (`dd-qgn`). Compile and install already work (`mise run device`).
  Play rooms 1–4 and a boss room on the iPad mini and fix whatever is broken.
  *Done when:* rooms 1–4 are playable, and the boss room works.
- [x] **Pull the board logic out of `GameScene` into a `Board` model** (`dd-1ij`) — pure Swift: grid,
  `findPair`, `ensureMove`, the clear/gravity steps, rubble. The scene keeps only drawing and input.
  *Done when:* `GameScene` calls `Board`, and `Board` has no SpriteKit import.
- [x] **Unit tests for `Board`** (`dd-mmj`, blocked by `dd-1ij`): an XCTest target in `project.yml`
  and a `mise run test` task. Cover: a square clears the whole colour, rubble next to a clear cracks,
  gravity refills every column, `ensureMove` always leaves a pair, rocks never exceed `maxRocks`.
- [ ] **Parent gate + settings** (`dd-ju1`). Long-press the sound button for 2 s to open settings:
  sound, haptics, reset progress, jump to a room. Kids can't open it by accident.
  *Done when:* the start card no longer needs the "Start again" link.
- [ ] **Investigate the `xcodebuild` "Supported platforms … is empty" warning** (`dd-5un`). Harmless so far.

## Next: things he'll notice

- [ ] **Dungeon map between rooms** (`dd-g52`). A winding path of room doors, with a crown on each
  beaten boss door and the current room glowing. Tap the glowing door to play.
  *Done when:* it replaces the "Next room" card and shows progress at a glance.
- [ ] **Sticker book of treasures** (`dd-2m5`, blocked by `dd-g52`). Each chest drops a random sticker
  (gems, potions, monster portraits). A book screen shows collected stickers and empty outlines.
  *Done when:* stickers persist and the book is reachable from the map.
- [ ] **Power-up tiles** (still no fail state):
  - [x] **Bomb** (`dd-yz6`) — a chain of 6+ leaves a bomb; tapping it clears the 3×3 around it.
  - [x] **Key** (`dd-toi`) — sometimes spawns; drop it to the bottom row (clear the dots under it) to open a bonus chest.
- [x] **Boss mini-games** (`dd-ox3`): every second boss (rooms 8, 16, 24...) is a Flow Free-style "power the light" puzzle:
  connect matching lights, each pair fires a beam at the boss. Rules in `FlowPuzzle.swift`, drawing in `LightLayer.swift`.
  Design: `docs/superpowers/specs/2026-12-04-light-boss-design.md`. Still to do: playtest on the iPad mini (`dd-qgn`),
  a web port (version gap), and a start-card hint picture for light bosses.
- [ ] **More boss attacks**, one per boss, all gentle:
  - [x] Slime boss (`dd-25z`): covers 2 dots in goo (needs one extra clear next to them).
  - [x] Bat boss (`dd-jjl`): swaps two dots.
  - [x] Ghost boss (`dd-zx4`): makes a dot invisible for one move (it shimmers).
- [ ] **Background music** (`dd-tm3`): a soft looping dungeon tune with its own volume, ducked during the fanfare.
  - Bat boss (`dd-jjl`): swaps two dots.
  - Ghost boss (`dd-zx4`): makes a dot invisible for one move (it shimmers).
- [x] **Background music** (`dd-tm3`): a soft looping dungeon tune with its own volume, ducked during the fanfare. Synthesized or a small bundled file; music is the one place a sound file is acceptable.

## Then: polish

- [x] **Port the anime monsters to the web version** (`dd-4u2`). See the version gaps table in `AGENTS.md`.
- [x] **Monster entrance** (`dd-b7d`): each monster drops in, bounces and waves before the room starts. Bosses get a dramatic slow walk-in.
- [x] **Bonk feedback** (`dd-c11`): a small floating "-1" / "-3" number and a brief white flash on the monster for each hit.
- [x] **Save mid-room** (`dd-amk`): keep the grid, hp and moves if the app is closed during a room.
- [ ] **Accessibility** (`dd-ost`): VoiceOver labels on cards and buttons, honour Reduce Motion (no screen shake,
  softer bursts), and check the treasures are distinguishable in greyscale (shapes already differ).
- [x] **World themes** (`dd-rk1`): the wall, board slab and torch flames change after every boss (every 4 rooms): dungeon → moss cave → ice crypt → lava forge, then repeat. Rules in `World.swift`, colours in `WorldTheme` (`Art.swift`), fade on the first room of a new world.

## Later / maybe

- [x] **TestFlight** (`dd-bol`): `mise run archive` + `xcrun altool`/App Store Connect upload, so the family iPad updates without a cable.
- [x] **Two-player pass-and-play** (`dd-hxf`): take turns bonking the same monster. A parent switches it on in settings; each move (or each beam in a light-puzzle boss) passes the turn, and a flame / drop badge in the top-left corner shows whose go it is. No scores, nobody loses.
- [x] **Room editor for Dad** (`dd-b6t`): hand-design boards, saved as JSON and loadable in the app. Paint a board in `web/editor.html`, save the JSON into the app's `Documents/Rooms` folder (Files app, or `mise run rooms`); that room then starts with the board. Format and rules in `RoomLayout.swift`; examples in `rooms/`.

## Done

- [x] Two Dots–style board, squares clear a whole colour, gravity refill, hint after 5 s
- [x] Monsters per room, flyers bonk the monster, chest on win
- [x] Boss every 4th room: crown, weakness ×3 bubble, stomp → rubble (capped at 8)
- [x] Native iOS/iPadOS app (SpriteKit + SwiftUI), iPad landscape layout, haptics, synthesized sound
- [x] Anime cel-shaded monsters (native)
- [x] Health as draining hearts + visible damage stages (native + web)
- [x] First build on a Mac: compiles, installs and launches on the iPad mini (2026-12-04)
