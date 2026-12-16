import Foundation

enum TaskDateFormatting {
    static func dueLabel(for date: Date, now: Date = Date()) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInTomorrow(date) { return "Tomorrow" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }

        let dayDiff = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        if dayDiff > 1 && dayDiff < 7 {
            let formatter = DateFormatter()
            formatter.dateFormat = "EEEE"
            return formatter.string(from: date)
        }

        let formatter = DateFormatter()
        formatter.dateFormat = calendar.isDate(date, equalTo: now, toGranularity: .year) ? "MMM d" : "MMM d, yyyy"
        return formatter.string(from: date)
    }

    static func isOverdue(_ date: Date, now: Date = Date()) -> Bool {
        Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: now)
    }

    static func isToday(_ date: Date, now: Date = Date()) -> Bool {
        Calendar.current.isDate(date, inSameDayAs: now)
    }

    /// Task due values are date-only and parsed as midnight UTC, so compare the
    /// due date's UTC calendar day with today's local calendar day.
    static func isDueOnOrBefore(_ date: Date, today: Date = Date()) -> Bool {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let dueDay = utc.dateComponents([.year, .month, .day], from: date)
        let todayDay = Calendar.current.dateComponents([.year, .month, .day], from: today)
        return (dueDay.year!, dueDay.month!, dueDay.day!) <= (todayDay.year!, todayDay.month!, todayDay.day!)
    }
}
