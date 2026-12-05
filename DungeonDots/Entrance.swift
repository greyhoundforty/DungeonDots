//  Entrance.swift
//  How a monster arrives at the start of a room. This file is only the timing (pure, so it can be tested);
//  MonsterNode.enter(...) turns it into animation.
//
//  Normal monsters drop in from above, land with a squash, bounce and wave hello.
//  Bosses make a slow, heavy walk in from the side, one footstep at a time, and stomp when they arrive.
//  Play is never blocked: he can start matching while the monster is still arriving.

import Foundation

struct EntrancePlan: Equatable {
    let boss: Bool
    /// Where the monster starts, in monster design units (the monster is about 100 units wide on each side)
    let dropFrom: Double          // above its spot (normal monsters)
    let walkFrom: Double          // to the side of its spot (bosses)
    /// Seconds it takes to arrive (fall or walk)
    let travel: Double
    /// Moments (seconds from the start) where a boss's foot hits the floor
    let stepTimes: [Double]
    /// Seconds spent landing, bouncing and waving / stomping after it arrives
    let settle: Double

    var total: Double { travel + settle }

    static func make(boss: Bool) -> EntrancePlan {
        if boss {
            // 1.6 s of walking with a heavy footstep every 0.4 s, then a stomp
            return EntrancePlan(boss: true, dropFrom: 0, walkFrom: 430, travel: 1.6,
                                stepTimes: [0.4, 0.8, 1.2, 1.6], settle: 0.5)
        }
        return EntrancePlan(boss: false, dropFrom: 480, walkFrom: 0, travel: 0.38, stepTimes: [], settle: 1.0)
    }
}
