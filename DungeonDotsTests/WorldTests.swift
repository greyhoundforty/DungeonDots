//  WorldTests.swift
//  Unit tests for the world (background theme) rules in World.swift. Run with `mise run test`.

import XCTest
@testable import DungeonDots

final class WorldTests: XCTestCase {
    func testFirstFourRoomsShareTheFirstWorld() {
        for room in 1...4 { XCTAssertEqual(World.forRoom(room, bossEvery: 4), .dungeon, "room \(room)") }
    }

    func testBeatingABossStartsTheNextWorld() {
        XCTAssertEqual(World.forRoom(4, bossEvery: 4), .dungeon, "the boss room still belongs to its own world")
        XCTAssertEqual(World.forRoom(5, bossEvery: 4), .mossCave)
        XCTAssertEqual(World.forRoom(8, bossEvery: 4), .mossCave)
        XCTAssertEqual(World.forRoom(9, bossEvery: 4), .iceCrypt)
        XCTAssertEqual(World.forRoom(13, bossEvery: 4), .lavaForge)
    }

    func testWorldsCycleAfterTheLastOne() {
        XCTAssertEqual(World.forRoom(17, bossEvery: 4), .dungeon)
        XCTAssertEqual(World.forRoom(21, bossEvery: 4), .mossCave)
    }

    func testBadInputDoesNotCrash() {
        XCTAssertEqual(World.forRoom(0, bossEvery: 4), .dungeon)
        XCTAssertEqual(World.forRoom(-3, bossEvery: 4), .dungeon)
        XCTAssertEqual(World.forRoom(5, bossEvery: 0), World.forRoom(5, bossEvery: 1))
    }

    func testNewWorldMarkerIsOnlyTheFirstRoomOfAWorld() {
        XCTAssertFalse(World.isFirstRoomOfNewWorld(1, bossEvery: 4), "the game's very first room is not a change")
        XCTAssertFalse(World.isFirstRoomOfNewWorld(4, bossEvery: 4))
        XCTAssertTrue(World.isFirstRoomOfNewWorld(5, bossEvery: 4))
        XCTAssertFalse(World.isFirstRoomOfNewWorld(6, bossEvery: 4))
        XCTAssertTrue(World.isFirstRoomOfNewWorld(9, bossEvery: 4))
    }

    func testEveryWorldHasADistinctTheme() {
        let walls = World.allCases.map { $0.theme.mortar.description }
        XCTAssertEqual(Set(walls).count, World.allCases.count)
    }
}
