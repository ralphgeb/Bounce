import SwiftUI

/// Friends: send your pet's card; open a friend's card and their pet comes over to play.
/// No account needed: the card carries the pet (name, animal, stage, hat), nothing about you.
struct FriendsSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var bad = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                SheetHeader(title: L.t("friends")) { dismiss() }
                Text(L.t("friends_line")).font(Theme.body(14)).foregroundStyle(Theme.ink.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                if game.pet.stage != .egg && game.pet.alive {
                    let p = game.pet
                    ShareLink(item: game.inviteURL, subject: Text("Tama"),
                              message: Text(L.t("invite_text", p.name, L.species(p.species), game.inviteURL.absoluteString))) {
                        HStack(spacing: 10) {
                            Icon("friends", dot: 3)
                            Text(L.t("invite")).font(Theme.label(17))
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 15)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.mint))
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text(L.t("enter_code")).font(Theme.label(15))
                    HStack(spacing: 10) {
                        TextField("tama://visit?d=…", text: $code)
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
                    }
                    Button {
                        if game.visit(from: code) {
                            code = ""
                            dismiss()
                        } else {
                            bad = true
                            Sound.shared.play("nope")
                        }
                    } label: {
                        Text(L.t("visit")).font(Theme.label(16)).frame(maxWidth: .infinity).padding(.vertical, 13)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.yellow))
                    .disabled(code.isEmpty)
                    if bad { Text(L.t("bad_code")).font(Theme.body(13)).foregroundStyle(Theme.ink) }
                }
                if !game.data.friends.isEmpty {
                    Text(L.t("met")).font(Theme.label(17))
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
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
        .onChange(of: code) { bad = false }
    }
}
