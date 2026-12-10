import SwiftUI

/// Friends: your pet's code (a QR code with your pet in the middle) for a friend to scan, a
/// scanner for theirs, and looking after one pet together. No account needed: a play-date code
/// carries the pet (name, animal, stage, hat), nothing about you; a shared pet lives in iCloud.
struct FriendsSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismiss
    @State private var mode = 0            // 0 play dates, 1 together
    @State private var scanning = false
    @State private var code = ""
    @State private var bad = false
    @State private var shareURL: URL?
    @State private var co = CoParent.shared

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: L.t("friends")) { dismiss() }
                HStack(spacing: 10) {
                    tab(0, L.t("tab_visit"))
                    tab(1, L.t("tab_together"))
                }
                if mode == 0 { visits } else { together }
                if !game.data.friends.isEmpty { friendsList }
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
        .onChange(of: code) { bad = false }
        .sheet(isPresented: $scanning) { scanner }
        .onAppear {
            if let u = game.data.share?.url { shareURL = URL(string: u) }
            if game.data.share != nil { mode = 1 }
        }
    }

    private func tab(_ m: Int, _ title: String) -> some View {
        Button {
            Sound.shared.play("tap", volume: 0.6)
            withAnimation(.snappy(duration: 0.2)) { mode = m }
        } label: {
            Text(title).font(Theme.label(14)).frame(maxWidth: .infinity).padding(.vertical, 10)
        }
        .buttonStyle(ChunkyStyle(fill: mode == m ? Theme.yellow : Theme.white, radius: 12))
    }

    // MARK: Play dates

    @ViewBuilder private var visits: some View {
        Text(L.t("friends_line")).font(Theme.body(14)).foregroundStyle(Theme.ink.opacity(0.8))
            .fixedSize(horizontal: false, vertical: true)
        if game.pet.stage != .egg && game.pet.alive {
            codeCard(text: game.inviteURL.absoluteString, caption: L.t("my_code"))
            let p = game.pet
            ShareLink(item: L.t("invite_text", p.name, L.species(p.species).lowercased(), game.inviteURL.absoluteString),
                      subject: Text("Kibi"), preview: SharePreview(L.t("invite_title", p.name))) {
                HStack(spacing: 10) {
                    Image(systemName: "square.and.arrow.up").font(.system(size: 16, weight: .bold))
                    Text(L.t("invite")).font(Theme.label(16))
                }
                .frame(maxWidth: .infinity).padding(.vertical, 14)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.mint))
        }
        scanButton
        pasteBox
    }

    private var scanButton: some View {
        Button {
            Sound.shared.play("select")
            scanning = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "qrcode.viewfinder").font(.system(size: 18, weight: .bold))
                Text(L.t("scan_code")).font(Theme.label(16))
            }
            .frame(maxWidth: .infinity).padding(.vertical, 14)
        }
        .buttonStyle(ChunkyStyle(fill: Theme.yellow))
    }

    private var pasteBox: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("enter_code")).font(Theme.label(14)).foregroundStyle(Theme.muted)
            HStack(spacing: 10) {
                TextField("kibi://…", text: $code)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(Theme.body(14))
                    .padding(12)
                    .chunky(Theme.white, radius: 12, shadow: 3)
                Button {
                    if UIPasteboard.general.hasStrings, let s = UIPasteboard.general.string { code = s }
                } label: {
                    Image(systemName: "doc.on.clipboard").font(.system(size: 17, weight: .bold)).frame(width: 46, height: 46)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 12))
                .accessibilityLabel("Paste")
                Button { handle(code) } label: {
                    Image(systemName: "arrow.right").font(.system(size: 17, weight: .black)).frame(width: 46, height: 46)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.yellow, radius: 12))
                .disabled(code.isEmpty)
                .accessibilityLabel(L.t("visit"))
            }
            if bad { Text(L.t("bad_code")).font(Theme.body(13)) }
        }
    }

    // MARK: Together

    @ViewBuilder private var together: some View {
        Text(L.t("together_line", game.pet.name.isEmpty ? L.t("st.egg") : game.pet.name))
            .font(Theme.body(14)).foregroundStyle(Theme.ink.opacity(0.8))
            .fixedSize(horizontal: false, vertical: true)
        if !CoParent.enabled {
            Label(L.t("together_setup"), systemImage: "icloud")
                .font(Theme.label(14))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .chunky(Theme.lavender, radius: 14)
        } else if let s = game.data.share {
            if let url = shareURL ?? s.url.flatMap(URL.init(string:)) {
                codeCard(text: url.absoluteString, caption: L.t(s.mine ? "together_code" : "together_joined"))
                ShareLink(item: url, subject: Text("Kibi"), message: Text(L.t("together_text", game.pet.name))) {
                    HStack(spacing: 10) {
                        Image(systemName: "square.and.arrow.up").font(.system(size: 16, weight: .bold))
                        Text(L.t("together_send")).font(Theme.label(16))
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.mint))
            }
            HStack(spacing: 8) {
                Image(systemName: co.problem == nil ? "checkmark.icloud" : "exclamationmark.icloud").font(.system(size: 15, weight: .bold))
                if let p = co.problem {
                    Text(p).font(Theme.label(13))
                } else if let t = co.lastSync {
                    Text(L.t("synced")).font(Theme.label(13))
                    Text(t, style: .relative).font(Theme.label(13)).foregroundStyle(Theme.muted)
                } else {
                    Text(L.t("syncing")).font(Theme.label(13))
                }
                Spacer()
            }
            Button {
                Task { await co.leave() }
            } label: {
                Text(L.t(s.mine ? "stop_sharing" : "leave_shared")).font(Theme.label(15)).frame(maxWidth: .infinity).padding(.vertical, 12)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.white))
        } else {
            if game.pet.alive {
                Button {
                    Task {
                        Sound.shared.play("select")
                        shareURL = await co.startSharing()
                    }
                } label: {
                    HStack(spacing: 10) {
                        if co.busy { ProgressView().tint(Theme.ink) } else { Image(systemName: "person.2.fill").font(.system(size: 16, weight: .bold)) }
                        Text(L.t("together_start", game.pet.name.isEmpty ? L.t("st.egg") : game.pet.name)).font(Theme.label(16))
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.mint))
                .disabled(co.busy)
            }
            scanButton
            if let p = co.problem { Text(p).font(Theme.body(13)) }
        }
    }

    // MARK: Pieces

    private func codeCard(text: String, caption: String) -> some View {
        VStack(spacing: 12) {
            PetQR(text: text, pet: game.pet, size: 230)
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white))
            Text(caption).font(Theme.label(14)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .chunky(Theme.white, radius: 24)
    }

    private var friendsList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L.t("met")).font(Theme.label(17)).padding(.top, 6)
            ForEach(game.data.friends) { f in
                HStack(spacing: 12) {
                    PetSprite(species: f.species, stage: f.stage, mood: .happy, hat: f.hat, pixel: 3)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(f.name).font(Theme.label(16))
                        Text("\(L.species(f.species)) · \(L.stage(f.stage))").font(Theme.body(12)).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Icon("heart", dot: 2)
                        Text("\(f.visits)").font(Theme.label(14))
                    }
                }
                .padding(12)
                .chunky(Theme.white, radius: 14, shadow: 3)
            }
        }
    }

    private var scanner: some View {
        VStack(spacing: 14) {
            SheetHeader(title: L.t("scan_code")) { scanning = false }
            if CodeScanner.available {
                CodeScanner { s in
                    scanning = false
                    Haptics.notify(.success)
                    handle(s)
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

    /// A scanned or pasted code: a play date, or an invitation to look after a pet together.
    private func handle(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.contains("icloud.com/share"), let url = URL(string: t) {
            Task { await co.open(url: url) }
            dismiss()
            return
        }
        if game.visit(from: t) {
            code = ""
            dismiss()
        } else {
            bad = true
            mode = 0
            Sound.shared.play("nope")
        }
    }
}
