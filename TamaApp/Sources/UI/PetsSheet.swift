import SwiftUI

/// Your pets: up to four places, your own pets and friends' pets you help with, side by side.
/// Tap one to show it; an empty place hatches a new egg or joins a friend's pet (Kibi Plus).
struct PetsSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismissSheet
    @Environment(\.paneClose) private var paneClose
    private func dismiss() { if let paneClose { paneClose() } else { dismissSheet() } }
    @State private var plus = Plus.shared
    @State private var scanning = false
    @State private var adding = false
    @State private var letGo: Game.Page?
    @State private var toStars: Game.Page?

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: L.t("pets_title")) { dismiss() }
                HStack(alignment: .firstTextBaseline) {
                    Text(L.t("pets_line")).font(Theme.body(14)).foregroundStyle(Theme.ink.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Chip(text: "\(game.petCount)/\(Game.maxPets)", fill: Theme.peach)
                }
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(game.pages) { card($0) }
                    ForEach(0..<max(0, Game.maxPets - game.petCount), id: \.self) { i in emptyPlace(first: i == 0) }
                }
                if game.canAddPet {
                    addButtons
                } else if game.petCount >= Game.maxPets {
                    Label(L.t("pets_full", Game.maxPets), systemImage: "house.fill")
                        .font(Theme.label(14)).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14).chunky(Theme.peach, radius: 14)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L.t("pets_plus_title")).font(Theme.label(17))
                        Text(L.t("pets_plus_line", Game.maxPets)).font(Theme.body(13)).foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 4)
                    PlusCard(compact: true)
                }
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
        .confirmationDialog(L.t("pets_add_q"), isPresented: $adding, titleVisibility: .visible) {
            Button(L.t("hatch_egg")) { hatch() }
            Button(L.t("join_friend_pet")) { scanning = true }
        }
        .sheet(isPresented: $scanning) { ScanSheet(game: game) { scanning = false; dismiss() } }
        .confirmationDialog(L.t("let_go_q", name(letGo?.pet)), isPresented: Binding(get: { letGo != nil }, set: { if !$0 { letGo = nil } }),
                            titleVisibility: .visible) {
            Button(L.t("let_go"), role: .destructive) {
                if let id = letGo?.slot { withAnimation(.snappy) { game.releasePet(id) } }
                letGo = nil
            }
        } message: { Text(L.t("let_go_body", name(letGo?.pet))) }
        .confirmationDialog(L.t("to_stars_q", name(toStars?.pet)), isPresented: Binding(get: { toStars != nil }, set: { if !$0 { toStars = nil } }),
                            titleVisibility: .visible) {
            Button(toStars?.slot == nil ? game.starsButton : L.t("to_stars"), role: .destructive) {
                if let t = toStars { withAnimation(.snappy) { game.sendToStars(t.slot) } }
                toStars = nil
            }
        } message: { Text(toStars?.slot == nil ? game.starsBody : L.t("to_stars_body_more", name(toStars?.pet))) }
    }

    private func name(_ p: Pet?) -> String {
        guard let p else { return "" }
        return p.stage == .egg || p.name.isEmpty ? L.t("st.egg") : p.name
    }

    // MARK: Places

    private func card(_ t: Game.Page) -> some View {
        let current = t.slot == nil
        let p = t.pet
        let calling = !current && (!p.calls.isEmpty || !p.alive)
        return Button {
            Sound.shared.play("select", volume: 0.6)
            Haptics.tap(.light)
            if let id = t.slot { game.switchPet(to: id) }
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .bottom) {
                    GridSky(night: false, cell: 14)
                    Rectangle().fill(Theme.mint).frame(height: 10)
                        .overlay(Rectangle().fill(Theme.ink).frame(height: 2), alignment: .top)
                    PetSprite(species: p.species, stage: p.stage, mood: p.alive ? (calling ? .sad : .happy) : .dead, hat: p.hat, pixel: 3.4, form: p.form)
                        .padding(.bottom, 8)
                }
                .frame(height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.ink, lineWidth: 2))
                .overlay(alignment: .topTrailing) {
                    if calling {
                        Circle().fill(Theme.pink).frame(width: 14, height: 14)
                            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2)).padding(6)
                    }
                }
                Text(name(p)).font(Theme.label(16)).lineLimit(1)
                HStack(spacing: 5) {
                    Image(systemName: t.share == nil ? "person.fill" : "person.2.fill").font(.system(size: 10, weight: .bold))
                    Text(L.t(t.share == nil ? "pet_yours" : (t.share?.mine ?? true) ? "pet_shared" : "pet_friends"))
                        .font(Theme.body(12)).lineLimit(1)
                }
                .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
        }
        .buttonStyle(ChunkyStyle(fill: current ? Theme.yellow : Theme.white, radius: 16))
        .overlay(alignment: .topLeading) {
            if current {
                Text(L.t("on_screen")).font(Theme.label(10)).padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Capsule().fill(Theme.white)).overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1.5))
                    .offset(x: 14, y: 14)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .topTrailing) {
            if t.share == nil {
                Menu {
                    Button(role: .destructive) { toStars = t } label: { Label(L.t("to_stars"), systemImage: "sparkles") }
                    if !current {
                        Button(role: .destructive) { letGo = t } label: { Label(L.t("let_go"), systemImage: "hand.wave") }
                    }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 13, weight: .black))
                        .frame(width: 30, height: 26)
                        .background(Capsule().fill(Theme.white))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1.5))
                }
                .padding(14)
            }
        }
        .accessibilityLabel(name(p) + (current ? ", " + L.t("on_screen") : ""))
    }

    /// A free place: with Kibi Plus it adds a pet; without, it shows the lock.
    private func emptyPlace(first: Bool) -> some View {
        let open = plus.active
        return Button {
            Sound.shared.play("tap", volume: 0.6)
            if open { adding = true }
        } label: {
            VStack(spacing: 8) {
                Image(systemName: open ? "plus" : "lock.fill").font(.system(size: 22, weight: .black))
                Text(L.t(open ? "pets_free" : "pets_locked")).font(Theme.label(13)).multilineTextAlignment(.center)
            }
            .foregroundStyle(open ? Theme.ink : Theme.muted)
            .frame(maxWidth: .infinity, minHeight: 172)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.white.opacity(open ? 0.7 : 0.35)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.ink.opacity(open ? 0.6 : 0.3), style: StrokeStyle(lineWidth: 2.5, dash: [7, 6])))
        }
        .buttonStyle(.plain)
        .disabled(!open)
    }

    private var addButtons: some View {
        VStack(spacing: 10) {
            Button(action: hatch) {
                HStack(spacing: 10) {
                    Icon("egg", dot: 2).frame(height: 22)
                    Text(L.t("hatch_egg")).font(Theme.label(16))
                }
                .frame(maxWidth: .infinity).padding(.vertical, 13)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.yellow))
            Button { Sound.shared.play("select"); scanning = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "qrcode.viewfinder").font(.system(size: 18, weight: .bold))
                    Text(L.t("join_friend_pet")).font(Theme.label(16))
                }
                .frame(maxWidth: .infinity).padding(.vertical, 13)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.mint))
            Text(L.t("join_friend_line")).font(Theme.body(12)).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func hatch() {
        Sound.shared.play("select")
        game.addEgg()
        dismiss()
    }
}

/// The camera, for a friend's code: a play date, or an invitation to look after their pet.
struct ScanSheet: View {
    @Bindable var game: Game
    var done: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            SheetHeader(title: L.t("scan_code")) { done() }
            if CodeScanner.available {
                CodeScanner { s in
                    Haptics.notify(.success)
                    if FriendCode.handle(s, game: game) { done() } else { Sound.shared.play("nope") }
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.border))
                Text(L.t("scan_line")).font(Theme.body(14)).foregroundStyle(Theme.ink.opacity(0.75)).multilineTextAlignment(.center)
            } else {
                Spacer()
                Image(systemName: "camera").font(.system(size: 40, weight: .bold))
                Text(L.t("no_camera")).font(Theme.label(15)).multilineTextAlignment(.center)
                Spacer()
            }
        }
        .padding(20)
        .foregroundStyle(Theme.ink)
        .presentationBackground(Theme.paper)
        .presentationCornerRadius(28)
    }
}

/// A scanned or pasted code: an iCloud invitation to look after a pet together, or a play date.
@MainActor
enum FriendCode {
    static func handle(_ text: String, game: Game) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.contains("icloud.com/share"), let url = URL(string: t) {
            Task { await CoParent.shared.open(url: url) }
            return true
        }
        return game.visit(from: t)
    }
}
