import Foundation

// MARK: - Модель пары

struct Lesson: Codable, Hashable, Identifiable {
    let dateISO: String
    let pair: Int
    let start: String
    let end: String
    let subgroup: String?
    let kind: String
    let subject: String
    let teacher: String
    let room: String

    var id: String { "\(dateISO)#\(pair)#\(subgroup ?? "-")#\(subject)" }

    var startMinutes: Int { Self.clockMinutes(start) }
    var endMinutes: Int { Self.clockMinutes(end) }

    /// "л." -> "л", "пр." -> "пр", "лаб." -> "лаб"
    var kindShort: String {
        kind.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
    }

    var timeRange: String { "\(start)–\(end)" }

    var hasDetails: Bool { !teacher.isEmpty || !room.isEmpty }

    static func clockMinutes(_ value: String) -> Int {
        let parts = value.split(separator: ":")
        guard parts.count == 2,
              let hours = Int(parts[0]),
              let minutes = Int(parts[1]) else { return 0 }
        return hours * 60 + minutes
    }
}

// MARK: - Учебный день

struct ScheduleDay: Identifiable, Hashable {
    let date: Date
    let iso: String
    let lessons: [Lesson]

    var id: String { iso }
    var isEmpty: Bool { lessons.isEmpty }
}

// MARK: - Расписание

struct Schedule: Codable {
    var code: String
    var title: String
    var updatedAt: Date
    var lessons: [Lesson]

    static let empty = Schedule(code: "", title: "", updatedAt: .distantPast, lessons: [])

    var displayTitle: String {
        if !title.isEmpty { return title }
        if !code.isEmpty { return code.uppercased() }
        return "Расписание"
    }

    var isEmpty: Bool { lessons.isEmpty }

    var days: [ScheduleDay] {
        Dictionary(grouping: lessons, by: { $0.dateISO })
            .compactMap { iso, items -> ScheduleDay? in
                guard let date = ScheduleCalendar.date(fromISO: iso) else { return nil }
                let sorted = items.sorted {
                    ($0.pair, $0.subgroup ?? "") < ($1.pair, $1.subgroup ?? "")
                }
                return ScheduleDay(date: date, iso: iso, lessons: sorted)
            }
            .sorted { $0.date < $1.date }
    }

    func day(for date: Date) -> ScheduleDay? {
        let iso = ScheduleCalendar.iso(from: date)
        guard let items = lessons.compactMap({ $0.dateISO == iso ? $0 : nil }).nilIfEmpty else {
            return nil
        }
        let sorted = items.sorted {
            ($0.pair, $0.subgroup ?? "") < ($1.pair, $1.subgroup ?? "")
        }
        return ScheduleDay(date: date, iso: iso, lessons: sorted)
    }
}

private extension Array {
    var nilIfEmpty: [Element]? { isEmpty ? nil : self }
}

// MARK: - Календарь (расписание живёт в псковском времени)

enum ScheduleCalendar {
    static let timeZone = TimeZone(identifier: "Europe/Moscow") ?? .current

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = Locale(identifier: "ru_RU")
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    static func date(fromISO iso: String) -> Date? {
        isoFormatter.date(from: iso)
    }

    static func iso(from date: Date) -> String {
        isoFormatter.string(from: date)
    }

    static func startOfDay(_ date: Date) -> Date {
        calendar.startOfDay(for: date)
    }

    static func startOfWeek(_ date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? startOfDay(date)
    }

    static func weekDays(_ weekStart: Date) -> [Date] {
        (0..<6).compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }
    }

    static func addingDays(_ days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    static func minutesSinceMidnight(_ date: Date) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    static func date(onISO iso: String, minutes: Int) -> Date? {
        guard let day = date(fromISO: iso),
              let dayStart = calendar.date(bySettingHour: 0, minute: 0, second: 0, of: day) else {
            return nil
        }
        return calendar.date(byAdding: .minute, value: minutes, to: dayStart)
    }

    static func weekdayTitle(_ date: Date) -> String {
        weekdayFormatter.string(from: date).capitalized
    }

    static func shortWeekday(_ date: Date) -> String {
        shortWeekdayFormatter.string(from: date).uppercased()
    }

    static func dayNumber(_ date: Date) -> String {
        dayFormatter.string(from: date)
    }

    static func monthTitle(_ date: Date) -> String {
        monthFormatter.string(from: date)
    }

    static func fullDate(_ date: Date) -> String {
        fullDateFormatter.string(from: date)
    }

    static func relativeDayTitle(_ date: Date) -> String {
        if calendar.isDateInToday(date) { return "Сегодня" }
        if calendar.isDateInTomorrow(date) { return "Завтра" }
        if calendar.isDateInYesterday(date) { return "Вчера" }
        return weekdayTitle(date)
    }

    // MARK: Форматтеры (один раз на процесс)

    private static let isoFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "EEEE"
        return formatter
    }()

    private static let shortWeekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "EE"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "d"
        return formatter
    }()

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "LLLL"
        return formatter
    }()

    private static let fullDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "d MMMM, EEEE"
        return formatter
    }()
}
