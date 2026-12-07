import AppKit
import Foundation

@main
enum DeepSeekPulseMain {
    @MainActor
    static func main() {
        if CommandLine.arguments.contains("--dump") {
            dumpSnapshot()
            return
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    private static func dumpSnapshot() {
        let semaphore = DispatchSemaphore(value: 0)
        Task.detached {
            do {
                let snapshot = try await PlatformAPI().fetch()
                print("balance=\(snapshot.balance)")
                print("topped_up=\(snapshot.toppedUp)")
                print("granted=\(snapshot.granted)")
                print("currency=\(snapshot.currency)")
                if let lifetime = snapshot.lifetimeCost {
                    print(String(format: "lifetime_cost=%.8f", lifetime))
                }
                print("today_tokens=\(snapshot.today.tokens)")
                print("today_requests=\(snapshot.today.requests)")
                print("today_cache=\(PulseFormat.cacheRate(snapshot.today.cacheHitRate))")
                print(String(format: "today_cost=%.8f", snapshot.today.cost))
                print("week_tokens=\(snapshot.last7Days.tokens)")
                print("week_requests=\(snapshot.last7Days.requests)")
                print("week_cache=\(PulseFormat.cacheRate(snapshot.last7Days.cacheHitRate))")
                print(String(format: "week_cost=%.8f", snapshot.last7Days.cost))
                print("month_tokens=\(snapshot.last30Days.tokens)")
                print("month_requests=\(snapshot.last30Days.requests)")
                print("month_cache=\(PulseFormat.cacheRate(snapshot.last30Days.cacheHitRate))")
                print(String(format: "month_cost=%.8f", snapshot.last30Days.cost))
                print("daily_costs=\(snapshot.dailyCosts.map { String(format: "%.6f", $0) })")
                print("hourly_tokens=\(snapshot.hourlyTokens)")
                print("daily_tokens=\(snapshot.dailyTokens)")
                print("hourly_costs=\(snapshot.hourlyCosts)")
                print("models=\(snapshot.hourlyModels.map { ($0.model, $0.hourlyTokens.reduce(0,+)) })")
                print("hourly_tool_calls=\(snapshot.hourlyToolCalls) daily_tool_total=\(snapshot.dailyToolCalls.reduce(0,+))")
                print("this_month_tokens=\(snapshot.thisMonth.stat.tokens) cost=\(snapshot.thisMonth.stat.cost) days=\(snapshot.thisMonth.dailyTokens.count)")
                print("last_month_tokens=\(snapshot.lastMonth.stat.tokens) cost=\(snapshot.lastMonth.stat.cost) days=\(snapshot.lastMonth.dailyTokens.count)")
                semaphore.signal()
            } catch {
                fputs("ERROR: \(error.localizedDescription)\n", stderr)
                exit(1)
            }
        }
        semaphore.wait()
        exit(0)
    }
}
