import Foundation

/// The calendar day a message was written on, in the phone's time zone, and the room's time
/// headers, as in Messages: one above each day's first message and above any message that comes
/// two hours or more after the one before, naming the day ("Today", "Yesterday", the weekday within
/// the past week, or the short date) and the time, each in the phone's language and region.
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

    /// The prefix of a time header's list row id; the rest is the id of the message it heads.
    static let pillPrefix = "system-day-"

    /// How long a pause in the conversation gets a new header within the same day.
    static let gap: TimeInterval = 2 * 60 * 60

    /// Whether a message written at `date` gets a header, after one written at `previous`.
    static func startsHeader(at date: Date, after previous: Date?, calendar: Calendar = .autoupdatingCurrent) -> Bool {
        guard let previous else { return true }
        return MessageDay(date, calendar: calendar) != MessageDay(previous, calendar: calendar)
            || date.timeIntervalSince(previous) >= gap
    }

    /// A header's two parts for a message written at `date`, as seen at `now`: the day, which is
    /// drawn bold, and the time.
    static func label(for date: Date, now: Date = .now, calendar: Calendar = .autoupdatingCurrent,
                      locale: Locale = .autoupdatingCurrent) -> (day: String, time: String) {
        let time = date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .hour().minute())
        return (dayName(for: date, now: now, calendar: calendar, locale: locale), time)
    }

    /// "Today", "Yesterday", the weekday for the five days before them ("Wednesday"), then the
    /// short date ("Mon, Mar 3"), with the year before this one.
    private static func dayName(for date: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        if days == 0 || days == 1 {
            // The system's localized "Today" and "Yesterday". Its relative wording always goes by
            // the real clock, so it is asked about the real today or yesterday.
            let clock = Date.now
            let relative = days == 0 ? clock : calendar.date(byAdding: .day, value: -1, to: clock) ?? clock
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
        if days > 1 && days < 7 { return date.formatted(style.weekday(.wide)) }
        let short = style.weekday(.abbreviated).month(.abbreviated).day()
        let isThisYear = calendar.isDate(date, equalTo: now, toGranularity: .year)
        return date.formatted(isThisYear ? short : short.year())
    }
}
