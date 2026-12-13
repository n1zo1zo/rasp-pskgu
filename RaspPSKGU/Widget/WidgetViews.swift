import SwiftUI
import WidgetKit

// MARK: - Фон виджета

struct WidgetBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.07, green: 0.07, blue: 0.12),
                    Color(red: 0.025, green: 0.025, blue: 0.045)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Theme.accent.opacity(0.55))
                .frame(width: 190, height: 190)
                .blur(radius: 55)
                .offset(x: 85, y: -95)

            Circle()
                .fill(Theme.violet.opacity(0.4))
                .frame(width: 170, height: 170)
                .blur(radius: 65)
                .offset(x: -90, y: 120)
        }
    }
}

// MARK: - Переключатель семейств

struct ScheduleWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ScheduleEntry

    var body: some View {
        switch family {
        case .systemMedium:
            MediumWidget(entry: entry)
        case .systemLarge:
            LargeWidget(entry: entry)
        case .accessoryRectangular:
            LockScreenWidget(entry: entry)
        case .accessoryInline:
            InlineWidget(entry: entry)
        default:
            SmallWidget(entry: entry)
        }
    }
}

// MARK: - Small

struct SmallWidget: View {
    let entry: ScheduleEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Text(headerTitle)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.1)
                    .foregroundStyle(Theme.accentLight)
                Spacer(minLength: 0)
                Text(entry.day.map { ScheduleCalendar.dayNumber($0.date) } ?? "—")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.45))
            }

            Spacer(minLength: 0)

            if let current = entry.current {
                statusLabel("СЕЙЧАС", tint: Theme.accentLight)
                Text(current.subject)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                Text("до \(current.end) · \(current.room)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            } else if let next = entry.next {
                statusLabel("ДАЛЬШЕ", tint: .white.opacity(0.4))
                Text(next.subject)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                Text("\(next.start) · \(next.room)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            } else {
                Text(entry.day == nil ? "Пар нет" : "На сегодня всё")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Text("Отдыхай ✨")
                    .font(.system(size: 11, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
            }

            Spacer(minLength: 0)

            Text(footer)
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.35))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var headerTitle: String {
        ScheduleCalendar.calendar.isDateInToday(entry.date) ? "СЕГОДНЯ" : "РАСПИСАНИЕ"
    }

    private var footer: String {
        let remaining = entry.remaining.count
        if remaining == 0 { return "Свободный день" }
        return "Осталось пар: \(remaining)"
    }

    private func statusLabel(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.system(size: 8, weight: .bold, design: .rounded))
            .tracking(1)
            .foregroundStyle(tint)
    }
}

// MARK: - Medium

struct MediumWidget: View {
    let entry: ScheduleEntry

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(weekday.uppercased())
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(Theme.accentLight)

                Text(dayNumber)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text(month)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.45))

                Spacer(minLength: 0)

                Text(shortStatus)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(2)
            }
            .frame(width: 66, alignment: .leading)

            Rectangle()
                .fill(.white.opacity(0.1))
                .frame(width: 1)

            VStack(alignment: .leading, spacing: 7) {
                if entry.day?.lessons.isEmpty ?? true {
                    Spacer(minLength: 0)
                    Text("Пар нет")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    Text("Свободный день")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.white.opacity(0.45))
                    Spacer(minLength: 0)
                } else {
                    ForEach(Array((entry.day?.lessons ?? []).prefix(4))) { lesson in
                        WidgetLessonRow(lesson: lesson, highlighted: entry.current?.id == lesson.id)
                    }
                    Spacer(minLength: 0)
                    if (entry.day?.lessons.count ?? 0) > 4 {
                        Text("и ещё \((entry.day?.lessons.count ?? 0) - 4)")
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.35))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var weekday: String {
        entry.day.map { ScheduleCalendar.weekdayTitle($0.date) } ?? "—"
    }

    private var dayNumber: String {
        entry.day.map { ScheduleCalendar.dayNumber($0.date) } ?? "–"
    }

    private var month: String {
        entry.day.map { ScheduleCalendar.monthTitle($0.date) } ?? ""
    }

    private var shortStatus: String {
        if let current = entry.current { return "Сейчас: \(current.start)–\(current.end)" }
        if let next = entry.next { return "Дальше в \(next.start)" }
        return entry.day == nil ? "Пар нет" : "На сегодня всё"
    }
}

// MARK: - Large

struct LargeWidget: View {
    let entry: ScheduleEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(weekday.uppercased())
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(Theme.accentLight)
                    Text(dateTitle)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                }
                Spacer()
                Text("\(lessons.count) \(pairsWord(lessons.count))")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.4))
            }

            if lessons.isEmpty {
                Spacer()
                VStack(spacing: 6) {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(Theme.accentLight.opacity(0.85))
                    Text("Сегодня пар нет")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    if let tomorrow = entry.tomorrow, !tomorrow.lessons.isEmpty {
                        Text("Завтра: \(tomorrow.lessons.count) \(pairsWord(tomorrow.lessons.count))")
                            .font(.system(size: 11, design: .rounded))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else {
                VStack(spacing: 9) {
                    ForEach(Array(lessons.prefix(7))) { lesson in
                        WidgetLessonRow(lesson: lesson, highlighted: entry.current?.id == lesson.id)
                    }
                }
                Spacer(minLength: 0)
                if lessons.count > 7 {
                    Text("и ещё \(lessons.count - 7)")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.35))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var lessons: [Lesson] { entry.day?.lessons ?? [] }

    private var weekday: String {
        entry.day.map { ScheduleCalendar.weekdayTitle($0.date) } ?? "—"
    }

    private var dateTitle: String {
        guard let day = entry.day else { return "Расписание" }
        return "\(ScheduleCalendar.dayNumber(day.date)) \(ScheduleCalendar.monthTitle(day.date))"
    }

    private func pairsWord(_ count: Int) -> String {
        let mod10 = count % 10
        let mod100 = count % 100
        if mod10 == 1 && mod100 != 11 { return "пара" }
        if (2...4).contains(mod10) && !(12...14).contains(mod100) { return "пары" }
        return "пар"
    }
}

// MARK: - Экран блокировки

struct LockScreenWidget: View {
    let entry: ScheduleEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let current = entry.current {
                Text("СЕЙЧАС · до \(current.end)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .widgetAccentable()
                Text(current.subject)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .lineLimit(2)
                Text([current.room, current.teacher].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.system(size: 10, design: .rounded))
                    .opacity(0.7)
                    .lineLimit(1)
            } else if let next = entry.next {
                Text("ДАЛЬШЕ · \(next.start)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .widgetAccentable()
                Text(next.subject)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .lineLimit(2)
                Text([next.room, next.teacher].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.system(size: 10, design: .rounded))
                    .opacity(0.7)
                    .lineLimit(1)
            } else {
                Text("РАСПИСАНИЕ")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .widgetAccentable()
                Text("Пар больше нет")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct InlineWidget: View {
    let entry: ScheduleEntry

    var body: some View {
        if let current = entry.current {
            Text("\(current.start)–\(current.end) \(current.subject)")
        } else if let next = entry.next {
            Text("\(next.start) \(next.subject)")
        } else {
            Text("Пар нет")
        }
    }
}

// MARK: - Строка пары

struct WidgetLessonRow: View {
    let lesson: Lesson
    var highlighted: Bool = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(lesson.start)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(highlighted ? Theme.accentLight : .white.opacity(0.5))

            Text(lesson.subject)
                .font(.system(size: 12, weight: highlighted ? .bold : .medium, design: .rounded))
                .foregroundStyle(.white.opacity(highlighted ? 1 : 0.85))
                .lineLimit(1)

            Spacer(minLength: 0)

            if !lesson.room.isEmpty {
                Text(lesson.room)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.35))
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 6)
        .background {
            if highlighted {
                RoundedRectangle(cornerRadius: 7)
                    .fill(Theme.accent.opacity(0.16))
            }
        }
    }
}
