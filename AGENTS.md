# AGENTS.md — Dungeon Dots

Read this before changing anything. It tells a coding agent (or a person) what this project is,
how it's put together, and the rules that keep it right for its player.

## What this is

A Two Dots–style puzzle game for a **5-year-old**. You drag across neighbouring matching treasures
to clear them, and every cleared treasure flies up and bonks a cute monster. Beat the monster to
clear the room. Every 4th room is a boss. The setting is a torch-lit dungeon, and the art is
cel-shaded (flat tones, a hard shadow, a thick ink outline). The monsters use an anime style.

There are two versions that should stay feature-matched:

| Version | Where | Tech |
|---|---|---|
| **Native iOS/iPadOS app** (main) | `DungeonDots/` | Swift, SpriteKit (game) + SwiftUI (shell), iOS 17+ |
| Web prototype (**frozen**) | `web/index.html` | One self-contained HTML file, canvas 2D, no dependencies |

**The web prototype is frozen (decided 2026-12-05, `dd-bal`): this project is iOS first.** Don't port new features to
`web/index.html` and don't add rows to "Version gaps" for new work; fix it only if it breaks. The table below records where it
stopped. `web/editor.html` is NOT frozen: it makes the boards the iOS app loads, so keep it matching the board format.
To un-freeze, make a bead for the specific port.

## Design rules for a 5-year-old (don't break these)

1. **No fail state by default.** Unlimited moves and no timers or game-over screens.
   *Three opt-in exceptions.* (1) A parent can switch on "Monster heals if you're slow" in settings (`dd-regen`, **off by default**; see
   `Recovery.swift`). The rule is: it only acts once the child has done nothing for 15 s (well after the 5 s hint), so the first heal
   comes about 19 s in; it heals a few percent every 4 s, gives back at most a quarter of a room's health, and never runs on the
   start card, the map, in light-puzzle bosses or while a finger is on the board. (`Recovery` is the pure rule; `GameScene` has to
   pass it `allowed(...)`, which `dd-gob` does.) (2) A parent can switch on "Bosses can heal a little" (`dd-bossheal`, **off by
   default**, `dd-kwj`): on a classic boss's turn the roll can come up "heal", which gives back about 8% (`Recovery.bossHeal`). It
   shares idle recovery's quarter-of-the-room cap, so the two together never give back more than that, it is never twice in a
   row, and light-puzzle bosses never heal. (3) Parents can enable “Move limit from room 13” (`dd-4a9`, off by default).
   This is a hard limit with unlimited free retries. The last move's damage lands before retry is offered.
   Turning the limit off lets the child continue the same board. Don't add any other timer or heal without the same treatment: off by default,
   parent-controlled, capped so a win stays reachable.
2. **No reading needed to play.** Show information with pictures: hearts for health, plasters for
   damage, a speech bubble with an item and "x3" for a boss's weakness. Text on cards is for the
   parent reading aloud.
3. **Never stuck.** `ensureMove()` must run after every board change, so a match always exists (even for a hand-made board that is mostly
   rubble: it frees a pair rather than loop forever). `PlaythroughTests` plays rooms 1-40 to a win and checks this after every move. A hint hops two matching dots after 5 idle seconds.
4. **Big, forgiving touch.** Cells are large, starting a chain accepts a touch anywhere in the cell,
   and extending it requires the finger near the dot's middle (`cellAt(strict:)`), so diagonal swipes don't misfire.
5. **Juice on everything.** Every action gets a sound plus a visual (and a haptic on iPhone). Keep the reactions happy, never scary.
   Respect Reduce Motion (`GameScene.reduceMotion`): no screen shake, smaller star bursts. New effects should check it.
   Treasures must stay different by *shape*, not only colour (checked in greyscale); outlined headings need an
   `.accessibilityLabel` so VoiceOver reads them once.
6. **Gentle bosses.** Boss attacks get in the way but never punish: rubble is capped at `maxRocks` and always crackable.

## Code conventions

- **Comment generously.** The owner is learning: explain *why* and how the logic works, not just
  what a line does. New functions get a doc comment, and tricky maths gets a sentence.
- **All art is drawn in code** (Core Graphics → `SKTexture`, or canvas in the web version). The only image file is the app icon. Don't add PNG sprites for game art.
- **Drawing coordinates are y-down, in "units".** Art functions draw around (0, 0) at a design size
  (`MonsterArt.S = 100`, `Art.itemR = 60`) and the scene scales sprites. SpriteKit itself is
  y-up, so convert design (x, y) to node (x, −y).
- **Cel shading goes through `Art.cel(...)`**: dark fill → clip → base fill nudged up-left →
  optional rim light → hard highlight → ink stroke. Reuse it, and keep to three flat tones per surface (`Tone`).
- **Palette lives in `Palette`** (`Art.swift`). Ink is `#1a0f1f`. Don't hard-code new colours in scene code.
- **Sound is synthesized** (`Synth` in `Audio.swift`): there are no audio files. Add sounds as named methods.
  The background tune is composed in code too (`MusicScore` in `Music.swift`, looped by `Synth.startMusic()`, ducked
  under fanfares, own on/off switch in parent settings, `dd-music`). Tune it by editing the score arrays there.
- **Tunable rules** sit as constants at the top of `GameScene` (`N`, `bossEvery`, `stompEvery`,
  `maxRocks`, `maxGoo`, `bombChain`, `keyChance`, `hintDelay`). Monster health is in `startLevel()`.
- **The project file is generated.** Edit `project.yml`, never `DungeonDots.xcodeproj` (it's git-ignored).
- **CLI first.** Workflows run as mise tasks in `mise.toml`. Add a task rather than documenting a manual Xcode click-path.

## Architecture (native)

```
DungeonDotsApp.swift  SwiftUI: SpriteView full-screen + HUD (title, mute) + parchment cards + settings
World.swift           Pure world rule: `World.forRoom(room, bossEvery:)` picks the wall style (changes after each boss,
                      cycles dungeon → moss cave → ice crypt → lava forge); colours are `WorldTheme` in Art.swift
Stickers.swift        Pure sticker-collection rules (StickerBook); StickerBookView.swift draws the book. 30 stickers: 5 original treasures + 6 monster
                      portraits (ids 0-10, the original book: a random one drops from each chest) + 18 outfit stickers (`dd-l6b`, ids 11-28: each monster
                      in each `MonsterGear` outfit). An outfit sticker is EARNED: beating a normal-room monster that wears an outfit gives that exact
                      sticker if he lacks it (`award(beating:)`; bosses give none); otherwise the chest usually gives a random base sticker.
                      Moon sticker 29 previews room 13 in the room-12 chest (later saves get it on their next non-outfit drop). All 18 outfits are reachable by
                      room 32. Old saves (ids 0-28) load unchanged.
MapView.swift         SwiftUI dungeon map shown after a room is cleared (replaces the old Next room card)
FlowPuzzle.swift      Pure rules of the "power the light" boss puzzle (paths, cut/shrink, hint, solver, generator, difficulty tiers)
LightLayer.swift      SKNode that draws that puzzle (gems, glowing paths, hint trail) and turns touches into moves
LightHint.swift       The start-card picture before a light boss: pure `LightHintPlan` (route + timing, unit tested) and
                      `LightHintView` (SwiftUI: a finger drags a line between two gems; static under Reduce Motion)
MoveLimit.swift       Pure shared budget, enabled by dd-move-limit. Dot boards count clears and bombs against ceil(4 × hp / 9).
                      Light bosses count drags with at least one accepted step (10 in room 16, 8 thereafter). Retry keeps the lights.
                      The HUD shows a gold meter and a number. Settings can disable the limit even from the retry card.
GameState.swift       @Observable state shared by SwiftUI and the scene; saved in UserDefaults
                      (dd-level, dd-muted, dd-haptics, dd-stickers, dd-music, dd-room, dd-two, dd-monsterstyle, dd-boards-off, dd-regen, dd-bossheal, dd-move-limit)
RoomSave.swift        Pure save of a half-played room (grid, hp, moves, boss weakness as JSON in `dd-room`); `GameScene` writes it
                      once the board settles after a change, resumes it on launch / Play, clears it on a fresh start or a win.
                      Light-puzzle boss rooms aren't saved. Invalid or mismatched saves are ignored.
Turns.swift           Pure two-player turn order (`TurnOrder`); `GameState.twoPlayer` (`dd-two`, parent settings) turns it on,
                      `GameScene.finishMove()` passes the turn, `TurnBadge` (flame = player one, drop = player two) shows it
BoardSwitches.swift   Pure: which of Dad's boards a parent switched off (`dd-boards-off`, file names; none saved = all on) and
                      `RoomLayout.preview` (the board as picture cells). `BoardPickerRow` in settings draws them.
RoomLayout.swift      colours(forRoom:) unlocks the moon at room 13 (dd-cam). Five-colour saves resume with six-colour refills. Pure format for Dad's hand-designed boards (JSON rows of `0-5 R B K`); `RoomLayouts.entries` lists them with file
                      names and `RoomLayouts.load(disabled:)` reads `Documents/Rooms/*.json`
GameRules.swift       Pure: the tunable numbers (board size, `bossEvery`, `stompEvery`, caps, `keyChance`, `bombChain`, `maxHp(forRoom:boss:)`); `GameScene`
                      and the play-through tests read the same values.
Board.swift           Pure rules, no SpriteKit: Tile grid, findPair, ensureMove, clear + gravity, rubble. `Board.scatter(forRoom:)`
                      (`dd-rks`) breaks up same-colour neighbours on the opening fill from room 6. Refills use 65% of that chance on new plain tiles only (dd-el5). Rooms 1-5 stay plain random.
Starfall.swift        Pure helper rule (dd-4f6). Every third dot-board move (including bombs) adds 2-6 hits based on chain length.
                      The saved move count supplies the shared charge. GameScene draws the lamps, preview and comet. Light bosses skip it.
StarArt.swift         Original code-drawn star companion and world-specific castle window behind the monster.
GameScene.swift       SKScene: layout (portrait / iPad landscape), touches → chain, clearing,
                      gravity, flyers → bonk(), hearts, boss stomp, effects
Entrance.swift        Pure timing of a monster's arrival (`EntrancePlan`); `MonsterNode.enter` animates it
Monster.swift         MonsterSpec (data) · MonsterArt (drawing) · MonsterNode (a single white silhouette covers the body and gear on hits in all styles, dd-10r; animated puppet:
                      blink, gaze, wings, hit face, damage stages via setHealth, which also heals: marks come off, `healSparkle`)
MonsterGear.swift     Pure (`dd-d80`): which flair a monster wears. From the second lap of monsters (room 9) every section of rooms gets one
                      of three outfits (helmet+shield, scarf+sword, helmet+cape+scarf; they cycle); a boss skips the helmet, since it
                      wears a crown. Cosmetic only. `MonsterSpec.forRoom` fills `spec.gear`; the roster itself stays plain. Each LAP through the three outfits
                      (12 rooms) wears the next colour set (`dd-gee`, `Palette.gearTones`: steel, bronze, gold; `MonsterGear.variant`, `spec.gearVariant`),
                      so rooms 9-20 steel, 21-32 bronze, 33-44 gold, then round again. Only colours change: the pieces, and so the outfit
                      sticker earned, are the same in every lap (stickers are always drawn in steel).
MonsterGearArt.swift  The pictures and placement for each `GearPiece` (drawn in code, fitted to each body shape). Gear parts are named
                      `gear.<piece>...v<variant>` so `MonsterStyle` snaps them to their own small palette (`PixelArt.gearPalette`, every variant's colours) in pixel and voxel.
HurtStage.swift       Pure: which damage look (0-3) a health value shows, with a small margin when healing so it doesn't flicker
HealthSummary.swift   Pure: the sentence VoiceOver reads for the board ("Monster has 3 of 5 hearts left"); `GameScene` refreshes it after a bonk, heal or resume
BossTricks.swift      Pure (`dd-kwj`): what a classic boss does on its turn. `BossTricks.roll` picks between its own trick,
                      a scramble of the board and, only if `BossHealSetting` (`dd-bossheal`, default off) allows and there is
                      cap left, a heal; never a scramble or heal twice in a row. The weights are each boss's personality
                      (`dd-z0j`, `MonsterSpec.odds`, own-trick/scramble/heal): Gloop 6/2/2 patient, Batty 4/4/2 fluttery (shuffles the most),
                      Rocky 7/1/2 stubborn, Boo 4/3/3 tricksy; anything else uses `BossOdds.standard` 5/3/2. `Board.scramble` re-deals the ordinary treasures'
                      colours (specials and the dragged chain stay put, `ensureMove` after). The roll is made one move into each
                      3-move cycle (`GameScene.rollNextTrick`) so `dd-06p`'s picture cue can warn one whole move ahead: a bubble on the
                      boss's other shoulder (potion ⇄ gem = scramble, heart + plus = heal; none for the boss's own trick), with a soft
                      `Synth.tell`, a wobble of the treasures or the boss breathing in just before (all skipped under Reduce Motion
                      except the bubble). `BossTricks.tellShows` / `usable` are the pure rules; a heal that stopped being allowed is dropped.
Recovery.swift        Pure opt-in idle healing: `Recovery` (grace, interval, step, per-room cap, `allowed`, plus `canHeal`/`bossHeal`
                      for the boss's heal on the same cap) and `RecoverySetting` (`dd-regen`,
                      default off). `GameState.recovery` holds the switch. `GameScene.update` ticks it and calls `heal` (a fresh `Recovery` per room;
                      `regained` is saved in `RoomSnapshot` so the cap survives closing the app).
MonsterStyle.swift    Art style of the monsters (cel / pixel / voxel), saved in `dd-monsterstyle`. `MonsterStyle.apply`
                      restyles one cel texture (cached); the puppet routes every part through it. Cel is untouched.
PixelArt.swift        Cel texture -> NES pixels: shrink to a 5-unit grid, snap to the monster's palette, hard alpha, blocky upscale
VoxelArt.swift        Pixel texture -> little cubes (top + right faces) on the silhouette parts (body, wings, hair, crown)
MonsterStylePicker.swift  Picture-only chooser on the start card (3 thumbnails of Gloop) + thumbnail cache
Art.swift             Palette, Tone, PathBuilder, cel(), treasures, rubble, bricks, slab, torch,
                      chest, crown, hearts, labels
Audio.swift           Synth (AVAudioEngine, cached generated buffers, music player + ducking) + Haptics
Music.swift           MusicScore: the background tune, rendered to samples (pure, unit tested)
```

**The game loop:** `touchesBegan/Moved/Ended` build `path: [Cell]`, and `release()` calls
`clear()`. `clear()` cracks neighbouring rubble, sends `fly()` flyers to the monster, removes the
dots, refills the columns from above, and runs `ensureMove()`. When a flyer lands it calls
`bonk(dmg)`, which updates hp, `MonsterNode.setHealth`, the hearts and `win()`. `update(_:)`
animates falling dots (`Dot.y` → row), the health hearts, the hint and the monster's gaze.

**Light-puzzle bosses** (`dd-ox3`): bosses alternate: classic dot-board bosses (rooms 4, 12, 20, 28...) are Gloop, Batty, Rocky, Boo in turn, each with
its own gentle attack every `stompEvery` moves (`MonsterSpec.attack`: goo, swap two treasures, rubble, hide two
treasures for one move; since `dd-kwj` each turn is a roll, see `BossTricks`: that trick, a board scramble or an opt-in heal); the light-puzzle bosses (rooms 8, 16...) are Cyclops and Dragon Pup (`MonsterSpec.bossIndex`,
`FlowPuzzle.isLightBoss`). `startLevel()` then hides the dot board and shows
`lightLayer`, a 6x6 puzzle with 4 pairs (room 8) or 5 (later; the five original treasures only). You drag from a light to its twin.
Rules (all in `FlowPuzzle`): paths never overlap; dragging onto another colour's path cuts it back, never an error;
going back over your trail shortens it; tapping a light clears its path; lifting a finger keeps what's drawn.
Each pair that first connects fires one beam (`fireBeam` -> `bonk(share, beam:)`), an equal share of `maxHp`
(`FlowPuzzle.split`, last pair takes the remainder), paid once per colour so redrawing never hurts or heals. The room
still ends through `win()`. Idle 5 s: a pair that still has a beam to give hops and a dotted route shows.
Difficulty (`dd-4ep`): rooms 8, 16 and 24+ each draw from ten preverified 6×6 layouts. Rotations, reflections and shuffled
colours vary the picture. The hidden routes fill at least 62%, 78% and 90% of the board respectively. Tests replay the hints,
check the independent solver, and try all colour orders including tied shortest paths. These checks measure connecting all
pairs simultaneously. Cutting a path still keeps its beam. Nonstandard grids can still use the general random-walk generator.
The start card for these rooms (`CardView`, `LightHintPlan.applies`) shows `LightHintView` and light-puzzle wording instead of
the dot-board text.
To see one: launch with `-dd-level 8` (e.g. `xcrun simctl launch <udid> dev.greyhoundforty.DungeonDots -dd-level 8`).

**Board model:** `Board.grid[col][row]` holds a `Tile` (type + `rock`). Row 0 is the top. The scene keeps
a `Dot` (sprite + falling position) per tile in `dots[tile.id]`. `center(c, r)` maps to screen space.
A tile with `rock == true` is rubble; `bomb == true` and `key == true` are power-ups, and `goo == true` is the slime boss's goo (`Tile.plain` is false for all of them: never chained, re-coloured or turned to rubble). Goo is wiped by clearing any neighbour (`ClearResult.cleaned`); the treasure under it stays. `Board.clear()` returns what was removed and what spawned, and the
scene animates that.

**Damage feedback** (`MonsterNode.setHealth`): the monster shrinks to 78% as it weakens.
At ≤75% health it gets a plaster, at ≤50% a 2nd plaster and a worried face, and at ≤25% dizzy
stars and tears. Hearts: 5 for normal monsters, 7 for bosses, draining via a crop mask.
It works in reverse too (`dd-ipz`): if health goes UP, the size grows back and each stage's marks come off, last stage first
(plasters peel up and fade, stars and tears fade, the normal face returns). `HurtStage.next` picks the stage; going down needs
health a little (`healMargin`) above the line so a heal then a bonk at the line doesn't flicker. `GameScene.heal(_:)` raises
`hp`, calls `setHealth`, plays `MonsterNode.healSparkle` and `Synth.heal()`; the hearts refill by themselves because
`updateHearts` redraws them from `shownHp` every frame. The only callers in a normal game are the opt-in idle recovery and the opt-in boss heal
(`Recovery`, ticked from `GameScene.update` when a parent switched it on: a heal starts about 19 s into doing nothing, then every 4 s,
at most a quarter of the room's health in total, and the cap is saved with the room). The settings card counts as not playing.
Light-puzzle bosses never heal. Under Reduce Motion the plasters just fade and the sparkle is smaller.

## Commands

```sh
mise install                 # xcodegen
mise run gen                 # write Config/Local.xcconfig from $DEVELOPMENT_TEAM + generate project
mise run build               # compile for the simulator (use this to verify changes)
mise run test                # all unit tests (XCTest, on the simulator named in $SIM_NAME)
UITEST_DEST='id=<udid>' mise run uitest   # UI tests: rotate and tap a simulator (own scheme; CI does not run them yet)
mise run sim                 # build, install, launch in the iPad simulator ($SIM_NAME)
DEVICE=helio mise run device # build, install, launch on the paired iPad mini (unlock it first)
mise run archive             # Release archive + App Store Connect .ipa in build/export (build number = timestamp)
ASC_KEY_ID=… ASC_ISSUER_ID=… mise run upload   # archive, then upload to TestFlight with an App Store Connect API key
mise run open                # open in Xcode
mise run clean
LABEL=after mise run contact # web monsters -> contact sheets in build/contact/ (needs python3 with playwright + pillow)
```

**TestFlight (`dd-bol`):** needs a paid developer account, the app created in App Store Connect with bundle ID
`dev.greyhoundforty.DungeonDots`, and an API key (App Store Connect > Users and Access > Integrations > Keys) saved as
`~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8`. `mise run archive` stamps `CFBundleVersion` from
`$BUILD_NUMBER` (default: the time), because every upload needs a higher number than the last. The first upload ran on
2026-12-09 (`dd-7jb`): `UPLOAD SUCCEEDED` (altool also prints a harmless `CDUploaderStateInfoResumeFilePath ... file doesn't exist`
ERROR line first). Not yet confirmed: processing in App Store Connect and an install through the TestFlight app. `MARKETING_VERSION` in `project.yml` is the visible version.

**Signing:** the Team ID lives in `mise.local.toml` (git-ignored, read by mise as `$DEVELOPMENT_TEAM`).
`mise run gen` rewrites `Config/Local.xcconfig` from that value, so if the variable is missing the team
is blank and device signing fails. Don't hard-code the Team ID anywhere that's committed.
`DEVICE` is a name from `xcrun devicectl list devices` (this Mac: `helio`, an iPad mini A17 Pro).

**UI tests** (`DungeonDotsUITests/`, scheme `DungeonDotsUITests`, `mise run uitest`) launch the app on a simulator, turn the
device and check real layout, using the debug launch switches. They need a simulator, so use an explicit UDID when more than one
is booted. `LayoutUITests` check the parent settings card (every button on screen, and the card keeping its 24 pt margin) in
portrait and iPad landscape. `FlowUITests` tap and hold through the real app: Play dismisses the start card; holding the sound
button for 2 s opens settings and Close closes them while a quick tap only mutes; tapping a board tile switches it Off and the choice
survives a relaunch; and (slow, about a minute) touching the board restarts the idle-heal clock, with an untouched monster as the
control. The whole suite takes about 2 minutes. They start from a known state with launch arguments (`-dd-level 1 -dd-room NONE
-dd-boards-off "()" -dd-regen NO`; any value given on the command line overrides what is saved) and a board the app writes for them
(`DD_TEST_BOARD`, debug only, see `RoomLayouts.applyTestBoard`). They save screenshots to `/tmp/dd-uitests` (`UITEST_SHOT_DIR` changes that). Note: a screenshot
taken while the iPad is on its side comes out portrait-shaped and cropped, so trust the measured frames, not the picture. The
frames are in every failure message and are attached to the test report as `*-frames` text (`-quiet` hides plain prints).
The scrolling fallback of the settings card is not covered (no screen is short enough to reach it; the tight layout wins first).
**Orientation:** iPhones are portrait-only (`UISupportedInterfaceOrientations`); only iPads turn sideways, and iPad mini landscape is
only 744 pt tall, which is why the settings card has a tighter layout and a scrolling fallback.

**Play-through soak test** (`PlaythroughTests`, `dd-zdz`, part of `mise run test`, about 12 s): a random simulated player plays every dot-board room 1-40
(bosses with their goo / swap / rubble / hide / scramble turns, bombs, squares, keys) 12 times each, checking after every move that a match exists, the
caps hold and the room is won; replays light-boss solutions; plays Dad's boards; and loads odd hand-made layouts under a 5 s timeout. A failure prints the
board as text (`0-5`, `R` rubble, `G` goo, `B` bomb, `K` key). It uses system randomness, so it can't be replayed by seed. Not covered: the real touch
handling, the scene's animation timing and the idle-heal / boss-heal (opt-in) paths.

`mise run test` runs everything in `DungeonDotsTests/` (over 100 tests) against the pure rules: `Board`, stickers, music,
turn order, room save and layouts, entrance timing, monster styles and so on. Every new pure rule gets a test file there.

To check the web version, open `web/index.html` in a browser (it needs no server). A quick
JavaScript syntax check: extract the `<script>` block and run `node --check`.

## Verifying a change

1. Run `mise run build`. It must compile cleanly with no new warnings.
2. Play through room 1 (3 colours) and a boss room. To jump to a room, set `dd-level` in
   UserDefaults, or set `state.level` temporarily in `GameState.init`.
3. Check both orientations on iPad (portrait and landscape layouts differ) and an iPhone portrait screen.
4. If you touched art, take a screenshot. If you changed rules, confirm design rules 1–6 still hold.

## Known state and gotchas

- **Status:** the game has been played to a win on the iPad mini and iPhone 17 simulators (portrait and iPad landscape) and
  installs on the paired iPad mini. A hands-on playtest on the real iPad for *feel* is still worth doing (`dd-dkv`). What is open
  right now is in `bd ready` and `gh pr list`, not in this file.
- A launch fails with "device was not, or could not be, unlocked" if the iPad is locked. Unlock it
  and rerun, or just retry the `devicectl … launch` step.
- `SKCropNode` is used for the eye irises and the heart fill. Masks use alpha.
- The particle stars are white with an ink outline and are tinted by `particleColorBlendFactor = 1`.
- Audio uses the `.ambient` category, so it obeys the silent switch (a deliberate choice).
- `UIRequiresFullScreen` is on, so the iPad has no split view. `UIFileSharingEnabled` is on, for `Documents/Rooms`.
- SpriteKit: setting `size` on a scaled `SKSpriteNode` stores a size/scale pair, so size a sprite only while its scale is 1.

**Things that trip up a fresh machine or worktree**

- **mise asks to trust `mise.toml` in every new worktree** (and `mise run …` blocks on the prompt). Answer it, or run `mise trust`.
- **The Xcode project is generated and goes stale when you switch branches.** If a build says "Build input file cannot be
  found" for a file that no longer exists, run `xcodegen generate` (or `mise run gen`).
- **More than one simulator may be booted** (e.g. two iPad minis on different iOS versions), so `booted` is ambiguous. Use an
  explicit UDID: `xcodebuild … -destination id=<udid>`, `SIM_UDID=<udid> mise run rooms`. The unit-test runner once failed to
  start on a hand-driven mini; an iPad Pro simulator ran the tests fine.
- **The app can crash at launch in the simulator** with an `AudioUnitInitialize` RPC timeout (audio engine start-up). Relaunch.
- **Debug launch switches:** `-dd-move-limit YES` (parent challenge), `DD_LAST_MOVE=1` (one move left on an eligible board, debug only), `-dd-level N` (jump to room N), `-dd-two YES` (two players), `SIMCTL_CHILD_DD_HP=0.2` (start the
  room at 20% health, to see the damage stages), `DD_CLASSIC_ART=1` (the old flat monsters), `SIMCTL_CHILD_DD_HEAL=1.2` (with `DD_HP=0.2`: heal a tenth every 1.2 s, debug builds only), `-dd-settings YES` (open parent settings at launch, debug builds only), `-dd-book YES` (open the sticker book at launch, debug builds only), `DD_TEST_BOARD='{json}'` (UI tests: write that board into Documents/Rooms; a normal launch removes it again),
  `-dd-boards-off "(heart.json,crown.json)"` (switch boards off), `DD_PLAY=1` (skip the start card and play at once, debug only), `SIMCTL_CHILD_DD_TRICK=scramble|heal|signature` (forces the boss's every roll to that trick, so it shows its warning cue 1 s into play and takes one forced turn at 6 s, debug builds only; `heal` also needs `-dd-bossheal YES` and a hurt boss, e.g. `DD_HP=0.5` with `-dd-level 12`), `-dd-bossheal YES` / `-dd-regen YES` (turn on the boss-heal / idle-heal setting; unlike the debug-only ones it also works in a release build, since it is just the saved setting). Example:
  `SIMCTL_CHILD_DD_HP=0.2 xcrun simctl launch <udid> dev.greyhoundforty.DungeonDots -dd-level 12`.
- **No music on a simulator:** `Synth.startMusic()` is skipped when built for the Simulator (sound effects still play), so testing is quiet.
  Launch with `SIMCTL_CHILD_DD_MUSIC=1` to hear the tune there. Devices are unaffected.
- **Reduce Motion on a simulator:** `xcrun simctl spawn <udid> defaults write com.apple.Accessibility ReduceMotionEnabled -bool true`
  (and `-bool false` to undo), then relaunch the app. `GameScene.reduceMotion` and SwiftUI's `accessibilityReduceMotion` both pick it up.
  To compare, take the same burst of `xcrun simctl io <udid> screenshot` frames with it on and off (the heal needs `DD_HP=0.2 DD_HEAL=1.2 DD_PLAY=1`).
- **Contact sheets** (`mise run contact`) need `uv run --with playwright python -m playwright install chromium` once.
- macOS `sed -i` needs an empty suffix (`sed -i '' …`); for multi-line edits a small Python script is safer.
- **CI** (`.github/workflows/ci.yml`, required check `build-and-test`, macOS 15) runs on every PR and push to `main`. A newer push
  cancels the older run on the same ref, so a "cancelled" run on `main` is not a failure; look at the latest one.
- The first `mise run archive` or `mise run device` may create signing certificates or profiles on the developer account
  (`-allowProvisioningUpdates`).

## Room editor (Dad's boards)

A board is a small JSON file: `{ "name": "Heart", "room": 3, "rows": ["001100", ...] }` with six rows of six characters
(`0`-`5` treasures, with 5 the moon from room 13, `R` rubble, `B` bomb, `K` key). The room named by `room` starts with that board; after the first
move it uses the usual refill rule for that room. Make one by painting in `web/editor.html` (open it in a browser, no server) or by
hand, then put it in the app's `Documents/Rooms` folder: the Files app shows it under "Dungeon Dots" (file sharing is on),
or run `mise run rooms` (booted simulator, `SIM_UDID=...` for a specific one, `DEVICE=helio` for the paired iPad). The files in
`rooms/` are seven examples (rooms 1-7 except the light-boss room 8); the unit tests check that each one loads, has a move
and doesn't claim a light-boss room. Bad files are skipped. Light-puzzle boss rooms ignore boards,
and a saved half-played room (`dd-room`) wins over the board so closing the app never resets it.

**Picking boards in the app:** parent settings (hold the sound button 2 s) shows "Dad's boards": a sideways row of little
pictures, one per valid file. Tap one to switch it off (dimmed, "Off") or back on. Off means that room fills randomly again;
the file is not deleted. Switches are saved by file name in `dd-boards-off`, so a new board is on by default. If two files claim
a room, the later file name wins, and switching it off hands the room to the earlier one.

## Version gaps (native vs web)

| Feature | Native | Web |
|---|---|---|
| Anime-style monsters (big eyes, blush, ahoge, sweat drop) | ✅ | ✅ |
| Monster materials (gel, stone, spirit, fur, plush, scales: `MonsterSpec.Material`; `DD_CLASSIC_ART=1` shows the old art) | ✅ | ✅ (`mat` on each `MONSTERS` entry) |
| Hearts + damage stages | ✅ | ✅ |
| Bonk feedback (floating -N number, white flash per hit) | ✅ | ❌ |
| Two-player pass-and-play (take turns, one move each; flame / drop badge) | ✅ | ❌ |
| Custom boards (`Documents/Rooms/*.json`, made with `web/editor.html`) | ✅ | ❌ (editor only) |
| Switching Dad's boards on/off in parent settings (pictures, `dd-boards-off`) | ✅ | ❌ |
| Mid-room save (closing the app keeps the grid, hp and moves) | ✅ | ❌ |
| Monster entrance (drop-in, bounce, wave; bosses walk in slowly) | ✅ | ❌ |
| Boss rooms (crown, weakness ×3, stomp rubble) | ✅ | ✅ |
| iPad landscape layout | ✅ | ❌ portrait only |
| Haptics | ✅ (iPhone) | ❌ |
| World themes (wall, slab and torch colours change after each boss) | ✅ | ❌ |
| Bomb power-up (chain of 6+ leaves a bomb, tap = 3×3 clear) | ✅ | ❌ |
| Key power-up (drop it to the bottom row: bonus chest of coins) | ✅ | ❌ |
| Slime boss goo (covers 2 treasures until a neighbour clears) | ✅ | ❌ |
| Bat boss swap and ghost boss hiding | ✅ | ❌ |
| Monster art styles (cel / pixel / voxel, picked on the start card; pixel/voxel are post-processes of the cel textures) | ✅ | ❌ |
| Light-puzzle bosses (every 2nd boss: connect matching lights, each pair fires a beam) | ✅ | ❌ |

## Where the work is (start here in a new session)

- **Tasks live in beads (`bd`)**, prefix `dd-`. Don't keep TODO lists in markdown. `ROADMAP.md` is a
  readable snapshot with bead IDs, so check `bd` for the live state.
- **Backlog:** run `bd ready` (it is the live list; this file doesn't name open beads, so it can't go stale). Work that
  needs the owner has been the iPad play-test (`dd-dkv`); the first TestFlight upload (`dd-7jb`) is done. Push the beads database with
  `bd dolt push` when asked. "Ideas for next" at the bottom of `ROADMAP.md`
  lists what could come next; make a bead (`bd create`) before starting one.
- **Start:** `bd prime`, then `bd ready`. Claim work with `bd update <id> --claim`, finish with `bd close <id> --reason "…"`.
- **Git:** `origin` is `git@github.com:greyhoundforty/DungeonDots.git`, default branch `main`. Beads syncs through a Dolt remote
  on that git remote (`refs/dolt/data`, pushed with `bd dolt push`). Sessions work in `.claude/worktrees/<name>`; the main
  checkout at `~/orca/projects/DungeonDots` can fall behind, so `git pull --ff-only` there before you rely on it.
- **Profile:** conservative. Don't commit, push, open a PR, merge, or run `bd dolt push` unless the user asks. Report the exact
  commands instead.

**The workflow that has been used for every bead** (and that the user expects):

1. `bd update <id> --claim`, then a branch from the latest `origin/main` (`claude/<short-name>`).
2. Implement with comments that explain *why*. Pure rules go in a file with no SpriteKit import and get unit tests.
3. Verify: `mise run build` clean, the tests pass, and look at it on a simulator (or the contact sheets for web art). Check
   design rules 1-6 still hold.
4. Update `AGENTS.md` (architecture, the version-gap table) and tick `ROADMAP.md`, then `bd close <id> --reason "…"`.
5. Tell the user what changed and what was *not* checked, then ask whether to commit and open the PR. On a yes: commit (end
   the message with the `Co-Authored-By` line), `git push -u origin <branch>`, `gh pr create --base main` (end the body with
   the "Generated with Claude Code" line).
6. **Merging:** only when asked. Use merge commits (`gh pr merge N --merge`), one PR at a time, and re-check the others for
   conflicts after each. On a conflict **merge `main` into the branch** (never rebase or force-push), keep both sides of the doc
   conflicts, rerun the tests, push, and wait for CI. A PR stacked on another branch is not retargeted automatically when its
   base merges: run `gh pr edit N --base main`. Merged `claude/*` branches can then be deleted.
7. Check PRs and runs with `gh pr checks N`, `gh run list --branch main`, `gh pr view N --json mergeable,mergeStateStatus`.

<!-- BEGIN BEADS INTEGRATION v:1 profile:minimal hash:1105d646 -->
## Beads Issue Tracker

This project uses **bd (beads)** for issue tracking. Run `bd prime` to see full workflow context and commands.

### Quick Reference

```bash
bd ready              # Find available work
bd show <id>          # View issue details
bd update <id> --claim  # Claim work
bd close <id>         # Complete work
```

### Rules

- Use `bd` for ALL task tracking — do NOT use TodoWrite, TaskCreate, or markdown TODO lists
- Run `bd prime` for detailed command reference and session close protocol
- Use `bd remember` for persistent knowledge — do NOT use MEMORY.md files

**Architecture in one line:** issues live in a local Dolt DB; sync uses `refs/dolt/data` on your git remote; `.beads/issues.jsonl` is a passive export. See https://github.com/gastownhall/beads/blob/main/docs/core-concepts/sync-concepts.md for details and anti-patterns.

## Agent Context Profiles

The managed Beads block is task-tracking guidance, not permission to override repository, user, or orchestrator instructions.

- **Conservative (default)**: Use `bd` for task tracking. Do not run git commits, git pushes, or Dolt remote sync unless explicitly asked. At handoff, report changed files, validation, and suggested next commands.
- **Minimal**: Keep tool instruction files as pointers to `bd prime`; use the same conservative git policy unless active instructions say otherwise.
- **Team-maintainer**: Only when the repository explicitly opts in, agents may close beads, run quality gates, commit, and push as part of session close. A current "do not commit" or "do not push" instruction still wins.

## Session Completion

This protocol applies when ending a Beads implementation workflow. It is subordinate to explicit user, repository, and orchestrator instructions.

1. **File issues for remaining work** - Create beads for anything that needs follow-up
2. **Run quality gates** (if code changed) - Tests, linters, builds
3. **Update issue status** - Close finished work, update in-progress items
4. **Handle git/sync by active profile**:
   ```bash
   # Conservative/minimal/default: report status and proposed commands; wait for approval.
   git status

   # Team-maintainer opt-in only, unless current instructions forbid it:
   git pull --rebase
   git push
   git status
   ```
5. **Hand off** - Summarize changes, validation, issue status, and any blocked sync/commit/push step

**Critical rules:**
- Explicit user or orchestrator instructions override this Beads block.
- Do not commit or push without clear authority from the active profile or the current user request.
- If a required sync or push is blocked, stop and report the exact command and error.
<!-- END BEADS INTEGRATION -->

<!-- BEGIN BEADS CODEX SETUP: generated by bd setup codex -->
## Beads Issue Tracker

Use Beads (`bd`) for durable task tracking in repositories that include it. Use the `beads` skill at `.agents/skills/beads/SKILL.md` (project install) or `~/.agents/skills/beads/SKILL.md` (global install) for Beads workflow guidance, then use the `bd` CLI for issue operations.

### Quick Reference

```bash
bd ready                # Find available work
bd show <id>            # View issue details
bd update <id> --claim  # Claim work
bd close <id>           # Complete work
bd prime                # Refresh Beads context
```

### Rules

- Use `bd` for all task tracking; do not create markdown TODO lists.
- Run `bd prime` when Beads context is missing or stale. Codex 0.129.0+ can load Beads context automatically through native hooks; use `/hooks` to inspect or toggle them.
- Keep persistent project memory in Beads via `bd remember`; do not create ad hoc memory files.

**Architecture in one line:** issues live in a local Dolt DB; sync uses `refs/dolt/data` on your git remote; `.beads/issues.jsonl` is a passive export. See https://github.com/gastownhall/beads/blob/main/docs/core-concepts/sync-concepts.md for details and anti-patterns.
<!-- END BEADS CODEX SETUP -->
