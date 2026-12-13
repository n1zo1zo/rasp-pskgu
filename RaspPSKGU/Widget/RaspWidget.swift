import SwiftUI
import WidgetKit

// MARK: - Точка входа виджета

@main
struct RaspWidgetBundle: WidgetBundle {
    var body: some Widget {
        ScheduleWidget()
    }
}

struct ScheduleWidget: Widget {
    let kind = "ScheduleWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RaspProvider()) { entry in
            ScheduleWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    WidgetBackground()
                }
                .widgetURL(URL(string: "rasp://today"))
        }
        .configurationDisplayName("Расписание")
        .description("Ближайшая пара и расписание на сегодня.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}

// MARK: - Запись таймлайна

struct ScheduleEntry: TimelineEntry {
    let date: Date
    let schedule: Schedule

    var day: ScheduleDay? { schedule.day(for: date) }

    var tomorrow: ScheduleDay? {
        schedule.day(for: ScheduleCalendar.addingDays(1, to: date))
    }

    private var minutesNow: Int {
        ScheduleCalendar.minutesSinceMidnight(date)
    }

    var current: Lesson? {
        day?.lessons.first { minutesNow >= $0.startMinutes && minutesNow <= $0.endMinutes }
    }

    var next: Lesson? {
        day?.lessons.first { $0.startMinutes > minutesNow }
    }

    var remaining: [Lesson] {
        guard let lessons = day?.lessons else { return [] }
        return lessons.filter { $0.endMinutes >= minutesNow }
    }

    static func placeholder(schedule: Schedule) -> ScheduleEntry {
        ScheduleEntry(date: Date(), schedule: schedule)
    }

    /// Пересчитываем виджет в моменты начала/конца пар и раз в час,
    /// чтобы статус «сейчас идёт» не врал.
    static func makeEntries(schedule: Schedule, now: Date = Date()) -> [ScheduleEntry] {
        guard !schedule.lessons.isEmpty else {
            return [ScheduleEntry(date: now, schedule: schedule)]
        }

        let horizon = ScheduleCalendar.addingDays(2, to: ScheduleCalendar.startOfDay(now))
        var times: Set<Date> = [now]

        for lesson in schedule.lessons {
            for minute in [lesson.startMinutes, lesson.endMinutes] {
                guard let moment = ScheduleCalendar.date(onISO: lesson.dateISO, minutes: minute) else { continue }
                if moment > now, moment < horizon {
                    times.insert(moment.addingTimeInterval(1))
                }
            }
        }

        var hour = now.addingTimeInterval(3600)
        while hour < horizon {
            times.insert(hour)
            hour = hour.addingTimeInterval(3600)
        }

        return times.sorted()
            .prefix(48)
            .map { ScheduleEntry(date: $0, schedule: schedule) }
    }
}

// MARK: - Провайдер

struct RaspProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScheduleEntry {
        .placeholder(schedule: ScheduleLoader.readSnapshot() ?? .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (ScheduleEntry) -> Void) {
        let schedule = ScheduleLoader.cached(code: ScheduleLoader.defaultCode)
            ?? ScheduleLoader.readSnapshot()
            ?? .empty
        completion(.placeholder(schedule: schedule))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScheduleEntry>) -> Void) {
        Task {
            let schedule = await ScheduleLoader.load(
                code: ScheduleLoader.defaultCode,
                maxAge: 3600
            )
            let entries = ScheduleEntry.makeEntries(schedule: schedule)
            completion(Timeline(entries: entries, policy: .atEnd))
        }
    }
}
