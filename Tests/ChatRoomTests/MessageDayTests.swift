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

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func day(_ date: Date, now: Date, locale: Locale? = nil) -> String {
        MessageDay.label(for: date, now: now, calendar: calendar, locale: locale ?? self.locale).day
    }

    func testNamesTodayYesterdayTheWeekAndEarlierDates() {
        // Sunday, November 15, 2026.
        let now = date(2026, 11, 15, 9)
        XCTAssertEqual(day(date(2026, 11, 15, 0), now: now), "Today")
        XCTAssertEqual(day(date(2026, 11, 14, 23), now: now), "Yesterday")
        XCTAssertEqual(day(date(2026, 11, 13), now: now), "Friday")
        XCTAssertEqual(day(date(2026, 11, 9), now: now), "Monday")
        XCTAssertEqual(day(date(2026, 11, 8), now: now), "Sun, Nov 8")
        XCTAssertEqual(day(date(2026, 1, 1), now: now), "Thu, Jan 1")
        XCTAssertEqual(day(date(2024, 12, 12), now: now), "Thu, Dec 12, 2024")
    }

    func testYesterdayAcrossNewYear() {
        let now = date(2027, 1, 1, 8)
        XCTAssertEqual(day(date(2026, 12, 31), now: now), "Yesterday")
        XCTAssertEqual(day(date(2026, 12, 30), now: now), "Wednesday")
        XCTAssertEqual(day(date(2026, 12, 20), now: now), "Sun, Dec 20, 2026")
    }

    func testFollowsTheRegion() {
        let now = date(2026, 11, 15)
        XCTAssertEqual(day(date(2026, 11, 2), now: now, locale: Locale(identifier: "en_GB")), "Mon 2 Nov")
        let time = MessageDay.label(for: date(2026, 11, 15, 18, 4), now: now, calendar: calendar,
                                    locale: Locale(identifier: "en_GB")).time
        XCTAssertEqual(time, "18:04")
        let usTime = MessageDay.label(for: date(2026, 11, 15, 18, 4), now: now, calendar: calendar, locale: locale).time
        XCTAssertEqual(usTime, "6:04\u{202F}PM")
    }

    func testHeadersEachDayAndEachPauseOfTwoHours() {
        XCTAssertTrue(MessageDay.startsHeader(at: date(2026, 11, 15, 9), after: nil, calendar: calendar))
        XCTAssertFalse(MessageDay.startsHeader(at: date(2026, 11, 15, 10, 59), after: date(2026, 11, 15, 9), calendar: calendar))
        XCTAssertTrue(MessageDay.startsHeader(at: date(2026, 11, 15, 11), after: date(2026, 11, 15, 9), calendar: calendar))
        // A new day always starts one, however short the pause.
        XCTAssertTrue(MessageDay.startsHeader(at: date(2026, 11, 15, 0, 1), after: date(2026, 11, 14, 23, 59), calendar: calendar))
    }

    /// Which of these messages, in the order they are listed, get a header above them.
    private func headers(_ dates: [Date]) -> [Bool] {
        var previous: Date?
        return dates.map { date in
            defer { previous = date }
            return MessageDay.startsHeader(at: date, after: previous, calendar: calendar)
        }
    }

    func testADayThatComesBackWithALateMessageGetsAHeaderAgain() {
        // Sent just after midnight, then a message from before midnight arrives late; messages stay
        // in the order they arrived.
        XCTAssertEqual(headers([date(2026, 11, 14, 22), date(2026, 11, 15, 0), date(2026, 11, 14, 23),
                                date(2026, 11, 14, 23), date(2026, 11, 15, 1), date(2026, 11, 14, 23)]),
                       [true, true, true, false, true, true])
    }

    func testALateMessageFromEarlierTheSameDayGetsNoHeader() {
        XCTAssertEqual(headers([date(2026, 11, 15, 9), date(2026, 11, 15, 11, 30), date(2026, 11, 15, 9, 10)]),
                       [true, true, false])
    }
}
