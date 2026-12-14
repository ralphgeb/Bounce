import SwiftUI
import UIKit

/// The player's settings, kept on the iPhone.
@MainActor
@Observable
final class Prefs {
    static let shared = Prefs()
    private let d = UserDefaults.standard

    enum Language: String, CaseIterable, Identifiable {
        case system, en, ja, ko, zhHans = "zh-Hans", zhHant = "zh-Hant", es, pt = "pt-BR", fr, de, ar
        var id: String { rawValue }
    }

    var language: Language { didSet { d.set(language.rawValue, forKey: "lang") } }
    var sound: Bool { didSet { d.set(sound, forKey: "sound") } }
    var haptics: Bool { didSet { d.set(haptics, forKey: "haptics") } }
    var notifications: Bool { didSet { d.set(notifications, forKey: "notify") } }
    var tutorialSeen: Bool { didSet { d.set(tutorialSeen, forKey: "tutorial") } }
    /// The welcome pages, once (players from before them count as welcomed).
    var onboarded: Bool { didSet { d.set(onboarded, forKey: "onboarded") } }
    var stepsAsked: Bool { didSet { d.set(stepsAsked, forKey: "stepsAsked") } }

    private init() {
        language = Language(rawValue: d.string(forKey: "lang") ?? "") ?? .system
        sound = d.object(forKey: "sound") as? Bool ?? true
        haptics = d.object(forKey: "haptics") as? Bool ?? true
        notifications = d.object(forKey: "notify") as? Bool ?? true
        tutorialSeen = d.bool(forKey: "tutorial")
        onboarded = d.object(forKey: "onboarded") as? Bool ?? d.bool(forKey: "tutorial")
        stepsAsked = d.bool(forKey: "stepsAsked")
    }

    /// Back to how a new install starts (Delete all my data).
    func resetAll() {
        language = .system
        sound = true
        haptics = true
        notifications = true
        tutorialSeen = false
        onboarded = false
        stepsAsked = false
    }

    /// The language the words are in: the one picked, or (Automatic) the first of the phone's
    /// languages that Kibi speaks, else English.
    var code: String {
        if language != .system { return language.rawValue }
        for id in Locale.preferredLanguages {
            if let c = Prefs.match(id) { return c }
        }
        return "en"
    }

    nonisolated static func match(_ id: String) -> String? {
        let l = Locale(identifier: id)
        let lang = l.language.languageCode?.identifier ?? String(id.prefix(2))
        switch lang {
        case "en", "ja", "ko", "es", "fr", "de", "ar": return lang
        case "pt": return "pt-BR"
        case "zh":
            let script = l.language.script?.identifier
            let region = l.language.region?.identifier ?? ""
            if script == "Hant" || (script == nil && ["TW", "HK", "MO"].contains(region)) { return "zh-Hant" }
            return "zh-Hans"
        default: return nil
        }
    }

    var isJapanese: Bool { code == "ja" }
    /// Arabic reads right to left.
    var rtl: Bool { code == "ar" }
}

/// TestFlight builds show a testing tab in Settings (never App Store downloads or App Review).
enum Distribution {
    static let isTestFlight: Bool = {
        #if DEBUG || targetEnvironment(simulator)
        return true
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }()
}

enum Haptics {
    @MainActor static func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light, intensity: CGFloat = 1) {
        guard Prefs.shared.haptics else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: intensity)
    }

    @MainActor static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard Prefs.shared.haptics else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}
