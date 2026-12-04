//  Stickers.swift
//  The sticker collection: which stickers he has found. Pure rules, no pictures (see
//  StickerBookView for how they look). Every cleared room's chest drops one.
//
//  Sticker ids: 0..<itemCount are the treasures (same order as Palette.items),
//  then one portrait per monster in MonsterSpec.all order.

import Foundation

struct StickerBook: Equatable {
    static let itemCount = 5
    static let monsterCount = 6
    static var total: Int { itemCount + monsterCount }

    private(set) var collected: Set<Int>

    /// Ignores any saved ids that aren't real stickers (e.g. from an older version).
    init(collected: Set<Int> = []) {
        self.collected = collected.filter { $0 >= 0 && $0 < Self.total }
    }

    func has(_ id: Int) -> Bool { collected.contains(id) }
    var isComplete: Bool { collected.count == Self.total }

    /// Sorted so what we save to disk is stable
    var saved: [Int] { collected.sorted() }

    /// The chest drops a random sticker he doesn't have yet, so every room feels like a prize.
    /// Once the book is full it drops a random one (a duplicate) so the chest is never empty.
    @discardableResult
    mutating func award<G: RandomNumberGenerator>(using generator: inout G) -> Int {
        let missing = (0..<Self.total).filter { !collected.contains($0) }
        let pick = (missing.isEmpty ? Array(0..<Self.total) : missing).randomElement(using: &generator)!
        collected.insert(pick)
        return pick
    }

    @discardableResult
    mutating func award() -> Int {
        var generator = SystemRandomNumberGenerator()
        return award(using: &generator)
    }
}
