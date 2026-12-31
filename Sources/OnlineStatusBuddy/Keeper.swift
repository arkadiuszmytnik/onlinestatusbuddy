import Foundation
import StatusCore

/// Keeps the status: looks at the Mac, moves the pointer in place when it is time, and sets the
/// clock for the next look. Nothing runs while the app is switched off.
@MainActor
final class Keeper {
    var preferences: Preferences {
        didSet {
            guard preferences != oldValue else { return }
            save(preferences)
            look()
        }
    }

    private(set) var state = State.off
    /// Called when `state` has changed.
    var onChange: () -> Void = {}

    private let mac: Mac
    private let save: (Preferences) -> Void
    private var stopClock: () -> Void = {}
    /// When the last look ended with a move.
    private var movedAt: Date?
    private var isBlocked = false

    init(preferences: Preferences, mac: Mac, save: @escaping (Preferences) -> Void) {
        self.preferences = preferences
        self.mac = mac
        self.save = save
    }

    func look() {
        stopClock()
        stopClock = {}
        let idle = mac.idle()
        if let movedAt, let counted = Rhythm.counted(idle: idle, sinceMove: mac.now().timeIntervalSince(movedAt)) {
            isBlocked = !counted
        }
        let decision = Rhythm.decide(situation(idle: idle))
        if decision.moves { mac.moveInPlace() }
        movedAt = decision.moves ? mac.now() : nil
        if let next = decision.next {
            stopClock = mac.after(next) { [weak self] in self?.look() }
        }
        if decision.state != state {
            state = decision.state
            // Also while blocked: the next try needs a display that is on.
            mac.keepScreenOn(state == .watching || state == .blocked)
            onChange()
        }
    }

    private func situation(idle: TimeInterval) -> Situation {
        Situation(isOn: preferences.isOn, mayPost: mac.mayPost(),
                  isInSchedule: !preferences.usesSchedule || preferences.schedule.covers(mac.now(), in: mac.calendar()),
                  isScreenInUse: mac.isScreenInUse(), isButtonDown: mac.isButtonDown(),
                  movedLastTime: movedAt != nil, isBlocked: isBlocked, idle: idle)
    }
}
