import Foundation
import StatusCore
import Testing

private func situation(_ change: (inout Situation) -> Void = { _ in }) -> Situation {
    var situation = Situation(isOn: true, mayPost: true, isInSchedule: true, isScreenInUse: true,
                              isButtonDown: false, movedLastTime: false, isBlocked: false,
                              idle: Rhythm.pause)
    change(&situation)
    return situation
}

@Test func thePauseIsOverBeforeTheFirstChatAppActs() {
    // Nextcloud Talk: away after 2 minutes, and it takes up to 15 seconds to notice a movement.
    #expect(Rhythm.pause < 2 * 60 - 15)
    #expect(Rhythm.pause > Rhythm.longestWait)
}

@Test func aPauseWithoutInputMovesThePointer() {
    #expect(Rhythm.decide(situation()) == Decision(state: .watching, moves: true, next: 2))
    #expect(Rhythm.decide(situation { $0.idle = 4000 }) == Decision(state: .watching, moves: true, next: 2))
}

@Test func aMoveIsJudgedByTheIdleTime() {
    #expect(Rhythm.counted(idle: 2.4, sinceMove: 2) == true)
    #expect(Rhythm.counted(idle: Rhythm.pause + 2, sinceMove: 2) == false)
    // Input of the user came in between.
    #expect(Rhythm.counted(idle: 0.1, sinceMove: 2) == nil)
    // The Mac slept in between, and the idle time did or did not go on.
    #expect(Rhythm.counted(idle: 3600, sinceMove: 3600) == true)
    #expect(Rhythm.counted(idle: Rhythm.pause + 2, sinceMove: 3600) == nil)
}

@Test func aBlockedMoveIsTriedAgainAMinuteLater() {
    #expect(Rhythm.decide(situation { $0.isBlocked = true; $0.movedLastTime = true; $0.idle += 2 })
        == Decision(state: .blocked, moves: false, next: 60))
    #expect(Rhythm.decide(situation { $0.isBlocked = true; $0.idle += 62 })
        == Decision(state: .blocked, moves: true, next: 2))
    #expect(Rhythm.decide(situation { $0.isBlocked = true; $0.idle = 0 })
        == Decision(state: .blocked, moves: false, next: 60))
}

@Test func nothingMovesBeforeThePauseIsOver() {
    #expect(Rhythm.decide(situation { $0.idle = 0 }) == Decision(state: .watching, moves: false, next: 60))
    #expect(Rhythm.decide(situation { $0.idle = Rhythm.pause - 70 })
        == Decision(state: .watching, moves: false, next: 60))
}

@Test func theLastLookFallsOnTheEndOfThePause() {
    #expect(Rhythm.decide(situation { $0.idle = Rhythm.pause - 25 })
        == Decision(state: .watching, moves: false, next: 25))
}

@Test func theNextLookIsNeverSoonerThanASecond() {
    #expect(Rhythm.decide(situation { $0.idle = Rhythm.pause - 0.1 })
        == Decision(state: .watching, moves: false, next: 1))
}

@Test func aHeldButtonIsLeftAlone() {
    #expect(Rhythm.decide(situation { $0.isButtonDown = true })
        == Decision(state: .watching, moves: false, next: 60))
}

@Test func switchedOffItDoesNotEvenLookAgain() {
    #expect(Rhythm.decide(situation { $0.isOn = false }) == Decision(state: .off, moves: false, next: nil))
}

@Test func whateverStandsInTheWayStopsTheMove() {
    #expect(Rhythm.decide(situation { $0.mayPost = false })
        == Decision(state: .needsPermission, moves: false, next: 5))
    #expect(Rhythm.decide(situation { $0.isInSchedule = false })
        == Decision(state: .outsideSchedule, moves: false, next: 60))
    #expect(Rhythm.decide(situation { $0.isScreenInUse = false })
        == Decision(state: .screenNotInUse, moves: false, next: 60))
}

@Test func aMissingPermissionIsNamedFirstUnlessItIsOff() {
    #expect(Rhythm.decide(situation { $0.mayPost = false; $0.isInSchedule = false }).state == .needsPermission)
    #expect(Rhythm.decide(situation { $0.mayPost = false; $0.isOn = false }).state == .off)
}
