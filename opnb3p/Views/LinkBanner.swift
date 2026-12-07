import SwiftUI

/// The status line above the sections: silent while the link is live, a reason and
/// the last time the buds were seen otherwise.
///
/// No retry button yet — there is nothing to retry until the link exists. A banner
/// that offers an action it cannot perform is worse than one that only explains.
struct LinkBanner: View {
    @Bindable var model: BudsModel

    var body: some View {
        if let notice = model.notice {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(notice)
                    .accessibilityIdentifier(AXID.linkNotice)
                Spacer(minLength: 0)
                if model.link == .notFound || model.link == .linkLost {
                    Button("Try Again") { model.retry() }
                        .controlSize(.small)
                        .accessibilityIdentifier(AXID.retry)
                }
            }
            .font(.callout)
            .foregroundStyle(.primary)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            // A solid fill, not a material: the audit fails contrast on translucent text, and a reason
            // the app is not working has to be the most readable thing on screen.
            .background(Color(nsColor: .windowBackgroundColor))
        }
    }

    private var symbol: String {
        switch model.link {
        case .connecting: "arrow.triangle.2.circlepath"
        case .notFound: model.snapshot.caseState.lidOpen ? "earbuds" : "moon.zzz"
        case .bluetoothOff: "bolt.slash"
        case .permissionDenied: "hand.raised"
        case .linkLost: "exclamationmark.triangle"
        case .idle, .ready: "wifi.slash"
        }
    }
}

#Preview {
    VStack(spacing: 0) {
        LinkBanner(model: BudsModel(
            snapshot: .asleepInCase,
            link: .notFound,
            lastSeen: .now.addingTimeInterval(-3 * 3600)
        ))
        Spacer()
    }
    .frame(width: 680, height: 200)
}
