import CoreMotion
import Foundation
import HealthKit

/// Today's steps, the same number Apple Health shows (it adds an Apple Watch's steps to the
/// iPhone's), or the iPhone's motion chip on its own if Health isn't allowed. Asks permission the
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

    private static let health = HKHealthStore()

    /// Steps since midnight (the higher of Health's count and the iPhone's), or nil if neither can be read.
    static func today() async -> Int? {
        let fromHealth = await healthToday()
        let fromPhone = await phoneToday()
        switch (fromHealth, fromPhone) {
        case let (h?, p?): return max(h, p)
        case let (h?, nil): return h
        default: return fromPhone
        }
    }

    /// Apple Health's step count for today (iPhone and Apple Watch together, without counting twice).
    private static func healthToday() async -> Int? {
        guard HKHealthStore.isHealthDataAvailable(), let type = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return nil }
        let store = health
        // Shows Apple's Health permission sheet the first time only.
        try? await store.requestAuthorization(toShare: [], read: [type])
        let start = Calendar.current.startOfDay(for: Date())
        let range = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { (cont: CheckedContinuation<Int?, Never>) in
            let q = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: range, options: .cumulativeSum) { @Sendable _, stats, _ in
                let n = stats?.sumQuantity()?.doubleValue(for: .count())
                cont.resume(returning: n.map { Int($0) })
            }
            store.execute(q)
        }
    }

    /// The iPhone's own count, from its motion chip.
    private static func phoneToday() async -> Int? {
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
