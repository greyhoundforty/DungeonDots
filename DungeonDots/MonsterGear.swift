//  MonsterGear.swift
//  Which flair a monster wears in which room (dd-d80). Pure: no SpriteKit, so it is unit tested.
//
//  There are only a handful of monsters and the normal rooms walk through them in order, so after the first
//  lap the same faces come round again. To keep them fresh, every *section* of rooms (the rooms between
//  two bosses, `bossEvery` long) from the second lap on gives everyone a new outfit. Rooms 1-8 are all new
//  faces and stay plain.
//
//  Gear is cosmetic only: it never changes health, damage or what a boss does (design rules 1 and 6).
//  Because it only depends on the room number, a room that is resumed after closing the app looks the same.

import Foundation

/// One bit of kit a monster can wear. The art for each lives in `MonsterArt.gear...` (MonsterGearArt.swift).
enum GearPiece: String, CaseIterable {
    case helmet     // a steel cap on the head (bosses wear a crown instead, so they skip it)
    case scarf      // a blue scarf with a tail
    case shield     // a round wooden shield held at the left side
    case sword      // a sword held at the right side
    case cape       // a red cape behind the body
}

enum MonsterGear {
    /// The outfits, one per section, in order. Each has at least one piece other than the helmet, so a boss
    /// (which can't wear a helmet over its crown) still shows something new. After the last one it starts again.
    static let outfits: [[GearPiece]] = [
        [.helmet, .shield],             // "guard"
        [.scarf, .sword],               // "rogue"
        [.helmet, .cape, .scarf],       // "hero"
    ]

    /// How many colour sets there are (`Palette.gearTones`: steel, bronze, gold). Each lap through all the outfits wears the next one.
    static let variantCount = 3

    /// Which colour set a room's gear wears: the first lap through the outfits is steel, the next bronze, then gold, then round again.
    /// (A lap is one go through every outfit, `outfits.count` sections.) Rooms with no gear answer 0.
    static func variant(forRoom room: Int, bossEvery: Int, monsterCount: Int) -> Int {
        let s = section(forRoom: room, bossEvery: bossEvery) - firstGearSection(monsterCount: monsterCount, bossEvery: bossEvery)
        guard s >= 0 else { return 0 }
        return (s / outfits.count) % variantCount
    }

    /// What each outfit is called (the sticker book reads this aloud for VoiceOver; the game never shows it as text).
    static let outfitNames = ["guard", "rogue", "hero"]

    /// Which section of rooms this room is in, from 0: rooms 1...bossEvery are section 0, and so on.
    /// A boss room belongs to the section it ends.
    static func section(forRoom room: Int, bossEvery: Int) -> Int {
        (max(1, room) - 1) / bossEvery
    }

    /// The first section where monsters repeat, so gear starts there. Each section has `bossEvery - 1` normal rooms and
    /// the normal rooms go through all `monsterCount` monsters, so that is how many sections one lap takes.
    static func firstGearSection(monsterCount: Int, bossEvery: Int) -> Int {
        let normalPerSection = max(1, bossEvery - 1)
        return (monsterCount + normalPerSection - 1) / normalPerSection     // rounded up
    }

    /// What the monster in `room` wears (empty during the first lap).
    static func pieces(forRoom room: Int, bossEvery: Int, monsterCount: Int, boss: Bool) -> [GearPiece] {
        let s = section(forRoom: room, bossEvery: bossEvery) - firstGearSection(monsterCount: monsterCount, bossEvery: bossEvery)
        guard s >= 0 else { return [] }
        let outfit = outfits[s % outfits.count]
        return boss ? outfit.filter { $0 != .helmet } : outfit      // the crown goes where a helmet would
    }
}
