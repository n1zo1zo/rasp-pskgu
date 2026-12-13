import Foundation

enum ScheduleLoaderError: LocalizedError {
    case badGroupCode
    case badResponse
    case emptySchedule

    var errorDescription: String? {
        switch self {
        case .badGroupCode: return "Код группы выглядит некорректно"
        case .badResponse: return "Сайт расписания ответил ошибкой"
        case .emptySchedule: return "В расписании не нашлось ни одной пары"
        }
    }
}

/// Загрузка, парсинг и кэширование расписания.
/// Один и тот же код работает и в приложении, и в виджете —
/// каждый процесс держит свой кэш.
enum ScheduleLoader {

    static let defaultCode = "102s"
    /// Группы, которые показываются при первом запуске.
    static let defaultGroups = ["102s", "101sisa", "101mtrpo"]
    static let siteHost = "https://rasp.pskgu.ru"

    /// Пользователь может ввести название так, как оно написано на сайте.
    private static let aliases: [String: String] = [
        "101-сиса": "101sisa",
        "1-01сиса": "101sisa",
        "101-мтрпо": "101mtrpo",
        "1-01мтрпо": "101mtrpo",
        "102-с": "102s",
        "1-02с": "102s"
    ]

    // MARK: - Коды групп

    /// Приводит код к виду, который понимает сайт: без пробелов, `.html` и регистра.
    static func normalized(_ code: String) -> String? {
        var cleaned = code
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        if cleaned.hasSuffix(".html") { cleaned.removeLast(5) }
        if let alias = aliases[cleaned] { return alias }
        guard !cleaned.isEmpty,
              cleaned.rangeOfCharacter(from: CharacterSet.alphanumerics.inverted) == nil else {
            return nil
        }
        return cleaned
    }

    static func url(for code: String) -> URL? {
        guard let cleaned = normalized(code) else { return nil }
        return URL(string: "\(siteHost)/k/groups/\(cleaned).html")
    }

    static func pageURL(for code: String) -> URL {
        url(for: code) ?? URL(string: "\(siteHost)/k/groups/\(defaultCode).html")!
    }

    // MARK: - Публичное API

    /// Читает кэш/снимок без сети — удобно для мгновенного старта UI.
    static func cached(code: String) -> Schedule? {
        guard let cleaned = normalized(code) else { return nil }
        if let cached = readCache(code: cleaned), !cached.lessons.isEmpty {
            return cached
        }
        return readSnapshot(code: cleaned)
    }

    /// Основной сценарий: кэш, если свежий, иначе сеть, иначе старый кэш/снимок.
    static func load(code: String, maxAge: TimeInterval = 3 * 3600) async -> Schedule {
        guard let cleaned = normalized(code) else { return .empty }

        if let cached = readCache(code: cleaned),
           !cached.lessons.isEmpty,
           Date().timeIntervalSince(cached.updatedAt) < maxAge {
            return cached
        }

        do {
            let fresh = try await fetch(code: cleaned)
            if !fresh.lessons.isEmpty {
                writeCache(fresh)
                return fresh
            }
        } catch {
            // Ниже отдадим кэш или снимок.
        }

        if let cached = readCache(code: cleaned) { return cached }
        if let snapshot = readSnapshot(code: cleaned) { return snapshot }
        return .empty
    }

    static func fetch(code: String) async throws -> Schedule {
        guard let cleaned = normalized(code), let url = url(for: cleaned) else {
            throw ScheduleLoaderError.badGroupCode
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw ScheduleLoaderError.badResponse
        }
        guard let html = String(data: data, encoding: .utf8), html.count > 2_000 else {
            throw ScheduleLoaderError.badResponse
        }

        let parsed = ScheduleParser.parse(html: html, code: cleaned)
        guard !parsed.lessons.isEmpty else { throw ScheduleLoaderError.emptySchedule }

        return Schedule(code: cleaned, title: parsed.title, updatedAt: Date(), lessons: parsed.lessons)
    }

    // MARK: - Диск

    private static var cacheDirectory: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
    }

    private static func cacheFileURL(for code: String) -> URL? {
        guard let directory = cacheDirectory, let cleaned = normalized(code) else { return nil }
        return directory.appendingPathComponent("schedule-cache-\(cleaned).json")
    }

    static func readCache(code: String) -> Schedule? {
        guard let url = cacheFileURL(for: code),
              let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(Schedule.self, from: data)
    }

    static func writeCache(_ schedule: Schedule) {
        guard let url = cacheFileURL(for: schedule.code) else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(schedule) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// Снимки расписаний, вшитые в бандл — чтобы приложение и виджет
    /// были полезны сразу после установки, без сети.
    private static func readSnapshots() -> [String: Schedule] {
        guard let url = Bundle.main.url(forResource: "ScheduleSnapshots", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([String: Schedule].self, from: data)) ?? [:]
    }

    static func readSnapshot(code: String) -> Schedule? {
        guard let cleaned = normalized(code) else { return nil }
        return readSnapshots()[cleaned]
    }

    static func readSnapshot() -> Schedule? {
        readSnapshot(code: defaultCode)
    }
}
