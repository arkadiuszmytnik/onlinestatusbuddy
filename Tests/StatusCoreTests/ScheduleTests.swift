import Foundation
import StatusCore
import Testing

private let warsaw: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
    return calendar
}()

/// January 2027: the 4th is a Monday, the 9th a Saturday, the 10th a Sunday.
private func january(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    warsaw.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
}

@Test func theDefaultIsMondayToFridayNineToSix() {
    #expect(Schedule() == Schedule(days: [2, 3, 4, 5, 6], start: 9 * 60, end: 18 * 60))
}

@Test func theStartCountsAndTheEndDoesNot() {
    let schedule = Schedule()
    #expect(!schedule.covers(january(4, 8, 59), in: warsaw))
    #expect(schedule.covers(january(4, 9), in: warsaw))
    #expect(schedule.covers(january(4, 17, 59), in: warsaw))
    #expect(!schedule.covers(january(4, 18), in: warsaw))
}

@Test func onlyTheChosenDaysCount() {
    #expect(!Schedule().covers(january(9, 12), in: warsaw))
    #expect(!Schedule().covers(january(10, 12), in: warsaw))
    #expect(!Schedule(days: []).covers(january(4, 12), in: warsaw))
}

@Test func aNightBelongsToTheDayItStartsOn() {
    let monday = Schedule(days: [2], start: 22 * 60, end: 6 * 60)
    #expect(!monday.covers(january(4, 5), in: warsaw))
    #expect(monday.covers(january(4, 22), in: warsaw))
    #expect(monday.covers(january(5, 5, 59), in: warsaw))
    #expect(!monday.covers(january(5, 6), in: warsaw))
    #expect(!monday.covers(january(5, 22), in: warsaw))
    // From Saturday into Sunday, where the numbers of the days start again.
    #expect(Schedule(days: [7], start: 22 * 60, end: 6 * 60).covers(january(10, 2), in: warsaw))
}

@Test func theSameStartAndEndIsTheWholeDay() {
    let schedule = Schedule(days: [2], start: 540, end: 540)
    #expect(schedule.covers(january(4, 0), in: warsaw))
    #expect(schedule.covers(january(4, 23, 59), in: warsaw))
    #expect(!schedule.covers(january(5, 0), in: warsaw))
}

@Test func valuesOutOfRangeAreBroughtBack() {
    #expect(Schedule(days: [0, 2, 8], start: -5, end: 2000) == Schedule(days: [2], start: 0, end: 1439))
}
