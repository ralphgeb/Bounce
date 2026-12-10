import UIKit

/// Things the phone already knows that need no permission: whether it's plugged in. Charging
/// the phone charges the pet too (one energy box a day).
@MainActor
enum Phone {
    private static var watching: NSObjectProtocol?

    static func start() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        check()
        guard watching == nil else { return }
        watching = NotificationCenter.default.addObserver(forName: UIDevice.batteryStateDidChangeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in check() }
        }
    }

    static func check() {
        let s = UIDevice.current.batteryState
        if s == .charging || s == .full { Game.shared.phoneCharging() }
    }
}
