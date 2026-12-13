import SwiftUI

/// Friends: your pet's code (a QR code with your pet in the middle) for a friend to scan, a
/// scanner for theirs, and looking after one pet together. No account needed: a play-date code
/// carries the pet (name, animal, stage, hat), nothing about you; a shared pet lives in iCloud.
struct FriendsSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismissSheet
    @Environment(\.paneClose) private var paneClose
    /// Closes the sheet, or the right-hand pane on a wide screen.
    private func dismiss() { if let paneClose { paneClose() } else { dismissSheet() } }
    @State private var mode = 1            // 1 together (first), 0 play dates
    @State private var scanning = false
    @State private var code = ""
    @State private var bad = false
    @State private var shareURL: URL?
    @State private var co = CoParent.shared
    @State private var myName = ""
    @State private var editingName = false
    @FocusState private var nameFocus: Bool
    @State private var confirmStop = false
    @State private var removing: Member?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: L.t("friends")) { dismiss() }
                HStack(spacing: 10) {
                    tab(1, L.t("tab_together"))
                    tab(0, L.t("tab_visit"))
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
        if game.data.share == nil {
            Text(L.t("together_line2", game.pet.name.isEmpty ? L.t("st.egg") : game.pet.name, CoParent.maxFriends))
                .font(Theme.body(14)).foregroundStyle(Theme.ink.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
        if !CoParent.enabled {
            Label(L.t("together_setup"), systemImage: "icloud")
                .font(Theme.label(14))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .chunky(Theme.lavender, radius: 14)
        } else {
            if let s = game.data.share {
                // Who's looking after it comes first; your own name sits below.
                if s.mine { ownerView(s) } else { friendView(s) }
                morePets
                nameBox
            } else {
                nameBox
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
                Text(L.t("together_join_line", Game.maxPets)).font(Theme.body(13)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if let p = co.problem { Text(p).font(Theme.body(13)) }
            }
        }
    }

    /// While this pet is shared: join a friend's pet too, or start another pet of your own (each
    /// gets its own tab: swipe between them).
    @ViewBuilder private var morePets: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("more_pets")).font(Theme.label(17)).padding(.top, 6)
            Text(L.t("more_pets_line", game.petCount, Game.maxPets)).font(Theme.body(13)).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            if game.petCount < Game.maxPets {
                scanButton
                Button {
                    Sound.shared.play("select")
                    game.addEgg()
                    dismiss()
                } label: {
                    HStack(spacing: 10) {
                        Icon("egg", dot: 2).frame(height: 22)
                        Text(L.t("new_pet")).font(Theme.label(16))
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white))
            } else {
                Text(L.t("pets_full", Game.maxPets)).font(Theme.label(13))
            }
        }
    }

    /// The name your friends see next to you: set once, then kept (Edit to change it on purpose).
    @ViewBuilder private var nameBox: some View {
        let saved = co.myName.trimmingCharacters(in: .whitespacesAndNewlines)
        if saved.isEmpty || editingName {
            VStack(alignment: .leading, spacing: 6) {
                Text(L.t("your_name")).font(Theme.label(14)).foregroundStyle(Theme.muted)
                HStack(spacing: 10) {
                    TextField(L.t("your_name_hint"), text: $myName)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($nameFocus)
                        .font(Theme.body(15))
                        .padding(12)
                        .chunky(Theme.white, radius: 12, shadow: 3)
                        .onSubmit(saveName)
                        .onChange(of: myName) { _, n in if n.count > 20 { myName = String(n.prefix(20)) } }
                    Button(L.t("save"), action: saveName)
                        .font(Theme.label(15)).padding(.horizontal, 16).frame(height: 46)
                        .buttonStyle(ChunkyStyle(fill: Theme.yellow, radius: 12))
                        .disabled(myName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { myName = co.myName }
        } else {
            HStack(spacing: 10) {
                Image(systemName: "person.crop.circle.fill").font(.system(size: 20, weight: .bold))
                Text(L.t("you_appear_as")).font(Theme.body(14)).foregroundStyle(Theme.muted)
                Text(saved).font(Theme.label(16)).lineLimit(1)
                Spacer(minLength: 4)
                Button {
                    myName = saved
                    editingName = true
                    nameFocus = true
                } label: {
                    Image(systemName: "pencil").font(.system(size: 15, weight: .bold)).frame(width: 38, height: 34)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 10))
                .accessibilityLabel(L.t("edit_name"))
            }
        }
    }

    private func saveName() {
        let n = myName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { return }
        co.myName = n
        nameFocus = false
        editingName = false
        Sound.shared.play("select", volume: 0.6)
    }

    /// Your pet, shared: the code to invite more friends, who's looking after it, and removing someone.
    @ViewBuilder private func ownerView(_ s: PetShare) -> some View {
        let n = co.friends.count
        memberList(owner: true)
        syncLine
        if n < CoParent.maxFriends, let url = shareURL ?? s.url.flatMap(URL.init(string:)) {
            codeCard(text: url.absoluteString, caption: L.t("together_code2"))
            ShareLink(item: url, subject: Text("Kibi"), message: Text(L.t("together_text", game.pet.name))) {
                HStack(spacing: 10) {
                    Image(systemName: "square.and.arrow.up").font(.system(size: 16, weight: .bold))
                    Text(L.t("together_send")).font(Theme.label(16))
                }
                .frame(maxWidth: .infinity).padding(.vertical, 14)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.mint))
        } else if n >= CoParent.maxFriends {
            Label(L.t("together_full", CoParent.maxFriends), systemImage: "person.3.fill")
                .font(Theme.label(14)).frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).chunky(Theme.peach, radius: 14)
        }
        Button { confirmStop = true } label: {
            Text(L.t("stop_sharing")).font(Theme.label(15)).frame(maxWidth: .infinity).padding(.vertical, 12)
        }
        .buttonStyle(ChunkyStyle(fill: Theme.white))
        .confirmationDialog(L.t("stop_sharing_q", game.pet.name), isPresented: $confirmStop, titleVisibility: .visible) {
            Button(L.t("stop_sharing"), role: .destructive) { Task { await co.leave() } }
        } message: { Text(L.t("stop_sharing_body")) }
    }

    /// A friend's pet you're helping with: who owns it and who else helps, and leaving.
    @ViewBuilder private func friendView(_ s: PetShare) -> some View {
        Label(L.t("together_joined2", co.owner?.name ?? L.t("owner_anon")), systemImage: "heart.fill")
            .font(Theme.label(14)).frame(maxWidth: .infinity, alignment: .leading)
            .padding(14).chunky(Theme.lavender, radius: 14)
        memberList(owner: false)
        syncLine
        Button { confirmStop = true } label: {
            Text(L.t("leave_shared")).font(Theme.label(15)).frame(maxWidth: .infinity).padding(.vertical, 12)
        }
        .buttonStyle(ChunkyStyle(fill: Theme.white))
        .confirmationDialog(L.t("leave_q", game.pet.name), isPresented: $confirmStop, titleVisibility: .visible) {
            Button(L.t("leave_shared"), role: .destructive) { Task { await co.leave() } }
        } message: { Text(L.t("leave_body", game.pet.name)) }
    }

    @ViewBuilder private var syncLine: some View {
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
        Text(L.t("sync_note")).font(Theme.body(12)).foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Everyone looking after the pet: the owner first, then each friend, with when they last
    /// looked in. The owner can remove a friend.
    private func memberList(owner: Bool) -> some View {
        let people = co.members.filter { $0.owner || ($0.gone != true && !co.removed.contains($0.id)) }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L.t("looking_after")).font(Theme.label(17))
                Spacer()
                Text(L.t("friends_count", co.friends.count, CoParent.maxFriends)).font(Theme.label(13)).foregroundStyle(Theme.muted)
            }
            .padding(.top, 4)
            if people.isEmpty {
                Text(L.t("syncing")).font(Theme.body(13)).foregroundStyle(Theme.muted)
            }
            ForEach(people) { m in
                HStack(spacing: 12) {
                    Image(systemName: m.owner ? "crown.fill" : "person.fill")
                        .font(.system(size: 15, weight: .bold))
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(m.owner ? Theme.yellow : Theme.mint))
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2))
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(m.name).font(Theme.label(15)).lineLimit(1)
                            if m.id == co.me { Chip(text: L.t("you"), fill: Theme.peach) }
                        }
                        Text(m.owner ? L.t("role_owner") : L.t("last_here", Self.ago(m.changed)))
                            .font(Theme.body(12)).foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 4)
                    if owner && !m.owner {
                        Button { removing = m } label: {
                            Text(L.t("remove")).font(Theme.label(13)).padding(.horizontal, 12).padding(.vertical, 8)
                        }
                        .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 10))
                    }
                }
                .padding(10)
                .chunky(Theme.white, radius: 14, shadow: 3)
            }
        }
        .confirmationDialog(L.t("remove_q", removing?.name ?? ""), isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible) {
            Button(L.t("remove"), role: .destructive) {
                if let m = removing { Task { await co.remove(m) } }
                removing = nil
            }
        } message: { Text(L.t("remove_body", removing?.name ?? "", game.pet.name)) }
    }

    static func ago(_ d: Date) -> String {
        let s = max(0, Date().timeIntervalSince(d))
        if s < 120 { return L.t("ago_now") }
        if s < 3600 { return L.t("ago_min", Int(s / 60)) }
        if s < 86400 { return L.t("ago_h", Int(s / 3600)) }
        return L.t("ago_d", Int(s / 86400))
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
