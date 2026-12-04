# Light-puzzle bosses Implementation Plan

> Executed natively in one session (owner said "build it"). Spec: `docs/superpowers/specs/2026-12-04-light-boss-design.md`

**Goal:** Every second boss (rooms 8, 16, 24...) is beaten by connecting matching lights; each connected pair fires a beam that bonks the boss.
**Architecture:** pure `FlowPuzzle` model (+ tests) -> `LightLayer` SKNode (drawing + touch) -> small hooks in `GameScene.startLevel/touches/layout/update`.
**Global constraints:** no SpriteKit in the model; all art drawn in code; no fail state/timers/move limits; room ends via `win()`; build with no warnings; iOS 17.

## Tasks
1. `DungeonDots/FlowPuzzle.swift` + `DungeonDotsTests/FlowPuzzleTests.swift`: `FlowPair`, `FlowMove`, `FlowPuzzle` (`begin(at:)`, `extend(_:to:)`, `isConnected`, `isSolved`, `claimNewlyConnected`, `hint`, `solve`, `generate`, `split`, `isLightBoss`, `size(forRoom:)`). Tests: no crossing (property test), cut, backtrack, endpoint rule, hint, generator solvable for many seeds, damage split sums.
2. `Synth.lightOn/beam`, `LightLayer.swift` (gems, glowing paths, hint pulse, strict/forgiving touch, callback `onConnected`).
3. `GameScene`: choose light mode in `startLevel`, hide dot board, forward touches, beam + `bonk(share)`, DEBUG `DD_FLOW=1`/`DD_LEVEL`.
4. Build, run tests, verify on iPad (portrait + landscape) and iPhone simulators, revert hacks, update AGENTS.md + ROADMAP.md.

## Review focus
- Dragging a colour across another colour's path never errors and never leaves overlapping cells (property test).
- Un-connecting a pair never heals the boss; each colour pays damage once.
- Finger lifts mid-path leave the path in place (no fail).
- Rotation mid-puzzle re-lays the board.
