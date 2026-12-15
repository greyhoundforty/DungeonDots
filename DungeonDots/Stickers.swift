//  Stickers.swift
//  The sticker collection: which stickers he has found. Pure rules, no pictures (see
//  StickerBookView for how they look). Every cleared room's chest drops one.
//
//  Sticker ids: 0..<firstPortrait are the treasures (same order as Palette.items),
//  then one portrait per monster in MonsterSpec.all order, then (dd-l6b) one "outfit" sticker for every
//  monster wearing every outfit (MonsterGear.outfits): `outfitID(monster:outfit:)`. The outfit stickers
//  are EARNED, not random: beating a monster that wears an outfit gives that exact sticker (see `award(beating:)`).
//  The first 11 ids never change, so a book saved before outfits existed loads as it was.

import Foundation

struct StickerBook: Equatable {
    // Save IDs are permanent. Append the moon after the outfits, but display
    // it beside the other treasures. Never shift a child's existing portraits.
    static let firstPortrait = 5
    static let itemCount = 6
    static let monsterCount = 6
    static var baseTotal: Int { firstPortrait + monsterCount }          // treasures + monster portraits: the original book
    static var outfitCount: Int { MonsterGear.outfits.count }
    static let moonID = 29
    static var total: Int { moonID + 1 }
    static let displayOrder = Array(0..<firstPortrait) + [moonID] + Array(firstPortrait..<moonID)

    /// Map the permanent sticker number to its picture in the treasure palette.
    static func treasureIndex(_ id: Int) -> Int? {
        if id == moonID { return 5 }
        return (0..<firstPortrait).contains(id) ? id : nil
    }

    /// The id of "this monster (index into MonsterSpec.all) in this outfit (index into MonsterGear.outfits)"
    static func outfitID(monster: Int, outfit: Int) -> Int { baseTotal + monster * outfitCount + outfit }

    /// Which monster and outfit an outfit sticker shows (nil for a treasure or a plain portrait)
    static func outfitParts(of id: Int) -> (monster: Int, outfit: Int)? {
        guard id >= baseTotal, id < moonID else { return nil }
        return ((id - baseTotal) / outfitCount, (id - baseTotal) % outfitCount)
    }

    /// The outfit sticker for beating this monster, if it is a normal-room monster wearing one of the outfits.
    /// (A boss wears a crown, so the helmet part of the outfit is missing and its picture wouldn't match; bosses give none.)
    static func outfitSticker(for spec: MonsterSpec) -> Int? {
        guard !spec.boss, !spec.gear.isEmpty,
              let monster = MonsterSpec.all.firstIndex(where: { $0.name == spec.name }),
              let outfit = MonsterGear.outfits.firstIndex(of: spec.gear) else { return nil }
        return outfitID(monster: monster, outfit: outfit)
    }

    private(set) var collected: Set<Int>

    /// Ignores any saved ids that aren't real stickers (e.g. from an older version).
    init(collected: Set<Int> = []) {
        self.collected = collected.filter { $0 >= 0 && $0 < Self.total }
    }

    func has(_ id: Int) -> Bool { collected.contains(id) }
    var isComplete: Bool { collected.count == Self.total }

    /// Sorted so what we save to disk is stable
    var saved: [Int] { collected.sorted() }

    /// The chest drops a random treasure or portrait sticker he doesn't have yet, so every room feels like a prize.
    /// Once those are all found it drops a random one (a duplicate) so the chest is never empty.
    /// Outfit stickers are never dropped at random: they come from `award(beating:)`.
    @discardableResult
    mutating func award<G: RandomNumberGenerator>(using generator: inout G) -> Int {
        let missing = (0..<Self.baseTotal).filter { !collected.contains($0) }
        let pick = (missing.isEmpty ? Array(0..<Self.baseTotal) : missing).randomElement(using: &generator)!
        collected.insert(pick)
        return pick
    }

    /// The chest after beating `spec`: if it wore an outfit he hasn't got the sticker for yet, THAT is the prize (so playing on
    /// past room 9 fills the book with what he actually saw); otherwise the usual random one.
    @discardableResult
    mutating func award<G: RandomNumberGenerator>(beating spec: MonsterSpec, using generator: inout G) -> Int {
        if let id = Self.outfitSticker(for: spec), !collected.contains(id) {
            collected.insert(id)
            return id
        }
        return award(using: &generator)
    }

    @discardableResult
    mutating func award(beating spec: MonsterSpec, entering room: Int = 1) -> Int {
        // The room-12 chest previews the new shape. Returning players get it
        // on their next ordinary drop, without missing an earned outfit.
        if RoomLayout.colours(forRoom: room) == 6, !has(Self.moonID),
           Self.outfitSticker(for: spec).map({ has($0) }) ?? true {
            collected.insert(Self.moonID)
            return Self.moonID
        }
        var generator = SystemRandomNumberGenerator()
        return award(beating: spec, using: &generator)
    }

    @discardableResult
    mutating func award() -> Int {
        var generator = SystemRandomNumberGenerator()
        return award(using: &generator)
    }
}
