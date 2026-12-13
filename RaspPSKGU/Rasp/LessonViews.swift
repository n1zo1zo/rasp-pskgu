import SwiftUI

// MARK: - Карточка пары

struct LessonCard: View {
    enum State { case past, now, future }

    let lesson: Lesson
    let state: State

    private var isNow: Bool { state == .now }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(lesson.start)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(isNow ? Theme.accentLight : .white.opacity(0.92))
                Text(lesson.end)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.38))
                Text("\(lesson.pair) пара")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.3))
                    .padding(.top, 1)
            }
            .frame(width: 52, alignment: .trailing)

            Capsule()
                .fill(isNow ? Theme.accent : Color.white.opacity(0.14))
                .frame(width: 3)
                .frame(maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(lesson.subject)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 0)

                    if !lesson.kindShort.isEmpty {
                        Chip(text: lesson.kindShort, tint: kindColor.opacity(0.24))
                    }
                }

                HStack(spacing: 8) {
                    if !lesson.room.isEmpty {
                        Chip(text: lesson.room, icon: "mappin.and.ellipse")
                    }
                    if let subgroup = lesson.subgroup {
                        Chip(text: subgroup, tint: Theme.violet.opacity(0.3))
                    }
                }

                if !lesson.teacher.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "person.fill")
                            .font(.system(size: 9))
                        Text(lesson.teacher)
                            .font(.system(size: 12, design: .rounded))
                    }
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(
            isNow
                ? .regular.tint(Theme.accent.opacity(0.28)).interactive()
                : .regular.interactive(),
            in: .rect(cornerRadius: 24)
        )
        .overlay {
            if isNow {
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(Theme.accent.opacity(0.65), lineWidth: 1)
            }
        }
        .opacity(state == .past ? 0.55 : 1)
        .contentShape(.rect(cornerRadius: 24))
    }

    private var kindColor: Color {
        let kind = lesson.kind.lowercased()
        if kind.contains("лаб") { return Theme.violet }
        if kind.contains("пр") { return .teal }
        if kind.contains("л") { return .blue }
        return Theme.accent
    }
}

// MARK: - Детали пары

struct LessonDetailSheet: View {
    @Environment(\.dismiss) private var dismiss

    let lesson: Lesson
    let code: String

    var body: some View {
        ZStack {
            AuroraBackground()

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                        Text(dateTitle)
                    }
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))

                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel("Закрыть")
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(lesson.subject)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 8) {
                        Chip(text: "\(lesson.start) – \(lesson.end)", icon: "clock")
                        if !lesson.kindShort.isEmpty {
                            Chip(text: lesson.kindShort)
                        }
                        if let subgroup = lesson.subgroup {
                            Chip(text: subgroup, tint: Theme.violet.opacity(0.3))
                        }
                    }
                }

                GlassCard(cornerRadius: 22) {
                    VStack(spacing: 0) {
                        if !lesson.teacher.isEmpty {
                            InfoRow(title: "Преподаватель", value: lesson.teacher, icon: "person.fill")
                            Divider().opacity(0.12)
                        }
                        if !lesson.room.isEmpty {
                            InfoRow(title: "Аудитория", value: lesson.room, icon: "mappin.and.ellipse")
                            Divider().opacity(0.12)
                        }
                        InfoRow(title: "Пара", value: "\(lesson.pair)-я", icon: "list.number")
                    }
                }

                Link(destination: ScheduleLoader.pageURL(for: code)) {
                    HStack {
                        Text("Открыть на сайте")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .glassEffect(.regular.tint(Theme.accent.opacity(0.18)).interactive(), in: .rect(cornerRadius: 20))
                }
                .foregroundStyle(.white)

                Spacer(minLength: 0)
            }
            .padding(20)
        }
        .presentationDetents([.height(470)])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(34)
        .presentationBackground(.clear)
    }

    private var dateTitle: String {
        guard let date = ScheduleCalendar.date(fromISO: lesson.dateISO) else { return lesson.dateISO }
        return ScheduleCalendar.fullDate(date).capitalizedFirst
    }
}

private extension String {
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
