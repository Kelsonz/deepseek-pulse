import Foundation

// MARK: - Public snapshot

struct UsageStat: Equatable {
    var tokens: Int64 = 0
    var requests: Int = 0
    var cost: Double = 0
    var cacheHitTokens: Int64 = 0
    var cacheMissTokens: Int64 = 0

    /// Input-token cache hit rate; output and reasoning tokens are excluded.
    var cacheHitRate: Double? {
        let input = cacheHitTokens + cacheMissTokens
        guard input > 0 else { return nil }
        return Double(cacheHitTokens) / Double(input)
    }
}

struct ModelHourlyUsage: Equatable, Identifiable {
    let model: String
    var hourlyTokens: [Int64]
    var id: String { model }
}

struct MonthUsage: Equatable {
    var stat = UsageStat()
    var dailyTokens: [Int64] = []
    var dailyCosts: [Double] = []
    var dailyToolCalls: [Int64] = []
}

struct PulseSnapshot: Equatable {
    let balance: Double
    let toppedUp: Double
    let granted: Double
    let currency: String
    let lifetimeCost: Double?
    let today: UsageStat
    let last7Days: UsageStat
    let last30Days: UsageStat
    let thisMonth: MonthUsage
    let lastMonth: MonthUsage
    let hourlyModels: [ModelHourlyUsage]
    let todayModelCosts: [String: Double]
    let hourlyToolCalls: [Int64]
    let dailyToolCalls: [Int64]
    let dailyCosts: [Double]
    /// Tokens per hour for the current local day, 24 entries.
    let hourlyTokens: [Int64]
    /// Cost per hour for the current local day, 24 entries.
    let hourlyCosts: [Double]
    /// Tokens per day for the last 30 local days, oldest first.
    let dailyTokens: [Int64]
    let updatedAt: Date
}

// MARK: - Errors

enum PulseError: LocalizedError {
    case missingCredential
    case unauthorized
    case rateLimited
    case network
    case invalidResponse
    case server(String)

    var errorDescription: String? {
        switch self {
        case .missingCredential:
            return L("未找到 DSH 登录状态")
        case .unauthorized:
            return L("DSH 登录已过期")
        case .rateLimited:
            return L("请求太频繁，稍后自动重试")
        case .network:
            return L("网络连接失败")
        case .invalidResponse:
            return L("平台返回了无法识别的数据")
        case .server(let message):
            return message
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .missingCredential:
            return L("请先在 DeepSeek Harness 中登录 DeepSeek 账号，再回到这里刷新。")
        case .unauthorized:
            return L("请在 DeepSeek Harness 的账号设置中重新登录，然后刷新。")
        case .rateLimited:
            return L("已保留上次读取的数据，稍后会自动重试。")
        case .network:
            return L("请检查网络连接；已显示上次成功读取的数据。")
        case .invalidResponse, .server:
            return L("已保留上次读取的数据，可稍后重试。")
        }
    }
}

// MARK: - DSH credential

enum DSHAccount {
    static let credentialPath = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".dsh/.credentials.yaml")

    /// Read only the DeepSeek Platform grant from DSH's local credential store.
    /// The token is never written anywhere by this app.
    static func loadToken() throws -> String {
        guard let contents = try? String(contentsOf: credentialPath, encoding: .utf8) else {
            throw PulseError.missingCredential
        }

        var inRecord = false
        for rawLine in contents.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed == "deepseek-account-platform/default:" {
                inRecord = true
                continue
            }
            guard inRecord else { continue }

            // The next top-level record begins at two spaces. Nested fields are deeper.
            if rawLine.hasPrefix("  "), !rawLine.hasPrefix("    "), trimmed.hasSuffix(":") {
                break
            }
            if trimmed.hasPrefix("token:") {
                var token = String(trimmed.dropFirst("token:".count))
                    .trimmingCharacters(in: .whitespaces)
                if token.count >= 2, token.hasPrefix("\""), token.hasSuffix("\"") {
                    token.removeFirst()
                    token.removeLast()
                }
                if !token.isEmpty {
                    return token
                }
            }
        }
        throw PulseError.missingCredential
    }

    static var isAvailable: Bool {
        (try? loadToken()) != nil
    }
}

// MARK: - Wire models

private struct APIEnvelope<T: Decodable>: Decodable {
    let code: Int
    let msg: String?
    let data: APIData<T>?
}

private struct APIData<T: Decodable>: Decodable {
    let bizCode: Int
    let bizMsg: String?
    let bizData: T?

    enum CodingKeys: String, CodingKey {
        case bizCode = "biz_code"
        case bizMsg = "biz_msg"
        case bizData = "biz_data"
    }
}

private struct SummaryPayload: Decodable {
    let normalWallets: [Wallet]
    let bonusWallets: [Wallet]
    let totalCosts: [CostTotal]?

    enum CodingKeys: String, CodingKey {
        case normalWallets = "normal_wallets"
        case bonusWallets = "bonus_wallets"
        case totalCosts = "total_costs"
    }
}

private struct Wallet: Decodable {
    let currency: String
    let balance: String
}

private struct CostTotal: Decodable {
    let currency: String
    let amount: String
}

private struct UsagePayload: Decodable {
    let start: Int
    let end: Int
    let bucket: Int
    let models: [String]?
    let series: [UsageSeries]
    let functions: [String]?
    let functionSeries: [FunctionSeries]?

    enum CodingKeys: String, CodingKey {
        case start, end, bucket, models, series, functions
        case functionSeries = "function_series"
    }
}

private struct UsageSeries: Decodable {
    let apiKey: APIKeyInfo
    let model: String
    let buckets: [UsageBucket]

    enum CodingKeys: String, CodingKey {
        case apiKey = "api_key"
        case model
        case buckets
    }
}

private struct APIKeyInfo: Decodable {
    let trackingId: String?
    let name: String?
    let sensitiveId: String?
    let valid: Bool?

    enum CodingKeys: String, CodingKey {
        case trackingId = "tracking_id"
        case name
        case sensitiveId = "sensitive_id"
        case valid
    }
}

private struct UsageBucket: Decodable {
    let time: Int
    let usage: TokenUsage
}

private struct TokenUsage: Decodable {
    let request: Int
    let responseToken: Int
    let promptCacheHitToken: Int
    let promptCacheMissToken: Int

    enum CodingKeys: String, CodingKey {
        case request = "REQUEST"
        case responseToken = "RESPONSE_TOKEN"
        case promptCacheHitToken = "PROMPT_CACHE_HIT_TOKEN"
        case promptCacheMissToken = "PROMPT_CACHE_MISS_TOKEN"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        request = try container.decodeIfPresent(Int.self, forKey: .request) ?? 0
        responseToken = try container.decodeIfPresent(Int.self, forKey: .responseToken) ?? 0
        promptCacheHitToken = try container.decodeIfPresent(Int.self, forKey: .promptCacheHitToken) ?? 0
        promptCacheMissToken = try container.decodeIfPresent(Int.self, forKey: .promptCacheMissToken) ?? 0
    }

    var totalTokens: Int64 {
        Int64(promptCacheHitToken) + Int64(promptCacheMissToken) + Int64(responseToken)
    }
}

private struct FunctionSeries: Decodable {
    let apiKey: APIKeyInfo
    let model: String
    let buckets: [FunctionBucket]

    enum CodingKeys: String, CodingKey {
        case apiKey = "api_key"
        case model, buckets
    }
}

private struct FunctionBucket: Decodable {
    let time: Int
    let usage: FunctionUsage
}

private struct FunctionUsage: Decodable {
    let functionCall: Int

    enum CodingKeys: String, CodingKey {
        case functionCall = "FUNCTION_CALL"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        functionCall = try container.decodeIfPresent(Int.self, forKey: .functionCall) ?? 0
    }
}

private struct CostPayload: Decodable {
    let start: Int
    let end: Int
    let bucket: Int
    let data: [CurrencyCost]
}

private struct CurrencyCost: Decodable {
    let currency: String
    let series: [CostSeries]
}

private struct CostSeries: Decodable {
    let apiKey: APIKeyInfo
    let model: String
    let buckets: [CostBucket]

    enum CodingKeys: String, CodingKey {
        case apiKey = "api_key"
        case model
        case buckets
    }
}

private struct CostBucket: Decodable {
    let time: Int
    let cost: String
}

// MARK: - API client

struct PlatformAPI: Sendable {
    private static let origin = "https://platform.deepseek.com"
    private static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
        + "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 30
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpShouldSetCookies = false
        session = URLSession(configuration: configuration)
    }

    func fetch() async throws -> PulseSnapshot {
        let token = try DSHAccount.loadToken()
        let now = Date()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current

        let startOfToday = calendar.startOfDay(for: now)
        guard
            let start7 = calendar.date(byAdding: .day, value: -6, to: startOfToday),
            let start30 = calendar.date(byAdding: .day, value: -29, to: startOfToday),
            let end = calendar.date(byAdding: .day, value: 1, to: startOfToday)
        else {
            throw PulseError.server("无法计算统计日期")
        }

        let timeZoneOffset = TimeZone.current.secondsFromGMT(for: now)
        let currentMonthStart = calendar.date(
            from: calendar.dateComponents([.year, .month], from: now)
        ) ?? start30
        let lastMonthStart = calendar.date(
            byAdding: .month, value: -1, to: currentMonthStart
        ) ?? start30

        async let summaryTask: SummaryPayload = request(
            path: "/api/v0/users/get_user_summary",
            token: token
        )
        async let amountTask: UsagePayload = request(
            path: "/api/v0/usage/by_api_key/amount",
            query: usageQuery(start: start30, end: end, timeZoneOffset: timeZoneOffset),
            token: token
        )
        async let costTask: CostPayload = request(
            path: "/api/v0/usage/by_api_key/cost",
            query: usageQuery(start: start30, end: end, timeZoneOffset: timeZoneOffset),
            token: token
        )
        async let hourlyTask = optionalUsage(
            path: "/api/v0/usage/by_api_key/amount",
            query: usageQuery(start: startOfToday, end: end, timeZoneOffset: timeZoneOffset),
            token: token
        )
        async let hourlyCostTask = optionalCost(
            path: "/api/v0/usage/by_api_key/cost",
            query: usageQuery(start: startOfToday, end: end, timeZoneOffset: timeZoneOffset),
            token: token
        )
        async let thisMonthAmountTask = optionalUsage(
            path: "/api/v0/usage/by_api_key/amount",
            query: usageQuery(start: currentMonthStart, end: end, timeZoneOffset: timeZoneOffset),
            token: token
        )
        async let thisMonthCostTask = optionalCost(
            path: "/api/v0/usage/by_api_key/cost",
            query: usageQuery(start: currentMonthStart, end: end, timeZoneOffset: timeZoneOffset),
            token: token
        )
        async let lastMonthAmountTask = optionalUsage(
            path: "/api/v0/usage/by_api_key/amount",
            query: usageQuery(start: lastMonthStart, end: currentMonthStart, timeZoneOffset: timeZoneOffset),
            token: token
        )
        async let lastMonthCostTask = optionalCost(
            path: "/api/v0/usage/by_api_key/cost",
            query: usageQuery(start: lastMonthStart, end: currentMonthStart, timeZoneOffset: timeZoneOffset),
            token: token
        )

        let (summary, amount, cost) = try await (summaryTask, amountTask, costTask)
        let hourly = await hourlyTask
        let hourlyCost = await hourlyCostTask
        let thisMonthAmount = await thisMonthAmountTask
        let thisMonthCost = await thisMonthCostTask
        let lastMonthAmount = await lastMonthAmountTask
        let lastMonthCost = await lastMonthCostTask
        return aggregate(
            summary: summary,
            amount: amount,
            cost: cost,
            now: now,
            startOfToday: startOfToday,
            start7: start7,
            start30: start30,
            hourly: hourly,
            hourlyCost: hourlyCost,
            thisMonthAmount: thisMonthAmount,
            thisMonthCost: thisMonthCost,
            lastMonthAmount: lastMonthAmount,
            lastMonthCost: lastMonthCost,
            currentMonthStart: currentMonthStart,
            lastMonthStart: lastMonthStart,
            calendar: calendar
        )
    }

    /// Backfill peak/off-peak cost and token slices for historical days that
    /// predate local split tracking. Each single-day query returns hourly
    /// buckets, which is the only granularity the platform exposes.
    func fetchDailySplits(for days: [Date], currency: String) async -> [String: DayPeriodSplit] {
        guard let token = try? DSHAccount.loadToken() else { return [:] }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let timeZoneOffset = TimeZone.current.secondsFromGMT()
        var result: [String: DayPeriodSplit] = [:]

        for day in days {
            if Task.isCancelled { break }
            let start = calendar.startOfDay(for: day)
            guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { continue }
            let query = usageQuery(start: start, end: end, timeZoneOffset: timeZoneOffset)
            async let amountTask: UsagePayload? = try? await request(
                path: "/api/v0/usage/by_api_key/amount",
                query: query,
                token: token
            )
            async let costTask: CostPayload? = try? await request(
                path: "/api/v0/usage/by_api_key/cost",
                query: query,
                token: token
            )
            let (amount, cost) = await (amountTask, costTask)
            guard amount != nil || cost != nil else { continue }

            var split = DayPeriodSplit()
            var tokensByModel: [String: Int64] = [:]
            var costByModel: [String: Double] = [:]
            var modelHourly: [String: [Int64]] = [:]
            var hourlyToolCalls = Array(repeating: Int64(0), count: 24)
            if let amount {
                var peakTokens: Int64 = 0
                var offTokens: Int64 = 0
                var hourly = Array(repeating: Int64(0), count: 24)
                for series in amount.series {
                    var seriesHourly = Array(repeating: Int64(0), count: 24)
                    for bucket in series.buckets {
                        let date = Date(timeIntervalSince1970: TimeInterval(bucket.time))
                        guard calendar.isDate(date, inSameDayAs: start) else { continue }
                        let tokens = bucket.usage.totalTokens
                        let hour = calendar.component(.hour, from: date)
                        if (0..<24).contains(hour) {
                            hourly[hour] += tokens
                            seriesHourly[hour] += tokens
                        }
                        if PriceSchedule.isPeak(date) {
                            peakTokens += tokens
                        } else {
                            offTokens += tokens
                        }
                        tokensByModel[series.model, default: 0] += tokens
                    }
                    modelHourly[series.model] = seriesHourly
                }
                split.peakTokens = peakTokens
                split.offTokens = offTokens
                split.hourlyTokens = hourly
                split.modelHourly = modelHourly
                for series in amount.functionSeries ?? [] where series.model == "server-tool-search" {
                    for bucket in series.buckets {
                        let date = Date(timeIntervalSince1970: TimeInterval(bucket.time))
                        guard calendar.isDate(date, inSameDayAs: start) else { continue }
                        let hour = calendar.component(.hour, from: date)
                        guard (0..<24).contains(hour) else { continue }
                        hourlyToolCalls[hour] += Int64(bucket.usage.functionCall)
                    }
                }
                split.hourlyToolCalls = hourlyToolCalls
            }
            if let cost {
                var peakCost = 0.0
                var offCost = 0.0
                var found = false
                for currencyCost in cost.data where currencyCost.currency == currency {
                    for series in currencyCost.series {
                        for bucket in series.buckets {
                            let date = Date(timeIntervalSince1970: TimeInterval(bucket.time))
                            guard calendar.isDate(date, inSameDayAs: start),
                                  let value = Double(bucket.cost) else { continue }
                            found = true
                            if PriceSchedule.isPeak(date) {
                                peakCost += value
                            } else {
                                offCost += value
                            }
                            costByModel[series.model, default: 0] += value
                        }
                    }
                }
                if found {
                    split.peakCost = peakCost
                    split.offCost = offCost
                }
            }
            if amount != nil || !costByModel.isEmpty {
                var models: [String: DailyModelUsage] = [:]
                for (model, tokens) in tokensByModel {
                    models[model] = DailyModelUsage(model: model, tokens: tokens, cost: costByModel[model])
                }
                for (model, cost) in costByModel where models[model] == nil {
                    models[model] = DailyModelUsage(model: model, tokens: 0, cost: cost)
                }
                split.models = models.values.sorted {
                    $0.tokens == $1.tokens ? $0.model < $1.model : $0.tokens > $1.tokens
                }
            }
            result[UsageHistoryFile.dayKey(for: start, calendar: calendar)] = split
        }
        return result
    }

    private func optionalCost(
        path: String,
        query: [URLQueryItem],
        token: String
    ) async -> CostPayload? {
        try? await request(path: path, query: query, token: token)
    }

    private func optionalUsage(
        path: String,
        query: [URLQueryItem],
        token: String
    ) async -> UsagePayload? {
        try? await request(path: path, query: query, token: token)
    }

    private func usageQuery(start: Date, end: Date, timeZoneOffset: Int) -> [URLQueryItem] {
        [
            URLQueryItem(name: "start", value: String(Int(start.timeIntervalSince1970))),
            URLQueryItem(name: "end", value: String(Int(end.timeIntervalSince1970))),
            URLQueryItem(name: "tz", value: String(timeZoneOffset)),
        ]
    }

    private func request<T: Decodable>(
        path: String,
        query: [URLQueryItem] = [],
        token: String
    ) async throws -> T {
        var components = URLComponents(string: Self.origin + path)
        if !query.isEmpty {
            components?.queryItems = query
        }
        guard let url = components?.url else {
            throw PulseError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(token, forHTTPHeaderField: "x-dsh-auth-token")
        request.setValue("", forHTTPHeaderField: "x-client-bundle-id")
        request.setValue("desktop-mac", forHTTPHeaderField: "x-client-platform")
        request.setValue("1.0.0", forHTTPHeaderField: "x-client-version")
        request.setValue("zh_CN", forHTTPHeaderField: "x-client-locale")
        request.setValue(String(TimeZone.current.secondsFromGMT()), forHTTPHeaderField: "x-client-timezone-offset")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.setValue("zh-CN,zh;q=0.9,en;q=0.7", forHTTPHeaderField: "Accept-Language")
        request.setValue("https://platform.deepseek.com/usage", forHTTPHeaderField: "Referer")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw PulseError.network
        }

        guard let http = response as? HTTPURLResponse else {
            throw PulseError.invalidResponse
        }
        switch http.statusCode {
        case 200...299:
            break
        case 401, 403:
            throw PulseError.unauthorized
        case 429:
            throw PulseError.rateLimited
        default:
            throw PulseError.server("平台暂时不可用（HTTP \(http.statusCode)）")
        }

        let envelope: APIEnvelope<T>
        do {
            envelope = try JSONDecoder().decode(APIEnvelope<T>.self, from: data)
        } catch {
            throw PulseError.invalidResponse
        }

        if envelope.code != 0 {
            if envelope.code == 40002 || envelope.code == 40003 {
                throw PulseError.unauthorized
            }
            throw PulseError.server(envelope.msg?.isEmpty == false ? envelope.msg! : "平台返回错误")
        }
        guard let dataBox = envelope.data else {
            throw PulseError.invalidResponse
        }
        if dataBox.bizCode != 0 {
            if dataBox.bizCode == 40002 || dataBox.bizCode == 40003 {
                throw PulseError.unauthorized
            }
            let message = dataBox.bizMsg?.isEmpty == false ? dataBox.bizMsg! : "平台返回错误"
            throw PulseError.server(message)
        }
        guard let payload = dataBox.bizData else {
            throw PulseError.invalidResponse
        }
        return payload
    }

    // MARK: Aggregation

    private func aggregate(
        summary: SummaryPayload,
        amount: UsagePayload,
        cost: CostPayload,
        now: Date,
        startOfToday: Date,
        start7: Date,
        start30: Date,
        hourly: UsagePayload?,
        hourlyCost: CostPayload?,
        thisMonthAmount: UsagePayload?,
        thisMonthCost: CostPayload?,
        lastMonthAmount: UsagePayload?,
        lastMonthCost: CostPayload?,
        currentMonthStart: Date,
        lastMonthStart: Date,
        calendar: Calendar
    ) -> PulseSnapshot {
        let currency = preferredCurrency(summary: summary, cost: cost)
        let currentMonthEnd = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now
        let normal = walletBalance(summary.normalWallets, currency: currency)
        let bonus = walletBalance(summary.bonusWallets, currency: currency)
        let lifetime = summary.totalCosts?
            .first(where: { $0.currency == currency })
            .flatMap { Double($0.amount) }

        var today = UsageStat()
        var week = UsageStat()
        var month = UsageStat()
        var dailyTokens = Array(repeating: Int64(0), count: 30)

        for series in amount.series {
            for bucket in series.buckets {
                let day = calendar.startOfDay(
                    for: Date(timeIntervalSince1970: TimeInterval(bucket.time))
                )
                let tokens = bucket.usage.totalTokens
                let requests = bucket.usage.request
                let cacheHit = Int64(bucket.usage.promptCacheHitToken)
                let cacheMiss = Int64(bucket.usage.promptCacheMissToken)
                month.tokens += tokens
                month.requests += requests
                month.cacheHitTokens += cacheHit
                month.cacheMissTokens += cacheMiss
                if let index = calendar.dateComponents([.day], from: start30, to: day).day,
                   (0..<dailyTokens.count).contains(index) {
                    dailyTokens[index] += tokens
                }
                if day >= start7 {
                    week.tokens += tokens
                    week.requests += requests
                    week.cacheHitTokens += cacheHit
                    week.cacheMissTokens += cacheMiss
                }
                if day >= startOfToday {
                    today.tokens += tokens
                    today.requests += requests
                    today.cacheHitTokens += cacheHit
                    today.cacheMissTokens += cacheMiss
                }
            }
        }

        var dailyCosts = Array(repeating: 0.0, count: 30)
        var todayModelCosts: [String: Double] = [:]
        for currencyCost in cost.data where currencyCost.currency == currency {
            for series in currencyCost.series {
                for bucket in series.buckets {
                    let value = Double(bucket.cost) ?? 0
                    let day = calendar.startOfDay(
                        for: Date(timeIntervalSince1970: TimeInterval(bucket.time))
                    )
                    month.cost += value
                    if day >= start7 {
                        week.cost += value
                    }
                    if day >= startOfToday {
                        today.cost += value
                        todayModelCosts[series.model, default: 0] += value
                    }
                    if let index = calendar.dateComponents([.day], from: start30, to: day).day,
                       index >= 0, index < dailyCosts.count {
                        dailyCosts[index] += value
                    }
                }
            }
        }

        return PulseSnapshot(
            balance: normal + bonus,
            toppedUp: normal,
            granted: bonus,
            currency: currency,
            lifetimeCost: lifetime,
            today: today,
            last7Days: week,
            last30Days: month,
            thisMonth: monthUsage(
                amount: thisMonthAmount,
                cost: thisMonthCost,
                currency: currency,
                monthStart: currentMonthStart,
                monthEnd: currentMonthEnd,
                calendar: calendar
            ),
            lastMonth: monthUsage(
                amount: lastMonthAmount,
                cost: lastMonthCost,
                currency: currency,
                monthStart: lastMonthStart,
                monthEnd: currentMonthStart,
                calendar: calendar
            ),
            hourlyModels: modelHourlyUsage(
                from: hourly,
                startOfToday: startOfToday,
                calendar: calendar
            ),
            todayModelCosts: todayModelCosts,
            hourlyToolCalls: hourlyToolCalls(
                from: hourly,
                startOfToday: startOfToday,
                calendar: calendar
            ),
            dailyToolCalls: dailyToolCalls(
                from: amount,
                start: start30,
                count: 30,
                calendar: calendar
            ),
            dailyCosts: dailyCosts,
            hourlyTokens: hourlyTokens(
                from: hourly,
                startOfToday: startOfToday,
                calendar: calendar
            ),
            hourlyCosts: hourlyCosts(
                from: hourlyCost,
                currency: currency,
                startOfToday: startOfToday,
                calendar: calendar
            ),
            dailyTokens: dailyTokens,
            updatedAt: now
        )
    }

    private func hourlyTokens(
        from payload: UsagePayload?,
        startOfToday: Date,
        calendar: Calendar
    ) -> [Int64] {
        var result = Array(repeating: Int64(0), count: 24)
        guard let payload else { return result }
        for series in payload.series {
            for bucket in series.buckets {
                let date = Date(timeIntervalSince1970: TimeInterval(bucket.time))
                guard calendar.isDate(date, inSameDayAs: startOfToday) else { continue }
                let hour = calendar.component(.hour, from: date)
                guard (0..<24).contains(hour) else { continue }
                result[hour] += bucket.usage.totalTokens
            }
        }
        return result
    }

    private func modelHourlyUsage(
        from payload: UsagePayload?,
        startOfToday: Date,
        calendar: Calendar
    ) -> [ModelHourlyUsage] {
        guard let payload else { return [] }
        var byModel: [String: [Int64]] = [:]
        for series in payload.series {
            var values = Array(repeating: Int64(0), count: 24)
            for bucket in series.buckets {
                let date = Date(timeIntervalSince1970: TimeInterval(bucket.time))
                guard calendar.isDate(date, inSameDayAs: startOfToday) else { continue }
                let hour = calendar.component(.hour, from: date)
                guard (0..<24).contains(hour) else { continue }
                values[hour] += bucket.usage.totalTokens
            }
            let existing = byModel[series.model] ?? Array(repeating: Int64(0), count: 24)
            byModel[series.model] = zip(existing, values).map(+)
        }
        return byModel
            .map { ModelHourlyUsage(model: $0.key, hourlyTokens: $0.value) }
            .sorted { lhs, rhs in
                let left = lhs.hourlyTokens.reduce(0, +)
                let right = rhs.hourlyTokens.reduce(0, +)
                return left == right ? lhs.model < rhs.model : left > right
            }
    }

    private func hourlyToolCalls(
        from payload: UsagePayload?,
        startOfToday: Date,
        calendar: Calendar
    ) -> [Int64] {
        var result = Array(repeating: Int64(0), count: 24)
        guard let payload else { return result }
        for series in payload.functionSeries ?? [] where series.model == "server-tool-search" {
            for bucket in series.buckets {
                let date = Date(timeIntervalSince1970: TimeInterval(bucket.time))
                guard calendar.isDate(date, inSameDayAs: startOfToday) else { continue }
                let hour = calendar.component(.hour, from: date)
                guard (0..<24).contains(hour) else { continue }
                result[hour] += Int64(bucket.usage.functionCall)
            }
        }
        return result
    }

    private func dailyToolCalls(
        from payload: UsagePayload?,
        start: Date,
        count: Int,
        calendar: Calendar
    ) -> [Int64] {
        var result = Array(repeating: Int64(0), count: count)
        guard let payload else { return result }
        for series in payload.functionSeries ?? [] where series.model == "server-tool-search" {
            for bucket in series.buckets {
                let day = calendar.startOfDay(
                    for: Date(timeIntervalSince1970: TimeInterval(bucket.time))
                )
                guard let index = calendar.dateComponents([.day], from: start, to: day).day,
                      (0..<count).contains(index) else { continue }
                result[index] += Int64(bucket.usage.functionCall)
            }
        }
        return result
    }

    private func monthUsage(
        amount: UsagePayload?,
        cost: CostPayload?,
        currency: String,
        monthStart: Date,
        monthEnd: Date,
        calendar: Calendar
    ) -> MonthUsage {
        let dayCount = max(
            calendar.dateComponents([.day], from: monthStart, to: monthEnd).day ?? 0,
            0
        )
        var result = MonthUsage(
            stat: UsageStat(),
            dailyTokens: Array(repeating: Int64(0), count: dayCount),
            dailyCosts: Array(repeating: 0.0, count: dayCount),
            dailyToolCalls: Array(repeating: Int64(0), count: dayCount)
        )
        guard dayCount > 0 else { return result }

        if let amount {
            for series in amount.series {
                for bucket in series.buckets {
                    let day = calendar.startOfDay(
                        for: Date(timeIntervalSince1970: TimeInterval(bucket.time))
                    )
                    guard let index = calendar.dateComponents(
                        [.day], from: monthStart, to: day
                    ).day, (0..<dayCount).contains(index) else { continue }
                    let tokens = bucket.usage.totalTokens
                    result.stat.tokens += tokens
                    result.stat.requests += bucket.usage.request
                    result.stat.cacheHitTokens += Int64(bucket.usage.promptCacheHitToken)
                    result.stat.cacheMissTokens += Int64(bucket.usage.promptCacheMissToken)
                    result.dailyTokens[index] += tokens
                }
            }
        }

        if let amount {
            for series in amount.functionSeries ?? [] where series.model == "server-tool-search" {
                for bucket in series.buckets {
                    let day = calendar.startOfDay(
                        for: Date(timeIntervalSince1970: TimeInterval(bucket.time))
                    )
                    guard let index = calendar.dateComponents(
                        [.day], from: monthStart, to: day
                    ).day, (0..<dayCount).contains(index) else { continue }
                    result.dailyToolCalls[index] += Int64(bucket.usage.functionCall)
                }
            }
        }

        if let cost {
            for currencyCost in cost.data where currencyCost.currency == currency {
                for series in currencyCost.series {
                    for bucket in series.buckets {
                        let value = Double(bucket.cost) ?? 0
                        let day = calendar.startOfDay(
                            for: Date(timeIntervalSince1970: TimeInterval(bucket.time))
                        )
                        guard let index = calendar.dateComponents(
                            [.day], from: monthStart, to: day
                        ).day, (0..<dayCount).contains(index) else { continue }
                        result.stat.cost += value
                        result.dailyCosts[index] += value
                    }
                }
            }
        }
        return result
    }

    private func hourlyCosts(
        from payload: CostPayload?,
        currency: String,
        startOfToday: Date,
        calendar: Calendar
    ) -> [Double] {
        var result = Array(repeating: 0.0, count: 24)
        guard let payload else { return result }
        for currencyCost in payload.data where currencyCost.currency == currency {
            for series in currencyCost.series {
                for bucket in series.buckets {
                    let date = Date(timeIntervalSince1970: TimeInterval(bucket.time))
                    guard calendar.isDate(date, inSameDayAs: startOfToday) else { continue }
                    let hour = calendar.component(.hour, from: date)
                    guard (0..<24).contains(hour) else { continue }
                    result[hour] += Double(bucket.cost) ?? 0
                }
            }
        }
        return result
    }

    private func preferredCurrency(summary: SummaryPayload, cost: CostPayload) -> String {
        let walletCurrencies = (summary.normalWallets + summary.bonusWallets).map(\.currency)
        if walletCurrencies.contains("CNY") { return "CNY" }
        if walletCurrencies.contains("USD") { return "USD" }
        if let first = walletCurrencies.first { return first }
        return cost.data.first?.currency ?? "CNY"
    }

    private func walletBalance(_ wallets: [Wallet], currency: String) -> Double {
        wallets
            .filter { $0.currency == currency }
            .compactMap { Double($0.balance) }
            .reduce(0, +)
    }
}

// MARK: - Formatting

enum PulseFormat {
    static func symbol(for currency: String) -> String {
        switch currency {
        case "CNY": return "¥"
        case "USD": return "$"
        default: return currency + " "
        }
    }

    static func money(_ value: Double, currency: String) -> String {
        symbol(for: currency) + decimalString(value, minimumFractionDigits: 2, maximumFractionDigits: 2)
    }

    static func compactMoney(_ value: Double) -> String {
        if value >= 1_000 {
            return String(format: "%.1fk", value / 1_000)
        }
        if value >= 100 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.2f", value)
    }

    static func tokens(_ value: Int64) -> String {
        let number = Double(value)
        if number >= 1_000_000_000 {
            return String(format: "%.2fB", number / 1_000_000_000)
        }
        if number >= 10_000_000 {
            return String(format: "%.1fM", number / 1_000_000)
        }
        if number >= 1_000_000 {
            return String(format: "%.2fM", number / 1_000_000)
        }
        if number >= 1_000 {
            return String(format: "%.1fK", number / 1_000)
        }
        return "\(value)"
    }

    static func cacheRate(_ value: Double?) -> String {
        guard let value else { return "—" }
        let percent = value * 100
        if percent >= 99.95 { return "100%" }
        return String(format: "%.1f%%", percent)
    }

    static func requests(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    static func decimalString(
        _ value: Double,
        minimumFractionDigits: Int,
        maximumFractionDigits: Int
    ) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        formatter.groupingSeparator = ","
        formatter.minimumFractionDigits = minimumFractionDigits
        formatter.maximumFractionDigits = maximumFractionDigits
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}
