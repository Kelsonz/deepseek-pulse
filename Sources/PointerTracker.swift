import SwiftUI

/// Tracks the pointer inside the compact panel so the beam glow can follow it.
@MainActor
final class PointerTracker: ObservableObject {
    @Published private(set) var location: CGPoint?
    @Published private(set) var isMoving = false

    private var idleTask: Task<Void, Never>?

    func update(_ point: CGPoint) {
        location = point
        isMoving = true
        idleTask?.cancel()
        idleTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            self?.isMoving = false
        }
    }

    func clear() {
        idleTask?.cancel()
        idleTask = nil
        location = nil
        isMoving = false
    }
}
