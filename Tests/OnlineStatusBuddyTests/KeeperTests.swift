import Foundation
import StatusCore
import Testing
@testable import OnlineStatusBuddy

/// A Mac that is only played: nothing here moves a pointer, waits or asks macOS anything.
@MainActor
private final class PlayedMac {
    var idle: TimeInterval = 0
    var mayPost = true
    var isScreenInUse = true
    var isButtonDown = false
    var keepsScreenOn = false
    /// Whether macOS takes a movement of the app for input.
    var countsMoves = true
    /// Monday 4 January 2027, 12:00 in Warsaw.
    var now = Date(timeIntervalSince1970: 1_799_060_400)
    var moves = 0
    var waits: [TimeInterval] = []
    private var pending: (id: Int, action: @MainActor () -> Void)?
    private var count = 0

    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        return calendar
    }

    var isWaiting: Bool { pending != nil }

    /// Lets the time of the last wait pass without any input.
    func passTime() {
        guard let waiting = pending, let wait = waits.last else { return }
        pending = nil
        idle += wait
        now += wait
        waiting.action()
    }

    var mac: Mac {
        Mac(idle: { self.idle }, moveInPlace: { self.moves += 1; if self.countsMoves { self.idle = 0 } },
            mayPost: { self.mayPost }, keepScreenOn: { self.keepsScreenOn = $0 },
            isScreenInUse: { self.isScreenInUse }, isButtonDown: { self.isButtonDown }, now: { self.now },
            calendar: { self.calendar },
            after: { seconds, action in
                #expect(!self.isWaiting, "a clock was left running")
                self.count += 1
                let id = self.count
                self.waits.append(seconds)
                self.pending = (id, action)
                return { if self.pending?.id == id { self.pending = nil } }
            })
    }
}

@MainActor
private func keeper(_ played: PlayedMac, _ preferences: Preferences = Preferences(),
                    save: @escaping (Preferences) -> Void = { _ in }) -> Keeper {
    Keeper(preferences: preferences, mac: played.mac, save: save)
}

/// Lets time pass until the pointer has been moved once more, and says how long that took.
@MainActor
private func timeToNextMove(_ played: PlayedMac) -> TimeInterval {
    let (start, moves) = (played.now, played.moves)
    while played.moves == moves, played.isWaiting { played.passTime() }
    return played.now.timeIntervalSince(start)
}

@MainActor @Test func aPauseApartWhileNobodyTouchesTheMac() {
    let played = PlayedMac()
    let keeper = keeper(played)
    keeper.look()
    #expect(played.moves == 0)
    for _ in 0..<3 { #expect(timeToNextMove(played) == Rhythm.pause) }
    #expect(played.moves == 3)
    #expect(keeper.state == .watching)
}

@MainActor @Test func inputInBetweenPutsTheMoveOff() {
    let played = PlayedMac()
    let keeper = keeper(played)
    keeper.look()
    played.passTime()
    #expect(played.moves == 0)
    // Somebody typed just now.
    played.idle = 0
    #expect(timeToNextMove(played) == Rhythm.pause)
    #expect(keeper.state == .watching)
}

@MainActor @Test func theScreenStaysOnOnlyWhileTheStatusIsKept() {
    let played = PlayedMac()
    let keeper = keeper(played)
    #expect(!played.keepsScreenOn)
    keeper.look()
    #expect(played.keepsScreenOn)
    // Locked: the screen may go dark, and at most a minute later the app has let go of it.
    played.isScreenInUse = false
    played.passTime()
    #expect(!played.keepsScreenOn)
    played.isScreenInUse = true
    played.passTime()
    #expect(played.keepsScreenOn)
    keeper.preferences.isOn = false
    #expect(!played.keepsScreenOn)
}

@MainActor @Test func aMovementThatDoesNotCountIsSaid() {
    let played = PlayedMac()
    played.countsMoves = false
    let keeper = keeper(played)
    keeper.look()
    _ = timeToNextMove(played)
    #expect(keeper.state == .watching)
    played.passTime()
    #expect(keeper.state == .blocked)
    // The displays stay on, or the next try would find them asleep.
    #expect(played.keepsScreenOn)
    #expect(timeToNextMove(played) == 60)
}

@MainActor @Test func aBlockedMovementIsStillSaidWhenTheUserIsBack() {
    let played = PlayedMac()
    played.countsMoves = false
    let keeper = keeper(played)
    keeper.look()
    _ = timeToNextMove(played)
    played.passTime()
    // Back at the Mac, and the menu opens.
    played.idle = 0
    keeper.look()
    #expect(keeper.state == .blocked)
    played.isScreenInUse = false
    keeper.look()
    #expect(keeper.state == .screenNotInUse)
    played.isScreenInUse = true
    keeper.look()
    #expect(keeper.state == .blocked)
    // Allowed in the meantime: the next movement that counts clears it.
    played.countsMoves = true
    #expect(timeToNextMove(played) == Rhythm.pause)
    #expect(keeper.state == .blocked)
    played.passTime()
    #expect(keeper.state == .watching)
}

@MainActor @Test func aUserWhoReturnsRightAfterAMovementProvesNothing() {
    let played = PlayedMac()
    played.countsMoves = false
    let keeper = keeper(played)
    keeper.look()
    _ = timeToNextMove(played)
    played.passTime()
    _ = timeToNextMove(played)
    played.now += 1.8
    played.idle = 0
    keeper.look()
    #expect(keeper.state == .blocked)
}

@MainActor @Test func switchingOffStopsTheClockAndOnStartsIt() {
    let played = PlayedMac()
    var saved: [Preferences] = []
    let keeper = keeper(played) { saved.append($0) }
    keeper.look()
    keeper.preferences.isOn = false
    #expect(keeper.state == .off)
    #expect(!played.isWaiting)
    keeper.preferences.isOn = true
    #expect(keeper.state == .watching)
    #expect(played.isWaiting)
    #expect(saved.map(\.isOn) == [false, true])
}

@MainActor @Test func aLookInBetweenLeavesOneClockRunning() {
    let played = PlayedMac()
    let keeper = keeper(played)
    keeper.look()
    keeper.look()
    #expect(timeToNextMove(played) == Rhythm.pause)
    #expect(played.moves == 1)
}

@MainActor @Test func theScheduleCountsOnlyWhenItIsUsed() {
    let played = PlayedMac()
    var preferences = Preferences()
    preferences.schedule = Schedule(days: [7])
    let keeper = keeper(played, preferences)
    keeper.look()
    #expect(keeper.state == .watching)
    keeper.preferences.usesSchedule = true
    #expect(keeper.state == .outsideSchedule)
    played.passTime()
    #expect(played.moves == 0)
}

@MainActor @Test func theScheduleStartsByItself() {
    let played = PlayedMac()
    var preferences = Preferences()
    preferences.usesSchedule = true
    preferences.schedule = Schedule(days: [2], start: 12 * 60 + 2, end: 18 * 60)
    let keeper = keeper(played, preferences)
    keeper.look()
    played.passTime()
    #expect(keeper.state == .outsideSchedule)
    played.passTime()
    #expect(keeper.state == .watching)
    // Nobody has touched the Mac for two minutes, so the first move comes at once.
    #expect(played.moves == 1)
}

@MainActor @Test func aPermissionThatArrivesIsNoticed() {
    let played = PlayedMac()
    played.mayPost = false
    let keeper = keeper(played)
    var changes = 0
    keeper.onChange = { changes += 1 }
    keeper.look()
    #expect(keeper.state == .needsPermission)
    played.mayPost = true
    played.passTime()
    #expect(keeper.state == .watching)
    #expect(changes == 2)
}

@MainActor @Test func aLockedMacIsLeftAlone() {
    let played = PlayedMac()
    played.isScreenInUse = false
    played.idle = 600
    let keeper = keeper(played)
    keeper.look()
    #expect(keeper.state == .screenNotInUse)
    #expect(played.moves == 0)
}
