import AppKit
import Combine
import SwiftUI

enum WidgetLayout {
    static let compactFullWidth: CGFloat = 300
    static let compactMinimalWidth: CGFloat = 230
    static let detailSize = CGSize(width: 364, height: 560)

    static func compactWidth(expanded: Bool) -> CGFloat {
        expanded ? compactFullWidth : compactMinimalWidth
    }

    static func compactHeight(expanded: Bool) -> CGFloat {
        expanded ? 144 : 60
    }
}

enum WidgetPresentation {
    case compact
    case detail
}

enum PulseTheme {
    static let accent = adaptive(
        light: NSColor(srgbRed: 0.24, green: 0.36, blue: 0.91, alpha: 1),
        dark: NSColor(srgbRed: 0.49, green: 0.58, blue: 1.00, alpha: 1)
    )
    static let accentText = adaptive(
        light: NSColor(srgbRed: 0.15, green: 0.26, blue: 0.78, alpha: 1),
        dark: NSColor(srgbRed: 0.64, green: 0.71, blue: 1.00, alpha: 1)
    )
    static let cyan = adaptive(
        light: NSColor(srgbRed: 0.05, green: 0.56, blue: 0.65, alpha: 1),
        dark: NSColor(srgbRed: 0.39, green: 0.90, blue: 1.00, alpha: 1)
    )
    static let green = adaptive(
        light: NSColor(srgbRed: 0.10, green: 0.56, blue: 0.35, alpha: 1),
        dark: NSColor(srgbRed: 0.36, green: 0.91, blue: 0.66, alpha: 1)
    )
    static let orange = adaptive(
        light: NSColor(srgbRed: 0.70, green: 0.35, blue: 0.00, alpha: 1),
        dark: NSColor(srgbRed: 1.00, green: 0.71, blue: 0.37, alpha: 1)
    )
    static let textPrimary = Color.primary
    static let textSecondary = Color.primary.opacity(0.72)
    static let textTertiary = Color.primary.opacity(0.48)

    /// Two-level numeric color system. Large numbers use the "primary" pair;
    /// small secondary values (daily averages, peak/off detail, recharge/granted)
    /// use the "secondary" pair so the hierarchy can never drift per-card.
    static let moneyPrimary = PulseTheme.green
    static let moneySecondary = PulseTheme.accentText
    static let tokenPrimary = Color.primary
    static let tokenSecondary = Color.primary.opacity(0.60)
    static let cardFill = Color.primary.opacity(0.060)
    static let cardStroke = Color.primary.opacity(0.10)
    static let tokenLineStart = adaptive(
        light: NSColor(srgbRed: 0.00, green: 0.62, blue: 0.74, alpha: 1),
        dark: NSColor(srgbRed: 0.37, green: 0.90, blue: 1.00, alpha: 1)
    )
    static let tokenLineEnd = adaptive(
        light: NSColor(srgbRed: 0.25, green: 0.31, blue: 0.88, alpha: 1),
        dark: NSColor(srgbRed: 0.62, green: 0.70, blue: 1.00, alpha: 1)
    )
    static let panelScrim = adaptive(
        light: NSColor(srgbRed: 1.00, green: 1.00, blue: 1.00, alpha: 0.30),
        dark: NSColor(srgbRed: 0.02, green: 0.03, blue: 0.07, alpha: 0.54)
    )

    private static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

struct WidgetView: View {
    @ObservedObject var store: PulseStore
    let presentation: WidgetPresentation
    @Namespace private var glassNamespace

    var body: some View {
        Group {
            if #available(macOS 26.0, *) {
                GlassEffectContainer(spacing: 8) {
                    content
                        .background {
                            panelShape
                                .fill(PulseTheme.panelScrim)
                        }
                        .glassEffect(
                            .regular,
                            in: panelShape
                        )
                        .glassEffectID("deepseek-pulse-panel", in: glassNamespace)
                }
            } else {
                content
                    .background(WidgetBackground())
                    .clipShape(panelShape)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .clipShape(panelShape)
        .contentShape(Rectangle())
        .environment(\.locale, store.language.locale)
        .animation(.easeInOut(duration: 0.25), value: store.appearance)
    }

    private var panelShape: RoundedRectangle {
        RoundedRectangle(
            cornerRadius: presentation == .detail ? 24 : 21,
            style: .continuous
        )
    }

    @ViewBuilder
    private var content: some View {
        switch presentation {
        case .compact:
            CompactView(store: store)
        case .detail:
            ExpandedView(store: store)
        }
    }
}

// MARK: - Background

private struct WidgetBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            VisualEffectView(
                material: colorScheme == .dark ? .hudWindow : .popover,
                blendingMode: .behindWindow
            )

            if colorScheme == .dark {
                Color(hex: 0x070B14, opacity: 0.82)
                LinearGradient(
                    colors: [
                        Color(hex: 0x162344, opacity: 0.70),
                        Color(hex: 0x080D18, opacity: 0.93),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [PulseTheme.accent.opacity(0.2), .clear],
                    center: .topTrailing,
                    startRadius: 0,
                    endRadius: 290
                )
            } else {
                Color(hex: 0xF7FAFF, opacity: 0.68)
                LinearGradient(
                    colors: [
                        Color(hex: 0xFFFFFF, opacity: 0.64),
                        Color(hex: 0xE6EDFF, opacity: 0.82),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [PulseTheme.accent.opacity(0.13), .clear],
                    center: .topTrailing,
                    startRadius: 0,
                    endRadius: 280
                )
            }

            RadialGradient(
                colors: [PulseTheme.cyan.opacity(colorScheme == .dark ? 0.055 : 0.035), .clear],
                center: .bottomLeading,
                startRadius: 0,
                endRadius: 220
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Compact

private struct CompactView: View {
    @ObservedObject var store: PulseStore

    @State private var balanceDelta: Double = 0
    @State private var balanceEffectTrigger = 0
    @State private var priceEffectTrigger = 0
    @State private var priceEffectPeriod: PricePeriod = .offPeak
    @State private var pricePop = false
    @State private var pricePopTask: Task<Void, Never>?

    private var snapshot: PulseSnapshot? { store.snapshot }

    private var hasChartData: Bool {
        chartPoints.contains { $0 > 0 } || chartTotal > 0
    }

    var body: some View {
        let expanded = store.compactExpanded

        ZStack {
            PointerGlow(tracker: store.pointer)

            VStack(spacing: 0) {
                if expanded {
                    regularHeader

                    if let snapshot, hasChartData {
                        TokenChartSummary(
                            period: store.tokenChartPeriod,
                            values: chartPoints,
                            total: chartTotal,
                            peakFlags: peakFlags
                        )
                        .padding(.horizontal, 14)
                        .padding(.top, 2)
                        .frame(height: 42)

                        if snapshot.today.tokens > 0 || snapshot.today.cost > 0.000001 {
                            CompactTodaySplit(snapshot: snapshot, now: store.clockNow, language: store.language)
                                .padding(.horizontal, 14)
                                .frame(height: 36)
                        } else {
                            Color.clear
                                .frame(height: 36)
                        }
                    } else if snapshot != nil {
                        Text(L("暂无模型调用数据"))
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(PulseTheme.textTertiary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 78)
                    } else {
                        TokenChartSummary(
                            period: store.tokenChartPeriod,
                            values: chartPoints,
                            total: nil,
                            peakFlags: peakFlags
                        )
                        .padding(.horizontal, 14)
                        .padding(.top, 2)
                        .frame(height: 42)

                        Color.clear
                            .frame(height: 36)
                    }
                } else {
                    minimalHeader
                        .padding(.horizontal, 14)
                        .frame(maxHeight: .infinity)
                }

                Spacer(minLength: 0)
            }
            .padding(.bottom, expanded ? 12 : 0)
            .frame(height: WidgetLayout.compactHeight(expanded: expanded))
            .animation(.easeInOut(duration: 0.2), value: store.tokenChartPeriod)

            PriceTransitionEffect(period: priceEffectPeriod, trigger: priceEffectTrigger)
            BalanceIncreaseEffect(
                delta: balanceDelta,
                trigger: balanceEffectTrigger,
                currency: snapshot?.currency ?? "CNY"
            )

            PointerRipple(tracker: store.pointer)
        }
        .onChange(of: snapshot?.balance) { oldValue, newValue in
            guard let oldValue, let newValue, newValue > oldValue + 0.005 else { return }
            balanceDelta = newValue - oldValue
            balanceEffectTrigger += 1
        }
        .onChange(of: pricePeriod) { oldValue, newValue in
            guard oldValue != newValue else { return }
            priceEffectPeriod = newValue
            priceEffectTrigger += 1
            pulsePriceInline()
        }
        .onAppear {
            runEffectDemoIfNeeded()
        }
        .onDisappear {
            pricePopTask?.cancel()
        }
    }

    private var regularHeader: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text("今日消耗")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(PulseTheme.textTertiary)
                Spacer(minLength: 4)
                Text("余额")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(PulseTheme.textTertiary)
                Circle()
                    .fill(statusColor)
                    .frame(width: 5, height: 5)
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(todayCostText)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(PulseTheme.moneyPrimary)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text(minimalTodayTokensText)
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(PulseTheme.tokenPrimary)
                            .contentTransition(.numericText())
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text("tok")
                            .font(.system(size: 6.2, weight: .medium))
                            .foregroundStyle(PulseTheme.textTertiary)
                    }
                }
                Spacer(minLength: 6)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(symbol)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.5))
                    Text(balanceText)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(PulseTheme.textPrimary)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    priceInline
                        .padding(.leading, 3)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .frame(height: 54, alignment: .top)
    }

    private var minimalLabelColumnWidth: CGFloat {
        store.language == .english ? 38 : 24
    }

    private var minimalHeader: some View {
        let state = PriceSchedule.state(at: priceDisplayNow)
        let statusColor = state.period == .peak ? PulseTheme.orange : PulseTheme.green

        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("今日")
                    .font(.system(size: 8.2, weight: .medium))
                    .foregroundStyle(PulseTheme.textSecondary)
                    .frame(width: minimalLabelColumnWidth, alignment: .leading)
                Text(todayCostText)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(PulseTheme.moneyPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: 62, alignment: .leading)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(minimalTodayTokensText)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(PulseTheme.tokenPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("tok")
                        .font(.system(size: 6.4, weight: .medium))
                        .foregroundStyle(PulseTheme.textTertiary)
                }
                .padding(.leading, 6)
            }

            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("余额")
                    .font(.system(size: 8.2, weight: .medium))
                    .foregroundStyle(PulseTheme.textSecondary)
                    .frame(width: minimalLabelColumnWidth, alignment: .leading)
                Text(minimalBalanceText)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(PulseTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: 62, alignment: .leading)
                Spacer(minLength: 4)
                HStack(spacing: 2) {
                    Image(systemName: state.period == .peak ? "clock" : "leaf")
                        .font(.system(size: 7.2, weight: .semibold))
                    Text(state.period == .peak ? L("峰时") : L("谷时"))
                        .font(.system(size: 7.8, weight: .semibold))
                    Text("·")
                        .font(.system(size: 6.8, weight: .medium))
                    Text(L("剩余"))
                        .font(.system(size: 6.8, weight: .medium))
                    Text(state.minimalRemainingText)
                        .font(.system(size: 7.8, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundStyle(statusColor)
                .lineLimit(1)
                .fixedSize()
            }

        }
    }

    private var priceInline: some View {
        CompactPriceInline(now: priceDisplayNow)
            .scaleEffect(pricePop ? 1.16 : 1)
            .shadow(color: priceColor.opacity(pricePop ? 0.55 : 0), radius: 5)
            .animation(.spring(response: 0.28, dampingFraction: 0.55), value: pricePop)
    }

    private var minimalBalanceText: String {
        guard let snapshot else { return "—" }
        return PulseFormat.money(snapshot.balance, currency: snapshot.currency)
    }

    private var minimalTodayTokensText: String {
        guard let snapshot else { return "—" }
        return PulseFormat.tokens(snapshot.today.tokens)
    }

    private var symbol: String {
        PulseFormat.symbol(for: snapshot?.currency ?? "CNY")
    }

    private var balanceText: String {
        guard let snapshot else { return "—" }
        return PulseFormat.decimalString(
            snapshot.balance,
            minimumFractionDigits: 2,
            maximumFractionDigits: 2
        )
    }

    private var todayCostText: String {
        guard let snapshot else { return "—" }
        return PulseFormat.money(snapshot.today.cost, currency: snapshot.currency)
    }

    private var chartPoints: [Int64] {
        guard let snapshot else { return [] }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = PriceSchedule.timeZone
        switch store.tokenChartPeriod {
        case .today:
            let hour = calendar.component(.hour, from: store.clockNow)
            let count = max(2, min(24, hour + 1))
            var values = Array(snapshot.hourlyTokens.prefix(count))
            if values.count < 2 {
                values.append(0)
            }
            return values
        case .last7:
            return Array(snapshot.dailyTokens.suffix(7))
        case .last30:
            return snapshot.dailyTokens
        case .thisMonth:
            let day = calendar.component(.day, from: store.clockNow)
            return Array(snapshot.thisMonth.dailyTokens.prefix(day))
        case .lastMonth:
            return snapshot.lastMonth.dailyTokens
        }
    }

    /// Peak/off-peak flags for the fixed 00–24 hourly axis; nil for daily periods.
    private var peakFlags: [Bool]? {
        guard store.tokenChartPeriod == .today else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = PriceSchedule.timeZone
        return (0..<24).map { hour in
            let date = calendar.date(
                bySettingHour: hour,
                minute: 0,
                second: 0,
                of: store.clockNow
            ) ?? store.clockNow
            return PriceSchedule.state(at: date).period == .peak
        }
    }

    private var chartTotal: Int64 {
        chartPoints.reduce(0, +)
    }

    private var priceDisplayNow: Date {
        if ProcessInfo.processInfo.environment["PULSE_EFFECT_DEMO"] == "price_peak" {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = PriceSchedule.timeZone
            return calendar.date(bySettingHour: 17, minute: 30, second: 0, of: store.clockNow)
                ?? store.clockNow
        }
        return store.clockNow
    }

    private var pricePeriod: PricePeriod {
        PriceSchedule.state(at: store.clockNow).period
    }

    private var priceColor: Color {
        pricePeriod.isPeak ? PulseTheme.orange : PulseTheme.green
    }

    private func pulsePriceInline() {
        pricePop = true
        pricePopTask?.cancel()
        pricePopTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 520_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                pricePop = false
            }
        }
    }

    /// Debug-only hook used to capture the two effects without waiting for a
    /// real recharge or a real 09:00 / 18:00 boundary.
    private func runEffectDemoIfNeeded() {
        guard let demo = ProcessInfo.processInfo.environment["PULSE_EFFECT_DEMO"] else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            switch demo {
            case "balance":
                balanceDelta = 25
                balanceEffectTrigger += 1
            case "price_peak":
                priceEffectPeriod = .peak
                priceEffectTrigger += 1
                pulsePriceInline()
            case "price_off":
                priceEffectPeriod = .offPeak
                priceEffectTrigger += 1
                pulsePriceInline()
            default:
                break
            }
        }
    }

    private var statusColor: Color {
        if store.error != nil { return PulseTheme.orange }
        if store.isLoading { return PulseTheme.accent }
        return PulseTheme.green
    }
}

private struct PointerGlow: View {
    @ObservedObject var tracker: PointerTracker
    @Environment(\.colorScheme) private var colorScheme

    private var core: Color {
        colorScheme == .dark ? .white : PulseTheme.accentText
    }

    var body: some View {
        GeometryReader { proxy in
            if let point = tracker.location {
                ZStack {
                    // Faint oscilloscope scan line: tracks the pointer exactly.
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    .clear,
                                    PulseTheme.cyan.opacity(0.07),
                                    PulseTheme.cyan.opacity(0.12),
                                    PulseTheme.cyan.opacity(0.07),
                                    .clear,
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: proxy.size.width, height: 0.8)
                        .blur(radius: 0.4)
                        .position(x: proxy.size.width / 2, y: point.y)

                    // Wide phosphor halo: locked to the cursor, no positional lag.
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [PulseTheme.cyan.opacity(0.16), .clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: 34
                            )
                        )
                        .frame(width: 68, height: 68)
                        .blur(radius: 10)
                        .position(point)

                    // Tight halo + bright core: also locked to the cursor.
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [core.opacity(0.26), .clear],
                                    center: .center,
                                    startRadius: 0,
                                    endRadius: 13
                                )
                            )
                            .frame(width: 26, height: 26)
                            .blur(radius: 3)

                        Circle()
                            .fill(core.opacity(0.92))
                            .frame(width: 2.6, height: 2.6)
                            .shadow(color: PulseTheme.cyan.opacity(0.9), radius: 4)
                    }
                    .position(point)
                }
                .blendMode(colorScheme == .dark ? .plusLighter : .normal)
                .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct PointerRipple: View {
    @ObservedObject var tracker: PointerTracker
    @Environment(\.colorScheme) private var colorScheme

    private var core: Color {
        colorScheme == .dark ? .white : PulseTheme.accentText
    }

    var body: some View {
        GeometryReader { proxy in
            if let point = tracker.location, !tracker.isMoving {
                RippleRings(color: core)
                    .position(point)
                    .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct RippleRings: View {
    let color: Color
    @State private var now = Date()
    private let ticker = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    var body: some View {
        let t = now.timeIntervalSinceReferenceDate
        ZStack {
            ring(phase: t)
            ring(phase: t + 0.55)
        }
        .onReceive(ticker) { now = $0 }
        .allowsHitTesting(false)
    }

    private func ring(phase t: TimeInterval) -> some View {
        let p = (t / 1.6).truncatingRemainder(dividingBy: 1)
        return Circle()
            .stroke(color.opacity(0.32), lineWidth: 0.9)
            .frame(width: 18, height: 18)
            .scaleEffect(0.7 + p * 2.3)
            .opacity((1 - p) * 0.5)
    }
}

private struct TokenChartSummary: View {
    let period: TokenChartPeriod
    let values: [Int64]
    let total: Int64?
    let peakFlags: [Bool]?

    var body: some View {
        let isToday = period == .today
        VStack(spacing: 1) {
            if !isToday {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(total.map(PulseFormat.tokens) ?? "—")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(PulseTheme.tokenLineEnd)
                    Text("tok")
                        .font(.system(size: 7.2, weight: .medium))
                        .foregroundStyle(PulseTheme.textTertiary)
                    Text("· \(period.compactTitle)")
                        .font(.system(size: 7.2, weight: .regular))
                        .foregroundStyle(PulseTheme.textTertiary)
                    Spacer(minLength: 4)
                }
            }

            TokenSparkline(
                values: values,
                peakFlags: peakFlags,
                slotCount: isToday ? 24 : nil
            )
            .frame(height: 20)

            if isToday {
                HStack(spacing: 0) {
                    axisText("00")
                    Spacer(minLength: 0)
                    axisText("06")
                    Spacer(minLength: 0)
                    axisText("12")
                    Spacer(minLength: 0)
                    axisText("18")
                    Spacer(minLength: 0)
                    axisText("24")
                }
                .padding(.horizontal, 0.5)
                .frame(height: 8)
            }
        }
    }

    private func axisText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 6.1, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(PulseTheme.textTertiary.opacity(0.8))
    }
}

struct TokenSparkline: View {
    let values: [Int64]
    let peakFlags: [Bool]?
    var slotCount: Int? = nil
    @State private var pulseProgress: CGFloat = 1

    private var slots: Int {
        max(slotCount ?? values.count, values.count, 1)
    }

    private func firePulse() {
        pulseProgress = 0
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 1.15)) {
                pulseProgress = 1
            }
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let rect = CGRect(origin: .zero, size: proxy.size)
            let endpoint = TokenChartGeometry.points(
                for: values,
                in: rect,
                slotCount: slotCount
            ).last

            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: rect.maxY - 1))
                    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 1))
                }
                .stroke(Color.primary.opacity(0.055), lineWidth: 0.5)

                Canvas { context, size in
                    guard values.count >= 2 else { return }
                    let area = TokenAreaShape(values: values, slotCount: slotCount)
                        .path(in: CGRect(origin: .zero, size: size))
                    context.clip(to: area)

                    var dots = Path()
                    let step: CGFloat = 4.0
                    var y = size.height - 2
                    while y > 0 {
                        var x: CGFloat = 1
                        while x < size.width {
                            dots.addEllipse(
                                in: CGRect(x: x - 0.8, y: y - 0.8, width: 1.6, height: 1.6)
                            )
                            x += step
                        }
                        y -= step
                    }
                    context.fill(
                        dots,
                        with: .linearGradient(
                            Gradient(colors: [
                                PulseTheme.tokenLineStart.opacity(0.42),
                                PulseTheme.tokenLineEnd.opacity(0.18),
                            ]),
                            startPoint: CGPoint(x: 0, y: size.height),
                            endPoint: CGPoint(x: 0, y: 0)
                        )
                    )
                }

                if let peakFlags, !peakFlags.isEmpty, peakFlags.count == slots {
                    Canvas { context, size in
                        let slot = size.width / CGFloat(peakFlags.count)
                        for (index, peak) in peakFlags.enumerated() {
                            let rect = CGRect(
                                x: CGFloat(index) * slot + 0.5,
                                y: size.height - 2.8,
                                width: max(0, slot - 0.9),
                                height: 1.6
                            )
                            context.fill(
                                Path(roundedRect: rect, cornerRadius: 0.8),
                                with: .color(
                                    (peak ? PulseTheme.orange : PulseTheme.green).opacity(0.55)
                                )
                            )
                        }
                    }
                    .allowsHitTesting(false)
                }

                if values.count >= 2 {
                    TokenCurveShape(values: values, slotCount: slotCount)
                        .stroke(
                            LinearGradient(
                                colors: [PulseTheme.tokenLineStart, PulseTheme.tokenLineEnd],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
                        )

                    if let endpoint {
                        Circle()
                            .fill(PulseTheme.tokenLineEnd.opacity(0.16))
                            .frame(width: 7, height: 7)
                            .position(endpoint)
                        Circle()
                            .fill(PulseTheme.tokenLineEnd)
                            .frame(width: 3, height: 3)
                            .position(endpoint)

                        if pulseProgress < 0.999 {
                            let p = pulseProgress
                            let q = max(0, (p - 0.15) / 0.85)

                            Circle()
                                .stroke(
                                    PulseTheme.tokenLineEnd.opacity(0.55 * (1 - p)),
                                    lineWidth: 1.1
                                )
                                .frame(width: 6 + 20 * p, height: 6 + 20 * p)
                                .position(endpoint)

                            Circle()
                                .stroke(
                                    PulseTheme.cyan.opacity(0.34 * (1 - q)),
                                    lineWidth: 0.8
                                )
                                .frame(width: 4 + 12 * q, height: 4 + 12 * q)
                                .position(endpoint)

                            Circle()
                                .fill(PulseTheme.tokenLineEnd.opacity(0.32 * (1 - p)))
                                .frame(width: 8 + 12 * p, height: 8 + 12 * p)
                                .blur(radius: 2.5)
                                .position(endpoint)
                        }
                    }
                } else if values.count == 1, let endpoint {
                    Circle()
                        .fill(PulseTheme.tokenLineEnd.opacity(0.16))
                        .frame(width: 8, height: 8)
                        .position(endpoint)
                    Circle()
                        .fill(PulseTheme.tokenLineEnd)
                        .frame(width: 4, height: 4)
                        .position(endpoint)
                }
            }
            .onChange(of: values) { oldValue, newValue in
                guard oldValue != newValue, !newValue.isEmpty else { return }
                firePulse()
            }
        }
    }
}

private struct TokenCurveShape: Shape {
    let values: [Int64]
    var slotCount: Int? = nil

    func path(in rect: CGRect) -> Path {
        TokenChartGeometry.smoothPath(
            points: TokenChartGeometry.points(for: values, in: rect, slotCount: slotCount),
            in: rect
        )
    }
}

private struct TokenAreaShape: Shape {
    let values: [Int64]
    var slotCount: Int? = nil

    func path(in rect: CGRect) -> Path {
        let points = TokenChartGeometry.points(for: values, in: rect, slotCount: slotCount)
        var path = TokenChartGeometry.smoothPath(points: points, in: rect)
        guard points.count >= 2, let first = points.first, let last = points.last else {
            return path
        }
        path.addLine(to: CGPoint(x: last.x, y: rect.maxY))
        path.addLine(to: CGPoint(x: first.x, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private enum TokenChartGeometry {
    static func points(
        for values: [Int64],
        in rect: CGRect,
        slotCount: Int? = nil
    ) -> [CGPoint] {
        guard !values.isEmpty else { return [] }
        let count = values.count
        let slots = max(slotCount ?? count, count, 1)
        let maximum = max(values.max() ?? 0, 1)
        let bottomInset: CGFloat = 5
        let baseline = rect.maxY - bottomInset
        let availableHeight = max(rect.height - bottomInset - 2, 1)
        if count == 1 {
            let ratio = sqrt(Double(values[0]) / Double(maximum))
            let y = baseline - CGFloat(ratio) * availableHeight
            return [CGPoint(x: slotCount == nil ? rect.midX : rect.minX, y: y)]
        }
        let denominator = CGFloat(max(slots - 1, 1))
        return values.enumerated().map { index, value in
            let x = rect.minX + rect.width * CGFloat(index) / denominator
            let ratio = sqrt(Double(value) / Double(maximum))
            let y = baseline - CGFloat(ratio) * availableHeight
            return CGPoint(x: x, y: y)
        }
    }

    static func smoothPath(points: [CGPoint], in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        guard points.count >= 2 else { return path }

        let tension: CGFloat = 0.85
        for index in 0..<(points.count - 1) {
            let p0 = points[max(index - 1, 0)]
            let p1 = points[index]
            let p2 = points[index + 1]
            let p3 = points[min(index + 2, points.count - 1)]

            var control1 = CGPoint(
                x: p1.x + (p2.x - p0.x) / 6 * tension,
                y: p1.y + (p2.y - p0.y) / 6 * tension
            )
            var control2 = CGPoint(
                x: p2.x - (p3.x - p1.x) / 6 * tension,
                y: p2.y - (p3.y - p1.y) / 6 * tension
            )
            control1.y = min(max(control1.y, rect.minY), rect.maxY)
            control2.y = min(max(control2.y, rect.minY), rect.maxY)
            path.addCurve(to: p2, control1: control1, control2: control2)
        }
        return path
    }
}

private struct CompactPriceInline: View {
    let now: Date

    var body: some View {
        let state = PriceSchedule.state(at: now)
        let color = state.period == .peak ? PulseTheme.orange : PulseTheme.green

        HStack(spacing: 3) {
            Image(systemName: state.period == .peak ? "clock" : "leaf")
                .font(.system(size: 7.5, weight: .semibold))
                .foregroundStyle(color)
            Text(state.compactRemainingShort)
                .font(.system(size: 8, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(PulseTheme.textTertiary)
        }
        .help("当前价格时段与距离下一个时段的剩余时间")
    }
}

// MARK: - Expanded shell

private struct ExpandedView: View {
    @ObservedObject var store: PulseStore

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 12)
                .padding(.top, 13)
                .padding(.bottom, 8)

            if store.showSettings {
                SettingsView(store: store)
            } else {
                UsageHistoryView(store: store)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder
    private var header: some View {
        if store.showSettings {
            HStack(spacing: 9) {
                IconButton(systemName: "chevron.left", help: "返回") {
                    store.closeSettings()
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("设置")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(PulseTheme.textPrimary)
                    Text("数据与刷新")
                        .font(.system(size: 8.5))
                        .foregroundStyle(PulseTheme.textTertiary)
                }
                Spacer()
            }
        } else {
            HStack(spacing: 5) {
                LogoMark(size: 25)
                VStack(alignment: .leading, spacing: 0) {
                    Text("DeepSeek Pulse")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(PulseTheme.textPrimary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    Text("余额 · 用量")
                        .font(.system(size: 8.1))
                        .foregroundStyle(PulseTheme.textTertiary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                Spacer()
                PriceStatusPill(store: store)
                IconButton(systemName: "dollarsign", help: "打开 DeepSeek 用量页") {
                    if let url = URL(string: "https://platform.deepseek.com/usage") {
                        NSWorkspace.shared.open(url)
                    }
                }
                IconButton(
                    systemName: store.isLoading ? "arrow.triangle.2.circlepath" : "arrow.clockwise",
                    help: "立即刷新",
                    disabled: store.isLoading
                ) {
                    store.refresh(force: true)
                }
                IconButton(systemName: "gearshape", help: "设置") {
                    store.openSettings()
                }
            }
        }
    }
}

private struct PriceStatusPill: View {
    @ObservedObject var store: PulseStore

    var body: some View {
        let state = PriceSchedule.state(at: store.clockNow)
        let color = state.period == .peak ? PulseTheme.orange : PulseTheme.green

        HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 4, height: 4)
            Text(state.period == .peak ? "峰" : "谷")
                .font(.system(size: 7.0, weight: .semibold))
                .foregroundStyle(color)
            Text(state.countdownCompact)
                .font(.system(size: 7.4, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(PulseTheme.textPrimary.opacity(0.82))
                .contentTransition(.numericText())
                .animation(.snappy(duration: 0.28), value: state.countdownCompact)
        }
        .lineLimit(1)
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .background {
            Capsule(style: .continuous)
                .fill(color.opacity(0.10))
        }
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(color.opacity(0.16), lineWidth: 0.5)
        }
        .help("当前价格时段与距离下一个时段的剩余时间")
    }
}


// MARK: - Today peak / off-peak split

struct TodayPeriodSplit {
    var peakTokens: Int64 = 0
    var offTokens: Int64 = 0
    var peakCost: Double = 0
    var offCost: Double = 0
    /// Active hours in which this period consumed tokens. Each hourly bucket
    /// with a non-zero token count contributes one hour.
    var peakDuration: TimeInterval = 0
    var offDuration: TimeInterval = 0

    init(snapshot: PulseSnapshot, now: Date) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = PriceSchedule.timeZone
        let day = calendar.startOfDay(for: snapshot.updatedAt)
        let tokenCount = min(24, snapshot.hourlyTokens.count)
        guard tokenCount > 0 else { return }

        for hour in 0..<tokenCount {
            guard let date = calendar.date(byAdding: .hour, value: hour, to: day) else { continue }
            let tokens = snapshot.hourlyTokens[hour]
            let cost = hour < snapshot.hourlyCosts.count ? snapshot.hourlyCosts[hour] : 0
            if PriceSchedule.isPeak(date) {
                peakTokens += tokens
                peakCost += cost
                if tokens > 0 { peakDuration += 3600 }
            } else {
                offTokens += tokens
                offCost += cost
                if tokens > 0 { offDuration += 3600 }
            }
        }
    }

    var totalTokens: Int64 { peakTokens + offTokens }
    var totalCost: Double { peakCost + offCost }
    var totalDuration: TimeInterval { peakDuration + offDuration }
    var peakTimeShare: Double {
        guard totalDuration > 0 else { return 0 }
        return peakDuration / totalDuration
    }
    var peakTimePercent: Int {
        guard totalDuration > 0 else { return 0 }
        return Int((peakTimeShare * 100).rounded())
    }
    var offTimePercent: Int {
        guard totalDuration > 0 else { return 0 }
        return max(0, 100 - peakTimePercent)
    }
    var peakDurationText: String { Self.durationText(peakDuration) }
    var offDurationText: String { Self.durationText(offDuration) }

    static func durationText(_ seconds: TimeInterval) -> String {
        let totalMinutes = max(0, Int(seconds / 60))
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 {
            return minutes == 0 ? "\(hours)h" : "\(hours)h\(minutes)m"
        }
        return "\(minutes)m"
    }
}

/// Two compact rows at the bottom of the compact widget. Values mirror the
/// Overview's "today" peak / off-peak split.
private struct CompactTodaySplit: View {
    let snapshot: PulseSnapshot
    let now: Date
    let language: AppLanguage

    var body: some View {
        let split = TodayPeriodSplit(snapshot: snapshot, now: now)
        let hasData = split.totalTokens > 0 || split.totalCost > 0
        let costAvailable = split.totalCost > 0.000001 || snapshot.today.cost < 0.000001

        if hasData {
            VStack(spacing: 2) {
                row(
                    title: L("峰时"),
                    color: PulseTheme.orange,
                    tokens: split.peakTokens,
                    cost: split.peakCost,
                    durationText: split.peakDurationText,
                    percentText: "\(split.peakTimePercent)%",
                    costAvailable: costAvailable
                )
                row(
                    title: L("谷时"),
                    color: PulseTheme.green,
                    tokens: split.offTokens,
                    cost: split.offCost,
                    durationText: split.offDurationText,
                    percentText: "\(split.offTimePercent)%",
                    costAvailable: costAvailable
                )
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(PulseTheme.green.opacity(0.30))
                        Capsule(style: .continuous)
                            .fill(PulseTheme.orange.opacity(0.70))
                            .frame(width: proxy.size.width * split.peakTimeShare)
                    }
                }
                .frame(height: 2.5)
            }
            .frame(height: 36)
            .help("今日峰时 / 谷时的成本、tok；时长与比例为有 token 消耗的小时数占比")
        }
    }

    private func row(
        title: String,
        color: Color,
        tokens: Int64,
        cost: Double,
        durationText: String,
        percentText: String,
        costAvailable: Bool
    ) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 4, height: 4)
            Text(title)
                .font(.system(size: 8.5, weight: .medium))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: language == .english ? 50 : 36, alignment: .leading)
            Spacer(minLength: 3)
            Text(costAvailable ? PulseFormat.money(cost, currency: snapshot.currency) : "—")
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(costAvailable ? PulseTheme.accentText : PulseTheme.textTertiary)
                .frame(width: 62, alignment: .trailing)
            HStack(spacing: 2) {
                Text(PulseFormat.tokens(tokens))
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(PulseTheme.textPrimary)
                Text("tok")
                    .font(.system(size: 6.2, weight: .medium))
                    .foregroundStyle(PulseTheme.textTertiary)
            }
            .frame(width: 64, alignment: .trailing)
            Text(durationText)
                .font(.system(size: 8.2, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(PulseTheme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 30, alignment: .trailing)
            Text(percentText)
                .font(.system(size: 8.2, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(PulseTheme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 30, alignment: .trailing)
        }
        .frame(height: 13)
    }
}

private struct PriceTableCard: View {
    let state: PriceState
    var embedded = false

    var body: some View {
        if embedded {
            content
        } else {
            content
                .padding(11)
                .background {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(PulseTheme.cardFill)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(PulseTheme.cardStroke, lineWidth: 0.6)
                }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("当前时段价格")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(PulseTheme.textPrimary)
                Spacer()
                Text(state.currentPriceHint)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(state.period == .peak ? PulseTheme.orange : PulseTheme.green)
                Text("元 / 百万 tok")
                    .font(.system(size: 6.8, weight: .regular))
                    .foregroundStyle(PulseTheme.textTertiary)
            }

            tableHeader

            VStack(spacing: 0) {
                ForEach(Array(PriceCatalog.models.enumerated()), id: \.element.id) { index, model in
                    PriceModelRow(model: model, state: state)
                    if index < PriceCatalog.models.count - 1 {
                        Divider()
                            .overlay(Color.primary.opacity(0.07))
                    }
                }
            }

            HStack(spacing: 4) {
                Text("\(L("小字为"))\(state.otherPriceHint)")
                    .font(.system(size: 6.8, weight: .regular))
                    .foregroundStyle(PulseTheme.textTertiary)
                Spacer()
                Text("谷价约为高峰价 5 折")
                    .font(.system(size: 6.8, weight: .regular))
                    .foregroundStyle(PulseTheme.textTertiary)
            }
        }
    }

    private var tableHeader: some View {
        HStack(spacing: 0) {
            Text("模型")
                .frame(width: 58, alignment: .leading)
            Text("缓存命中")
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text("未命中")
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text("输出")
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: 7, weight: .semibold))
        .tracking(0.2)
        .foregroundStyle(PulseTheme.textTertiary)
    }
}

private struct PriceModelRow: View {
    let model: PriceModel
    let state: PriceState

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 1) {
                Text(model.shortName)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(PulseTheme.textPrimary)
                Text("DeepSeek")
                    .font(.system(size: 6.2, weight: .regular))
                    .foregroundStyle(PulseTheme.textTertiary)
            }
            .frame(width: 58, alignment: .leading)

            PriceRateCell(
                current: state.rates(for: model).cacheHit,
                other: state.otherRates(for: model).cacheHit,
                otherHint: state.otherPriceHint
            )
            PriceRateCell(
                current: state.rates(for: model).cacheMiss,
                other: state.otherRates(for: model).cacheMiss,
                otherHint: state.otherPriceHint
            )
            PriceRateCell(
                current: state.rates(for: model).output,
                other: state.otherRates(for: model).output,
                otherHint: state.otherPriceHint
            )
        }
        .padding(.vertical, 5)
    }
}

private struct PriceRateCell: View {
    let current: Double
    let other: Double
    let otherHint: String

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(PriceFormat.rate(current))
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(PulseTheme.textPrimary)
            Text("\(otherHint) \(PriceFormat.rate(other))")
                .font(.system(size: 6.3, weight: .regular, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(PulseTheme.textTertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

private struct PriceRulesCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ruleRow(
                symbol: "clock",
                color: PulseTheme.orange,
                title: "高峰",
                text: "周一至周五 09:00–12:00、14:00–18:00，法定节假日除外"
            )
            ruleRow(
                symbol: "leaf",
                color: PulseTheme.green,
                title: "谷价",
                text: "其余全部时间，约为高峰价 5 折"
            )
            Text("内置 2026–2027 节假日安排 · 官方牌价 2026-08-17 生效 · 实际扣费以平台账单为准")
                .font(.system(size: 8.0, weight: .regular))
                .foregroundStyle(PulseTheme.textTertiary)
                .lineLimit(2)
                .minimumScaleFactor(0.9)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(PulseTheme.cardFill)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(PulseTheme.cardStroke, lineWidth: 0.6)
        }
    }

    private func ruleRow(symbol: String, color: Color, title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 9.0, weight: .semibold))
                    .foregroundStyle(color)
                Text(L(title))
                    .font(.system(size: 9.6, weight: .semibold))
                    .foregroundStyle(PulseTheme.textPrimary)
            }
            Text(L(text))
                .font(.system(size: 9.6, weight: .regular))
                .foregroundStyle(PulseTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Settings

private struct SettingsView: View {
    @ObservedObject var store: PulseStore

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 11) {
                sectionLabel("数据源")

                SettingsCard {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(PulseTheme.accent.opacity(0.14))
                                .frame(width: 32, height: 32)
                            Image(systemName: "key.horizontal.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(PulseTheme.accentText)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("DeepSeek Harness 登录状态")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(PulseTheme.textPrimary)
                            Text("令牌仅在本机读取，应用不另存")
                                .font(.system(size: 8.2))
                                .foregroundStyle(PulseTheme.textTertiary)
                        }

                        Spacer(minLength: 6)

                        Text(sourceStatus)
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(sourceStatusColor)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(sourceStatusColor.opacity(0.1))
                            )
                    }

                    Divider()
                        .overlay(Color.primary.opacity(0.06))

                    HStack {
                        Text("刷新频率")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(PulseTheme.textPrimary)
                        Spacer()
                        FixedSegmentedControl(
                            options: [(L("30 秒"), 30), (L("2 分钟"), 120), (L("5 分钟"), 300)],
                            selection: $store.refreshSeconds,
                            width: 190
                        )
                    }

                    if let error = store.error {
                        Text(error.localizedDescription)
                            .font(.system(size: 8.5))
                            .foregroundStyle(PulseTheme.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                HStack {
                    sectionLabel("面板")
                    Spacer()
                    Text("拖动缩略窗可调整位置")
                        .font(.system(size: 8.2))
                        .foregroundStyle(PulseTheme.textTertiary)
                }

                SettingsCard {
                    HStack(spacing: 8) {
                        Image(systemName: "globe")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(PulseTheme.accentText)
                            .frame(width: 14)
                        Text("语言")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(PulseTheme.textPrimary)
                        Spacer()
                        FixedSegmentedControl(
                            options: [
                                ("中文", AppLanguage.chinese),
                                ("繁體中文", AppLanguage.traditionalChinese),
                                ("English", AppLanguage.english),
                            ],
                            selection: $store.language,
                            width: 180
                        )
                    }

                    Divider()
                        .overlay(Color.primary.opacity(0.06))

                    HStack(spacing: 8) {
                        Image(systemName: store.appearance.symbol)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(PulseTheme.accentText)
                            .frame(width: 14)
                        Text("外观")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(PulseTheme.textPrimary)
                        Spacer()
                        FixedSegmentedControl(
                            options: AppearanceMode.allCases.map { ($0.shortLabel, $0) },
                            selection: $store.appearance,
                            width: 150
                        )
                    }

                    Divider()
                        .overlay(Color.primary.opacity(0.06))

                    HStack(spacing: 8) {
                        Image(systemName: "chart.xyaxis.line")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(PulseTheme.tokenLineEnd)
                            .frame(width: 14)
                        Text("tok 缩略图")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(PulseTheme.textPrimary)
                        Spacer()
                        FixedSegmentedControl(
                            options: TokenChartPeriod.allCases.map { ($0.shortTitle, $0) },
                            selection: $store.tokenChartPeriod,
                            width: 188
                        )
                    }
                }

                HStack {
                    sectionLabel("使用记录")
                    Spacer()
                }

                SettingsCard {
                    HStack(spacing: 9) {
                        Image(systemName: "target")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(PulseTheme.accentText)
                            .frame(width: 14)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L("每日基准成本"))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(PulseTheme.textPrimary)
                            Text(L("达到基准后热力饱满，超过更亮；未达到不告警"))
                                .font(.system(size: 7.6))
                                .foregroundStyle(PulseTheme.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        UsageBaselineEditor(store: store)
                    }

                    Divider()
                        .overlay(Color.primary.opacity(0.06))

                    HStack(spacing: 5) {
                        Image(systemName: "externaldrive.fill")
                            .font(.system(size: 7.5, weight: .semibold))
                            .foregroundStyle(PulseTheme.textTertiary)
                        Text(L("每日数据会保存在本机；平台接口只保留最近 31 天，超出后仍保留历史"))
                            .font(.system(size: 7.6))
                            .foregroundStyle(PulseTheme.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                HStack {
                    sectionLabel("价格")
                    Spacer()
                    Button {
                        if let url = URL(string: "https://api-docs.deepseek.com/quick_start/pricing") {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Text("官方说明")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 7, weight: .semibold))
                        }
                    }
                    .buttonStyle(CompactCapsuleButtonStyle())
                    .help("打开 DeepSeek 官方价格说明")
                }

                SettingsCard {
                    PriceTableCard(state: PriceSchedule.state(at: store.clockNow), embedded: true)
                }

                PriceRulesCard()

                HStack {
                    sectionLabel("关于")
                    Spacer()
                }

                SettingsCard {
                    HStack(spacing: 7) {
                        Text("DeepSeek Pulse")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(PulseTheme.textPrimary)
                        Spacer()
                        Text("1.9.0")
                            .font(.system(size: 9, design: .rounded))
                            .foregroundStyle(PulseTheme.textTertiary)
                    }
                    Text("原生 macOS 悬浮窗 · 数据来自 DeepSeek 平台账单")
                        .font(.system(size: 8.2))
                        .foregroundStyle(PulseTheme.textTertiary)
                    HStack(spacing: 4) {
                        Text(L("作者"))
                            .font(.system(size: 8.2, weight: .medium))
                            .foregroundStyle(PulseTheme.textTertiary)
                        Text("桔梗克拉 with DeepSeek")
                            .font(.system(size: 8.2, weight: .regular))
                            .foregroundStyle(PulseTheme.textSecondary)
                        Spacer(minLength: 0)
                    }
                }

                Spacer(minLength: 2)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
    }

    private var sourceStatus: String {
        if store.credentialAvailable { return L("已连接") }
        return L("未找到")
    }

    private var sourceStatusColor: Color {
        store.credentialAvailable ? PulseTheme.green : PulseTheme.orange
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(L(text))
            .font(.system(size: 8.5, weight: .semibold))
            .tracking(0.6)
            .foregroundStyle(PulseTheme.textTertiary)
    }
}

private struct SettingsCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(PulseTheme.cardFill)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(PulseTheme.cardStroke, lineWidth: 0.6)
        }
    }
}

// MARK: - Controls

private struct FixedSegmentedControl<Value: Hashable>: View {
    let options: [(label: String, value: Value)]
    @Binding var selection: Value
    var width: CGFloat

    var body: some View {
        HStack(spacing: 1) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(.system(size: 7.8, weight: selection == option.value ? .semibold : .medium))
                        .foregroundStyle(
                            selection == option.value
                                ? Color.white
                                : Color.primary.opacity(0.62)
                        )
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(width: segmentWidth, height: 20)
                        .background {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(
                                    selection == option.value
                                        ? PulseTheme.accent
                                        : Color.clear
                                )
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .frame(width: width, height: 24)
        .background {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.055), lineWidth: 0.5)
        }
    }

    private var segmentWidth: CGFloat {
        let count = max(options.count, 1)
        return max((width - 6 - CGFloat(count - 1)) / CGFloat(count), 1)
    }
}

private struct IconButton: View {
    let systemName: String
    var active = false
    var help: String
    var disabled = false
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        control
            .disabled(disabled)
            .opacity(disabled ? 0.6 : 1)
            .onHover { hovering = $0 }
            .help(help)
    }

    @ViewBuilder
    private var control: some View {
        if #available(macOS 26.0, *) {
            Button(action: action) {
                icon
                    .glassEffect(
                        .regular
                            .tint(active ? PulseTheme.accent.opacity(0.30) : nil)
                            .interactive(),
                        in: Circle()
                    )
            }
            .buttonStyle(.plain)
        } else {
            Button(action: action) {
                icon
                    .background {
                        Circle()
                            .fill(
                                active
                                    ? PulseTheme.accent.opacity(0.24)
                                    : Color.primary.opacity(hovering ? 0.09 : 0.045)
                            )
                    }
                    .overlay {
                        Circle()
                            .strokeBorder(
                                active
                                    ? PulseTheme.accent.opacity(0.4)
                                    : Color.primary.opacity(0.055),
                                lineWidth: 0.5
                            )
                    }
            }
            .buttonStyle(.plain)
        }
    }

    private var icon: some View {
        Image(systemName: systemName)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(foregroundColor)
            .frame(width: 24, height: 24)
            .contentShape(Circle())
    }

    private var foregroundColor: Color {
        if active { return PulseTheme.accentText }
        return Color.primary.opacity(hovering ? 0.92 : 0.56)
    }
}

private struct AccentCapsuleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(Color.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [PulseTheme.accent, Color(hex: 0x4968E8)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .opacity(configuration.isPressed ? 0.75 : 1)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5)
            )
    }
}

private struct CompactCapsuleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(PulseTheme.accentText)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                Capsule(style: .continuous)
                    .fill(PulseTheme.accent.opacity(configuration.isPressed ? 0.2 : 0.13))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(PulseTheme.accent.opacity(0.2), lineWidth: 0.5)
            )
    }
}

// MARK: - Mark

struct LogoMark: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x7C95FF), Color(hex: 0x3D5BE8)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(alignment: .topLeading) {
                    Circle()
                        .fill(Color.white.opacity(0.18))
                        .frame(width: size * 0.55, height: size * 0.55)
                        .blur(radius: size * 0.12)
                        .offset(x: -size * 0.1, y: -size * 0.15)
                }

            Image(systemName: "water.waves")
                .font(.system(size: size * 0.47, weight: .semibold))
                .foregroundStyle(Color.white)

            Circle()
                .fill(PulseTheme.green)
                .frame(width: size * 0.17, height: size * 0.17)
                .overlay {
                    Circle()
                        .stroke(Color(hex: 0x111A33), lineWidth: size * 0.035)
                }
                .offset(x: size * 0.31, y: size * 0.31)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
        .shadow(color: PulseTheme.accent.opacity(0.25), radius: size * 0.28, y: size * 0.12)
    }
}
