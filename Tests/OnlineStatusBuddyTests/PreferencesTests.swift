import Foundation
import StatusCore
import Testing
@testable import OnlineStatusBuddy

private func withDefaults(_ body: (UserDefaults) -> Void) {
    // A path keeps the file out of the Preferences folder of whoever runs the tests.
    let name = FileManager.default.temporaryDirectory.appending(path: "OnlineStatusBuddyTests.\(UUID().uuidString)").path
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    body(defaults)
}

@Test func aFirstStartIsOnWithTheScheduleReadyAndUnused() {
    withDefaults { defaults in
        let preferences = Preferences(from: defaults)
        #expect(preferences.isOn)
        #expect(!preferences.usesSchedule)
        // The app stays off the network until the user wants it otherwise.
        #expect(!preferences.updatesAutomatically)
        #expect(preferences.schedule == Schedule())
    }
}

@Test func whatIsSavedComesBack() {
    withDefaults { defaults in
        var preferences = Preferences()
        preferences.isOn = false
        preferences.usesSchedule = true
        preferences.updatesAutomatically = true
        preferences.schedule = Schedule(days: [1, 7], start: 0, end: 90)
        preferences.save(to: defaults)
        #expect(Preferences(from: defaults) == preferences)
    }
}

@Test func noDaysAtAllAreKeptToo() {
    withDefaults { defaults in
        var preferences = Preferences()
        preferences.schedule.days = []
        preferences.save(to: defaults)
        #expect(Preferences(from: defaults).schedule.days.isEmpty)
    }
}

@Test func whatMakesNoSenseIsBroughtBack() {
    withDefaults { defaults in
        defaults.set([3, 99], forKey: "scheduleDays")
        defaults.set(-10, forKey: "scheduleStart")
        defaults.set("later", forKey: "scheduleEnd")
        #expect(Preferences(from: defaults).schedule == Schedule(days: [3], start: 0, end: 18 * 60))
    }
}
