import SwiftUI

struct SettingsScreen: View {
    @Environment(ScheduleStore.self) private var store

    @State private var draftCode = ""
    @State private var savedAt: Date?
    @State private var addError: String?
    @State private var isAdding = false

    private var activeSchedule: Schedule { store.activeSchedule }

    var body: some View {
        ZStack {
            AuroraBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    groupsCard
                    statusCard
                    widgetCard
                    aboutCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
            .refreshable { await store.refresh(force: true) }
        }
    }

    // MARK: - Шапка

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Настройки")
                .font(.system(size: 32, weight: .bold, design: .rounded))
            Text("Группы и обновление расписания")
                .font(.system(size: 13, design: .rounded))
                .foregroundStyle(.white.opacity(0.45))
        }
    }

    // MARK: - Группы

    private var groupsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Группы")

            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(spacing: 0) {
                        ForEach(store.groups, id: \.self) { code in
                            groupRow(code)

                            if code != store.groups.last {
                                Divider().opacity(0.1)
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        TextField("Код группы, напр. 101sisa", text: $draftCode)
                            .textFieldStyle(.plain)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .onSubmit { addGroup() }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
                            .overlay {
                                RoundedRectangle(cornerRadius: 14)
                                    .strokeBorder(.white.opacity(0.08), lineWidth: 1)
                            }

                        Button {
                            addGroup()
                        } label: {
                            if isAdding {
                                ProgressView()
                                    .tint(.white)
                                    .frame(width: 44, height: 44)
                            } else {
                                Image(systemName: "plus")
                                    .font(.system(size: 15, weight: .bold))
                                    .frame(width: 44, height: 44)
                            }
                        }
                        .buttonStyle(.glassProminent)
                        .tint(Theme.accent)
                        .disabled(isAdding || draftCode.trimmingCharacters(in: .whitespaces).isEmpty)
                        .accessibilityLabel("Добавить группу")
                    }

                    if let addError {
                        Text(addError)
                            .font(.system(size: 11, design: .rounded))
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    } else if let savedAt {
                        Label("Группа добавлена", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(Theme.accentLight)
                            .id(savedAt)
                    } else {
                        Text("Код видно в адресе страницы: rasp.pskgu.ru/k/groups/101sisa.html")
                            .font(.system(size: 11, design: .rounded))
                            .foregroundStyle(.white.opacity(0.35))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func groupRow(_ code: String) -> some View {
        let isSelected = code == store.selectedCode

        return HStack(spacing: 12) {
            Button {
                store.select(code)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(isSelected ? Theme.accent.opacity(0.3) : .white.opacity(0.06))
                            .frame(width: 34, height: 34)
                        Image(systemName: isSelected ? "checkmark" : "graduationcap.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(isSelected ? Theme.accentLight : .white.opacity(0.45))
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text(store.displayTitle(for: code))
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(code)
                            .font(.system(size: 11, design: .rounded))
                            .foregroundStyle(.white.opacity(0.35))
                    }

                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    _ = store.removeGroup(code)
                }
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 17))
            }
            .buttonStyle(.plain)
            .foregroundStyle(store.groups.count > 1 ? .white.opacity(0.25) : .white.opacity(0.08))
            .disabled(store.groups.count == 1)
            .accessibilityLabel("Удалить группу \(store.displayTitle(for: code))")
        }
        .padding(.vertical, 9)
    }

    // MARK: - Состояние данных

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Данные")

            GlassCard(cornerRadius: 24) {
                VStack(spacing: 0) {
                    InfoRow(title: "Пар в базе", value: "\(activeSchedule.lessons.count)", icon: "list.bullet")
                    Divider().opacity(0.1)
                    InfoRow(title: "Учебных дней", value: "\(activeSchedule.days.count)", icon: "calendar")
                    Divider().opacity(0.1)
                    InfoRow(title: "Обновлено", value: updatedText, icon: "clock.arrow.circlepath")
                    Divider().opacity(0.1)
                    HStack(spacing: 12) {
                        Image(systemName: "network")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.accentLight)
                            .frame(width: 22)
                        Link("rasp.pskgu.ru", destination: ScheduleLoader.pageURL(for: store.selectedCode))
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                    .padding(.vertical, 9)
                }
            }
        }
    }

    // MARK: - Виджет

    private var widgetCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Виджет")

            GlassCard(tint: Theme.violet.opacity(0.18)) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: "square.grid.2x2.fill")
                            .foregroundStyle(Theme.accentLight)
                        Text("Расписание на рабочем экране")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                    }

                    Text("Нажми и удерживай рабочий экран → «Добавить виджет» → найди «Расписание». Доступны размеры S, M, L и виджет экрана блокировки.")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Виджет показывает группу 1-02С.")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.white.opacity(0.35))
                }
            }
        }
    }

    // MARK: - О приложении

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Приложение")

            GlassCard(cornerRadius: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    InfoRow(title: "Версия", value: "1.1 (2)", icon: "info.circle")
                    Divider().opacity(0.1)
                    Text("Неофициальный клиент расписания колледжа ПсковГУ. Данные берутся с открытой страницы расписания и кэшируются на устройстве.")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundStyle(.white.opacity(0.4))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 4)
                }
            }
        }
    }

    // MARK: - Действия

    private var updatedText: String {
        let date = activeSchedule.updatedAt
        guard date > .distantPast else { return "—" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    private func addGroup() {
        let raw = draftCode
        guard !raw.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        guard let code = ScheduleLoader.normalized(raw) else {
            addError = "Код группы — латиницей, как в адресе сайта."
            return
        }

        addError = nil
        savedAt = nil
        isAdding = true

        Task {
            let success = await store.addGroup(code)
            isAdding = false
            if success {
                draftCode = ""
                withAnimation(.snappy) { savedAt = Date() }
            } else {
                addError = store.error(for: code) ?? "Не удалось загрузить расписание."
            }
        }
    }
}
