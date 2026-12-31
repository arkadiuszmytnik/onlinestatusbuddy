import Foundation
import StatusCore

/// What the user has chosen in the menu.
struct Preferences: Equatable {
    var isOn = true
    var usesSchedule = false
    var schedule = Schedule()
    var updatesAutomatically = false

    init() {}

    /// Whatever is missing or makes no sense is replaced by what a first start has.
    init(from defaults: UserDefaults) {
        isOn = defaults.object(forKey: "isOn") as? Bool ?? isOn
        usesSchedule = defaults.object(forKey: "usesSchedule") as? Bool ?? usesSchedule
        let days = defaults.array(forKey: "scheduleDays") as? [Int]
        schedule = Schedule(days: days.map(Set.init) ?? schedule.days,
                            start: defaults.object(forKey: "scheduleStart") as? Int ?? schedule.start,
                            end: defaults.object(forKey: "scheduleEnd") as? Int ?? schedule.end)
        updatesAutomatically = defaults.object(forKey: "updatesAutomatically") as? Bool ?? updatesAutomatically
    }

    func save(to defaults: UserDefaults) {
        defaults.set(isOn, forKey: "isOn")
        defaults.set(usesSchedule, forKey: "usesSchedule")
        defaults.set(schedule.days.sorted(), forKey: "scheduleDays")
        defaults.set(schedule.start, forKey: "scheduleStart")
        defaults.set(schedule.end, forKey: "scheduleEnd")
        defaults.set(updatesAutomatically, forKey: "updatesAutomatically")
    }
}
