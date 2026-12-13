import Foundation

struct ParsedSchedule {
    let title: String
    let lessons: [Lesson]
}

/// Разбирает HTML-страницу расписания ПсковГУ.
/// Структура страницы: недели -> строки дней -> ячейки пар -> блоки `lesscount1/lesscount2`.
enum ScheduleParser {

    static func parse(html: String, code: String) -> ParsedSchedule {
        let title = parseTitle(html) ?? code.uppercased()
        var lessons: [Lesson] = []

        for row in matches("<tr([^>]*schedule-day-row[^>]*)>(.*?)</tr>", in: html) {
            guard row.count >= 3,
                  let attrs = row[1],
                  let body = row[2],
                  let iso = attribute("data-schedule-date-iso", in: attrs),
                  iso.count == 10 else { continue }

            for cell in matches("<td([^>]*class=\"[^\"]*lesson[^\"]*\"[^>]*)>(.*?)</td>", in: body) {
                guard cell.count >= 3,
                      let cellAttrs = cell[1],
                      let cellBody = cell[2],
                      let pairText = attribute("data-pair-index", in: cellAttrs),
                      let pair = Int(pairText) else { continue }

                let start = attribute("data-start", in: cellAttrs) ?? ""
                let end = attribute("data-end", in: cellAttrs) ?? ""

                for block in lessonBlocks(cellBody) {
                    guard let subject = firstGroup("<div class=\"lessonsubject\">(.*?)</div>", in: block).map(plain),
                          !subject.isEmpty else { continue }

                    let subgroup = firstGroup("<h3 class=\"subgroup\">(.*?)</h3>", in: block).map(plain)
                    let kind = firstGroup("<h3 class=\"lessontype\">(.*?)</h3>", in: block).map(plain) ?? ""
                    let teacher = parseTeacher(block)
                    let room = firstGroup("<div class=\"lessonaud[^\"]*\">(.*?)</div>", in: block).map(plain) ?? ""

                    lessons.append(
                        Lesson(
                            dateISO: iso,
                            pair: pair,
                            start: start,
                            end: end,
                            subgroup: (subgroup?.isEmpty == false) ? subgroup : nil,
                            kind: kind,
                            subject: subject,
                            teacher: teacher,
                            room: room
                        )
                    )
                }
            }
        }

        lessons.sort {
            if $0.dateISO != $1.dateISO { return $0.dateISO < $1.dateISO }
            if $0.pair != $1.pair { return $0.pair < $1.pair }
            return ($0.subgroup ?? "") < ($1.subgroup ?? "")
        }

        return ParsedSchedule(title: title, lessons: lessons)
    }

    // MARK: - Поля пары

    private static func parseTeacher(_ block: String) -> String {
        let parts = matches("<span class=\"teacher-name-part\">(.*?)</span>", in: block)
            .compactMap { $0.count > 1 ? $0[1] : nil }
            .map { plain($0) }
            .filter { !$0.isEmpty }

        if !parts.isEmpty { return parts.joined(separator: " ") }

        return firstGroup("<div class=\"lessonprep\">(.*?)</div>", in: block).map(plain) ?? ""
    }

    private static func parseTitle(_ html: String) -> String? {
        if let value = firstGroup("<div class=\"numberweek\"><h3>[^<]*</h3></div>\\s*<h3>(.*?)</h3>", in: html).map(plain),
           !value.isEmpty {
            return value
        }
        if let value = firstGroup("<title>(.*?)</title>", in: html) {
            let name = plain(value).components(separatedBy: " — ").first ?? ""
            return name.isEmpty ? nil : name
        }
        return nil
    }

    /// Ячейка может содержать несколько блоков (подгруппы). Блоки идут подряд,
    /// поэтому режем по началам `<div class="lesscountN">`.
    private static func lessonBlocks(_ cell: String) -> [String] {
        guard cell.contains("lesscount") else { return [] }
        let ns = cell as NSString
        let starts = regexMatches("<div class=\"lesscount\\d+\">", in: cell)
        guard !starts.isEmpty else { return [] }

        return starts.enumerated().map { index, range in
            let end = index + 1 < starts.count ? starts[index + 1].location : ns.length
            let length = max(0, end - range.location)
            return ns.substring(with: NSRange(location: range.location, length: length))
        }
    }

    // MARK: - HTML-утилиты

    private static func regexMatches(_ pattern: String, in text: String) -> [NSRange] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return []
        }
        let ns = text as NSString
        return regex.matches(in: text, options: [], range: NSRange(location: 0, length: ns.length)).map { $0.range }
    }

    /// Возвращает группы всех совпадений: [0] — всё совпадение, [1...] — группы.
    private static func matches(_ pattern: String, in text: String) -> [[String?]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return []
        }
        let ns = text as NSString
        let found = regex.matches(in: text, options: [], range: NSRange(location: 0, length: ns.length))
        return found.map { match in
            (0..<match.numberOfRanges).map { index -> String? in
                let range = match.range(at: index)
                guard range.location != NSNotFound else { return nil }
                return ns.substring(with: range)
            }
        }
    }

    private static func firstGroup(_ pattern: String, in text: String) -> String? {
        guard let match = matches(pattern, in: text).first, match.count > 1 else { return nil }
        return match[1]
    }

    private static func attribute(_ name: String, in attrs: String) -> String? {
        firstGroup("\(name)\\s*=\\s*\"([^\"]*)\"", in: attrs)
    }

    static func plain(_ html: String) -> String {
        var text = html.replacingOccurrences(of: "<br\\s*/?>", with: " ", options: [.regularExpression, .caseInsensitive])
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        text = decodeEntities(text)
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeEntities(_ text: String) -> String {
        var result = text
        let named: [String: String] = [
            "&nbsp;": " ", "&amp;": "&", "&quot;": "\"", "&apos;": "'",
            "&#39;": "'", "&lt;": "<", "&gt;": ">", "&laquo;": "«",
            "&raquo;": "»", "&mdash;": "—", "&ndash;": "–", "&hellip;": "…"
        ]
        for (key, value) in named {
            result = result.replacingOccurrences(of: key, with: value)
        }

        guard result.contains("&#") else { return result }
        guard let regex = try? NSRegularExpression(pattern: "&#(x?[0-9a-fA-F]+);") else { return result }
        let ns = result as NSString
        let found = regex.matches(in: result, options: [], range: NSRange(location: 0, length: ns.length))
        for match in found.reversed() {
            guard match.numberOfRanges > 1 else { continue }
            let raw = ns.substring(with: match.range(at: 1))
            let value: UInt32?
            if raw.lowercased().hasPrefix("x") {
                value = UInt32(raw.dropFirst(), radix: 16)
            } else {
                value = UInt32(raw)
            }
            guard let scalarValue = value, let scalar = UnicodeScalar(scalarValue) else { continue }
            let full = ns.substring(with: match.range)
            result = result.replacingOccurrences(of: full, with: String(Character(scalar)))
        }
        return result
    }
}
