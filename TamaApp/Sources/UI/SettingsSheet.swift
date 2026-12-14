import SwiftUI

/// Settings, and (in TestFlight builds only) tools for trying everything quickly.
struct SettingsSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismissSheet
    @Environment(\.paneClose) private var paneClose
    /// Closes the sheet, or the right-hand pane on a wide screen.
    private func dismiss() { if let paneClose { paneClose() } else { dismissSheet() } }
    @State private var prefs = Prefs.shared
    @State private var sharing = Stats.shared.sharing
    @State private var confirmErase = false
    @State private var erasing = false
    @State private var page = 0             // 0 general, 1 your data, 2 TestFlight
    @State private var editingAvatar = SettingsSheet.openAvatar
    /// Screenshots: open the avatar maker straight away.
    static var openAvatar = false
    @State private var askStars = false
    @State private var avatar = Avatar.mine
    @State private var name = CoParent.shared.myName
    @FocusState private var naming: Bool

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                SheetHeader(title: L.t("settings")) { dismiss() }
                HStack(spacing: 10) {
                    tab(0, L.t("set_general"))
                    tab(1, L.t("your_data"))
                    if Distribution.isTestFlight { tab(2, L.t("set_test")) }
                }
                switch page {
                case 1: yourData
                case 2: testFlight
                default: general
                }
                Text("Kibi \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                    .font(Theme.body(12)).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
        .sheet(isPresented: $editingAvatar) { AvatarEditor { avatar = $0; CoParent.shared.changed() } }
        .alert(L.t("erase_title"), isPresented: $confirmErase) {
            Button(L.t("erase_yes"), role: .destructive) {
                erasing = true
                Task {
                    let online = await game.eraseAll()
                    erasing = false
                    game.say(L.t(online ? "erase_done" : "erase_offline"))
                    dismiss()
                }
            }
            Button(L.t("cancel"), role: .cancel) {}
        } message: {
            Text(L.t("erase_body"))
        }
        .alert(L.t("to_stars_q", petName), isPresented: $askStars) {
            Button(game.starsButton, role: .destructive) { game.sendToStars(nil); dismiss() }
            Button(L.t("cancel"), role: .cancel) {}
        } message: { Text(game.starsBody) }
        .onChange(of: sharing) { _, on in Stats.shared.sharing = on }
        .onChange(of: prefs.notifications) { _, on in
            if on { Task { _ = await Notify.ask() } }
        }
    }

    private func tab(_ p: Int, _ title: String) -> some View {
        Button {
            Sound.shared.play("tap", volume: 0.6)
            withAnimation(.snappy(duration: 0.2)) { page = p }
        } label: {
            Text(title).font(Theme.label(14)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).padding(.vertical, 10)
        }
        .buttonStyle(ChunkyStyle(fill: page == p ? Theme.yellow : Theme.white, radius: 12))
    }

    // MARK: General

    @ViewBuilder private var general: some View {
        // You: your face and the name friends see.
        HStack(spacing: 14) {
            Button { editingAvatar = true } label: {
                Group {
                    if let avatar { AvatarView(avatar: avatar, size: 64) } else {
                        Image(systemName: "face.smiling").font(.system(size: 28, weight: .bold))
                            .frame(width: 64, height: 64)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.paper))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.ink, style: StrokeStyle(lineWidth: 2, dash: [5, 4])))
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "pencil").font(.system(size: 10, weight: .black))
                        .padding(5).background(Circle().fill(Theme.yellow))
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1.5))
                        .offset(x: 5, y: 5)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L.t("avatar_title"))
            VStack(alignment: .leading, spacing: 6) {
                TextField(L.t("your_name_hint"), text: $name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($naming)
                    .font(Theme.label(18))
                    .onSubmit { CoParent.shared.myName = name.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .onChange(of: naming) { _, on in if !on { CoParent.shared.myName = name.trimmingCharacters(in: .whitespacesAndNewlines) } }
                    .onChange(of: name) { _, n in if n.count > 20 { name = String(n.prefix(20)) } }
                Button(L.t(avatar == nil ? "avatar_make" : "avatar_edit")) { editingAvatar = true }
                    .font(Theme.label(13)).tint(Theme.ink)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .chunky(Theme.white, radius: 18)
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
        HStack(spacing: 10) {
            Button {
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.35))
                    withAnimation { prefs.onboarded = false }
                }
            } label: {
                Label(L.t("tour_again"), systemImage: "sparkles").font(Theme.label(15))
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.white))
            Button { GameCenter.shared.show() } label: {
                Label(L.t("gc_rankings"), systemImage: "trophy.fill").font(Theme.label(15))
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.white))
        }
        if game.canSendToStars(nil) {
            Button { askStars = true } label: {
                HStack(spacing: 10) {
                    Icon("moon", dot: 2.5)
                    Text(L.t("to_stars_named", petName)).font(Theme.label(15)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .foregroundStyle(Theme.white)
                .frame(maxWidth: .infinity).padding(.vertical, 13)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.night))
        }
        PlusCard()
    }

    private var petName: String { game.pet.stage == .egg || game.pet.name.isEmpty ? L.t("st.egg") : game.pet.name }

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

    // MARK: Your data

    private var yourData: some View {
        VStack(alignment: .leading, spacing: 12) {
            group {
                toggle(L.t("share_stats"), $sharing)
            }
            Button { confirmErase = true } label: {
                HStack(spacing: 8) {
                    if erasing { ProgressView().tint(Theme.ink) }
                    Text(L.t("erase_button")).font(Theme.label(15))
                }
                .frame(maxWidth: .infinity).padding(.vertical, 13)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.pink))
            .disabled(erasing)
            Link(L.t("privacy"), destination: Plus.privacyURL)
                .font(Theme.label(13)).tint(Theme.ink)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: TestFlight tools

    /// Whether Game Center is signed in and taking scores, and where you stand.
    private var gameCenterBox: some View {
        let gc = GameCenter.shared
        return VStack(alignment: .leading, spacing: 6) {
            Text("Game Center").font(Theme.label(14))
            Text(gc.status).font(Theme.body(12))
            if !gc.lastSent.isEmpty { Text(gc.lastSent).font(Theme.body(12)).foregroundStyle(Theme.muted) }
            ForEach(gc.ranks, id: \.self) { Text($0).font(Theme.body(12)) }
            HStack(spacing: 8) {
                Button {
                    gc.opened()
                } label: {
                    Text("Send my bests").font(Theme.label(13)).frame(maxWidth: .infinity).padding(.vertical, 9)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 10))
                Button {
                    Task { await gc.loadRanks() }
                } label: {
                    Text("My ranks").font(Theme.label(13)).frame(maxWidth: .infinity).padding(.vertical, 9)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 10))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .chunky(Theme.white, radius: 14, shadow: 3)
    }

    private var testFlight: some View {
        VStack(alignment: .leading, spacing: 14) {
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
            Button {
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.4))
                    game.previewSage()
                }
            } label: {
                Label(L.t("sage_preview"), systemImage: "star.circle.fill").font(Theme.label(14))
                    .frame(maxWidth: .infinity).padding(.vertical, 11)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.yellow, radius: 12))
            gameCenterBox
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
