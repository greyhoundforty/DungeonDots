# Roadmap — Dungeon Dots

Readable snapshot of the plan. **The live source of truth is beads** (`bd list`, `bd ready`).
Each item shows its bead ID (`dd-…`). If this file and `bd` disagree, trust `bd` and update this file.

**Status (2026-12-05): every bead is closed (`bd stats`: 28 of 28) and everything is merged to `main`.** The sections below are
the history, in the order it was planned. Ideas for what to do next are at the bottom (none are beads yet: `bd create` one
before starting).

- [x] `dd-4ep` Give each light boss ten rotating, mirrored puzzles with a required detour. In 200 seeds per room, shortest-path wins fell from 170 to 0 in room 8 and 155 to 0 in room 16.
- [x] `dd-4a9` Offer an optional move limit from room 13 with a shared meter and free retries.
- [x] `dd-cam` Moon treasure and sticker from room 13, with editor support.
- [x] `dd-el5` Spread out new arrivals after gravity from room 6.
- [x] `dd-10r` Flash worn gear with the monster on impact.
- [x] `dd-4f6` Starfall — charge a smiling star together, finish with a comet, and discover four castle skies.

Ordered by priority. Each item has a short "done when" so it's clear when to tick it off.
Keep `AGENTS.md` design rules in mind: no fail state, no reading required, never stuck.

## Now: make it solid

- [x] **Playtest on the iPad** (`dd-qgn`). Compile and install already work (`mise run device`).
  Play rooms 1–4 and a boss room on the iPad mini and fix whatever is broken.
  *Done when:* rooms 1–4 are playable, and the boss room works.
- [x] **Pull the board logic out of `GameScene` into a `Board` model** (`dd-1ij`) — pure Swift: grid,
  `findPair`, `ensureMove`, the clear/gravity steps, rubble. The scene keeps only drawing and input.
  *Done when:* `GameScene` calls `Board`, and `Board` has no SpriteKit import.
- [x] **Unit tests for `Board`** (`dd-mmj`, blocked by `dd-1ij`): an XCTest target in `project.yml`
  and a `mise run test` task. Cover: a square clears the whole colour, rubble next to a clear cracks,
  gravity refills every column, `ensureMove` always leaves a pair, rocks never exceed `maxRocks`.
- [x] **Parent gate + settings** (`dd-ju1`). Long-press the sound button for 2 s to open settings:
  sound, haptics, reset progress, jump to a room. Kids can't open it by accident.
  *Done when:* the start card no longer needs the "Start again" link.
- [x] **Investigate the `xcodebuild` "Supported platforms … is empty" warning** (`dd-5un`). Not reproducible any more (Xcode 27.2): a device deploy prints nothing.

## Next: things he'll notice

- [x] **Dungeon map between rooms** (`dd-g52`). A winding path of room doors, with a crown on each
  beaten boss door and the current room glowing. Tap the glowing door to play.
  *Done when:* it replaces the "Next room" card and shows progress at a glance.
- [x] **Sticker book of treasures** (`dd-2m5`). Each chest drops a random sticker
  (gems, potions, monster portraits). A book screen shows collected stickers and empty outlines.
  *Done when:* stickers persist and the book is reachable from the map.
- [x] **Power-up tiles** (still no fail state):
  - [x] **Bomb** (`dd-yz6`) — a chain of 6+ leaves a bomb; tapping it clears the 3×3 around it.
  - [x] **Key** (`dd-toi`) — sometimes spawns; drop it to the bottom row (clear the dots under it) to open a bonus chest.
- [x] **Boss mini-games** (`dd-ox3`): every second boss (rooms 8, 16, 24...) is a Flow Free-style "power the light" puzzle:
  connect matching lights, each pair fires a beam at the boss. Rules in `FlowPuzzle.swift`, drawing in `LightLayer.swift`.
  Design: `docs/superpowers/specs/2026-12-04-light-boss-design.md`. Still to do: playtest on the iPad mini (`dd-qgn`),
  a web port (version gap), and a start-card hint picture for light bosses.
- [x] **More boss attacks**, one per boss, all gentle:
  - [x] Slime boss (`dd-25z`): covers 2 dots in goo (needs one extra clear next to them).
  - [x] Bat boss (`dd-jjl`): swaps two dots.
  - [x] Ghost boss (`dd-zx4`): makes a dot invisible for one move (it shimmers).
- [x] **Background music** (`dd-tm3`): a soft looping dungeon tune with its own volume, ducked during the fanfare. Synthesized or a small bundled file; music is the one place a sound file is acceptable.

## Then: polish

- [x] **Port the anime monsters to the web version** (`dd-4u2`). See the version gaps table in `AGENTS.md`.
- [x] **Monster entrance** (`dd-b7d`): each monster drops in, bounces and waves before the room starts. Bosses get a dramatic slow walk-in.
- [x] **Bonk feedback** (`dd-c11`): a small floating "-1" / "-3" number and a brief white flash on the monster for each hit.
- [x] **Save mid-room** (`dd-amk`): keep the grid, hp and moves if the app is closed during a room.
- [x] **Accessibility** (`dd-ost`): VoiceOver labels on cards and buttons, honour Reduce Motion (no screen shake,
  softer bursts), and check the treasures are distinguishable in greyscale (shapes already differ).
- [x] **World themes** (`dd-rk1`): the wall, board slab and torch flames change after every boss (every 4 rooms): dungeon → moss cave → ice crypt → lava forge, then repeat. Rules in `World.swift`, colours in `WorldTheme` (`Art.swift`), fade on the first room of a new world.

## Later / maybe

- [x] **TestFlight** (`dd-bol`): `mise run archive` + `xcrun altool`/App Store Connect upload, so the family iPad updates without a cable.
- [x] **Two-player pass-and-play** (`dd-hxf`): take turns bonking the same monster. A parent switches it on in settings; each move (or each beam in a light-puzzle boss) passes the turn, and a flame / drop badge in the top-left corner shows whose go it is. No scores, nobody loses.
- [x] **Room editor for Dad** (`dd-b6t`): hand-design boards, saved as JSON and loadable in the app. Paint a board in `web/editor.html`, save the JSON into the app's `Documents/Rooms` folder (Files app, or `mise run rooms`); that room then starts with the board. Format and rules in `RoomLayout.swift`; examples in `rooms/`.

## Also done (not in the plan above)

- [x] **Web monster materials** (`dd-5ms`) and the **web room editor** (`web/editor.html`, `dd-b6t`).
- [x] **Plaster, star and belly-plate overlaps** (`dd-qim`) and a **silhouette pass** from the concept art (`dd-37r`, notes in
  `docs/monster-concepts.md`, made for `dd-dog`): Gloop's skirt, Rocky's boulder with arms and feet, Boo's bell shape.
- [x] **Monster art style toggle** (cel / pixel / voxel) on the start card, from a parallel session (PR #25, plan and spec in
  `docs/superpowers/`).
- [x] **GitHub Actions CI** (`build-and-test` on every PR and push to `main`).

## Monster recovery (opt-in: the monster heals if the child is idle a long time)

Off by default and switched on by a parent, because it bends design rule 1 (no timers, no punishment).

- [x] **Reverse the damage visuals** (`dd-ipz`): plasters peel off, the worried face and stars/tears go, the size and hearts grow back, with a
  sparkle and a soft tune (`HurtStage.swift`, `MonsterNode.setHealth` both ways, `GameScene.heal`). Checked on the iPad mini 26.2 simulator in
  cel, pixel and voxel with the debug switch `DD_HEAL`. Not checked: hearts refilling on screen (the start card hides them), Reduce Motion on a device, the real iPad.
- [x] **The pure `Recovery` rule, tests and the parent setting** (`dd-1e1`): `Recovery.swift` (grace 15 s, a heal every 4 s, about 4% a step,
  at most 25% per room, never in light bosses or while a finger is down, ignores huge time steps), the `dd-regen` switch in parent settings
  (off by default) and the amendment to design rule 1 in `AGENTS.md`.
- [x] **Wire the idle heal into `GameScene`** (`dd-gob`): `update` ticks `Recovery` and heals; `regained` is saved in the room save so the
  cap holds across relaunches; the settings card counts as not playing. Checked on the iPad mini 26.2 simulator with `DD_PLAY=1`: on, the
  monster starts healing about 20 s in, hearts refill and stars/tears go, and it stops at the cap; off, nothing changes. Not checked: touching
  the screen mid-wait on a real device, closing and resuming after a heal, two-player mode, the real iPad.
- [x] **Less grouped starting boards from room 6** (`dd-rks`): `Board.scatter(forRoom:)` (0 up to room 5, then 0.45 rising to 0.75) makes the
  opening fill re-colour treasures that match the one to their left or above; if that leaves no pair, one is planted. Refills are still
  plain random. Tested by averaging neighbouring pairs over 300 boards (room 12 under 60% of room 5) and a 500-board always-has-a-move check.
  Looked at rooms 3 and 10 on the iPad mini 26.1 simulator. Not checked: how it *feels* on the real iPad (`dd-dkv`).
- [x] **Gear for recycled monsters** (`dd-d80`): from room 9, when the six monsters start repeating, each section of rooms gives everyone a new
  outfit (`MonsterGear`: helmet+shield, scarf+sword, helmet+cape+scarf, then round again; bosses skip the helmet). Cosmetic only. Checked all six
  monsters plus bosses in cel, and three of them in pixel and voxel, on the iPad mini 26.1 simulator. Not checked: the real iPad, iPhone,
  and the white hit-flash (it covers the body, not the gear). Ideas: colour variants per lap, gear in the sticker book.
- [x] **Harder flow-laser bosses** (`dd-9m1`): `FlowPuzzle.tier(forRoom:)` fills 62% / 78% / 90% of the grid by boss (was 44-70%), the first light boss
  now has 4 pairs (was 3), and the generator prefers boards a shortest-route-in-turn player can't beat (`isNaivelySolvable`). Still solvable by construction;
  tests cover coverage, solvability and "harder than the old generator". Looked at rooms 8 and 16 on the iPad mini 26.1 simulator. Not checked: real-iPad feel
  (`dd-dkv`), and a play-through to a win on the new boards. Honest limit: about half of room 8 and 16 boards can still be beaten by the naive method.
- [x] **Boss tricks: scramble and opt-in heal** (`dd-kwj`): a classic boss's turn is now a roll (`BossTricks`): its own trick, a scramble of the
  whole board (`Board.scramble`), or, with the new parent switch "Bosses can heal a little" (`dd-bossheal`, off by default), a heal of about 8% that shares
  idle recovery's quarter-of-the-room cap. Rule 1 in `AGENTS.md` now names both opt-in exceptions. Checked on the iPad mini simulator with the debug switch
  `DD_TRICK`: the heal (hearts and face recover) and a scramble (full valid board); UI layout tests pass with the extra settings row. Not checked: a scramble
  caught mid-drag on a device, the real iPad, a long boss fight with every trick in turn.
- [x] **Play-through soak test** (`dd-zdz`): `PlaythroughTests` plays every dot-board room 1-40 to a win with a random player (all boss tricks included), checks
  "never stuck" after every move, replays light-boss solutions, plays Dad's boards and loads odd layouts. Found and fixed a real hang: a hand-made layout with no two
  touching treasures (a chequerboard of rubble) sent `ensureMove` into an endless loop; it now frees a pair. Both a missing guard and a missing post-refill
  `ensureMove` were confirmed to make the tests fail. `GameRules.swift` now holds the shared numbers. Not done: a UI-level version through the real touch handling.

- [x] **Boss warning cue** (`dd-06p`): a picture bubble opposite the weakness bubble warns one whole move before a scramble (potion ⇄ gem) or a heal (heart + plus); the boss's
  own trick has none. The trick is now rolled one move into each cycle (so a heal sees the boss's real health), a soft sound plays, and just before the boss acts the
  treasures wobble or the boss breathes in (skipped under Reduce Motion; the bubble stays). Checked both cues on the iPad mini 26.1 simulator with `DD_TRICK`. Not checked:
  the cue in a real fight, iPhone portrait (bubble position near the screen edge), Reduce Motion on a device, the real iPad.

- [x] **Gear in the sticker book** (`dd-l6b`): 18 new outfit stickers (each of the 6 monsters in each of the 3 outfits), earned by beating a normal-room monster that wears
  the outfit (`StickerBook.award(beating:)`); the book grows from 11 to 29 and old saves load unchanged. Rendered all 29 pictures in cel and pixel style (a throwaway contact
  sheet); the book view itself was opened on the simulator with `-dd-book YES` but only its first rows, which show the old stickers. Not checked: scrolling to the outfit
  rows in the real book, the "new sticker" pop for an outfit sticker, voxel style, iPhone, the real iPad.

- [x] **Boss personalities** (`dd-z0j`): each classic boss has its own odds for its own trick / a scramble / a heal (`MonsterSpec.odds`, `BossOdds`): Gloop 6/2/2, Batty 4/4/2 (shuffles
  the most), Rocky 7/1/2 (almost always rubble), Boo 4/3/3; the no-repeat rule and heal opt-in are unchanged, and the soak test rolls with each boss's own odds. Batty started at 3/5/2 and
  was toned down after a test showed it would scramble more than half its turns. Checked on the simulator that the `DD_TRICK` debug switch still forces the cue. Not checked: how the four
  fights feel over a whole boss fight on the iPad.

- [x] **Gear colour variants per lap** (`dd-gee`): each lap through the three outfits wears the next colour set (`Palette.gearTones`, `MonsterGear.variant`): steel for rooms 9-20,
  bronze (teal scarf, purple cape, silver trim) for 21-32, gold (pink scarf, blue cape, orange trim) for 33-44, then round again. Only colours change, so outfit stickers stay
  the same and are always drawn in steel. Looked at four monsters x three outfits x three colour sets in cel (a throwaway contact sheet). Not checked: pixel and voxel in the new
  colours (the pixel palette includes them and a test builds every combination), the real iPad, a purple cape against Batty (low contrast, but the ink outline separates it).

## Layout and UI tests

- [x] **Settings card on short screens** (`dd-6wg`): in iPad mini landscape (744 pt tall) the card was 742 pt tall and ran 20 pt off the bottom of
  the screen; it now picks a roomy layout, then a tighter one, then a scrolling copy (`ViewThatFits`), and the long "Monster heals if you're slow"
  label no longer truncates on an iPhone. iPhones are portrait-only, so there is no iPhone-landscape case. Found and checked with the new UI tests.
  Not checked: other iPhone sizes, Dynamic Type (the card uses fixed font sizes), the start card and map in landscape, the real iPad.
- [x] **UI tests that tap** (`dd-do7`): `FlowUITests` (5 tests) join the 2 layout tests: Play, long-press into settings and Close, a quick tap only
  mutes, a board tile switches Off and stays Off after a relaunch, and a touch restarts the idle-heal clock. 176 unit tests and all 7 UI tests pass
  on the iPad mini and iPhone 17 simulators; the heal test was mutation-checked (without the touch it fails). Not done: CI does not run them yet
  (about 2 minutes, simulator-dependent), the board tile on a real touch, the real iPad.
  *Found on the way:* the text VoiceOver reads for the board ("Monster has N of 5 hearts left") was only set when a room was built or the monster
  healed, so it said "5 of 5" through a whole room of bonks; it now follows the monster's real health (`HealthSummary`, pure and tested).
- [x] **Reduce Motion variants on the simulator** (`dd-128`). Checked on the iPad mini 26.2 simulator with Reduce Motion on, against the
  same frames with it off: the light-boss start card shows the finished line with the finger at its end and does not move; a healing
  monster loses its stars, second plaster and worried face by fading in place (no tilt), and the heal sparkle is a couple of tiny
  stars instead of an arc of 5-7 that climbs. Not checked: the shake and star burst on a bonk (needs a touch), a real device, the real iPad.

## Ideas for next (none are beads yet)

- **Play it on the real iPad for feel** (`dd-qgn` was checked on simulators): drag comfort, sound levels, how long a room takes,
  and whether the entrance and Reduce Motion behave.
- [x] **First real `mise run upload`** to TestFlight (`dd-7jb`, 2026-12-09): run by the owner with their App Store Connect key;
  `UPLOAD SUCCEEDED`, delivery accepted. Not recorded here: how the build did in App Store Connect processing, or an install through
  the TestFlight app.
- [x] **Decide the web prototype's future** (`dd-bal`): frozen, iOS first (2026-12-05). `web/editor.html` stays maintained because it
  makes the boards the app loads. Un-freezing would need a bead per feature port.
- [x] **A start-card hint picture for light bosses** (`dd-365`): the card before room 8, 16, ... shows a finger dragging a line between two
  gems (`LightHint.swift`) with wording that fits the light puzzle. Static under Reduce Motion. The web port of the light puzzle is dropped
  (web is frozen, `dd-bal`). Not checked: iPhone, landscape, Reduce Motion on a device, VoiceOver, the real iPad.
- [x] **More of Dad's boards and an in-app way to pick them** (`dd-cli`): six new example boards in `rooms/` (rooms 1, 2, 4, 5, 6, 7) and a
  "Dad's boards" row in parent settings with an on/off switch per board (`BoardSwitches.swift`, `dd-boards-off`). Not checked: tapping a
  tile on a simulator (no tap tool), iPhone portrait, iPad landscape, VoiceOver, or on the real iPad.
- [x] **Pixel and voxel versions of the new silhouettes** (`dd-bl1`): checked on the iPad mini 26.2 simulator for the boss versions of
  Gloop (room 4), Rocky (20) and Boo (28); crown, eyes, blush and outline all survive the pixel and voxel conversion. Not checked:
  the non-boss versions, damage stages at low hp, and iPad landscape.

## Done

- [x] Two Dots–style board, squares clear a whole colour, gravity refill, hint after 5 s
- [x] Monsters per room, flyers bonk the monster, chest on win
- [x] Boss every 4th room: crown, weakness ×3 bubble, stomp → rubble (capped at 8)
- [x] Native iOS/iPadOS app (SpriteKit + SwiftUI), iPad landscape layout, haptics, synthesized sound
- [x] Anime cel-shaded monsters (native)
- [x] Health as draining hearts + visible damage stages (native + web)
- [x] First build on a Mac: compiles, installs and launches on the iPad mini (2026-12-04)
