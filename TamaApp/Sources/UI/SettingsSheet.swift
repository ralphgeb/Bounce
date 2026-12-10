import SwiftUI

/// Settings, and (in TestFlight builds only) tools for trying everything quickly.
struct SettingsSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismiss
    @State private var prefs = Prefs.shared

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                SheetHeader(title: L.t("settings")) { dismiss() }
                group {
                    row(L.t("language")) {
                        Picker("", selection: $prefs.language) {
                            ForEach(Prefs.Language.allCases) { Text(L.t("lang." + $0.rawValue)).tag($0) }
                        }
                        .pickerStyle(.menu)
                        .tint(Theme.ink)
                    }
                    toggle(L.t("sounds"), $prefs.sound)
                    toggle(L.t("haptics"), $prefs.haptics)
                    toggle(L.t("notifications"), $prefs.notifications)
                }
                Button {
                    dismiss()
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(0.35))
                        game.overlay = .tutorial
                    }
                } label: {
                    Text(L.t("tutorial_again")).font(Theme.label(16)).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white))
                PlusCard()
                if Distribution.isTestFlight { testFlight }
                Text("Tama \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                    .font(Theme.body(12)).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
        .onChange(of: prefs.notifications) { _, on in
            if on { Task { _ = await Notify.ask() } }
        }
    }

    private func group<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .padding(.horizontal, 16)
            .chunky(Theme.white, radius: 18)
    }

    private func row<Trailing: View>(_ title: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack {
            Text(title).font(Theme.label(15))
            Spacer()
            trailing()
        }
        .frame(minHeight: 52)
    }

    private func toggle(_ title: String, _ on: Binding<Bool>) -> some View {
        Toggle(isOn: on) { Text(title).font(Theme.label(15)) }
            .tint(Theme.lilac)
            .frame(minHeight: 52)
    }

    // MARK: TestFlight tools

    private var testFlight: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "hammer.fill")
                Text(L.t("tf_tools")).font(Theme.label(18))
            }
            Text(L.t("speed")).font(Theme.label(14))
            HStack(spacing: 8) {
                ForEach([1.0, 10, 60, 360, 1440], id: \.self) { s in
                    Button { game.setSpeed(s) } label: {
                        Text(s == 1 ? "1×" : "\(Int(s))×").font(Theme.label(13)).frame(maxWidth: .infinity).padding(.vertical, 9)
                    }
                    .buttonStyle(ChunkyStyle(fill: game.speed == s ? Theme.yellow : Theme.white, radius: 10))
                }
            }
            Text(L.t("next_egg")).font(Theme.label(14))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                tfChoice(nil)
                ForEach(Species.allCases) { tfChoice($0) }
            }
            Text(L.t("unicorn_chance", Game.unicornOdds)).font(Theme.body(12)).foregroundStyle(Theme.muted)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                tool("grow") { game.growNow() }
                tool("make_hungry") { game.debug("hungry") }
                tool("make_dirty") { game.debug("dirty") }
                tool("make_sick") { game.debug("sick") }
                tool("make_tantrum") { game.debug("tantrum") }
                tool("make_sleepy") { game.debug("sleepy") }
                tool("make_lonely") { game.debug("lonely") }
                tool("give_coins") { game.addCoins(500) }
                tool("add_steps") { game.addSteps(2000) }
                tool("refill_energy") { game.addBoxes(5); game.save() }
                tool("drain_energy") { game.addBoxes(-5); game.save() }
            }
            if Plus.shared.active && !Plus.shared.subscribed {
                Button(L.t("plus_test_end")) { Plus.shared.testCancel() }.font(Theme.label(14))
            }
            Button("Send a test notification in 5 s") { Notify.test(name: game.pet.name) }
                .font(Theme.label(14))
            Button("Pretend a friend visited") { _ = game.visit(from: Self.sampleFriend) ; dismiss() }
                .font(Theme.label(14))
            HStack(spacing: 10) {
                Button { game.kill(); dismiss() } label: {
                    Text(L.t("kill")).font(Theme.label(13)).frame(maxWidth: .infinity).padding(.vertical, 11)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.pink, radius: 12))
                Button { game.startOver(); dismiss() } label: {
                    Text(L.t("fresh")).font(Theme.label(13)).frame(maxWidth: .infinity).padding(.vertical, 11)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.pink, radius: 12))
            }
        }
        .padding(16)
        .chunky(Theme.sky, radius: 18)
    }

    /// A made-up friend's card, for trying visits.
    static let sampleFriend: String = {
        let card = ["n": "Mochi", "s": "rabbit", "t": "teen", "h": "hat_bow"]
        let raw = (try? JSONSerialization.data(withJSONObject: card, options: [.sortedKeys])) ?? Data()
        return raw.base64EncodedString()
    }()

    private func tfChoice(_ s: Species?) -> some View {
        let on = game.nextSpecies == s
        return Button { game.setNextSpecies(s) } label: {
            Text(s.map { L.species($0) } ?? L.t("random")).font(Theme.label(11)).lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity).padding(.vertical, 9)
        }
        .buttonStyle(ChunkyStyle(fill: on ? Theme.yellow : Theme.white, radius: 10))
    }

    private func tool(_ key: String, run: @escaping () -> Void) -> some View {
        Button {
            run()
            Haptics.tap(.light)
        } label: {
            Text(L.t(key)).font(Theme.label(12)).lineLimit(2).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 34).padding(.vertical, 6)
        }
        .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 10))
    }
}
