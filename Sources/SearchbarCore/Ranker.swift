import Foundation

public enum Matcher {
    public static func score(_ candidate: String, query: String) -> Double? {
        let c = candidate.lowercased()
        let q = query.lowercased().trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return nil }
        let lengthPenalty = Double(c.count) * 0.01
        if c.hasPrefix(q) { return 100 - lengthPenalty }
        let words = c.split(whereSeparator: { " -_.".contains($0) }).map(String.init)
        if words.contains(where: { $0.hasPrefix(q) }) { return 80 - lengthPenalty }
        let initials = String(words.compactMap(\.first))
        if q.count > 1, initials.hasPrefix(q) { return 70 }
        if c.contains(q) { return 60 - lengthPenalty }
        return fuzzy(c, q)
    }

    private static func fuzzy(_ c: String, _ q: String) -> Double? {
        var gaps = 0
        var index = c.startIndex
        var started = false
        for ch in q {
            var found = false
            while index < c.endIndex {
                let current = c[index]
                index = c.index(after: index)
                if current == ch {
                    found = true
                    started = true
                    break
                }
                if started { gaps += 1 }
            }
            if !found { return nil }
        }
        return max(1, 40 - Double(gaps))
    }
}

public enum Ranker {
    public static let maxRecents = 20

    public static func rank(_ apps: [AppEntry], query: String, recents: [String], limit: Int = 8) -> [AppEntry] {
        let scored = apps.compactMap { app -> (AppEntry, Double)? in
            let best = [Matcher.score(app.name, query: query), Matcher.score(app.fileName, query: query)]
                .compactMap { $0 }
                .max()
            guard let best else { return nil }
            let boost = recents.firstIndex(of: app.url.path).map { Double(maxRecents - $0) } ?? 0
            return (app, best + boost)
        }
        return scored
            .sorted {
                $0.1 != $1.1
                    ? $0.1 > $1.1
                    : $0.0.name.localizedCaseInsensitiveCompare($1.0.name) == .orderedAscending
            }
            .prefix(limit)
            .map(\.0)
    }

    public static func recording(_ path: String, in recents: [String]) -> [String] {
        Array(([path] + recents.filter { $0 != path }).prefix(maxRecents))
    }
}
