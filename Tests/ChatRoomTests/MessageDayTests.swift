import Foundation
import XCTest
@testable import ChatRoomCore

final class MessageDayTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()
    private let locale = Locale(identifier: "en_US")

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func label(_ date: Date, now: Date) -> String {
        MessageDay.label(for: date, now: now, calendar: calendar, locale: locale)
    }

    func testNamesTodayYesterdayThisYearAndEarlierYears() {
        let now = date(2026, 11, 15, 9)
        XCTAssertEqual(label(date(2026, 11, 15, 0), now: now), "Today")
        XCTAssertEqual(label(date(2026, 11, 14, 23), now: now), "Yesterday")
        XCTAssertEqual(label(date(2026, 11, 13), now: now), "November 13")
        XCTAssertEqual(label(date(2026, 1, 1), now: now), "January 1")
        XCTAssertEqual(label(date(2024, 12, 12), now: now), "December 12, 2024")
    }

    func testYesterdayAcrossNewYear() {
        let now = date(2027, 1, 1, 8)
        XCTAssertEqual(label(date(2026, 12, 31), now: now), "Yesterday")
        XCTAssertEqual(label(date(2026, 12, 30), now: now), "December 30, 2026")
    }

    func testFollowsTheRegion() {
        let label = MessageDay.label(for: date(2026, 11, 12), now: date(2026, 11, 15), calendar: calendar,
                                     locale: Locale(identifier: "en_GB"))
        XCTAssertEqual(label, "12 November")
    }

    func testGroupsByCalendarDayInTheTimeZone() {
        let late = MessageDay(date(2026, 11, 14, 23), calendar: calendar)
        let early = MessageDay(date(2026, 11, 15, 0), calendar: calendar)
        XCTAssertNotEqual(late.pillID, early.pillID)
        XCTAssertEqual(early.pillID, MessageDay(date(2026, 11, 15, 22), calendar: calendar).pillID)
    }

    private func pills(_ dates: [Date]) -> [String?] {
        var pills = MessageDay.Pills()
        return dates.map { pills.pill(above: $0, calendar: calendar) }
    }

    func testOnePillAboveTheFirstMessageOfEachDay() {
        let first = MessageDay(date(2026, 11, 14), calendar: calendar).pillID
        let second = MessageDay(date(2026, 11, 15), calendar: calendar).pillID
        XCTAssertEqual(pills([date(2026, 11, 14, 9), date(2026, 11, 14, 23), date(2026, 11, 15, 0), date(2026, 11, 15, 8)]),
                       [first, nil, second, nil])
    }

    func testADayThatComesBackGetsAPillOfItsOwn() {
        // Sent just after midnight, then a message from before midnight arrives late.
        let ids = pills([date(2026, 11, 14, 22), date(2026, 11, 15, 0), date(2026, 11, 14, 23), date(2026, 11, 14, 23),
                         date(2026, 11, 15, 1), date(2026, 11, 14, 23)])
        let yesterday = MessageDay(date(2026, 11, 14), calendar: calendar).pillID
        let today = MessageDay(date(2026, 11, 15), calendar: calendar).pillID
        XCTAssertEqual(ids, [yesterday, today, "\(yesterday)#2", nil, "\(today)#2", "\(yesterday)#3"])
        XCTAssertEqual(Set(ids.compactMap { $0 }).count, 5)
        XCTAssertTrue(ids.compactMap { $0 }.allSatisfy { $0.hasPrefix(MessageDay.pillPrefix) })
    }

    func testEarlierPillsKeepTheirIDsAsMessagesAreAdded() {
        let dates = [date(2026, 11, 14, 22), date(2026, 11, 15, 0), date(2026, 11, 14, 23)]
        XCTAssertEqual(Array(pills(dates + [date(2026, 11, 15, 2), date(2026, 11, 16, 2)]).prefix(3)), pills(dates))
    }
}
