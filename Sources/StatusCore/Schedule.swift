import Foundation

/// The days and hours the app works in, when the user has switched the schedule on.
public struct Schedule: Equatable, Sendable {
    /// Days as `Calendar` counts them: 1 is Sunday, 7 is Saturday.
    public var days: Set<Int>
    /// Minutes after midnight. The start counts, the end no longer does.
    public var start: Int
    public var end: Int

    public init(days: Set<Int> = [2, 3, 4, 5, 6], start: Int = 9 * 60, end: Int = 18 * 60) {
        self.days = days.filter { (1...7).contains($0) }
        self.start = min(max(start, 0), 24 * 60 - 1)
        self.end = min(max(end, 0), 24 * 60 - 1)
    }

    /// An end before the start means the next morning, and the night belongs to the day it starts
    /// on. The same start and end mean the whole day.
    public func covers(_ date: Date, in calendar: Calendar) -> Bool {
        let now = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let day = now.weekday, let hour = now.hour, let minute = now.minute else { return false }
        let time = hour * 60 + minute
        if start == end { return days.contains(day) }
        if start < end { return days.contains(day) && start <= time && time < end }
        if time >= start { return days.contains(day) }
        return time < end && days.contains(day == 1 ? 7 : day - 1)
    }
}
