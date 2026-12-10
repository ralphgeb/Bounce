import CoreMotion
import Foundation

/// Today's steps from the iPhone's motion chip (no Health access needed). Asks permission the
/// first time it's used; your steps never leave the phone.
@MainActor
enum Steps {
    private static let pedometer = CMPedometer()

    static var available: Bool { CMPedometer.isStepCountingAvailable() }

    static var denied: Bool {
        let s = CMPedometer.authorizationStatus()
        return s == .denied || s == .restricted
    }

    static var allowed: Bool { CMPedometer.authorizationStatus() == .authorized }

    /// Steps since midnight, or nil if they can't be read.
    static func today() async -> Int? {
        guard available, !denied else { return nil }
        let start = Calendar.current.startOfDay(for: Date())
        let p = pedometer
        return await withCheckedContinuation { (cont: CheckedContinuation<Int?, Never>) in
            // The answer comes on a background queue: the closure must not be tied to the main thread.
            p.queryPedometerData(from: start, to: Date()) { @Sendable data, _ in
                cont.resume(returning: data?.numberOfSteps.intValue)
            }
        }
    }
}
