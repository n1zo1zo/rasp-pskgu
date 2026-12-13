import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class ScheduleStore {
    /// Расписания по коду группы.
    private(set) var schedules: [String: Schedule] = [:]
    /// Ошибки загрузки по коду группы.
    private(set) var errors: [String: String] = [:]
    /// Коды групп, которые сейчас обновляются.
    private(set) var refreshingCodes: Set<String> = []
    /// Группы в порядке показа: первая — стартовая.
    private(set) var groups: [String]
    /// Активная группа (её видно в шапке и настройках).
    private(set) var selectedCode: String

    private let groupsKey = "groupCodes"
    private let selectedKey = "groupCode"

    init() {
        let defaults = UserDefaults.standard

        var cleaned: [String] = []
        for raw in defaults.stringArray(forKey: groupsKey) ?? [] {
            if let code = ScheduleLoader.normalized(raw), !cleaned.contains(code) {
                cleaned.append(code)
            }
        }
        if cleaned.isEmpty { cleaned = ScheduleLoader.defaultGroups }

        let savedSelected = defaults.string(forKey: selectedKey) ?? cleaned[0]
        let selected = cleaned.contains(savedSelected) ? savedSelected : cleaned[0]

        groups = cleaned
        selectedCode = selected

        var loaded: [String: Schedule] = [:]
        for code in cleaned {
            if let cached = ScheduleLoader.cached(code: code) {
                loaded[code] = cached
            }
        }
        schedules = loaded

        Task { await refresh(code: selected) }
    }

    // MARK: - Доступ к данным

    func schedule(for code: String) -> Schedule {
        schedules[code] ?? .empty
    }

    func displayTitle(for code: String) -> String {
        let title = schedule(for: code).title
        return title.isEmpty ? code.uppercased() : title
    }

    func error(for code: String) -> String? {
        errors[code]
    }

    func isLoading(_ code: String) -> Bool {
        refreshingCodes.contains(code)
    }

    var activeSchedule: Schedule { schedule(for: selectedCode) }

    var hasData: Bool { !activeSchedule.lessons.isEmpty }

    // MARK: - Выбор и обновление

    func select(_ code: String) {
        guard groups.contains(code) else { return }
        selectedCode = code
        UserDefaults.standard.set(code, forKey: selectedKey)
    }

    func refresh(force: Bool = false) async {
        await refresh(code: selectedCode, force: force)
    }

    func refresh(code: String, force: Bool = false) async {
        guard groups.contains(code), !refreshingCodes.contains(code) else { return }

        refreshingCodes.insert(code)
        defer { refreshingCodes.remove(code) }

        do {
            let result: Schedule
            if force {
                result = try await ScheduleLoader.fetch(code: code)
                ScheduleLoader.writeCache(result)
            } else {
                result = await ScheduleLoader.load(code: code)
            }

            guard groups.contains(code) else { return }

            if result.lessons.isEmpty {
                errors[code] = "Расписание пустое — проверь код группы"
            } else {
                schedules[code] = result
                errors[code] = nil
                WidgetCenter.shared.reloadAllTimelines()
            }
        } catch {
            errors[code] = error.localizedDescription
        }
    }

    // MARK: - Список групп

    /// Добавляет группу (если её ещё нет) и делает активной.
    @discardableResult
    func addGroup(_ raw: String) async -> Bool {
        guard let code = ScheduleLoader.normalized(raw) else { return false }

        if !groups.contains(code) {
            groups.append(code)
            persistGroups()
            if let cached = ScheduleLoader.cached(code: code) {
                schedules[code] = cached
            }
        }

        select(code)
        await refresh(code: code, force: true)
        return errors[code] == nil
    }

    /// Удаляет группу из списка. Последнюю удалить нельзя.
    @discardableResult
    func removeGroup(_ code: String) -> Bool {
        guard groups.count > 1,
              let index = groups.firstIndex(of: code) else { return false }

        let wasSelected = selectedCode == code
        groups.remove(at: index)
        schedules[code] = nil
        errors[code] = nil
        persistGroups()

        if wasSelected, let first = groups.first {
            selectedCode = first
            UserDefaults.standard.set(first, forKey: selectedKey)
            if schedule(for: first).isEmpty {
                Task { await refresh(code: first) }
            }
        }
        return true
    }

    private func persistGroups() {
        UserDefaults.standard.set(groups, forKey: groupsKey)
    }
}
