import Foundation
import SwiftUI

// MARK: - Layout budget (single source of truth)

private enum DetailLayout {
    static let header: CGFloat = 48
    static let outerV: CGFloat = 8
    static let gap: CGFloat = 10
    static let balance: CGFloat = 88
    static let today: CGFloat = 96
    static let heatmap: CGFloat = 196
    static let stats: CGFloat = 80

    static var contentFits: Bool {
        let zones = balance + today + heatmap + stats
        let gaps = gap * 3
        let padding = outerV * 2
        return zones + gaps + padding <= (WidgetLayout.detailSize.height - header)
    }
}

private enum HeatGrid {
    static let cell: CGFloat = 22
    static let gap: CGFloat = 2
    static let columns = 12
    static let rows = 7
    static let width = CGFloat(columns) * cell + CGFloat(columns - 1) * gap
    static let height = CGFloat(rows) * cell + CGFloat(rows - 1) * gap
}

private struct HeatCellFrameKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

private struct HighestDayFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

private struct TodayDayFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

#if DEBUG
private let _detailLayoutCheck: Bool = {
    assert(DetailLayout.contentFits, "Detail layout exceeds panel height")
    return DetailLayout.contentFits
}()
#endif

// MARK: - Overview

struct UsageHistoryView: View {
    @ObservedObject var store: PulseStore
    @State private var selectedDayKey: String?
    @State private var popoverAnchor: CGRect?
    @State private var cellFrames: [String: CGRect] = [:]
    @State private var highestFrame: CGRect = .zero
    @State private var todayFrame: CGRect = .zero

    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = .current
        value.firstWeekday = 2
        value.minimumDaysInFirstWeek = 4
        return value
    }

    private var currency: String {
        store.snapshot?.currency ?? "CNY"
    }

    private var baseline: Double {
        max(store.usageBaselineCost, 0.01)
    }

    var body: some View {
        let model = UsageHeatmapModel(
            records: Dictionary(uniqueKeysWithValues: store.usageHistory.map { ($0.dayKey, $0) }),
            now: store.clockNow,
            calendar: calendar,
            locale: store.language.locale
        )
        let summary = UsageHistorySummary(
            records: store.usageHistory,
            locale: store.language.locale
        )
        let selected = selectedDayKey.flatMap { key in
            resolveCell(dayKey: key, model: model)
        }
        let anchor = popoverAnchor ?? selected.flatMap { cellFrames[$0.id] }

        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                overview(model: model, summary: summary, selectedID: selected?.id)

                if let selected, let frame = anchor {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture {
                            dismissPopover()
                        }
                        .zIndex(0.5)

                    cellHitLayer(model: model)
                        .zIndex(1)

                    highestHitLayer(summary: summary)
                        .zIndex(1)

                    todayHitLayer()
                        .zIndex(1)

                    DayPopover(
                        cell: selected,
                        baseline: baseline,
                        currency: currency,
                        locale: store.language.locale,
                        language: store.language,
                        modelCosts: modelCosts(for: selected)
                    )
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: 212, alignment: .leading)
                    .offset(
                        popoverOffset(
                            for: frame,
                            in: proxy.size,
                            hasModels: !(selected.record?.models?.isEmpty ?? true)
                        )
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .topLeading)))
                    .zIndex(2)
                }
            }
            .coordinateSpace(name: "detail")
        }
        .onPreferenceChange(HeatCellFrameKey.self) { cellFrames = $0 }
        .onPreferenceChange(HighestDayFrameKey.self) { highestFrame = $0 }
        .onPreferenceChange(TodayDayFrameKey.self) { todayFrame = $0 }
        .onChange(of: store.isDetailVisible) { _, _ in
            dismissPopover()
        }
        .onChange(of: store.showSettings) { _, _ in
            dismissPopover()
        }
    }

    private func overview(
        model: UsageHeatmapModel,
        summary: UsageHistorySummary,
        selectedID: String?
    ) -> some View {
        VStack(alignment: .leading, spacing: DetailLayout.gap) {
            todayCard
            balanceCard(summary: summary)
            heatmapCard(model: model, selectedID: selectedID)
            statsCard(summary: summary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, DetailLayout.outerV)
    }

    private func resolveCell(
        dayKey: String,
        model: UsageHeatmapModel
    ) -> UsageHeatmapModel.Cell? {
        if let cell = model.weeks.flatMap({ $0 }).first(where: { $0.dayKey == dayKey }) {
            return cell
        }
        guard let date = UsageHistoryFile.date(for: dayKey, calendar: calendar) else {
            return nil
        }
        let record = store.usageHistory.first(where: { $0.dayKey == dayKey })
        return UsageHeatmapModel.Cell(
            date: date,
            dayKey: dayKey,
            record: record,
            isFuture: false
        )
    }

    private func openPopover(dayKey: String, anchor: CGRect?) {
        withAnimation(.easeOut(duration: 0.15)) {
            selectedDayKey = dayKey
            popoverAnchor = anchor
        }
    }

    private func dismissPopover() {
        withAnimation(.easeOut(duration: 0.12)) {
            selectedDayKey = nil
            popoverAnchor = nil
        }
    }

    private func toggleSelection(_ cell: UsageHeatmapModel.Cell) {
        guard !cell.isFuture, let key = cell.dayKey else { return }
        if selectedDayKey == key {
            dismissPopover()
        } else {
            openPopover(dayKey: key, anchor: cellFrames[cell.id])
        }
    }

    private func toggleMaxDay(summary: UsageHistorySummary) {
        guard !summary.maxDayKey.isEmpty else { return }
        if selectedDayKey == summary.maxDayKey {
            dismissPopover()
        } else {
            let anchor = highestFrame == .zero
                ? CGRect(x: 16, y: 414, width: 160, height: 64)
                : highestFrame
            openPopover(dayKey: summary.maxDayKey, anchor: anchor)
        }
    }

    private func highestHitLayer(summary: UsageHistorySummary) -> some View {
        Group {
            if highestFrame != .zero, !summary.maxDayKey.isEmpty {
                Color.clear
                    .contentShape(Rectangle())
                    .frame(width: highestFrame.width, height: highestFrame.height)
                    .position(x: highestFrame.midX, y: highestFrame.midY)
                    .onTapGesture {
                        toggleMaxDay(summary: summary)
                    }
            }
        }
    }

    private var todayDayKey: String {
        UsageHistoryFile.dayKey(for: store.clockNow, calendar: calendar)
    }

    private var todayTimestampText: String {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = store.language.locale
        dateFormatter.setLocalizedDateFormatFromTemplate("MMM d")
        let timeFormatter = DateFormatter()
        timeFormatter.locale = store.language.locale
        timeFormatter.dateFormat = "HH:mm"
        let dateText = dateFormatter.string(from: store.clockNow)
        let timeText = timeFormatter.string(from: store.clockNow)
        return "\(dateText) \(timeText)"
    }

    private func toggleToday() {
        let key = todayDayKey
        if selectedDayKey == key {
            dismissPopover()
        } else {
            let anchor = todayFrame == .zero
                ? CGRect(x: 16, y: 102, width: 150, height: 64)
                : todayFrame
            openPopover(dayKey: key, anchor: anchor)
        }
    }

    private func todayHitLayer() -> some View {
        Group {
            if todayFrame != .zero {
                Color.clear
                    .contentShape(Rectangle())
                    .frame(width: todayFrame.width, height: todayFrame.height)
                    .position(x: todayFrame.midX, y: todayFrame.midY)
                    .onTapGesture {
                        toggleToday()
                    }
            }
        }
    }

    private func popoverOffset(for frame: CGRect, in size: CGSize, hasModels: Bool) -> CGSize {
        let width: CGFloat = 212
        let height: CGFloat = hasModels ? 156 : 124
        let rightX = frame.maxX + 10
        let leftX = frame.minX - width - 10

        if rightX + width <= size.width - 8 {
            return CGSize(
                width: rightX,
                height: max(8, min(frame.midY - height / 2, size.height - height - 8))
            )
        }
        if leftX >= 8 {
            return CGSize(
                width: leftX,
                height: max(8, min(frame.midY - height / 2, size.height - height - 8))
            )
        }

        // Neither side fits (e.g. the wide "最高单日" block): place the
        // popover above or below the anchor instead of covering it.
        let x = max(8, min(frame.midX - width / 2, size.width - width - 8))
        let belowY = frame.maxY + 8
        let aboveY = frame.minY - height - 8
        let y: CGFloat
        if belowY + height <= size.height - 8 {
            y = belowY
        } else if aboveY >= 8 {
            y = aboveY
        } else {
            y = max(8, min(frame.midY - height / 2, size.height - height - 8))
        }
        return CGSize(width: x, height: y)
    }

    private func modelCosts(for cell: UsageHeatmapModel.Cell) -> [String: Double] {
        let todayKey = UsageHistoryFile.dayKey(for: store.clockNow, calendar: calendar)
        guard cell.dayKey == todayKey else { return [:] }
        return store.snapshot?.todayModelCosts ?? [:]
    }

    /// While the day popover is open, the full-screen dismiss catcher sits
    /// below this transparent layer. Each heat cell keeps its own tap target,
    /// so clicking another day switches the popover instead of just closing it.
    private func cellHitLayer(model: UsageHeatmapModel) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(model.weeks.flatMap { $0 }) { cell in
                if let rect = cellFrames[cell.id] {
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                        .onTapGesture {
                            toggleSelection(cell)
                        }
                }
            }
        }
    }

    // MARK: Shared card chrome

    private func detailCard<Content: View>(
        height: CGFloat,
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: height, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(PulseTheme.cardFill)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(PulseTheme.cardStroke, lineWidth: 0.6)
            }
    }

    // MARK: ① Balance

    private func balanceCard(summary: UsageHistorySummary) -> some View {
        let balance = store.snapshot.map {
            PulseFormat.decimalString($0.balance, minimumFractionDigits: 2, maximumFractionDigits: 2)
        } ?? "—"
        let toppedUp = store.snapshot.map { PulseFormat.money($0.toppedUp, currency: currency) } ?? "—"
        let granted = store.snapshot.map { PulseFormat.money($0.granted, currency: currency) } ?? "—"
        let lifetimeCost = store.snapshot?.lifetimeCost.map {
            PulseFormat.money($0, currency: currency)
        } ?? "—"

        return detailCard(height: DetailLayout.balance) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(L("累计消耗"))
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(PulseTheme.textTertiary)

                    Spacer(minLength: 2)

                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(lifetimeCost)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(PulseTheme.moneyPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.68)
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(PulseFormat.tokens(summary.totalTokens))
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(PulseTheme.tokenPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.68)
                            Text("tok")
                                .font(.system(size: 6.6, weight: .medium))
                                .foregroundStyle(PulseTheme.textTertiary)
                        }
                    }

                    Spacer(minLength: 2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

                Rectangle()
                    .fill(Color.primary.opacity(0.06))
                    .frame(width: 0.6)
                    .padding(.vertical, 2)

                VStack(alignment: .trailing, spacing: 0) {
                    Text(L("可用余额"))
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(PulseTheme.textTertiary)

                    Spacer(minLength: 2)

                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(PulseFormat.symbol(for: currency))
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.primary.opacity(0.55))
                        Text(balance)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(PulseTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    HStack(spacing: 6) {
                        Text(L("充值"))
                            .foregroundStyle(PulseTheme.textTertiary)
                        Text(toppedUp)
                            .foregroundStyle(PulseTheme.moneySecondary)
                        Text("·")
                            .foregroundStyle(PulseTheme.textTertiary)
                        Text(L("赠送"))
                            .foregroundStyle(PulseTheme.textTertiary)
                        Text(granted)
                            .foregroundStyle(PulseTheme.moneySecondary)
                    }
                    .font(.system(size: 8.2, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .padding(.top, 2)

                    Spacer(minLength: 2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            }
            .frame(maxHeight: .infinity)
        }
    }

    // MARK: ② Today

    private var todayCard: some View {
        let snapshot = store.snapshot
        let cost = snapshot.map { PulseFormat.money($0.today.cost, currency: currency) } ?? "—"
        let tokens = snapshot.map { PulseFormat.tokens($0.today.tokens) } ?? "—"
        let split = snapshot.map { TodayPeriodSplit(snapshot: $0, now: store.clockNow) }

        return detailCard(height: DetailLayout.today) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Text(L("今日消耗"))
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundStyle(PulseTheme.textTertiary)
                        Spacer(minLength: 0)
                        Text(todayTimestampText)
                            .font(.system(size: 7.2, weight: .regular))
                            .foregroundStyle(PulseTheme.textTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 6, weight: .semibold))
                            .foregroundStyle(PulseTheme.textTertiary)
                    }

                    Spacer(minLength: 2)

                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text(cost)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(PulseTheme.moneyPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.68)
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(tokens)
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(PulseTheme.tokenPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.68)
                            Text("tok")
                                .font(.system(size: 6.6, weight: .medium))
                                .foregroundStyle(PulseTheme.textTertiary)
                        }
                    }

                    Spacer(minLength: 2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .contentShape(Rectangle())
                .onTapGesture {
                    toggleToday()
                }
                .background {
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: TodayDayFrameKey.self,
                            value: geo.frame(in: .named("detail"))
                        )
                    }
                }

                Rectangle()
                    .fill(Color.primary.opacity(0.06))
                    .frame(width: 0.6)
                    .padding(.vertical, 2)

                VStack(alignment: .leading, spacing: 0) {
                    Text(L("峰谷"))
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(PulseTheme.textTertiary)

                    Spacer(minLength: 2)

                    VStack(alignment: .leading, spacing: 3) {
                        if let split {
                            compactPeriodLine(
                                title: L("峰时"),
                                color: PulseTheme.orange,
                                cost: split.peakCost,
                                tokens: split.peakTokens
                            )
                            compactPeriodLine(
                                title: L("谷时"),
                                color: PulseTheme.green,
                                cost: split.offCost,
                                tokens: split.offTokens
                            )
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule(style: .continuous)
                                        .fill(PulseTheme.green.opacity(0.30))
                                    Capsule(style: .continuous)
                                        .fill(PulseTheme.orange.opacity(0.72))
                                        .frame(width: proxy.size.width * split.peakTimeShare)
                                }
                            }
                            .frame(height: 2.5)
                        } else {
                            Text(L("今日分段数据暂不可用"))
                                .font(.system(size: 7.5))
                                .foregroundStyle(PulseTheme.textTertiary)
                        }
                    }

                    Spacer(minLength: 2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func compactPeriodLine(
        title: String,
        color: Color,
        cost: Double,
        tokens: Int64
    ) -> some View {
        let isEnglish = store.language == .english
        let labelWidth: CGFloat = isEnglish ? 34 : 18
        let moneyWidth: CGFloat = isEnglish ? 34 : 46
        let tokenWidth: CGFloat = isEnglish ? 56 : 60
        return HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 4, height: 4)
            Text(title)
                .font(.system(size: 8.2, weight: .medium))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: labelWidth, alignment: .leading)
            Text(PulseFormat.money(cost, currency: currency))
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(PulseTheme.moneySecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: moneyWidth, alignment: .trailing)
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(PulseFormat.tokens(tokens))
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(PulseTheme.tokenSecondary)
                Text("tok")
                    .font(.system(size: 6, weight: .medium))
                    .foregroundStyle(PulseTheme.textTertiary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(width: tokenWidth, alignment: .trailing)
        }
        .frame(height: 12)
    }

    // MARK: ④ Stats

    private func statsCard(summary: UsageHistorySummary) -> some View {
        detailCard(height: DetailLayout.stats) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Text(L("最高单日"))
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundStyle(PulseTheme.textTertiary)
                        Spacer(minLength: 0)
                        Text(summary.maxDayLabel)
                            .font(.system(size: 7.2, weight: .regular))
                            .foregroundStyle(PulseTheme.textTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 6, weight: .semibold))
                            .foregroundStyle(PulseTheme.textTertiary)
                    }

                    Spacer(minLength: 2)

                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text(PulseFormat.money(summary.maxCost, currency: currency))
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(PulseTheme.moneyPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.68)
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(PulseFormat.tokens(summary.maxDayTokens))
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(PulseTheme.tokenPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.68)
                            Text("tok")
                                .font(.system(size: 6.6, weight: .medium))
                                .foregroundStyle(PulseTheme.textTertiary)
                        }
                    }

                    Spacer(minLength: 2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .contentShape(Rectangle())
                .onTapGesture {
                    toggleMaxDay(summary: summary)
                }
                .background {
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: HighestDayFrameKey.self,
                            value: geo.frame(in: .named("detail"))
                        )
                    }
                }

                Rectangle()
                    .fill(Color.primary.opacity(0.06))
                    .frame(width: 0.6)
                    .padding(.vertical, 2)

                VStack(alignment: .leading, spacing: 0) {
                    Text(L("日均"))
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(PulseTheme.textTertiary)

                    Spacer(minLength: 2)

                    VStack(alignment: .leading, spacing: 3) {
                        dailyScaleRow(label: "7d", cost: averageUsage(days: 7).cost, tokens: averageUsage(days: 7).tokens)
                        dailyScaleRow(label: "30d", cost: averageUsage(days: 30).cost, tokens: averageUsage(days: 30).tokens)
                    }

                    Spacer(minLength: 2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func dailyScaleRow(label: String, cost: Double, tokens: Int64) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(label)
                .font(.system(size: 7.5, weight: .semibold))
                .foregroundStyle(PulseTheme.textTertiary)
                .frame(width: 22, alignment: .leading)
            Text(PulseFormat.money(cost, currency: currency))
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(PulseTheme.moneySecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(PulseFormat.tokens(tokens))
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(PulseTheme.tokenSecondary)
                Text("tok")
                    .font(.system(size: 6, weight: .medium))
                    .foregroundStyle(PulseTheme.textTertiary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
    }

    private func averageUsage(days: Int) -> (cost: Double, tokens: Int64) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        guard let start = calendar.date(
            byAdding: .day,
            value: -(days - 1),
            to: calendar.startOfDay(for: store.clockNow)
        ) else { return (0, 0) }
        var totalCost = 0.0
        var totalTokens: Int64 = 0
        var count = 0
        for record in store.usageHistory {
            guard let date = UsageHistoryFile.date(for: record.dayKey, calendar: calendar),
                  date >= start,
                  date <= calendar.startOfDay(for: store.clockNow) else { continue }
            totalCost += record.cost
            totalTokens += record.tokens
            count += 1
        }
        guard count > 0 else { return (0, 0) }
        return (totalCost / Double(count), Int64((Double(totalTokens) / Double(count)).rounded()))
    }

    // MARK: ③ Heatmap

    private func heatmapCard(model: UsageHeatmapModel, selectedID: String?) -> some View {
        VStack(spacing: 4) {
            monthRow(model: model)
            heatmapGrid(model: model, selectedID: selectedID)
        }
        .frame(width: HeatGrid.width)
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .frame(height: DetailLayout.heatmap)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(PulseTheme.cardFill)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(PulseTheme.cardStroke, lineWidth: 0.6)
        }
    }

    private func monthRow(model: UsageHeatmapModel) -> some View {
        HStack(spacing: HeatGrid.gap) {
            ForEach(0..<HeatGrid.columns, id: \.self) { index in
                Text(model.monthLabels[index] ?? "")
                    .font(.system(size: 7, weight: .medium))
                    .foregroundStyle(PulseTheme.textTertiary)
                    .lineLimit(1)
                    .frame(width: HeatGrid.cell, alignment: .leading)
            }
        }
        .frame(width: HeatGrid.width, alignment: .leading)
    }

    private func heatmapGrid(model: UsageHeatmapModel, selectedID: String?) -> some View {
        HStack(spacing: HeatGrid.gap) {
            ForEach(0..<model.weeks.count, id: \.self) { week in
                VStack(spacing: HeatGrid.gap) {
                    ForEach(model.weeks[week]) { cell in
                        UsageHeatCell(
                            cell: cell,
                            baseline: baseline,
                            currency: currency,
                            locale: store.language.locale,
                            isSelected: selectedID == cell.id,
                            onSelect: { toggleSelection(cell) }
                        )
                        .background {
                            GeometryReader { geo in
                                Color.clear.preference(
                                    key: HeatCellFrameKey.self,
                                    value: [cell.id: geo.frame(in: .named("detail"))]
                                )
                            }
                        }
                    }
                }
            }
        }
        .frame(width: HeatGrid.width, alignment: .leading)
    }
}

// MARK: - Summary

private struct UsageHistorySummary {
    let totalCost: Double
    let averageCost: Double
    let maxCost: Double
    let totalTokens: Int64
    let averageTokens: Int64
    let recordedDays: Int
    let maxDayTokens: Int64
    let maxDayLabel: String
    let maxDayKey: String

    init(records: [DailyUsageRecord], locale: Locale) {
        let sorted = records.sorted { $0.dayKey < $1.dayKey }
        recordedDays = sorted.count
        totalCost = sorted.reduce(0) { $0 + $1.cost }
        totalTokens = sorted.reduce(0) { $0 + $1.tokens }
        averageCost = sorted.isEmpty ? 0 : totalCost / Double(sorted.count)
        averageTokens = sorted.isEmpty ? 0 : Int64((Double(totalTokens) / Double(sorted.count)).rounded())
        let maxRecord = sorted.max { $0.cost < $1.cost }
        maxCost = maxRecord?.cost ?? 0
        maxDayTokens = maxRecord?.tokens ?? 0
        maxDayKey = maxRecord?.dayKey ?? ""
        if let maxRecord,
           let date = UsageHistoryFile.date(for: maxRecord.dayKey) {
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.setLocalizedDateFormatFromTemplate("MMM d")
            maxDayLabel = formatter.string(from: date)
        } else {
            maxDayLabel = "—"
        }
    }
}

// MARK: - Heatmap model

private struct UsageHeatmapModel {
    struct Cell: Identifiable {
        let date: Date?
        let dayKey: String?
        let record: DailyUsageRecord?
        let isFuture: Bool

        var id: String {
            if let dayKey { return dayKey }
            if let date { return "empty-\(date.timeIntervalSince1970)" }
            return "empty"
        }
    }

    let weeks: [[Cell]]
    let monthLabels: [String?]

    init(records: [String: DailyUsageRecord], now: Date, calendar: Calendar, locale: Locale) {
        var calendar = calendar
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        let today = calendar.startOfDay(for: now)
        let currentWeekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start
            ?? today
        let firstWeekStart = calendar.date(byAdding: .weekOfYear, value: -11, to: currentWeekStart)
            ?? currentWeekStart

        var builtWeeks: [[Cell]] = []
        var labels = Array(repeating: nil as String?, count: 12)
        let monthFormatter = DateFormatter()
        monthFormatter.locale = locale
        monthFormatter.setLocalizedDateFormatFromTemplate("MMM")

        for week in 0..<12 {
            guard let weekStart = calendar.date(byAdding: .weekOfYear, value: week, to: firstWeekStart) else {
                builtWeeks.append([])
                continue
            }
            var cells: [Cell] = []
            for day in 0..<7 {
                guard let date = calendar.date(byAdding: .day, value: day, to: weekStart) else {
                    cells.append(Cell(date: nil, dayKey: nil, record: nil, isFuture: true))
                    continue
                }
                let dayStart = calendar.startOfDay(for: date)
                let key = UsageHistoryFile.dayKey(for: dayStart, calendar: calendar)
                cells.append(
                    Cell(
                        date: dayStart,
                        dayKey: key,
                        record: records[key],
                        isFuture: dayStart > today
                    )
                )
                if calendar.component(.day, from: dayStart) == 1 {
                    labels[week] = monthFormatter.string(from: dayStart)
                }
            }
            builtWeeks.append(cells)
        }

        weeks = builtWeeks
        monthLabels = labels
    }
}

// MARK: - Cost tiers

private enum UsageCostTier: Int {
    case below = 0
    case over = 1
    case over15 = 2
    case over2 = 3
    case over5 = 4
    case over10 = 5

    init(cost: Double, baseline: Double) {
        let ratio = cost / max(baseline, 0.01)
        switch ratio {
        case ..<1: self = .below
        case ..<1.5: self = .over
        case ..<2: self = .over15
        case ..<5: self = .over2
        case ..<10: self = .over5
        default: self = .over10
        }
    }

    var label: String {
        switch self {
        case .below: return L("未超过")
        case .over: return L("超过")
        case .over15: return L("超过 1.5×")
        case .over2: return L("超过 2×")
        case .over5: return L("超过 5×")
        case .over10: return L("超过 10×")
        }
    }

    var glowRadius: CGFloat {
        switch self {
        case .below, .over: return 0
        case .over15: return 3
        case .over2: return 5
        case .over5: return 7
        case .over10: return 9.5
        }
    }

    var glowOpacity: Double {
        switch self {
        case .below, .over: return 0
        case .over15: return 0.30
        case .over2: return 0.42
        case .over5: return 0.56
        case .over10: return 0.72
        }
    }

    var whiteOverlay: Double {
        switch self {
        case .below, .over: return 0
        case .over15: return 0.05
        case .over2: return 0.10
        case .over5: return 0.16
        case .over10: return 0.23
        }
    }

    var edgeWidth: CGFloat {
        switch self {
        case .below: return 0
        case .over: return 0.6
        case .over15: return 0.9
        case .over2: return 1.1
        case .over5: return 1.35
        case .over10: return 1.65
        }
    }

    var edgeColor: Color {
        switch self {
        case .below: return .clear
        case .over: return PulseTheme.textSecondary
        case .over15: return PulseTheme.accentText
        case .over2: return PulseTheme.cyan
        case .over5: return PulseTheme.orange
        case .over10: return PulseTheme.green
        }
    }

    var edgeOpacity: Double {
        switch self {
        case .below: return 0
        case .over: return 0.45
        case .over15: return 0.58
        case .over2: return 0.68
        case .over5: return 0.78
        case .over10: return 0.90
        }
    }
}

// MARK: - Heat cell

private struct UsageHeatCell: View {
    @Environment(\.colorScheme) private var colorScheme
    let cell: UsageHeatmapModel.Cell
    let baseline: Double
    let currency: String
    let locale: Locale
    let isSelected: Bool
    let onSelect: () -> Void

    private var record: DailyUsageRecord? { cell.record }

    private var tier: UsageCostTier {
        guard let record else { return .below }
        return UsageCostTier(cost: record.cost, baseline: baseline)
    }

    private var billionTokens: Bool {
        (record?.tokens ?? 0) >= 1_000_000_000
    }

    private var unitLetter: String? {
        guard let tokens = record?.tokens, tokens > 0 else { return nil }
        if tokens >= 1_000_000_000 { return "B" }
        if tokens >= 1_000_000 { return "M" }
        return "K"
    }

    private var unitInk: Color {
        colorScheme == .light
            ? Color(red: 0.14, green: 0.15, blue: 0.16)
            : Color(red: 0.97, green: 0.95, blue: 0.90)
    }

    private var unitKind: String? {
        guard let tokens = record?.tokens, tokens > 0 else { return nil }
        if tokens >= 1_000_000_000 { return "B" }
        if tokens >= 1_000_000 { return "M" }
        return "K"
    }

    private var unitOpacity: Double {
        guard let tokens = record?.tokens, tokens > 0, let unitKind else { return 0 }
        let value: Double
        switch unitKind {
        case "B": value = Double(tokens) / 1_000_000_000.0
        case "M": value = Double(tokens) / 1_000_000.0
        default: value = Double(tokens) / 1_000.0
        }
        let fraction = min(1, max(0, log10(max(value, 1)) / log10(999.0)))
        let base: Double
        let span: Double
        switch unitKind {
        case "B":
            base = colorScheme == .light ? 0.74 : 0.80
            span = colorScheme == .light ? 0.22 : 0.18
        case "M":
            base = colorScheme == .light ? 0.52 : 0.60
            span = colorScheme == .light ? 0.18 : 0.16
        default:
            base = colorScheme == .light ? 0.32 : 0.42
            span = colorScheme == .light ? 0.16 : 0.14
        }
        return base + span * fraction
    }

    private var glowRadius: CGFloat {
        max(tier.glowRadius, billionTokens ? 5.5 : 0)
    }

    private var glowOpacity: Double {
        max(tier.glowOpacity, billionTokens ? 0.50 : 0)
    }

    private var achieved: Bool {
        guard let record else { return false }
        return record.cost + 0.0001 >= baseline
    }

    private var ratio: Double {
        guard let record else { return 0 }
        return max(0, record.cost / max(baseline, 0.01))
    }

    private var peakShare: Double? {
        guard let record,
              let peak = record.peakTokens,
              let off = record.offTokens,
              peak + off > 0 else { return nil }
        return Double(peak) / Double(peak + off)
    }

    private var intensity: Double {
        if cell.isFuture { return 0 }
        guard let record else { return 1 }
        if record.tokens == 0, record.cost == 0 { return 1 }
        if billionTokens { return 1 }
        if achieved { return 1 }
        return 0.22 + 0.46 * min(1, ratio)
    }

    private var fillOpacity: Double {
        if colorScheme == .light {
            if cell.isFuture { return 0 }
            guard let record else { return 1 }
            if record.tokens == 0, record.cost == 0 { return 1 }
            return 0.55 + 0.45 * intensity
        }
        return intensity
    }

    private var glowColor: Color {
        guard let peakShare else { return PulseTheme.accent }
        return peakShare >= 0.5 ? PulseTheme.orange : PulseTheme.green
    }

    private func cleanLightFill(peakShare: Double) -> Color {
        let hue = 0.43 + (0.075 - 0.43) * peakShare
        let saturation = 0.29 + 0.09 * peakShare
        return Color(hue: hue, saturation: saturation, brightness: 0.965)
    }

    var body: some View {
        ZStack {
            ZStack {
                if cell.isFuture {
                    Color.clear
                } else if let record {
                    if record.tokens == 0, record.cost == 0 {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Color.primary.opacity(0.045))
                    } else if let peakShare {
                        if colorScheme == .light {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(cleanLightFill(peakShare: peakShare))
                        } else {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(PulseTheme.green)
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(PulseTheme.orange.opacity(peakShare))
                        }
                    } else {
                        if colorScheme == .light {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Color(hue: 0.62, saturation: 0.20, brightness: 0.97))
                        } else {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            PulseTheme.accent.opacity(0.72),
                                            PulseTheme.tokenLineEnd,
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                    }
                    let overlay = max(tier.whiteOverlay, billionTokens ? 0.09 : 0)
                    if overlay > 0 {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Color.white.opacity(overlay))
                    }
                } else {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color.primary.opacity(0.035))
                }
            }
            .opacity(fillOpacity)

            if let unitLetter {
                Text(unitLetter)
                    .font(
                        .system(
                            size: 7,
                            weight: unitLetter == "B" ? .black : (unitLetter == "M" ? .heavy : .bold),
                            design: .rounded
                        )
                    )
                    .foregroundStyle(unitInk.opacity(unitOpacity))
            }
        }
        .frame(width: HeatGrid.cell, height: HeatGrid.cell)
        .overlay {
            if tier != .below {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(
                        tier.edgeColor.opacity(tier.edgeOpacity),
                        lineWidth: tier.edgeWidth
                    )
            }
            if tier.rawValue >= 3 {
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5)
                    .padding(1.2)
            }
            if isSelected {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.9), lineWidth: 1.1)
            }
        }
        .shadow(
            color: glowOpacity > 0 ? glowColor.opacity(glowOpacity) : .clear,
            radius: glowRadius
        )
        .contentShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .onTapGesture(perform: onSelect)
        .accessibilityLabel(helpText)
    }

    private var helpText: String {
        guard let date = cell.date, !cell.isFuture else { return "" }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("MMM d")
        let dateText = formatter.string(from: date)
        guard let record else {
            return "\(dateText) · \(L("暂无记录"))"
        }
        let peakCost = record.peakCost.map { PulseFormat.money($0, currency: currency) } ?? "—"
        let offCost = record.offCost.map { PulseFormat.money($0, currency: currency) } ?? "—"
        let totalCost = PulseFormat.money(record.cost, currency: currency)
        let peakTokens = record.peakTokens.map(PulseFormat.tokens) ?? "—"
        let offTokens = record.offTokens.map(PulseFormat.tokens) ?? "—"
        return [
            "\(dateText) · \(PulseFormat.tokens(record.tokens)) tok · \(tier.label)",
            "\(L("峰时")) \(peakTokens) tok · \(peakCost)",
            "\(L("谷时")) \(offTokens) tok · \(offCost)",
            "\(L("总成本")) \(totalCost)",
        ].joined(separator: "\n")
    }
}


// MARK: - Day popover

private struct DayPopover: View {
    let cell: UsageHeatmapModel.Cell
    let baseline: Double
    let currency: String
    let locale: Locale
    let language: AppLanguage
    let modelCosts: [String: Double]

    private var record: DailyUsageRecord? { cell.record }

    private var tier: UsageCostTier {
        guard let record else { return .below }
        return UsageCostTier(cost: record.cost, baseline: baseline)
    }

    private var tierAccent: Color {
        switch tier {
        case .below: return PulseTheme.green
        default: return tier.edgeColor
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(dateText)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(PulseTheme.textSecondary)

            if let record {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(PulseFormat.money(record.cost, currency: currency))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(PulseTheme.moneyPrimary)
                    Spacer(minLength: 6)
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(PulseFormat.tokens(record.tokens))
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(PulseTheme.tokenPrimary)
                        Text("tok")
                            .font(.system(size: 6, weight: .medium))
                            .foregroundStyle(PulseTheme.textTertiary)
                    }
                }

                Rectangle()
                    .fill(Color.primary.opacity(0.07))
                    .frame(height: 0.6)

                if record.peakTokens != nil || record.offTokens != nil {
                    periodRow(
                        title: L("峰时"),
                        color: PulseTheme.orange,
                        tokens: record.peakTokens ?? 0,
                        cost: record.peakCost
                    )
                    periodRow(
                        title: L("谷时"),
                        color: PulseTheme.green,
                        tokens: record.offTokens ?? 0,
                        cost: record.offCost
                    )
                }

                let models = (record.models ?? [])
                    .filter { $0.tokens > 0 }
                    .sorted { $0.tokens > $1.tokens }
                    .prefix(2)
                if !models.isEmpty {
                    Rectangle()
                        .fill(Color.primary.opacity(0.07))
                        .frame(height: 0.6)
                    ForEach(Array(models.enumerated()), id: \.offset) { index, model in
                        modelRow(index: index, model: model)
                    }
                }
            } else {
                Text(L("暂无记录"))
                    .font(.system(size: 9))
                    .foregroundStyle(PulseTheme.textTertiary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.regularMaterial)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    tier == .below ? PulseTheme.cardStroke : tierAccent.opacity(0.35),
                    lineWidth: 0.8
                )
        }
        .shadow(color: Color.black.opacity(0.18), radius: 18, y: 8)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture { }
    }

    private func periodRow(title: String, color: Color, tokens: Int64, cost: Double?) -> some View {
        let isEnglish = language == .english
        let labelWidth: CGFloat = isEnglish ? 40 : 28
        let moneyWidth: CGFloat = isEnglish ? 46 : 54
        let tokenWidth: CGFloat = isEnglish ? 72 : 78
        return HStack(spacing: 4) {
            Circle().fill(color).frame(width: 4, height: 4)
            Text(title)
                .font(.system(size: 8, weight: .medium))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: labelWidth, alignment: .leading)
            Spacer(minLength: 0)
            Text(cost.map { PulseFormat.money($0, currency: currency) } ?? "—")
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(PulseTheme.moneySecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: moneyWidth, alignment: .trailing)
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(PulseFormat.tokens(tokens))
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(PulseTheme.tokenSecondary)
                Text("tok")
                    .font(.system(size: 5.8, weight: .medium))
                    .foregroundStyle(PulseTheme.textTertiary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(width: tokenWidth, alignment: .trailing)
        }
    }

    private func modelRow(index: Int, model: DailyModelUsage) -> some View {
        let cost = model.cost ?? modelCosts[model.model]
        return HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 1.2, style: .continuous)
                .fill(modelColor(model.model, index: index))
                .frame(width: 5, height: 5)
            Text(modelName(model.model))
                .font(.system(size: 8, weight: .medium))
                .foregroundStyle(PulseTheme.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(cost.map { PulseFormat.money($0, currency: currency) } ?? "—")
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(cost == nil ? PulseTheme.textTertiary : PulseTheme.moneySecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 54, alignment: .trailing)
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(PulseFormat.tokens(model.tokens))
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(PulseTheme.tokenSecondary)
                Text("tok")
                    .font(.system(size: 6, weight: .medium))
                    .foregroundStyle(PulseTheme.textTertiary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(width: 78, alignment: .trailing)
        }
    }

    private var dateText: String {
        guard let date = cell.date else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("MMM d")
        return formatter.string(from: date)
    }

    private func modelName(_ raw: String) -> String {
        let name = raw.lowercased()
        if name.contains("flash") { return "Flash" }
        if name.contains("pro") { return "V4 Pro" }
        return raw
    }

    private func modelColor(_ raw: String, index: Int) -> Color {
        let name = raw.lowercased()
        if name.contains("flash") { return PulseTheme.cyan }
        if name.contains("pro") { return PulseTheme.tokenLineEnd }
        let palette = [PulseTheme.orange, PulseTheme.green, PulseTheme.cyan]
        return palette[index % palette.count]
    }
}

// MARK: - Baseline editor

struct UsageBaselineEditor: View {
    @ObservedObject var store: PulseStore

    var body: some View {
        HStack(spacing: 2) {
            Text(PulseFormat.symbol(for: store.snapshot?.currency ?? "CNY"))
                .font(.system(size: 8.2, weight: .medium))
                .foregroundStyle(PulseTheme.textTertiary)
            TextField(
                "10",
                value: $store.usageBaselineCost,
                format: .number.precision(.fractionLength(0...2))
            )
            .textFieldStyle(.plain)
            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .frame(width: 46)
        }
        .padding(.horizontal, 7)
        .frame(height: 24)
        .background {
            Capsule(style: .continuous)
                .fill(Color.primary.opacity(0.06))
        }
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        }
    }
}
