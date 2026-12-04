//  World.swift
//  Pure rules for "worlds": every boss you beat moves the story to a new look for the walls.
//  No UIKit or SpriteKit in here, so it can be unit tested. The colours for each world live in
//  `WorldTheme` (Art.swift), because colours belong in the palette.

/// The four looks of the dungeon. Rooms 1-4 are the first world, 5-8 the second, and so on;
/// after the last world the list starts again, so the game never runs out of backgrounds.
enum World: Int, CaseIterable {
    case dungeon     // torch-lit stone bricks (where the game starts)
    case mossCave    // green moss and teal torchlight
    case iceCrypt    // pale blue ice blocks and cold flames
    case lavaForge   // dark basalt with glowing lava cracks

    /// Which world a room belongs to. A boss room is the LAST room of its world, so beating the
    /// boss (room 4, 8, 12 ...) is what changes the scenery for the next room.
    /// `(room - 1) / bossEvery` counts how many bosses came before this room; `%` wraps the list.
    static func forRoom(_ room: Int, bossEvery: Int) -> World {
        let bosses = max(0, room - 1) / max(1, bossEvery)
        return World(rawValue: bosses % allCases.count)!
    }

    /// True for the first room of a world other than the very first one (the scenery just changed).
    static func isFirstRoomOfNewWorld(_ room: Int, bossEvery: Int) -> Bool {
        room > 1 && (room - 1) % max(1, bossEvery) == 0
    }
}
