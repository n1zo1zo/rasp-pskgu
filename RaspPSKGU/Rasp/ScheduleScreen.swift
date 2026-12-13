import Combine
import SwiftUI

extension Notification.Name {
    static let jumpToToday = Notification.Name("rasp.jumpToToday")
}

// MARK: - Экран расписания с группами

struct ScheduleScreen: View {
    @Environment(ScheduleStore.self) private var store

    @State private var selection: String
    @Namespace private var groupNamespace

    init(initialCode: String = ScheduleLoader.defaultCode) {
        _selection = State(initialValue: initialCode)
    }

    private var activeCode: String {
        store.groups.contains(selection) ? selection : store.selectedCode
    }

    private var activeSchedule: Schedule { store.schedule(for: activeCode) }

    var body: some View {
        ZStack {
            AuroraBackground()

            VStack(alignment: .leading, spacing: 12) {
                header
                groupSwitcher

                TabView(selection: $selection) {
                    ForEach(store.groups, id: \.self) { code in
                        GroupSchedulePage(code: code)
                            .tag(code)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            .padding(.top, 8)
        }
        .onChange(of: selection) { _, newValue in
            store.select(newValue)
        }
        .onChange(of: store.selectedCode) { _, newValue in
            guard selection != newValue else { return }
            withAnimation(.snappy(duration: 0.25)) { selection = newValue }
        }
        .onChange(of: store.groups) { _, newValue in
            if !newValue.contains(selection) {
                selection = store.selectedCode
            }
        }
    }

    // MARK: - Шапка

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Расписание")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                HStack(spacing: 5) {
                    Text(activeSchedule.displayTitle.isEmpty ? activeCode.uppercased() : activeSchedule.displayTitle)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.accentLight)
                    Text("· Колледж ПсковГУ")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }

            Spacer(minLength: 0)

            Button {
                Task { await store.refresh(code: activeCode, force: true) }
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 44, height: 44)
                    .rotationEffect(.degrees(store.isLoading(activeCode) ? 360 : 0))
                    .animation(
                        store.isLoading(activeCode)
                            ? .linear(duration: 0.9).repeatForever(autoreverses: false)
                            : .default,
                        value: store.isLoading(activeCode)
                    )
            }
            .buttonStyle(.glass)
            .accessibilityLabel("Обновить расписание")
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Переключатель групп

    private var groupSwitcher: some View {
        ScrollView(.horizontal) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(store.groups, id: \.self) { code in
                        let isSelected = code == activeCode

                        Button {
                            guard selection != code else { return }
                            withAnimation(.snappy(duration: 0.25)) { selection = code }
                        } label: {
                            HStack(spacing: 6) {
                                if isSelected {
                                    Circle()
                                        .fill(Theme.accentLight)
                                        .frame(width: 5, height: 5)
                                }
                                Text(store.displayTitle(for: code))
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(isSelected ? .white : .white.opacity(0.55))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(
                            isSelected
                                ? .regular.tint(Theme.accent.opacity(0.55)).interactive()
                                : .regular.interactive(),
                            in: .capsule
                        )
                        .glassEffectID(code, in: groupNamespace)
                        .accessibilityLabel("Группа \(store.displayTitle(for: code))")
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, 16, for: .scrollContent)
    }
}

// MARK: - Страница одной группы

private struct GroupSchedulePage: View {
    @Environment(ScheduleStore.self) private var store

    let code: String

    @State private var selectedISO: String
    @State private var weekStart: Date
    @State private var detail: Lesson?
    @Namespace private var chipNamespace

    init(code: String) {
        self.code = code
        let today = Date()
        let weekday = ScheduleCalendar.calendar.component(.weekday, from: today)
        let anchor = weekday == 1 ? ScheduleCalendar.addingDays(1, to: today) : today
        _selectedISO = State(initialValue: ScheduleCalendar.iso(from: anchor))
        _weekStart = State(initialValue: ScheduleCalendar.startOfWeek(anchor))
    }

    private var schedule: Schedule { store.schedule(for: code) }
    private var todayISO: String { ScheduleCalendar.iso(from: Date()) }
    private var days: [Date] { ScheduleCalendar.weekDays(weekStart) }
    private var selectedDate: Date { ScheduleCalendar.date(fromISO: selectedISO) ?? Date() }
    private var day: ScheduleDay? { schedule.day(for: selectedDate) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                weekStrip
                if let banner = upcoming {
                    upcomingBanner(banner.title, lesson: banner.lesson)
                }
                if let error = store.error(for: code) {
                    errorCard(error)
                }
                lessonList
                footer
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .refreshable { await store.refresh(code: code, force: true) }
        .sheet(item: $detail) { lesson in
            LessonDetailSheet(lesson: lesson, code: code)
        }
        .onReceive(NotificationCenter.default.publisher(for: .jumpToToday)) { _ in
            jumpToToday()
        }
        .task(id: code) {
            await store.refresh(code: code)
        }
    }

    // MARK: - Неделя

    private var weekStrip: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Text(periodTitle)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.6))

                Spacer()

                if weekStart != ScheduleCalendar.startOfWeek(Date()) {
                    Button("Сегодня") { jumpToToday() }
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .buttonStyle(.glass)
                        .controlSize(.small)
                }

                HStack(spacing: 2) {
                    Button { shiftWeek(-1) } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .bold))
                            .frame(width: 30, height: 30)
                    }
                    .disabled(!canShift(-1))

                    Button { shiftWeek(1) } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                            .frame(width: 30, height: 30)
                    }
                    .disabled(!canShift(1))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white.opacity(0.8))
            }
            .padding(.horizontal, 4)

            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(days, id: \.self) { date in
                        let iso = ScheduleCalendar.iso(from: date)
                        dayChip(date, iso: iso, selected: iso == selectedISO)
                            .glassEffect(
                                iso == selectedISO
                                    ? .regular.tint(Theme.accent.opacity(0.55)).interactive()
                                    : .regular.interactive(),
                                in: .rect(cornerRadius: 18)
                            )
                            .glassEffectID(iso, in: chipNamespace)
                            .onTapGesture {
                                withAnimation(.snappy(duration: 0.22)) { selectedISO = iso }
                            }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func dayChip(_ date: Date, iso: String, selected: Bool) -> some View {
        let lessons = schedule.lessons.filter { $0.dateISO == iso }.count
        let isToday = iso == todayISO

        return VStack(spacing: 3) {
            Text(ScheduleCalendar.shortWeekday(date))
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(selected ? .white.opacity(0.85) : .white.opacity(0.4))

            Text(ScheduleCalendar.dayNumber(date))
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(selected ? .white : .white.opacity(0.75))

            Circle()
                .fill(isToday ? Theme.accentLight : .white.opacity(0.75))
                .frame(width: 4, height: 4)
                .opacity(lessons > 0 ? 1 : 0.18)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 62)
        .contentShape(.rect(cornerRadius: 18))
        .overlay(alignment: .top) {
            if isToday {
                Circle()
                    .fill(Theme.accentLight)
                    .frame(width: 4, height: 4)
                    .offset(y: 4)
                    .opacity(selected ? 0 : 0.9)
            }
        }
    }

    // MARK: - Ближайшая пара

    private var upcoming: (title: String, lesson: Lesson)? {
        guard selectedISO == todayISO, let day, !day.isEmpty else { return nil }
        let now = ScheduleCalendar.minutesSinceMidnight(Date())

        if let current = day.lessons.first(where: { now >= $0.startMinutes && now <= $0.endMinutes }) {
            return ("Сейчас идёт", current)
        }
        if let next = day.lessons.first(where: { $0.startMinutes > now }) {
            return ("Следующая пара", next)
        }
        return nil
    }

    private func upcomingBanner(_ title: String, lesson: Lesson) -> some View {
        GlassCard(tint: Theme.accent.opacity(0.22)) {
            HStack(spacing: 13) {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.35))
                        .frame(width: 38, height: 38)
                    Image(systemName: "sparkles")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.accentLight)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(Theme.accentLight)
                    Text(lesson.subject)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                    Text([lesson.room, lesson.teacher].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.system(size: 12, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                VStack(alignment: .trailing, spacing: 1) {
                    Text(lesson.start)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    Text(lesson.end)
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
        }
        .onTapGesture { detail = lesson }
    }

    // MARK: - Список пар

    @ViewBuilder
    private var lessonList: some View {
        if let day, !day.isEmpty {
            HStack(alignment: .firstTextBaseline) {
                Text(dayTitle)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(day.lessons.count) \(pairsWord(day.lessons.count))")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .padding(.top, 4)

            ForEach(day.lessons) { lesson in
                LessonCard(lesson: lesson, state: lessonState(lesson))
                    .onTapGesture { detail = lesson }
            }
        } else if store.isLoading(code) || schedule.isEmpty {
            loadingOrEmptyCard
        } else {
            restCard
        }
    }

    private var loadingOrEmptyCard: some View {
        GlassCard {
            HStack(spacing: 12) {
                ProgressView()
                    .tint(Theme.accentLight)
                Text(store.isLoading(code) ? "Загружаю расписание…" : "Расписание пока не загружено")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer(minLength: 0)
            }
        }
    }

    private var restCard: some View {
        GlassCard {
            VStack(spacing: 10) {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Theme.accentLight.opacity(0.9))
                Text("Пар нет")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                Text(dayTitle)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(.white.opacity(0.45))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
    }

    private func errorCard(_ message: String) -> some View {
        GlassCard(tint: Color.red.opacity(0.16)) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text(message)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer(minLength: 0)
                Button("Повторить") {
                    Task { await store.refresh(code: code, force: true) }
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .buttonStyle(.glass)
                .controlSize(.small)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            if !schedule.lessons.isEmpty {
                Text("Обновлено \(relativeUpdate)")
                    .font(.system(size: 11, design: .rounded))
                    .foregroundStyle(.white.opacity(0.3))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }

    // MARK: - Вычисления

    private var dayTitle: String {
        if selectedISO == todayISO { return "Сегодня, \(ScheduleCalendar.fullDate(selectedDate))" }
        if ScheduleCalendar.iso(from: ScheduleCalendar.addingDays(1, to: Date())) == selectedISO {
            return "Завтра, \(ScheduleCalendar.fullDate(selectedDate))"
        }
        return ScheduleCalendar.fullDate(selectedDate)
    }

    private var periodTitle: String {
        guard let first = days.first, let last = days.last else { return "" }
        let firstMonth = ScheduleCalendar.monthTitle(first)
        let lastMonth = ScheduleCalendar.monthTitle(last)
        let firstDay = ScheduleCalendar.dayNumber(first)
        let lastDay = ScheduleCalendar.dayNumber(last)

        if firstMonth == lastMonth {
            return "\(firstDay) – \(lastDay) \(firstMonth)"
        }
        return "\(firstDay) \(firstMonth) – \(lastDay) \(lastMonth)"
    }

    private var relativeUpdate: String {
        let date = schedule.updatedAt
        guard date > .distantPast else { return "давно" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    private func lessonState(_ lesson: Lesson) -> LessonCard.State {
        guard selectedISO == todayISO else {
            let isPast = (ScheduleCalendar.date(fromISO: selectedISO) ?? Date()) < ScheduleCalendar.startOfDay(Date())
            return isPast ? .past : .future
        }
        let now = ScheduleCalendar.minutesSinceMidnight(Date())
        if now > lesson.endMinutes { return .past }
        if now >= lesson.startMinutes { return .now }
        return .future
    }

    private func pairsWord(_ count: Int) -> String {
        let mod10 = count % 10
        let mod100 = count % 100
        if mod10 == 1 && mod100 != 11 { return "пара" }
        if (2...4).contains(mod10) && !(12...14).contains(mod100) { return "пары" }
        return "пар"
    }

    // MARK: - Навигация

    private func shiftWeek(_ delta: Int) {
        let newStart = ScheduleCalendar.addingDays(delta * 7, to: weekStart)
        withAnimation(.snappy(duration: 0.28)) {
            weekStart = newStart
            selectedISO = ScheduleCalendar.iso(from: ScheduleCalendar.weekDays(newStart).first ?? newStart)
        }
    }

    private func canShift(_ delta: Int) -> Bool {
        guard let first = schedule.days.first?.date,
              let last = schedule.days.last?.date else { return true }
        let newStart = ScheduleCalendar.addingDays(delta * 7, to: weekStart)
        return newStart >= ScheduleCalendar.startOfWeek(first)
            && newStart <= ScheduleCalendar.startOfWeek(last)
    }

    private func jumpToToday() {
        let today = Date()
        let weekday = ScheduleCalendar.calendar.component(.weekday, from: today)
        let anchor = weekday == 1 ? ScheduleCalendar.addingDays(1, to: today) : today

        withAnimation(.snappy(duration: 0.28)) {
            weekStart = ScheduleCalendar.startOfWeek(anchor)
            selectedISO = ScheduleCalendar.iso(from: anchor)
        }
    }
}
