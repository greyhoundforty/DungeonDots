# Dungeon Dots (iOS)

A Two Dots–style puzzle for little fingers: connect matching treasures to bonk cute
anime-style monsters. No fail state, a hint after 5 quiet seconds, and a boss every 4th room.
SpriteKit for the game, SwiftUI for the app shell. All art is drawn in code — no image files
except the app icon.

## Run it

Requires Xcode 15+ (iOS 17 SDK) and [mise](https://mise.jdx.dev).

```sh
mise install                 # installs xcodegen
# one-time: put your Team ID in mise.local.toml (git-ignored)
#   [env]
#   DEVELOPMENT_TEAM = "ABCDE12345"
mise run sim                 # build + launch in the iPad simulator
DEVICE="Ryan's iPad" mise run device   # build + install on his iPad
mise run open                # or just open it in Xcode and press Run
```

`xcrun devicectl list devices` shows the exact device names. The first install on a device needs
Developer Mode turned on (Settings → Privacy & Security), and with a free Apple ID the app
expires after 7 days. Just reinstall it.

The `.xcodeproj` is generated from `project.yml`; edit that, not the project file.

The browser version lives in `web/index.html`: open it directly, no server needed.

**Working on it?** Read `AGENTS.md` (architecture, conventions, design rules) and `ROADMAP.md` (what's next).

## Files

| File | What's in it |
|---|---|
| `DungeonDotsApp.swift` | SwiftUI shell: game view, title, sound button, parchment cards |
| `GameState.swift` | State shared by SwiftUI and the scene (room, card text, mute), saved in UserDefaults |
| `GameScene.swift` | The game: layout (portrait + iPad landscape), dragging chains, gravity, bonks, boss stomps |
| `Monster.swift` | Monster list, anime cel-shaded drawing, and the animated puppet (blinks, gaze, wings, hit face) |
| `Art.swift` | Palette, the `cel()` shading trick, treasures, bricks, torches, chest, labels |
| `Audio.swift` | Tiny synthesizer for sound effects (no audio files) + iPhone haptics |

## Easy tweaks

- **Difficulty**: at the top of `GameScene`, change `bossEvery`, `stompEvery`, `maxRocks`, `hintDelay`.
- **Monster health**: `maxHp` in `startLevel()`.
- **New monster**: add a `MonsterSpec` to `MonsterSpec.all` (shape, eyes, wings, horns, fangs, colours).
- **Sound vs silent switch**: `Audio.swift` uses `.ambient`, which follows the mute switch.
  Change it to `.playback` if you want sound even when the switch is on silent.
