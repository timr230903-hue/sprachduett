import SwiftUI

/// Einladen per CKShare-Link (Nachricht, Mail, AirDrop …) oder Debug-Partner aktivieren.
struct PairingCard: View {
    @Environment(AppModel.self) private var model
    @State private var working = false

    var body: some View {
        VStack(spacing: 18) {
            CoupleAvatars(me: model.myAvatar, partner: nil, size: 88)
            Text("Noch kein Duett").font(.duettTitle).foregroundStyle(Theme.ink)
            Text("Schick deinem Partner einen Einladungslink. Sobald er angenommen ist, seht ihr euch hier gegenseitig.")
                .font(.duettBody).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)

            switch model.couple.pairing {
            case .unavailable(let reason):
                Label(reason, systemImage: "icloud.slash").font(.duettBody).foregroundStyle(Theme.danger)
                    .multilineTextAlignment(.center)
            case .invited(let url):
                if let url = url ?? model.couple.inviteURL {
                    inviteShare(url)
                }
                Text("Warte darauf, dass dein Partner den Link öffnet …").font(.duettCaption).foregroundStyle(Theme.inkSoft)
            default:
                if model.couple.sync == nil {
                    Text("iCloud-Paarung ist in diesem Build deaktiviert. Aktiviere unter Profil → Entwickler den simulierten Partner, um alles auszuprobieren.")
                        .font(.duettCaption).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
                } else if let url = model.couple.inviteURL {
                    inviteShare(url)
                } else {
                    Button {
                        Task {
                            working = true
                            _ = await model.couple.createInvite(ownerName: model.progress.profile.name)
                            working = false
                        }
                    } label: {
                        Label(working ? "Einladung wird erstellt …" : "Einladung erstellen", systemImage: "link")
                    }
                    .buttonStyle(.duett())
                    .disabled(working)
                    .accessibilityIdentifier("pairing.create")
                }
            }
            if let error = model.couple.errorMessage {
                Text(error).font(.duettCaption).foregroundStyle(Theme.danger).multilineTextAlignment(.center)
            }
            Button("Simulierten Partner nutzen (Debug)") { model.setSimulatedPartner(true) }
                .font(.duettCaption)
                .foregroundStyle(Theme.orchid)
                .accessibilityIdentifier("pairing.simulate")
        }
        .frame(maxWidth: .infinity)
        .duettCard(padding: 22)
    }

    private func inviteShare(_ url: URL) -> some View {
        ShareLink(item: url,
                  subject: Text("Lernen wir zusammen Thai?"),
                  message: Text("Komm in mein Sprachduett! 💞 Tippe auf den Link, um unser Duett zu starten.")) {
            Label("Einladung senden", systemImage: "paperplane.fill")
        }
        .buttonStyle(.duett())
        .accessibilityIdentifier("pairing.share")
    }
}
