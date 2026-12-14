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
                petHeader
                HStack(spacing: 10) {
                    tab(1, L.t("tab_together"))
                    tab(0, L.t("tab_visit"))
                }
                if mode == 0 {
                    visits
                    if !game.data.friends.isEmpty { friendsList }
                } else {
                    together
                }
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
        .onChange(of: code) { bad = false }
        .sheet(isPresented: $scanning) { ScanSheet(game: game) { scanning = false; dismiss() } }
        .onAppear {
            if let u = game.data.share?.url { shareURL = URL(string: u) }
        }
    }

    private var petName: String { game.pet.stage == .egg || game.pet.name.isEmpty ? L.t("st.egg") : game.pet.name }

    /// The pet this page is about, who it's shared with, and the way to your other pets.
    private var petHeader: some View {
        let p = game.pet
        return HStack(spacing: 12) {
            ZStack(alignment: .bottom) {
                GridSky(night: false, cell: 12)
                Rectangle().fill(Theme.mint).frame(height: 8)
                PetSprite(species: p.species, stage: p.stage, mood: p.alive ? .happy : .dead, hat: p.hat, pixel: 2.6, form: p.form)
                    .padding(.bottom, 5)
            }
            .frame(width: 70, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.ink, lineWidth: 2))
            VStack(alignment: .leading, spacing: 3) {
                Text(petName).font(Theme.label(18)).lineLimit(1)
                HStack(spacing: 5) {
                    Image(systemName: game.data.share == nil ? "person.fill" : "person.2.fill").font(.system(size: 11, weight: .bold))
                    Text(shareState).font(Theme.body(12)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(game.data.share == nil ? Theme.muted : Theme.ink)
            }
            Spacer(minLength: 4)
            Button {
                Sound.shared.play("tap", volume: 0.6)
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { game.requestedSheet = .pets }
            } label: {
                VStack(spacing: 1) {
                    Image(systemName: "square.grid.2x2.fill").font(.system(size: 15, weight: .bold))
                    Text("\(game.petCount)/\(Game.maxPets)").font(Theme.label(11))
                }
                .frame(width: 48, height: 48)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 12))
            .accessibilityLabel(L.t("your_pets"))
        }
        .padding(10)
        .chunky(game.data.share == nil ? Theme.white : (game.data.share?.mine ?? true) ? Color(hex: 0xD3F1EA) : Theme.lavender, radius: 18)
    }

    private var shareState: String {
        guard let s = game.data.share else { return L.t("share_state_none") }
        let names = co.members.filter { !$0.owner && $0.id != co.me && $0.gone != true && !co.removed.contains($0.id) }.map(\.name)
        if !s.mine { return L.t("share_state_friend", co.owner?.name ?? L.t("owner_anon")) }
        if names.isEmpty { return L.t("share_state_waiting") }
        return L.t("share_state_mine", ListFormatter.localizedString(byJoining: names))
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
        if !CoParent.enabled {
            Label(L.t("together_setup"), systemImage: "icloud")
                .font(Theme.label(14))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .chunky(Theme.lavender, radius: 14)
        } else if let s = game.data.share {
            if s.mine { ownerView(s) } else { friendView(s) }
            nameBox.padding(.top, 4)
        } else {
            Text(L.t("together_line2", petName, CoParent.maxFriends))
                .font(Theme.body(14)).foregroundStyle(Theme.ink.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
            if game.pet.alive {
                Button {
                    Task {
                        Sound.shared.play("select")
                        shareURL = await co.startSharing()
                    }
                } label: {
                    HStack(spacing: 10) {
                        if co.busy { ProgressView().tint(Theme.ink) } else { Image(systemName: "person.2.fill").font(.system(size: 16, weight: .bold)) }
                        Text(L.t("together_start", petName)).font(Theme.label(16))
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.mint))
                .disabled(co.busy)
            }
            if let p = co.problem { Text(p).font(Theme.body(13)) }
            VStack(alignment: .leading, spacing: 10) {
                Text(L.t("join_friend_title")).font(Theme.label(17))
                Text(game.canAddPet ? L.t("together_join_line", Game.maxPets) : L.t("together_join_plus", petName, Game.maxPets))
                    .font(Theme.body(13)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                scanButton
            }
            .padding(.top, 6)
            nameBox.padding(.top, 4)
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
                if let face = Avatar.mine {
                    AvatarView(avatar: face, size: 34)
                } else {
                    Image(systemName: "person.crop.circle.fill").font(.system(size: 20, weight: .bold))
                }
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
        syncLine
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
                Text(L.t("sync_now")).font(Theme.label(13))
                TimelineView(.periodic(from: .now, by: 20)) { _ in
                    Text(Self.ago(t)).font(Theme.label(13)).foregroundStyle(Theme.muted)
                }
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
                    Group {
                        if let face = Avatar(code: m.id == co.me ? Avatar.mine?.code ?? m.avatar : m.avatar) {
                            AvatarView(avatar: face, size: 38)
                        } else {
                            Image(systemName: "person.fill")
                                .font(.system(size: 15, weight: .bold))
                                .frame(width: 38, height: 38)
                                .background(Circle().fill(Theme.mint))
                                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2))
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if m.owner {
                            Image(systemName: "crown.fill").font(.system(size: 9, weight: .bold))
                                .padding(3).background(Circle().fill(Theme.yellow))
                                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1.5))
                                .offset(x: 6, y: -6)
                        }
                    }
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
