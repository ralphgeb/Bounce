import SwiftUI
import CloudKit

/// iOS hands a tapped iCloud share link (a friend's shared pet) to the scene.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: session.role)
        c.delegateClass = SceneDelegate.self
        return c
    }

    /// Which ways round the app turns. An iPad, or an unfolded iPhone Duo, any way: sideways is the
    /// two-pane layout. A phone-sized screen (an iPhone, a Duo's cover screen) stays upright: on
    /// its side it's too short for either layout.
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        if UIDevice.current.userInterfaceIdiom == .pad { return .all }
        let b = window?.windowScene?.screen.bounds.size ?? window?.bounds.size ?? .zero
        guard b.width > 0 else { return .portrait }
        return min(b.width, b.height) < 560 ? .portrait : .allButUpsideDown
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        if let meta = options.cloudKitShareMetadata {
            Task { @MainActor in CoParent.shared.offer(meta) }
        }
    }

    /// Folded or unfolded (a Duo moving between its screens): ask again which ways round it may turn.
    func windowScene(_ windowScene: UIWindowScene, didUpdate previousCoordinateSpace: UICoordinateSpace,
                     interfaceOrientation previousInterfaceOrientation: UIInterfaceOrientation,
                     traitCollection previousTraitCollection: UITraitCollection) {
        guard previousCoordinateSpace.bounds.size != windowScene.coordinateSpace.bounds.size else { return }
        windowScene.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        NotificationCenter.default.post(name: Layout.reshaped, object: nil)
        // Folded onto the cover screen while sideways: back upright (it only works upright).
        let b = windowScene.screen.bounds.size
        if UIDevice.current.userInterfaceIdiom != .pad, min(b.width, b.height) < 560,
           !windowScene.effectiveGeometry.interfaceOrientation.isPortrait {
            windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait))
        }
        // Once more after the change has settled.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            NotificationCenter.default.post(name: Layout.reshaped, object: nil)
        }
    }

    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata) {
        Task { @MainActor in CoParent.shared.offer(metadata) }
    }
}

@main
struct TamaApp: App {
    /// "Uni the unicorn" (or "an egg").
    static func petLabel(_ p: Pet?) -> String {
        guard let p else { return "" }
        if p.stage == .egg || p.name.isEmpty { return L.t("cloud_egg", L.species(p.species).lowercased()) }
        return L.t("cloud_pet", p.name, L.species(p.species).lowercased())
    }

    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var game = Game.shared
    @State private var co = CoParent.shared
    @State private var cloud = CloudSave.shared
    @Environment(\.scenePhase) private var phase
    private let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    /// The opening screen: only the very first time the app is opened (never again once you've
    /// started playing). In the screenshot runs only when asked for, and then it stays.
    @State private var splash = UserDefaults.standard.string(forKey: "demo").map { $0.contains("splash") }
        ?? !(UserDefaults.standard.bool(forKey: "splash.seen") || Prefs.shared.onboarded)

    var body: some Scene {
        WindowGroup {
            ZStack {
                HomeView(game: game)
                if let o = game.overlay {
                    OverlayView(game: game, overlay: o)
                        .readingDirection()
                        .transition(.opacity)
                        .id(o.id)
                }
                #if DEBUG
                if game.showWidgets { WidgetGallery(game: game) }
                #endif
            }
            .appColumn()
            .overlay {
                if splash {
                    SplashView()
                        .transition(.opacity)
                        .task {
                            if UserDefaults.standard.string(forKey: "demo") != nil { return }
                            UserDefaults.standard.set(true, forKey: "splash.seen")
                            try? await Task.sleep(for: .milliseconds(2500))
                            withAnimation(.easeOut(duration: 0.35)) { splash = false }
                        }
                }
            }
            .animation(.easeOut(duration: 0.2), value: game.overlay)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: game.toast)
            .preferredColorScheme(.light)
            .onReceive(clock) { _ in game.tick() }
            .onOpenURL { url in
                if url.scheme == "kibi" || url.scheme == "tama" {
                    game.visit(from: url.absoluteString)
                } else if url.absoluteString.contains("icloud.com/share") {
                    Task { await co.open(url: url) }
                }
            }
            .alert(L.t("join_title", co.pendingName ?? "Kibi"), isPresented: Binding(
                get: { co.pending != nil },
                set: { if !$0 { co.declinePending() } })) {
                if game.canAddPet {
                    Button(L.t("join_tab", co.pendingName ?? "Kibi")) { co.acceptPending(replace: false) }
                }
                Button(L.t("join_replace", Self.petLabel(game.pet)), role: .destructive) { co.acceptPending(replace: true) }
                Button(L.t("cancel"), role: .cancel) { co.declinePending() }
            } message: {
                Text(L.t(game.canAddPet ? "join_body2" : game.petCount >= Game.maxPets ? "join_body_full" : "join_body_plus",
                         co.pendingName ?? "Kibi", Self.petLabel(game.pet)))
            }
            .alert(L.t("cloud_title"), isPresented: Binding(
                get: { cloud.choice != nil },
                set: { if !$0 && cloud.choice != nil { cloud.choose(cloud: true) } })) {
                Button(L.t("cloud_use", Self.petLabel(cloud.choice?.cloud.pet))) { cloud.choose(cloud: true) }
                Button(L.t("cloud_keep", Self.petLabel(game.pet))) { cloud.choose(cloud: false) }
            } message: {
                Text(L.t("cloud_body", Self.petLabel(cloud.choice?.cloud.pet), Self.petLabel(game.pet)))
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                // A new time zone (or the clocks went forward or back): bedtime moves with it.
                NSTimeZone.resetSystemTimeZone()
                game.tick()
                WidgetLink.write(pet: game.pet, stepped: game.data.stepped, simNow: game.simNow, lastReal: game.data.lastReal, speed: game.speed, coins: game.coins,
                                 boxes: game.boxes, reload: true,
                                 others: game.others.map { ($0.pet, $0.stepped, $0.share != nil) }, shared: game.data.share != nil)
            }
            .onChange(of: phase) { _, now in
                switch now {
                case .active:
                    // Travelled, or the time zone changed while away: night follows the clock here.
                    NSTimeZone.resetSystemTimeZone()
                    cloud.refresh()
                    Notify.clear()
                    Stats.shared.began()
                    game.checkWidget()
                    game.tick()
                    co.opened()
                    GameCenter.shared.opened()
                    PlayDates.shared.start()
                    Phone.check()
                    Task { if Steps.allowed || Prefs.shared.stepsAsked { await game.updateSteps() } }
                case .background:
                    co.stopPolling()
                    PlayDates.shared.stop()
                    game.tick()
                    game.save()
                    if let raw = try? JSONEncoder().encode(game.data) { cloud.saved(raw, now: true) }
                    Stats.shared.ended()
                    Notify.schedule(pet: game.pet, simNow: game.simNow, speed: game.speed)
                    WidgetLink.write(pet: game.pet, stepped: game.data.stepped, simNow: game.simNow, lastReal: game.data.lastReal, speed: game.speed, coins: game.coins,
                                     boxes: game.boxes, reload: true,
                                     others: game.others.map { ($0.pet, $0.stepped, $0.share != nil) }, shared: game.data.share != nil)
                default:
                    break
                }
            }
            .task {
                #if DEBUG
                if let scene = UserDefaults.standard.string(forKey: "demo") { game.demo(scene) }
                #endif
                Sound.shared.prepare()
                GameCenter.shared.start()
                cloud.start()
                co.startPolling()
                PlayDates.shared.start()
                Phone.start()
            }
        }
    }
}
