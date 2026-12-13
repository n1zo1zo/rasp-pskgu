import SwiftUI

@main
struct RaspApp: App {
    @State private var store = ScheduleStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}

private enum AppTab: String, CaseIterable, Identifiable {
    case schedule
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .schedule: return "Расписание"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .schedule: return "calendar"
        case .settings: return "slider.horizontal.3"
        }
    }
}

struct RootView: View {
    @Environment(ScheduleStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    @State private var tab: AppTab = .schedule
    @Namespace private var tabNamespace

    var body: some View {
        ZStack {
            ScheduleScreen(initialCode: store.selectedCode)
                .opacity(tab == .schedule ? 1 : 0)
                .allowsHitTesting(tab == .schedule)
                .accessibilityHidden(tab != .schedule)

            SettingsScreen()
                .opacity(tab == .settings ? 1 : 0)
                .allowsHitTesting(tab == .settings)
                .accessibilityHidden(tab != .settings)
        }
        .background(Color.black.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            bottomBar
                .padding(.bottom, 4)
        }
        .onOpenURL { _ in
            jumpToToday()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await store.refresh() }
        }
    }

    // MARK: - Стеклянная панель вкладок

    private var bottomBar: some View {
        HStack(spacing: 10) {
            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 4) {
                    ForEach(AppTab.allCases) { item in
                        tabButton(item)
                    }
                }
                .padding(5)
                .glassEffect(
                    .regular.tint(Color.white.opacity(0.03)).interactive(),
                    in: .capsule
                )
            }

            Button {
                jumpToToday()
            } label: {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 54, height: 54)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Перейти к сегодняшнему дню")
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private func tabButton(_ item: AppTab) -> some View {
        let isSelected = tab == item

        return Button {
            guard tab != item else { return }
            withAnimation(.snappy(duration: 0.22)) { tab = item }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: item.icon)
                    .font(.system(size: 17, weight: .semibold))
                Text(item.title)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? Theme.accentLight : .white.opacity(0.6))
            .frame(width: 82, height: 48)
            .background {
                if isSelected {
                    Capsule()
                        .fill(Theme.accent.opacity(0.22))
                        .overlay {
                            Capsule()
                                .strokeBorder(Theme.accentLight.opacity(0.3), lineWidth: 0.5)
                        }
                        .matchedGeometryEffect(id: "tabSelection", in: tabNamespace)
                }
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : AccessibilityTraits())
    }

    private func jumpToToday() {
        withAnimation(.snappy(duration: 0.22)) { tab = .schedule }
        NotificationCenter.default.post(name: .jumpToToday, object: nil)
    }
}
