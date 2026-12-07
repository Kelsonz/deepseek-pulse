import Foundation

/// One locally persisted day of usage. The app keeps this record after the
/// platform's rolling 31-day API window no longer includes the day.
struct DailyModelUsage: Codable, Equatable, Identifiable {
    let model: String
    var tokens: Int64
    var cost: Double?

    var id: String { model }
}

struct DailyUsageRecord: Codable, Equatable, Identifiable {
    let dayKey: String
    var tokens: Int64
    var cost: Double
    /// Optional because history written before peak/off splits were tracked
    /// only has the daily totals. Missing values fall back to a neutral tile.
    var peakTokens: Int64?
    var offTokens: Int64?
    var peakCost: Double?
    var offCost: Double?
    var models: [DailyModelUsage]?
    var hourlyTokens: [Int64]?
    var modelHourly: [String: [Int64]]?
    var hourlyToolCalls: [Int64]?

    var id: String { dayKey }
}

/// Peak / off-peak slice of one day's hourly usage.
struct DayPeriodSplit {
    var peakTokens: Int64?
    var offTokens: Int64?
    var peakCost: Double?
    var offCost: Double?
    var models: [DailyModelUsage]?
    var hourlyTokens: [Int64]?
    var modelHourly: [String: [Int64]]?
    var hourlyToolCalls: [Int64]?
}

private struct UsageHistoryDocument: Codable {
    var version: Int = 1
    var days: [DailyUsageRecord] = []
}

/// Small JSON sidecar in Application Support. Kept separate from UserDefaults
/// so the history can grow for years without slowing preference reads.
struct UsageHistoryFile {
    let url: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        let directory = base.appendingPathComponent("DeepSeek Pulse", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        url = directory.appendingPathComponent("usage-history.json", isDirectory: false)
    }

    func load() -> [DailyUsageRecord] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        guard let document = try? JSONDecoder().decode(UsageHistoryDocument.self, from: data) else {
            return []
        }
        return Self.uniqueSorted(document.days)
    }

    func save(_ records: [DailyUsageRecord]) {
        let document = UsageHistoryDocument(version: 1, days: Self.uniqueSorted(records))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(document) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 1970,
            components.month ?? 1,
            components.day ?? 1
        )
    }

    static func date(for dayKey: String, calendar: Calendar = .current) -> Date? {
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    private static func mergeModelHourly(
        _ lhs: [String: [Int64]]?,
        _ rhs: [String: [Int64]]?
    ) -> [String: [Int64]]? {
        guard lhs != nil || rhs != nil else { return nil }
        var merged = lhs ?? [:]
        for (model, values) in (rhs ?? [:]) {
            merged[model] = mergeHourly(merged[model], values)
        }
        return merged
    }

    private static func mergeHourly(_ lhs: [Int64]?, _ rhs: [Int64]?) -> [Int64]? {
        guard lhs != nil || rhs != nil else { return nil }
        let count = max(lhs?.count ?? 0, rhs?.count ?? 0)
        return (0..<count).map { index in
            let left = (index < (lhs?.count ?? 0)) ? lhs![index] : 0
            let right = (index < (rhs?.count ?? 0)) ? rhs![index] : 0
            return max(left, right)
        }
    }

    private static func mergeModels(
        _ lhs: [DailyModelUsage]?,
        _ rhs: [DailyModelUsage]?
    ) -> [DailyModelUsage]? {
        guard lhs != nil || rhs != nil else { return nil }
        var byModel: [String: DailyModelUsage] = [:]
        for entry in (lhs ?? []) + (rhs ?? []) {
            if var existing = byModel[entry.model] {
                existing.tokens = max(existing.tokens, entry.tokens)
                existing.cost = mergeOptional(existing.cost, entry.cost)
                byModel[entry.model] = existing
            } else {
                byModel[entry.model] = entry
            }
        }
        return byModel.values.sorted {
            $0.tokens == $1.tokens ? $0.model < $1.model : $0.tokens > $1.tokens
        }
    }

    private static func mergeOptional<T: Comparable>(_ lhs: T?, _ rhs: T?) -> T? {
        switch (lhs, rhs) {
        case let (lhs?, rhs?): return max(lhs, rhs)
        case let (lhs?, nil): return lhs
        case let (nil, rhs?): return rhs
        case (nil, nil): return nil
        }
    }

    private static func uniqueSorted(_ records: [DailyUsageRecord]) -> [DailyUsageRecord] {
        var byKey: [String: DailyUsageRecord] = [:]
        for record in records where !record.dayKey.isEmpty {
            if let existing = byKey[record.dayKey] {
                // Usage never decreases. Taking the max makes a temporary API
                // zero (or a partially written day) unable to erase history.
                byKey[record.dayKey] = DailyUsageRecord(
                    dayKey: record.dayKey,
                    tokens: max(existing.tokens, record.tokens),
                    cost: max(existing.cost, record.cost),
                    peakTokens: Self.mergeOptional(existing.peakTokens, record.peakTokens),
                    offTokens: Self.mergeOptional(existing.offTokens, record.offTokens),
                    peakCost: Self.mergeOptional(existing.peakCost, record.peakCost),
                    offCost: Self.mergeOptional(existing.offCost, record.offCost),
                    models: Self.mergeModels(existing.models, record.models),
                    hourlyTokens: Self.mergeHourly(existing.hourlyTokens, record.hourlyTokens),
                    modelHourly: Self.mergeModelHourly(existing.modelHourly, record.modelHourly),
                    hourlyToolCalls: Self.mergeHourly(existing.hourlyToolCalls, record.hourlyToolCalls)
                )
            } else {
                byKey[record.dayKey] = record
            }
        }
        return byKey.values.sorted { $0.dayKey < $1.dayKey }
    }
}
