# Light-puzzle bosses (dd-ox3) — design

## Intent
Some bosses are beaten by a different puzzle in the same style: a Flow Free-like "power the light" game.
Connect each pair of matching coloured lights with a path; each finished path fires a beam that hurts
the boss. For a 5-year-old: no fail state, no reading, big forgiving touch, happy feedback everywhere.

## Goals / non-goals
- Goals: variety between bosses; every puzzle always solvable; room still ends via `win()` (chest, crown, map, stickers unchanged).
- Non-goals: timers, move limits, scores, text on screen, PNG art, web port (record as a version gap).
- Anti-goals: any state where the player is stuck or "wrong" in a way they can see as failure.

## Decisions (owner)
- Bosses alternate: boss #1 (room 4) classic with weakness x3, boss #2 (room 8) light puzzle, #3 classic, #4 puzzle...

## Approaches
1. **Own layer inside `GameScene` (chosen):** `GameScene` owns a `lightLayer` node and a `FlowPuzzle`; touch events route to it while active. Reuses monster, hearts, `bonk()`, `win()`, `burst`, `Synth`.
2. Separate `SKScene`: duplicates hearts/monster/win and rewires map flow. Rejected.
3. Mode flag in the dot-board code: tangles two touch models. Rejected.

## Design
- **Model (`FlowPuzzle.swift`, no SpriteKit):** `n x n` grid, `pairs` (colour id, two endpoint cells), `paths[colour] = [Cell]`.
  - Rules: a path starts at an endpoint, extends to an orthogonal neighbour, never crosses another colour's path or endpoint, ends at the twin endpoint. Dragging into another colour's path *cuts* that path back to the point of contact (no error). Dragging back along your own path shrinks it. Tapping an endpoint clears that colour's path.
  - `isConnected(colour)`, `isSolved`, `hint()` (the next unconnected pair plus a route for it), `solve()` (backtracking, used by tests and by `hint()`).
  - Generator: partition the grid into `k` non-touching-issue random walks (build paths first, endpoints = path ends), so the board is solvable by construction; reject boards where a path is shorter than 3 cells or any pair is adjacent-trivial; verify with `solve()`.
  - Size (changed while building): always 6x6 so it reuses the dot board's slab and layout; pairs: 3 (room 8), 4 (rooms 9-16), 5 (later).
- **Damage:** each newly connected pair fires one bolt = equal share of boss max HP (`bonk(share)`); the last pair does the remainder so HP hits 0 exactly. Un-connecting a pair after connecting never heals the boss (no punishment, my call): damage is awarded once per colour.
- **Scene:** lights are cel-shaded gems (`Art.cel`, `Palette`), paths are thick rounded glowing lines in the colour, a beam flies path→boss on connect with `burst`, new `Synth` sounds (`lightOn`, `beam`) and a haptic. Cell hit-test uses the same strict/forgiving split as `cellAt(strict:)`. Idle 5s → hint pulses the next pair's two lights (like the dot hint).
- **Layout:** puzzle board occupies the same rect as the dot board in portrait and iPad landscape, so `layout()` is reused.
- **Debug:** no code switch needed: launch with `-dd-level 8` (UserDefaults argument) to land on a light boss.
- **Tests (`FlowPuzzleTests.swift`):** no crossing, endpoint matching, cutting, shrink/clear, solved detection, hint always valid, generator yields solvable boards for many seeds and sizes.

## Left to the builder
Exact colours (reuse the treasure palette), beam animation timing, sound design.
