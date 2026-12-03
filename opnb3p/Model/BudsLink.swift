import Foundation

/// The link: how we know what the snapshot claims, and what to say when we do
/// not know it.
///
/// Kept beside `BudsModel` rather than inside its file, because the model's job is
/// the editable state and this is the seam the transport fills in.
extension BudsModel {
    /// How the link stands, in the states the device actually produces.
    ///
    /// Every case here was observed while building the `buds` CLI. "Asleep in case"
    /// is not one of them: the buds do not connect with the lid shut, so it is
    /// `notFound` plus a last-known reading that says they are docked — which is why
    /// `notice` needs both. `busy` is the phone owning the vendor channel, which the
    /// firmware answers with silence rather than a refusal.
    enum Link: Equatable, Sendable {
        case idle, connecting, ready
        case notFound, busy, bluetoothOff, permissionDenied, linkLost
    }

    /// Everything that writes to the buds needs a live link; reads fall back to the
    /// last-known snapshot.
    var isLive: Bool { link == .ready }

    /// The line at the top of the window, or nil while the link is live.
    var notice: String? {
        let reason: String
        switch link {
        case .ready: return nil
        case .connecting: reason = String(localized: "Connecting…")
        case .idle: reason = String(localized: "Not connected")
        case .notFound: reason = snapshot.caseState.lidOpen ? String(localized: "Buds not found") : String(localized: "Asleep in case")
        case .busy: reason = String(localized: "Phone has the buds")
        case .bluetoothOff: reason = String(localized: "Bluetooth is off")
        case .permissionDenied: reason = String(localized: "Bluetooth permission needed")
        case .linkLost: reason = String(localized: "Connection lost")
        }
        guard let lastSeen else { return reason }
        return String(localized: "\(reason) · last seen \(lastSeen.formatted(date: .omitted, time: .shortened))")
    }
}
