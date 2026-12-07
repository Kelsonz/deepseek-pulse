import Foundation
import SwiftUI

/// A gold coin flips up out of the balance area when the balance grows.
struct BalanceIncreaseEffect: View {
    let delta: Double
    let trigger: Int
    let currency: String

    @State private var active = false
    @State private var start = Date()
    @State private var hideTask: Task<Void, Never>?

    private let duration: Double = 2.1

    var body: some View {
        Group {
            if active, trigger > 0 {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                    GeometryReader { proxy in
                        let t = max(0, min(1, timeline.date.timeIntervalSince(start) / duration))
                        let appear = smoothstep(t / 0.14)
                        let disappear = 1 - smoothstep((t - 0.72) / 0.28)
                        let opacity = min(appear, disappear)
                        let rise = -22 * easeOutCubic(min(1, t / 0.95))
                        let spin = 720 * easeInOutCubic(min(1, t / 0.92))
                        let bob = sin(t * .pi * 2) * 1.5
                        let scale = 0.55 + 0.45 * appear + 0.05 * sin(t * .pi * 4)

                        SpinningCoin(
                            symbol: PulseFormat.symbol(for: currency),
                            angle: spin,
                            glow: opacity
                        )
                        .scaleEffect(scale)
                        .opacity(opacity)
                        .position(
                            x: proxy.size.width * 0.50,
                            y: proxy.size.height * 0.52 + rise + bob
                        )
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, newValue in
            if newValue > 0 { fire() }
        }
        .onAppear {
            if trigger > 0 { fire() }
        }
        .onDisappear {
            hideTask?.cancel()
        }
    }

    private func fire() {
        hideTask?.cancel()
        start = Date()
        active = true
        hideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64((duration + 0.05) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            active = false
        }
    }
}

/// A quick full-panel flash in the new price period's color.
struct PriceTransitionEffect: View {
    let period: PricePeriod
    let trigger: Int

    @State private var active = false
    @State private var start = Date()
    @State private var hideTask: Task<Void, Never>?

    private let duration: Double = 1.15

    private var color: Color {
        period.isPeak ? PulseTheme.orange : PulseTheme.green
    }

    var body: some View {
        Group {
            if active, trigger > 0 {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                    let t = max(0, min(1, timeline.date.timeIntervalSince(start) / duration))
                    color
                        .opacity(flashOpacity(t))
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, newValue in
            if newValue > 0 { fire() }
        }
        .onAppear {
            if trigger > 0 { fire() }
        }
        .onDisappear {
            hideTask?.cancel()
        }
    }

    private func fire() {
        hideTask?.cancel()
        start = Date()
        active = true
        hideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64((duration + 0.05) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            active = false
        }
    }

    private func flashOpacity(_ t: Double) -> Double {
        let attack = smoothstep(min(1, t / 0.07))
        let first = exp(-pow((t - 0.13) / 0.09, 2)) * 0.30
        let second = exp(-pow((t - 0.40) / 0.13, 2)) * 0.18
        return max(0, min(0.40, (first + second) * attack))
    }
}

private struct SpinningCoin: View {
    let symbol: String
    let angle: Double
    let glow: Double

    private let goldLight = Color(red: 1.00, green: 0.94, blue: 0.66)
    private let goldMid = Color(red: 0.96, green: 0.72, blue: 0.22)
    private let goldDeep = Color(red: 0.72, green: 0.44, blue: 0.08)
    private let goldInk = Color(red: 0.39, green: 0.24, blue: 0.03)

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [goldMid.opacity(0.30 * glow), .clear],
                        center: .center,
                        startRadius: 2,
                        endRadius: 26
                    )
                )
                .frame(width: 46, height: 46)
                .blur(radius: 4)

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [goldLight, goldMid, goldDeep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                Circle()
                    .stroke(Color.white.opacity(0.45), lineWidth: 0.55)
                    .padding(1.2)

                Circle()
                    .stroke(goldDeep.opacity(0.55), lineWidth: 0.6)
                    .padding(3.2)

                Ellipse()
                    .fill(Color.white.opacity(0.38))
                    .frame(width: 7.5, height: 3.4)
                    .blur(radius: 0.8)
                    .offset(x: -4.2, y: -5.1)

                Text(symbol)
                    .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(goldInk.opacity(0.92))
            }
            .frame(width: 20, height: 20)
            .rotation3DEffect(
                .degrees(angle),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.55
            )
            .shadow(color: goldMid.opacity(0.55), radius: 5)
        }
        .frame(width: 46, height: 46)
    }
}

private func smoothstep(_ value: Double) -> Double {
    let v = max(0, min(1, value))
    return v * v * (3 - 2 * v)
}

private func easeOutCubic(_ value: Double) -> Double {
    let v = max(0, min(1, value))
    return 1 - pow(1 - v, 3)
}

private func easeInOutCubic(_ value: Double) -> Double {
    let v = max(0, min(1, value))
    if v < 0.5 {
        return 4 * v * v * v
    }
    let shifted = -2 * v + 2
    return 1 - (shifted * shifted * shifted) / 2
}
