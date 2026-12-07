import Foundation

// MARK: - Period and catalog

enum PricePeriod: String {
    case peak
    case offPeak

    var isPeak: Bool { self == .peak }

    var title: String {
        self == .peak ? "高峰时段" : "谷价时段"
    }

    var shortTitle: String {
        self == .peak ? "高峰" : "谷价"
    }

    var other: PricePeriod {
        self == .peak ? .offPeak : .peak
    }
}

struct PriceRates {
    let cacheHit: Double
    let cacheMiss: Double
    let output: Double
}

struct PriceModel: Identifiable {
    let id: String
    let name: String
    let shortName: String
    let peak: PriceRates
    let offPeak: PriceRates

    func rates(for period: PricePeriod) -> PriceRates {
        period == .peak ? peak : offPeak
    }
}

enum PriceCatalog {
    /// Official DeepSeek API list prices, CNY per million tokens.
    /// Effective 2026-08-17; off-peak is half of peak.
    static let models: [PriceModel] = [
        PriceModel(
            id: "deepseek-flash",
            name: "DeepSeek-V4.1-Flash",
            shortName: "Flash",
            peak: PriceRates(cacheHit: 0.04, cacheMiss: 2.00, output: 8.00),
            offPeak: PriceRates(cacheHit: 0.02, cacheMiss: 1.00, output: 4.00)
        ),
        PriceModel(
            id: "deepseek-v4-pro",
            name: "DeepSeek-V4-Pro",
            shortName: "V4 Pro",
            peak: PriceRates(cacheHit: 0.30, cacheMiss: 9.00, output: 27.00),
            offPeak: PriceRates(cacheHit: 0.15, cacheMiss: 4.50, output: 13.50)
        ),
    ]

    static let effectiveDate = "2026-08-17"
}

// MARK: - State

struct PriceState {
    let now: Date
    let period: PricePeriod
    let nextPeriod: PricePeriod
    let previousTransition: Date
    let nextTransition: Date
    let remaining: TimeInterval
    let progress: Double
    let isPeakDay: Bool

    var countdownText: String {
        PriceFormat.countdown(remaining)
    }

    var compactPeriodTitle: String {
        period == .peak ? L("峰价") : L("谷价")
    }

    var compactPeriodShort: String {
        period == .peak ? L("峰") : L("谷")
    }

    /// Hours until the next period; minutes only inside the final hour.
    var compactRemainingShort: String {
        if remaining < 3_600 {
            let minutes = max(1, Int(ceil(remaining / 60)))
            return "\(minutes)m"
        }
        return "\(Int(remaining / 3_600))h"
    }
    /// Compact badge text: hours, then whole minutes below one hour, then
    /// whole seconds below one minute. The compact timer switches to 1 s while
    /// minimal mode is visible so the seconds stay accurate.
    var minimalRemainingText: String {
        if remaining < 60 {
            let seconds = min(59, max(1, Int(ceil(remaining))))
            return "\(seconds)s"
        }
        if remaining < 3_600 {
            let minutes = max(1, Int(remaining / 60))
            return "\(minutes)m"
        }
        return "\(Int(remaining / 3_600))h"
    }


    var countdownCompact: String {
        if remaining >= 86_400 {
            let days = Int(remaining) / 86_400
            let hours = (Int(remaining) % 86_400) / 3_600
            return "\(days)\(L("天"))\(hours)h"
        }
        return PriceFormat.countdown(remaining)
    }

    var compactAction: String {
        period == .peak ? L("距谷价") : L("谷价中")
    }

    var actionTitle: String {
        period == .peak ? L("距谷价") : L("谷价进行中")
    }

    var stateChip: String {
        period == .peak ? L("高峰价") : L("谷价")
    }

    var nextShort: String {
        PriceFormat.shortTransition(nextTransition, from: now)
    }

    var nextLabel: String {
        PriceFormat.transition(nextTransition, from: now)
    }

    var detailText: String {
        if period == .peak {
            return "\(nextLabel) 进入谷价 · 当前按高峰价计费"
        }
        if !isPeakDay {
            return "今日全天谷价 · \(nextLabel) 恢复高峰"
        }
        return "\(nextLabel) 恢复高峰 · 当前按谷价计费"
    }

    var currentWindowLabel: String {
        guard period == .peak else { return L("谷价时段") }
        return "\(PriceFormat.clock(previousTransition))–\(PriceFormat.clock(nextTransition))"
    }

    var currentPriceHint: String {
        period == .peak ? L("当前高峰价") : L("当前谷价")
    }

    var otherPriceHint: String {
        period == .peak ? L("谷价") : L("高峰价")
    }

    func rates(for model: PriceModel) -> PriceRates {
        model.rates(for: period)
    }

    func otherRates(for model: PriceModel) -> PriceRates {
        model.rates(for: period.other)
    }
}

// MARK: - Schedule

enum PriceSchedule {
    static let timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = Locale(identifier: "zh_Hans_CN")
        return calendar
    }

    private static let boundaryTimes: [(hour: Int, minute: Int)] = [
        (9, 0), (12, 0), (14, 0), (18, 0),
    ]

    /// Weekday statutory holidays for 2026–2027. Weekend holidays are already
    /// off-peak by the weekend rule, so only weekday dates need to be stored.
    /// Sources: State Council 2026 and 2027 holiday notices.
    private static let holidayKeys: Set<String> = [
        // 2026
        "2026-01-01", "2026-01-02",
        "2026-02-16", "2026-02-17", "2026-02-18", "2026-02-19", "2026-02-20", "2026-02-23",
        "2026-04-06",
        "2026-05-01", "2026-05-04", "2026-05-05",
        "2026-06-19",
        "2026-09-25",
        "2026-10-01", "2026-10-02", "2026-10-05", "2026-10-06", "2026-10-07",
        // 2027
        "2027-01-01",
        "2027-02-05", "2027-02-08", "2027-02-09", "2027-02-10", "2027-02-11", "2027-02-12",
        "2027-04-05",
        "2027-05-03", "2027-05-04", "2027-05-05",
        "2027-06-09",
        "2027-09-15",
        "2027-10-01", "2027-10-04", "2027-10-05", "2027-10-06", "2027-10-07",
    ]

    static func state(at date: Date = Date()) -> PriceState {
        let period: PricePeriod = isPeak(date) ? .peak : .offPeak
        let previous = previousTransition(before: date)
        let next = nextTransition(after: date)
        let duration = next.timeIntervalSince(previous)
        let elapsed = date.timeIntervalSince(previous)
        let progress = duration > 0 ? min(max(elapsed / duration, 0), 1) : 0

        return PriceState(
            now: date,
            period: period,
            nextPeriod: period.other,
            previousTransition: previous,
            nextTransition: next,
            remaining: max(0, next.timeIntervalSince(date)),
            progress: progress,
            isPeakDay: isPeakDay(date)
        )
    }

    static func isPeak(_ date: Date) -> Bool {
        let cal = calendar
        let weekday = cal.component(.weekday, from: date)
        guard (2...6).contains(weekday), !isHoliday(date) else { return false }
        let components = cal.dateComponents([.hour, .minute], from: date)
        let minutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        return (9 * 60..<12 * 60).contains(minutes) || (14 * 60..<18 * 60).contains(minutes)
    }

    static func isPeakDay(_ date: Date) -> Bool {
        let cal = calendar
        let weekday = cal.component(.weekday, from: date)
        return (2...6).contains(weekday) && !isHoliday(date)
    }

    static func isHoliday(_ date: Date) -> Bool {
        holidayKeys.contains(dateKey(date))
    }

    static func nextTransition(after date: Date) -> Date {
        let cal = calendar
        let start = cal.startOfDay(for: date)
        for dayOffset in 0...15 {
            guard let day = cal.date(byAdding: .day, value: dayOffset, to: start) else { continue }
            for boundary in boundaryTimes {
                guard let candidate = cal.date(
                    bySettingHour: boundary.hour,
                    minute: boundary.minute,
                    second: 0,
                    of: day
                ) else { continue }
                guard candidate > date else { continue }
                if isPeak(candidate.addingTimeInterval(-1)) != isPeak(candidate) {
                    return candidate
                }
            }
        }
        return date.addingTimeInterval(24 * 60 * 60)
    }

    static func previousTransition(before date: Date) -> Date {
        let cal = calendar
        let start = cal.startOfDay(for: date)
        for dayOffset in 0...15 {
            guard let day = cal.date(byAdding: .day, value: -dayOffset, to: start) else { continue }
            for boundary in boundaryTimes.reversed() {
                guard let candidate = cal.date(
                    bySettingHour: boundary.hour,
                    minute: boundary.minute,
                    second: 0,
                    of: day
                ) else { continue }
                guard candidate <= date else { continue }
                if isPeak(candidate.addingTimeInterval(-1)) != isPeak(candidate) {
                    return candidate
                }
            }
        }
        return cal.startOfDay(for: date)
    }

    private static func dateKey(_ date: Date) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 0,
            components.month ?? 0,
            components.day ?? 0
        )
    }
}

// MARK: - Formatting

enum PriceFormat {
    static let timeZone = PriceSchedule.timeZone

    static func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        formatter.timeZone = timeZone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    static func transition(_ date: Date, from now: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let targetDay = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: today, to: targetDay).day ?? 0
        let time = clock(date)

        if days == 0 { return "今天 \(time)" }
        if days == 1 { return "明天 \(time)" }
        if (2...6).contains(days) {
            let names = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
            let weekday = calendar.component(.weekday, from: date)
            return "\(names[max(0, min(6, weekday - 1))]) \(time)"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        formatter.timeZone = timeZone
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter.string(from: date)
    }

    static func shortTransition(_ date: Date, from now: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let targetDay = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: today, to: targetDay).day ?? 0
        let time = clock(date)
        if days == 0 { return time }
        if days == 1 { return "明天 \(time)" }
        if (2...6).contains(days) {
            let names = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
            let weekday = calendar.component(.weekday, from: date)
            return "\(names[max(0, min(6, weekday - 1))]) \(time)"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        formatter.timeZone = timeZone
        formatter.dateFormat = "M/d HH:mm"
        return formatter.string(from: date)
    }

    static func countdown(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded(.up)))
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        let seconds = total % 60
        if days > 0 {
            return String(format: "%d天 %02d:%02d:%02d", days, hours, minutes, seconds)
        }
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    static func rate(_ value: Double) -> String {
        String(format: "¥%.2f", value)
    }

    static func ratePair(_ rates: PriceRates) -> String {
        "\(rate(rates.cacheHit)) / \(rate(rates.cacheMiss)) / \(rate(rates.output))"
    }
}
