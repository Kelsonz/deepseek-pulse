import AppKit

/// Watches the app bundle's build stamp.  When a freshly built bundle is put
/// in place, the running app relaunches itself from the same path, so local
/// development does not need to reinstall a DMG.
@MainActor
final class HotReloadController {
    static let shared = HotReloadController()

    private let defaultsKey = "deepseekPulse.autoHotReload"
    private var timer: Timer?
    private var launchStamp: String?
    private var pendingStamp: String?
    private var stableTicks = 0
    private var isReloading = false

    var autoEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: defaultsKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: defaultsKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: defaultsKey)
        }
    }

    func start() {
        launchStamp = currentBuildStamp()
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func reloadNow() {
        guard !isReloading else { return }
        isReloading = true
        performReload()
    }

    private func tick() {
        guard autoEnabled, !isReloading else { return }
        guard let stamp = currentBuildStamp() else { return }

        guard stamp != launchStamp else {
            pendingStamp = nil
            stableTicks = 0
            return
        }

        if stamp == pendingStamp {
            stableTicks += 1
        } else {
            pendingStamp = stamp
            stableTicks = 0
        }

        // Wait until the new bundle has been stable for two ticks, so a build
        // that is still being assembled cannot trigger a relaunch.
        guard stableTicks >= 2 else { return }
        isReloading = true
        performReload()
    }

    private func currentBuildStamp() -> String? {
        guard let url = Bundle.main.url(forResource: "build-info", withExtension: "txt"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return String(decoding: data, as: UTF8.self)
    }

    private func performReload() {
        let appURL = Bundle.main.bundleURL
        let executable = appURL.appendingPathComponent("Contents/MacOS/DeepSeekPulse")
        guard FileManager.default.isExecutableFile(atPath: executable.path) else {
            isReloading = false
            return
        }

        let pid = ProcessInfo.processInfo.processIdentifier
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = [
            "-c",
            "while kill -0 \"$DSH_RELOAD_PID\" 2>/dev/null; do sleep 0.15; done; /usr/bin/open -n \"$DSH_RELOAD_APP\"",
        ]
        helper.environment = [
            "DSH_RELOAD_PID": String(pid),
            "DSH_RELOAD_APP": appURL.path,
        ]

        do {
            try helper.run()
        } catch {
            isReloading = false
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            NSApp.terminate(nil)
        }
    }
}
