import AppKit
import Combine
import Foundation

enum TokenChartPeriod: String, CaseIterable, Identifiable {
    case today
    case last7
    case last30
    case thisMonth
    case lastMonth

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return L("今日")
        case .last7: return L("近 7 天")
        case .last30: return L("近 30 天")
        case .thisMonth: return L("本月")
        case .lastMonth: return L("上月")
        }
    }

    var shortTitle: String {
        switch self {
        case .today: return L("今日")
        case .last7: return L("7 天")
        case .last30: return L("30 天")
        case .thisMonth: return L10n.language == .english ? "This M" : "本月"
        case .lastMonth: return L10n.language == .english ? "Last M" : "上月"
        }
    }

    /// Full label used in the compact widget and table.
    var compactTitle: String {
        switch self {
        case .today: return L("今日")
        case .last7: return L("近 7 天")
        case .last30: return L("近 30 天")
        case .thisMonth: return L("本月")
        case .lastMonth: return L("上月")
        }
    }
}

@MainActor
final class PulseStore: ObservableObject {
    @Published private(set) var snapshot: PulseSnapshot?
    @Published private(set) var isLoading = false
    @Published private(set) var error: PulseError?
    @Published private(set) var lastAttempt: Date?
    @Published private(set) var credentialAvailable = false
    @Published private(set) var clockNow = Date()

    @Published var showSettings = false
    /// Tracks whether the detail panel is currently on screen. The SwiftUI
    /// view is kept alive when the panel is ordered out, so transient UI state
    /// (e.g. the day popover) needs an explicit reset signal.
    @Published var isDetailVisible = false
    @Published var language: AppLanguage = .chinese {
        didSet {
            guard oldValue != language else { return }
            L10n.language = language
            UserDefaults.standard.set(language.rawValue, forKey: Self.languageDefaultsKey)
            onLanguageChange?(language)
        }
    }
    @Published var appearance: AppearanceMode = .system {
        didSet {
            guard oldValue != appearance else { return }
            UserDefaults.standard.set(appearance.rawValue, forKey: Self.appearanceDefaultsKey)
            onAppearanceChange?(appearance)
        }
    }

    @Published var tokenChartPeriod: TokenChartPeriod = .last30 {
        didSet {
            guard oldValue != tokenChartPeriod else { return }
            UserDefaults.standard.set(tokenChartPeriod.rawValue, forKey: Self.tokenChartDefaultsKey)
        }
    }

    @Published var compactExpanded = false {
        didSet {
            guard oldValue != compactExpanded else { return }
            UserDefaults.standard.set(compactExpanded, forKey: Self.compactExpandedDefaultsKey)
        }
    }

    @Published var usageBaselineCost: Double = 10 {
        didSet {
            guard oldValue != usageBaselineCost else { return }
            UserDefaults.standard.set(usageBaselineCost, forKey: Self.usageBaselineDefaultsKey)
        }
    }

    @Published private(set) var usageHistory: [DailyUsageRecord] = []

    @Published var refreshSeconds: Int = 120 {
        didSet {
            guard oldValue != refreshSeconds else { return }
            UserDefaults.standard.set(refreshSeconds, forKey: Self.refreshDefaultsKey)
            scheduleTimer()
        }
    }

    var onAppearanceChange: ((AppearanceMode) -> Void)?
    var onLanguageChange: ((AppLanguage) -> Void)?
    var onCloseDetail: (() -> Void)?

    private static let refreshDefaultsKey = "deepseekPulse.refreshSeconds"
    private static let appearanceDefaultsKey = "deepseekPulse.appearance"
    private static let languageDefaultsKey = "deepseekPulse.language"
    private static let tokenChartDefaultsKey = "deepseekPulse.tokenChartPeriod"
    private static let compactExpandedDefaultsKey = "deepseekPulse.compactExpanded"
    private static let usageBaselineDefaultsKey = "deepseekPulse.usageBaselineCost"
    let pointer = PointerTracker()
    private let api = PlatformAPI()
    private let usageHistoryFile = UsageHistoryFile()
    private var isBackfillingSplits = false
    private var splitBackfillAttemptedAt: Date?
    private var timer: Timer?
    private var secondTimer: Timer?
    private var clockInterval: TimeInterval = 5
    private var collapseWork: DispatchWorkItem?
    private var hasStarted = false
    private var wakeObserver: NSObjectProtocol?
    private var activity: NSObjectProtocol?

    init() {
        let stored = UserDefaults.standard.integer(forKey: Self.refreshDefaultsKey)
        if [30, 120, 300].contains(stored) {
            refreshSeconds = stored
        }
        if let raw = UserDefaults.standard.string(forKey: Self.languageDefaultsKey),
           let storedLanguage = AppLanguage(rawValue: raw) {
            language = storedLanguage
        }
        L10n.language = language
        if let raw = UserDefaults.standard.string(forKey: Self.appearanceDefaultsKey),
           let storedAppearance = AppearanceMode(rawValue: raw) {
            appearance = storedAppearance
        }
        if let raw = UserDefaults.standard.string(forKey: Self.tokenChartDefaultsKey),
           let storedPeriod = TokenChartPeriod(rawValue: raw) {
            tokenChartPeriod = storedPeriod
        }
        if UserDefaults.standard.object(forKey: Self.compactExpandedDefaultsKey) != nil {
            compactExpanded = UserDefaults.standard.bool(forKey: Self.compactExpandedDefaultsKey)
        }
        if UserDefaults.standard.object(forKey: Self.usageBaselineDefaultsKey) != nil {
            usageBaselineCost = UserDefaults.standard.double(forKey: Self.usageBaselineDefaultsKey)
        }
        usageHistory = usageHistoryFile.load()
        credentialAvailable = DSHAccount.isAvailable
    }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        // Keep the 1-second countdown ticking even when another app is frontmost
        // and this accessory app would otherwise be eligible for App Nap.
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep],
            reason: "DeepSeek Pulse live price countdown"
        )
        startSecondTimer()
        scheduleTimer()
        refresh(force: true)
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refresh(force: true)
            }
        }
    }

    deinit {
        timer?.invalidate()
        secondTimer?.invalidate()
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
        if let activity {
            ProcessInfo.processInfo.endActivity(activity)
        }
    }

    // MARK: - Data

    func refresh(force: Bool = false) {
        guard !isLoading else { return }
        if !force, let lastAttempt, Date().timeIntervalSince(lastAttempt) < 8 {
            return
        }
        isLoading = true
        lastAttempt = Date()
        credentialAvailable = DSHAccount.isAvailable

        Task { [weak self] in
            guard let self else { return }
            do {
                let next = try await api.fetch()
                self.apply(next)
            } catch let pulseError as PulseError {
                self.fail(pulseError)
            } catch {
                self.fail(.server(error.localizedDescription))
            }
        }
    }

    private func apply(_ next: PulseSnapshot) {
        mergeUsageHistory(from: next)
        snapshot = next
        error = nil
        isLoading = false
        credentialAvailable = true
        startSplitBackfillIfNeeded()
    }

    /// Merge the rolling API window into the local long-term history. Month
    /// payloads add older days that the 30-day payload no longer contains, and
    /// existing keys are never erased when the API window moves past them.
    private func mergeUsageHistory(from snapshot: PulseSnapshot) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let endDay = calendar.startOfDay(for: snapshot.updatedAt)
        var byKey = Dictionary(uniqueKeysWithValues: usageHistory.map { ($0.dayKey, $0) })

        func mergeOptional<T: Comparable>(_ lhs: T?, _ rhs: T?) -> T? {
            switch (lhs, rhs) {
            case let (lhs?, rhs?): return max(lhs, rhs)
            case let (lhs?, nil): return lhs
            case let (nil, rhs?): return rhs
            case (nil, nil): return nil
            }
        }

        func mergeHourly(_ lhs: [Int64]?, _ rhs: [Int64]?) -> [Int64]? {
            guard lhs != nil || rhs != nil else { return nil }
            let count = max(lhs?.count ?? 0, rhs?.count ?? 0)
            return (0..<count).map { index in
                let left = (index < (lhs?.count ?? 0)) ? lhs![index] : 0
                let right = (index < (rhs?.count ?? 0)) ? rhs![index] : 0
                return max(left, right)
            }
        }

        func mergeModelHourly(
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

        func mergeModels(_ lhs: [DailyModelUsage]?, _ rhs: [DailyModelUsage]?) -> [DailyModelUsage]? {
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

        func add(_ date: Date, tokens: Int64, cost: Double, split: DayPeriodSplit? = nil) {
            let key = UsageHistoryFile.dayKey(for: date, calendar: calendar)
            if var existing = byKey[key] {
                existing.tokens = max(existing.tokens, tokens)
                existing.cost = max(existing.cost, cost)
                if let split {
                    existing.peakTokens = mergeOptional(existing.peakTokens, split.peakTokens)
                    existing.offTokens = mergeOptional(existing.offTokens, split.offTokens)
                    existing.peakCost = mergeOptional(existing.peakCost, split.peakCost)
                    existing.offCost = mergeOptional(existing.offCost, split.offCost)
                    existing.models = mergeModels(existing.models, split.models)
                    existing.hourlyTokens = mergeHourly(existing.hourlyTokens, split.hourlyTokens)
                    existing.modelHourly = mergeModelHourly(existing.modelHourly, split.modelHourly)
                    existing.hourlyToolCalls = mergeHourly(existing.hourlyToolCalls, split.hourlyToolCalls)
                }
                byKey[key] = existing
            } else {
                byKey[key] = DailyUsageRecord(
                    dayKey: key,
                    tokens: tokens,
                    cost: cost,
                    peakTokens: split?.peakTokens,
                    offTokens: split?.offTokens,
                    peakCost: split?.peakCost,
                    offCost: split?.offCost,
                    models: split?.models,
                    hourlyTokens: split?.hourlyTokens,
                    modelHourly: split?.modelHourly,
                    hourlyToolCalls: split?.hourlyToolCalls
                )
            }
        }

        let rollingCount = max(snapshot.dailyTokens.count, snapshot.dailyCosts.count)
        if rollingCount > 0 {
            let start = calendar.date(byAdding: .day, value: -29, to: endDay) ?? endDay
            for index in 0..<rollingCount {
                guard let date = calendar.date(byAdding: .day, value: index, to: start),
                      date <= endDay else { continue }
                let tokens = index < snapshot.dailyTokens.count ? snapshot.dailyTokens[index] : 0
                let cost = index < snapshot.dailyCosts.count ? snapshot.dailyCosts[index] : 0
                add(date, tokens: tokens, cost: cost)
            }
        }

        let monthComponents = calendar.dateComponents([.year, .month], from: endDay)
        let currentMonthStart = calendar.date(from: monthComponents) ?? endDay
        let lastMonthStart = calendar.date(byAdding: .month, value: -1, to: currentMonthStart) ?? currentMonthStart
        addMonth(snapshot.thisMonth, start: currentMonthStart, endDay: endDay, calendar: calendar, add: add)
        addMonth(snapshot.lastMonth, start: lastMonthStart, endDay: endDay, calendar: calendar, add: add)

        // Today's hourly buckets are already in the snapshot, so its split is
        // known immediately. Historical days are backfilled separately below.
        add(
            endDay,
            tokens: snapshot.today.tokens,
            cost: snapshot.today.cost,
            split: todaySplit(from: snapshot, day: endDay, calendar: calendar)
        )

        let merged = byKey.values.sorted { $0.dayKey < $1.dayKey }
        guard merged != usageHistory else { return }
        usageHistory = merged
        usageHistoryFile.save(merged)
    }

    private func todaySplit(
        from snapshot: PulseSnapshot,
        day: Date,
        calendar: Calendar
    ) -> DayPeriodSplit {
        var peakTokens: Int64 = 0
        var offTokens: Int64 = 0
        var peakCost = 0.0
        var offCost = 0.0
        for hour in 0..<24 {
            guard let date = calendar.date(byAdding: .hour, value: hour, to: day) else { continue }
            let tokens = hour < snapshot.hourlyTokens.count ? snapshot.hourlyTokens[hour] : 0
            let cost = hour < snapshot.hourlyCosts.count ? snapshot.hourlyCosts[hour] : 0
            if PriceSchedule.isPeak(date) {
                peakTokens += tokens
                peakCost += cost
            } else {
                offTokens += tokens
                offCost += cost
            }
        }
        let costAvailable = snapshot.today.cost < 0.000001
            || snapshot.hourlyCosts.contains { $0 > 0.000001 }
        var models: [DailyModelUsage] = []
        for model in snapshot.hourlyModels {
            let total = model.hourlyTokens.reduce(0, +)
            guard total > 0 else { continue }
            models.append(DailyModelUsage(model: model.model, tokens: total, cost: nil))
        }
        models.sort { lhs, rhs in
            lhs.tokens == rhs.tokens ? lhs.model < rhs.model : lhs.tokens > rhs.tokens
        }
        return DayPeriodSplit(
            peakTokens: peakTokens,
            offTokens: offTokens,
            peakCost: costAvailable ? peakCost : nil,
            offCost: costAvailable ? offCost : nil,
            models: models.isEmpty ? nil : models,
            hourlyTokens: snapshot.hourlyTokens,
            modelHourly: Dictionary(
                uniqueKeysWithValues: snapshot.hourlyModels.map { ($0.model, $0.hourlyTokens) }
            ),
            hourlyToolCalls: snapshot.hourlyToolCalls
        )
    }

    private func addMonth(
        _ month: MonthUsage,
        start: Date,
        endDay: Date,
        calendar: Calendar,
        add: (Date, Int64, Double, DayPeriodSplit?) -> Void
    ) {
        let count = max(month.dailyTokens.count, month.dailyCosts.count)
        guard count > 0 else { return }
        for index in 0..<count {
            guard let date = calendar.date(byAdding: .day, value: index, to: start),
                  date <= endDay else { continue }
            let tokens = index < month.dailyTokens.count ? month.dailyTokens[index] : 0
            let cost = index < month.dailyCosts.count ? month.dailyCosts[index] : 0
            add(date, tokens, cost, nil)
        }
    }

    private func startSplitBackfillIfNeeded() {
        guard !isBackfillingSplits else { return }
        if let splitBackfillAttemptedAt,
           Date().timeIntervalSince(splitBackfillAttemptedAt) < 1800 {
            return
        }
        guard let snapshot else { return }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let today = calendar.startOfDay(for: snapshot.updatedAt)
        guard let cutoff = calendar.date(byAdding: .day, value: -30, to: today) else { return }

        let missing = usageHistory.compactMap { record -> Date? in
            guard record.peakTokens == nil || record.models == nil || record.hourlyTokens == nil || record.modelHourly == nil || record.hourlyToolCalls == nil,
                  let date = UsageHistoryFile.date(for: record.dayKey, calendar: calendar),
                  date >= cutoff, date < today else { return nil }
            return date
        }
        guard !missing.isEmpty else { return }

        isBackfillingSplits = true
        splitBackfillAttemptedAt = Date()
        let currency = snapshot.currency
        let dates = missing.sorted()
        Task { [weak self] in
            guard let self else { return }
            let splits = await self.api.fetchDailySplits(for: dates, currency: currency)
            self.applySplitBackfill(splits)
            self.isBackfillingSplits = false
        }
    }

    private func applySplitBackfill(_ splits: [String: DayPeriodSplit]) {
        guard !splits.isEmpty else { return }
        var byKey = Dictionary(uniqueKeysWithValues: usageHistory.map { ($0.dayKey, $0) })
        var changed = false
        for (key, split) in splits {
            guard var record = byKey[key] else { continue }
            if let peakTokens = split.peakTokens, let offTokens = split.offTokens {
                record.peakTokens = peakTokens
                record.offTokens = offTokens
                changed = true
            }
            if let peakCost = split.peakCost, let offCost = split.offCost {
                record.peakCost = peakCost
                record.offCost = offCost
                changed = true
            }
            if let models = split.models, !models.isEmpty {
                record.models = models
                changed = true
            }
            if let hourly = split.hourlyTokens, !hourly.isEmpty {
                record.hourlyTokens = hourly
                changed = true
            }
            if let modelHourly = split.modelHourly, !modelHourly.isEmpty {
                record.modelHourly = modelHourly
                changed = true
            }
            if let hourlyToolCalls = split.hourlyToolCalls, !hourlyToolCalls.isEmpty {
                record.hourlyToolCalls = hourlyToolCalls
                changed = true
            }
            byKey[key] = record
        }
        guard changed else { return }
        let merged = byKey.values.sorted { $0.dayKey < $1.dayKey }
        usageHistory = merged
        usageHistoryFile.save(merged)
    }

    private func fail(_ next: PulseError) {
        error = next
        isLoading = false
        if case .missingCredential = next {
            credentialAvailable = false
        }
        if case .unauthorized = next {
            credentialAvailable = false
        }
    }

    var refreshLabel: String {
        if refreshSeconds < 60 {
            return "\(refreshSeconds) \(L("秒刷新"))"
        }
        return "\(refreshSeconds / 60) \(L("分钟刷新"))"
    }

    var statusText: String {
        if isLoading && snapshot == nil { return L("同步中") }
        if error != nil {
            return snapshot == nil ? L("未连接") : L("离线")
        }
        return L("已连接")
    }

    var displayErrorTitle: String {
        error?.errorDescription ?? L("读取失败")
    }

    var displayErrorDetail: String {
        error?.recoverySuggestion ?? L("请稍后重试。")
    }

    // MARK: - Detail

    func openSettings() {
        showSettings = true
    }

    func closeSettings() {
        showSettings = false
    }

    func closeDetail() {
        onCloseDetail?()
    }

    // MARK: - Timers

    /// The compact widget shows hour/minute countdowns, so it only needs a slow
    /// clock. The detail panel shows seconds, so it switches to 1 s while open.
    func setClockInterval(_ seconds: TimeInterval) {
        let next = max(1, min(5, seconds))
        guard next != clockInterval else { return }
        clockInterval = next
        clockNow = Date()
        startSecondTimer()
    }

    private func startSecondTimer() {
        secondTimer?.invalidate()
        let timer = Timer(timeInterval: clockInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.clockNow = Date()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        secondTimer = timer
    }

    private func scheduleTimer() {
        timer?.invalidate()
        let timer = Timer(timeInterval: TimeInterval(refreshSeconds), repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refresh(force: true)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
