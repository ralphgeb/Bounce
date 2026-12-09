import SwiftUI

@main
struct TamaApp: App {
    @State private var game = Game.shared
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
            }
            .animation(.easeOut(duration: 0.2), value: game.overlay)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: game.toast)
            .preferredColorScheme(.light)
            .onReceive(clock) { _ in game.tick() }
            .onOpenURL { url in
                if url.scheme == "tama" { game.visit(from: url.absoluteString) }
            }
            .onChange(of: phase) { _, now in
                switch now {
                case .active:
                    Notify.clear()
                    game.tick()
                    Task { if Steps.allowed || Prefs.shared.stepsAsked { await game.updateSteps() } }
                case .background:
                    game.tick()
                    game.save()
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
                if Prefs.shared.notifications && UserDefaults.standard.string(forKey: "demo") == nil { _ = await Notify.ask() }
            }
        }
    }
}
