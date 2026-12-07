import Foundation

@main
struct PriceTest {
    static func main() {
        run()
    }

    static func run() {
let formatter = DateFormatter()
formatter.locale = Locale(identifier: "en_US_POSIX")
formatter.timeZone = PriceSchedule.timeZone
formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"

let samples = [
    "2026-12-01 10:00:00",
    "2026-12-01 12:30:00",
    "2026-12-01 17:25:00",
    "2026-12-01 18:30:00",
    "2026-12-04 17:30:00",
    "2026-12-04 18:30:00",
    "2026-12-05 10:00:00",
    "2027-01-01 10:00:00",
    "2027-02-05 10:00:00",
    "2027-10-01 10:00:00",
    "2027-10-08 09:30:00",
]

for text in samples {
    guard let date = formatter.date(from: text) else { continue }
    let state = PriceSchedule.state(at: date)
    print("\(text) -> \(state.period.shortTitle), next \(PriceFormat.transition(state.nextTransition, from: date)), prev \(PriceFormat.clock(state.previousTransition)), progress \(String(format: "%.2f", state.progress)), countdown \(state.countdownText)")
}
    }
}
