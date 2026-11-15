import Foundation

/// The calendar day a message was written on, in the phone's time zone, and how the room's date
/// pill names it: "Today", "Yesterday", the month and day this year ("November 12"), or the full
/// date for earlier years ("December 12, 2024"), each in the phone's language and region.
struct MessageDay: Hashable, Sendable {
    let year: Int
    let month: Int
    let day: Int

    init(_ date: Date, calendar: Calendar = .autoupdatingCurrent) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        year = parts.year ?? 0
        month = parts.month ?? 0
        day = parts.day ?? 0
    }

    /// The list row id of the day's pill: the same for every message of the day.
    var pillID: String { "\(Self.pillPrefix)\(year)-\(month)-\(day)" }

    static let pillPrefix = "system-day-"

    /// The pill's text for a day containing `date`, as seen at `now`.
    static func label(for date: Date, now: Date = .now, calendar: Calendar = .autoupdatingCurrent,
                      locale: Locale = .autoupdatingCurrent) -> String {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        let isToday = calendar.isDate(date, inSameDayAs: now)
        if isToday || calendar.isDate(date, inSameDayAs: yesterday) {
            // The system's localized "Today" and "Yesterday". Its relative wording always goes by
            // the real clock, so it is asked about the real today or yesterday.
            let clock = Date.now
            let relative = isToday ? clock : calendar.date(byAdding: .day, value: -1, to: clock) ?? clock
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            formatter.doesRelativeDateFormatting = true
            formatter.formattingContext = .standalone
            return formatter.string(from: relative)
        }
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone,
                                     capitalizationContext: .standalone)
            .month(.wide).day()
        let isThisYear = calendar.isDate(date, equalTo: now, toGranularity: .year)
        return date.formatted(isThisYear ? style : style.year())
    }
}
