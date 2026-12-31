import AppKit
import StatusCore
import Testing
@testable import OnlineStatusBuddy

@Test func theWeekStartsWhereTheUserStartsIt() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.firstWeekday = 2
    #expect(StatusMenu.week(calendar) == [2, 3, 4, 5, 6, 7, 1])
    calendar.firstWeekday = 1
    #expect(StatusMenu.week(calendar) == [1, 2, 3, 4, 5, 6, 7])
}

@Test func hoursAreOfferedByTheHalfHour() {
    #expect(StatusMenu.times(including: 540).count == 48)
    #expect(StatusMenu.times(including: 540).first == 0)
    #expect(StatusMenu.times(including: 540).last == 23 * 60 + 30)
}

@Test func anOddHourFromTheSettingsIsOfferedToo() {
    #expect(StatusMenu.times(including: 545).firstIndex(of: 545) == 19)
    #expect(StatusMenu.times(including: 545).count == 49)
}

@Test func theCupSteamsOnlyWhileTheStatusIsKept() {
    let cold = StatusMenu.icon(for: .off)
    #expect(cold != nil)
    for state in [State.needsPermission, .outsideSchedule, .screenNotInUse, .blocked] {
        #expect(StatusMenu.icon(for: state)?.tiffRepresentation == cold?.tiffRepresentation)
    }
    #expect(StatusMenu.icon(for: .watching) != nil)
    if #available(macOS 15, *) {
        #expect(StatusMenu.icon(for: .watching)?.tiffRepresentation != cold?.tiffRepresentation)
    }
}
