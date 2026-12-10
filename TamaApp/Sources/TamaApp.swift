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
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        if let meta = options.cloudKitShareMetadata {
            Task { @MainActor in CoParent.shared.offer(meta) }
        }
    }

    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata) {
        Task { @MainActor in CoParent.shared.offer(metadata) }
    }
}

@main
struct TamaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var game = Game.shared
    @State private var co = CoParent.shared
    @Environment(\.scenePhase) private var phase
    private let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some Scene {
        WindowGroup {
            ZStack {
                HomeView(game: game)
                if let o = game.overlay {
                    OverlayView(game: game, overlay: o)
                        .transition(.opacity)
                        .id(o.id)
                }
                #if DEBUG
                if game.showWidgets { WidgetGallery(game: game) }
                #endif
            }
            .appColumn()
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
                Button(L.t("join_yes")) { Task { await co.acceptPending() } }
                Button(L.t("cancel"), role: .cancel) { co.declinePending() }
            } message: {
                Text(L.t("join_body", co.pendingName ?? "Kibi", game.pet.name.isEmpty ? L.t("st.egg") : game.pet.name))
            }
            .onChange(of: phase) { _, now in
                switch now {
                case .active:
                    Notify.clear()
                    Stats.shared.began()
                    game.checkWidget()
                    game.tick()
                    co.startPolling()
                    Phone.check()
                    Task { if Steps.allowed || Prefs.shared.stepsAsked { await game.updateSteps() } }
                case .background:
                    co.stopPolling()
                    game.tick()
                    game.save()
                    Stats.shared.ended()
                    Notify.schedule(pet: game.pet, simNow: game.simNow, speed: game.speed)
                    WidgetLink.write(pet: game.pet, simNow: game.simNow, speed: game.speed, reload: true)
                default:
                    break
                }
            }
            .task {
                #if DEBUG
                if let scene = UserDefaults.standard.string(forKey: "demo") { game.demo(scene) }
                #endif
                Sound.shared.prepare()
                co.startPolling()
                Phone.start()
            }
        }
    }
}
