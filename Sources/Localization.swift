import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case chinese
    case traditionalChinese
    case english

    var id: String { rawValue }

    var label: String {
        switch self {
        case .chinese: return "中文"
        case .traditionalChinese: return "繁體中文"
        case .english: return "English"
        }
    }

    var locale: Locale {
        switch self {
        case .chinese: return Locale(identifier: "zh-Hans")
        case .traditionalChinese: return Locale(identifier: "zh-Hant")
        case .english: return Locale(identifier: "en")
        }
    }
}

enum L10n {
    static var language: AppLanguage = .chinese

    static func t(_ key: String) -> String {
        switch language {
        case .chinese:
            return key
        case .traditionalChinese:
            return traditionalize(key)
        case .english:
            return english[key] ?? key
        }
    }

    static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: t(key), arguments: args)
    }

    private static let traditionalPhrases: [(String, String)] = [
        ("刷新频率", "重新整理頻率"),
        ("数据源", "資料來源"),
        ("数据", "資料"),
        ("设置", "設定"),
        ("刷新", "重新整理"),
        ("账号", "帳號"),
        ("登录", "登入"),
        ("账单", "帳單"),
        ("连接", "連線"),
        ("网络", "網路"),
        ("用户", "使用者"),
        ("默认", "預設"),
        ("令牌", "權杖"),
        ("缓存", "快取"),
        ("分钟", "分鐘"),
        ("外观", "外觀"),
        ("夜间", "夜間"),
        ("跟随系统", "跟隨系統"),
        ("充值", "儲值"),
        ("官方说明", "官方說明"),
        ("价格规则", "價格規則"),
        ("峰价", "峰價"),
        ("谷价中", "谷價中"),
        ("距谷价", "距谷價"),
        ("谷价", "谷價"),
        ("余", "餘"),
    ]

    private static func traditionalize(_ key: String) -> String {
        var value = key
        for (source, target) in traditionalPhrases {
            value = value.replacingOccurrences(of: source, with: target)
        }
        return value.applyingTransform(
            StringTransform("Simplified-Traditional"),
            reverse: false
        ) ?? value
    }

    private static let english: [String: String] = [
        "今日": "Today",
        "使用": "Usage",
        "使用记录": "Usage history",
        "总成本": "Total cost",
        "平台累计": "Platform lifetime",
        "模型": "Models",
        "累计 Token": "Total tokens",
        "日均 Token": "Daily tokens",
        "悬停查看每天详情": "Hover a day for details",
        "未超过": "Below baseline",
        "超过": "Above baseline",
        "超过 1.5×": "Above 1.5×",
        "超过 2×": "Above 2×",
        "超过 5×": "Above 5×",
        "超过 10×": "Above 10×",
        "颜色表示峰时 / 谷时 token 占比，亮度表示相对基准的成本": "Hue is the peak/off-peak token mix; brightness is cost vs baseline",
        "未达": "Below",
        "全部记录": "All time",
        "最近 12 周": "Last 12 weeks",
        "每日基准成本": "Daily baseline cost",
        "达到基准后热力饱满，超过更亮；未达到不告警": "Reach the baseline for a full tile; above it glows brighter, below it stays calm",
        "每日数据会保存在本机；平台接口只保留最近 31 天，超出后仍保留历史": "Daily data is saved locally; the platform only keeps 31 days",
        "基准": "Baseline",
        "在设置中修改每日基准成本": "Change the daily baseline in Settings",
        "累计成本": "Total cost",
        "日均成本": "Daily average",
        "达标天数": "Days reached",
        "达标线": "Baseline",
        "共": "of",
        "天记录": "days recorded",
        "单日最高": "Peak day",
        "每天成本": "Daily cost",
        "未达基准": "Below",
        "达到": "Reached",
        "记录自": "Tracked since",
        "每日数据保存在本机；平台接口只保留最近 31 天": "Daily data is saved locally; the platform keeps only 31 days",
        "暂无记录": "No record",
        "剩余": "left",
        "近 7 天": "Last 7 days",
        "近 30 天": "Last 30 days",
        "本月": "This month",
        "上月": "Last month",
        "7 天": "7D",
        "30 天": "30D",
        "概览": "Overview",
        "价格": "Pricing",
        "峰": "Peak",
        "谷": "Off-peak",
        "峰价": "Peak",
        "谷价": "Off-peak",
        "谷价中": "Off-peak",
        "距谷价": "Peak",
        "距峰价": "Off-peak",
        "系统": "System",
        "日间": "Light",
        "夜间": "Dark",
        "2 分钟": "2 min",
        "5 分钟": "5 min",
        "30 秒": "30 s",
        "当前谷价": "Current off-peak",
        "当前高峰价": "Current peak",
        "高峰价": "Peak",
        "最高": "Max",
        "最高单日": "Peak day",
        "统计": "Stats",
        "日均": "Daily avg",
        "边缘/光晕 = 成本等级 · B/M/K = 当日 token 量级": "Edge/glow = cost tier · B/M/K = daily volume",
        "均值": "Avg",
        "次": "calls",
        "今日消耗": "Today",
        "可用余额": "Available balance",
        "累计消耗": "Lifetime spend",
        "充值": "Top-up",
        "赠送": "Granted",
        "分钟刷新": "min refresh",
        "秒刷新": "s refresh",
        "用量概览": "Usage overview",
        "全部 API Key": "All API keys",
        "周期": "Period",
        "请求": "Requests",
        "成本": "Cost",
        "模型调用": "Model calls",
        "峰价时段占": "Peak share",
        "缓存命中": "Cache hit",
        "未命中": "Miss",
        "输出": "Output",
        "元 / 百万 tok": "CNY / M tok",
        "当前时段价格": "Current pricing",
        "官方说明": "Official pricing",
        "设置": "Settings",
        "数据与刷新": "Data & refresh",
        "数据源": "Data source",
        "DeepSeek Harness 登录状态": "DeepSeek Harness login",
        "令牌仅在本机读取，应用不另存": "Token is read locally and never stored by the app",
        "已连接": "Connected",
        "未找到": "Not found",
        "刷新频率": "Refresh rate",
        "面板": "Panel",
        "拖动缩略窗可调整位置": "Drag the compact window to move it",
        "外观": "Appearance",
        "语言": "Language",
        "tok 缩略图": "tok chart",
        "成本图表": "Cost chart",
        "工具曲线": "Tool curve",
        "概览周期": "Overview periods",
        "关于": "About",
        "原生 macOS 悬浮窗 · 数据来自 DeepSeek 平台账单": "Native macOS widget · Data from DeepSeek Platform",
        "小字为高峰价": "Small text: peak price",
        "小字为谷价": "Small text: off-peak price",
        "谷价约为高峰价 5 折": "Off-peak is about 50% of peak",
        "高峰价与谷价": "Peak and off-peak",
        "其余全部时间，约为高峰价 5 折": "All other times, about 50% of peak",
        "周一至周五 09:00–12:00、14:00–18:00，法定节假日除外": "Mon–Fri 09:00–12:00, 14:00–18:00, excluding public holidays",
        "内置 2026–2027 节假日安排 · 官方牌价 2026-08-17 生效 · 实际扣费以平台账单为准": "2026–2027 holidays included · Official rates effective 2026-08-17 · Billing follows the platform",
        "打开 DeepSeek 官方价格说明": "Open official DeepSeek pricing",
        "打开 DeepSeek 用量页": "Open DeepSeek usage",
        "当前价格时段与距离下一个时段的剩余时间": "Current pricing period and remaining time",
        "拖动移动位置": "Drag to move",
        "点击桌面其他位置可关闭详情": "Click elsewhere to close",
        "余额 · 用量 · 价格": "Balance · Usage · Pricing",
        "正在读取 DeepSeek 账单…": "Reading DeepSeek billing…",
        "重试": "Retry",
        "读取失败": "Read failed",
        "关闭详情": "Close details",
        "打开详情": "Open details",
        "显示缩略窗": "Show compact widget",
        "开发": "Developer",
        "隐藏缩略窗": "Hide compact widget",
        "立即刷新": "Refresh now",
        "峰谷": "Peak / off-peak",
        "峰时": "Peak",
        "谷时": "Off-peak",
        "今日分段数据暂不可用": "Today's peak/off-peak split is unavailable",
        "暂无模型调用数据": "No model calls yet",
        "重新载入最新构建": "Reload latest build",
        "自动热更新": "Auto hot reload",
        "设置…": "Settings…",
        "退出 DeepSeek Pulse": "Quit DeepSeek Pulse",
        "未找到 DSH 登录状态": "DSH login not found",
        "已保留上次读取的数据，稍后会自动重试。": "Showing the last data; retrying automatically.",
        "已保留上次读取的数据，可稍后重试。": "Showing the last data; try again later.",

        "天": "d",
        "同步中": "Syncing",
        "未连接": "Disconnected",
        "离线": "Offline",
        "请稍后重试。": "Please try again later.",
        "DSH 登录已过期": "DSH login expired",
        "请求太频繁，稍后自动重试": "Too many requests; retrying automatically",
        "网络连接失败": "Network connection failed",
        "请先在 DeepSeek Harness 中登录 DeepSeek 账号，再回到这里刷新。": "Sign in to DeepSeek in DeepSeek Harness, then refresh here.",
        "请在 DeepSeek Harness 的账号设置中重新登录，然后刷新。": "Sign in again in DeepSeek Harness settings, then refresh.",
        "请检查网络连接；已显示上次成功读取的数据。": "Check your connection; showing the last successful data.",
        "谷价时段": "Off-peak window",
        "谷价进行中": "Off-peak active",
        "小字为": "Small text: ",


        "跟随系统": "System",
        "自动跟随 macOS 外观": "Follow the macOS appearance",
        "始终使用浅色面板": "Always use the light panel",
        "始终使用深色面板": "Always use the dark panel",
        "高峰": "Peak",

        "查看价格倒计时": "View pricing countdown",
        "价格规则": "Price rules",
        "作者": "Author",
    ]
}

func L(_ key: String) -> String { L10n.t(key) }
