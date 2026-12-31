import Foundation

/// All that decides whether the pointer is moved now.
public struct Situation: Equatable, Sendable {
    /// The switch in the menu.
    public var isOn: Bool
    /// Whether the user gave the app its permission.
    public var mayPost: Bool
    /// True also when no schedule is in use.
    public var isInSchedule: Bool
    /// False while the Mac is locked, its displays sleep or another user is at it.
    public var isScreenInUse: Bool
    public var isButtonDown: Bool
    /// Whether the last look ended with a move.
    public var movedLastTime: Bool
    /// Whether macOS did not count the last move that could be judged.
    public var isBlocked: Bool
    /// Seconds since the last input of any kind. A move made by the app counts as input too.
    public var idle: TimeInterval

    public init(isOn: Bool, mayPost: Bool, isInSchedule: Bool, isScreenInUse: Bool, isButtonDown: Bool,
                movedLastTime: Bool, isBlocked: Bool, idle: TimeInterval) {
        self.isOn = isOn
        self.mayPost = mayPost
        self.isInSchedule = isInSchedule
        self.isScreenInUse = isScreenInUse
        self.isButtonDown = isButtonDown
        self.movedLastTime = movedLastTime
        self.isBlocked = isBlocked
        self.idle = idle
    }
}

/// What the app is doing, as the menu words it. Blocked means that macOS did not count its last move
/// as input, whatever it said about the permission.
public enum State: Equatable, Sendable {
    case off, needsPermission, outsideSchedule, screenNotInUse, watching, blocked
}

public struct Decision: Equatable, Sendable {
    public var state: State
    public var moves: Bool
    /// Seconds until the next look, or nil when there is nothing to wait for.
    public var next: TimeInterval?

    public init(state: State, moves: Bool, next: TimeInterval?) {
        self.state = state
        self.moves = moves
        self.next = next
    }
}

/// When the pointer is moved: shortly before the first chat app would call the user away, and never
/// while there is input.
public enum Rhythm {
    /// The first is Nextcloud Talk, after two minutes. It can take 15 seconds to notice a move, and
    /// the rest is for a timer that comes late. See docs/design.md for the others.
    public static let pause: TimeInterval = 100
    /// How long the app goes without a look, so that a lock, a wake-up or the schedule is noticed.
    public static let longestWait: TimeInterval = 60
    /// How soon after a move the app looks whether macOS counted it. The answer can lag by a second.
    public static let moveCheck: TimeInterval = 2
    /// How soon a permission that was just granted is noticed.
    public static let permissionCheck: TimeInterval = 5

    public static func decide(_ now: Situation) -> Decision {
        guard now.isOn else { return Decision(state: .off, moves: false, next: nil) }
        guard now.mayPost else { return Decision(state: .needsPermission, moves: false, next: permissionCheck) }
        guard now.isInSchedule else { return Decision(state: .outsideSchedule, moves: false, next: longestWait) }
        guard now.isScreenInUse else { return Decision(state: .screenNotInUse, moves: false, next: longestWait) }
        let state = now.isBlocked ? State.blocked : .watching
        guard now.idle >= pause else {
            return Decision(state: state, moves: false, next: min(max(pause - now.idle, 1), longestWait))
        }
        // A button held that long is a drag at rest, which a move would disturb.
        guard !now.isButtonDown, !now.movedLastTime else {
            return Decision(state: state, moves: false, next: longestWait)
        }
        return Decision(state: state, moves: true, next: moveCheck)
    }

    /// Whether macOS counted a move as input, told from the idle time so many seconds after it. Nil when
    /// that proves nothing, because the user was at it in between or the Mac slept.
    public static func counted(idle: TimeInterval, sinceMove elapsed: TimeInterval) -> Bool? {
        if idle >= elapsed + pause / 2 { return false }
        return abs(idle - elapsed) <= 1 ? true : nil
    }
}
