import SwiftUI

/// Launcher dot for a scheduled extension command. The shared row embeds it but owns nothing of it.
struct ExtensionRefreshIndicator: View {
    let state: ExtensionRefreshState

    var body: some View {
        switch state {
        case .active:
            Image(oncast: "antenna.radiowaves.left.and.right")
                .foregroundStyle(.secondary)
                .help("Refreshes in the background")
        case .idle:
            Image(oncast: "antenna.radiowaves.left.and.right.slash")
                .foregroundStyle(.tertiary)
                .help("Background refresh is off — enable it from Actions")
        case .failed(let message):
            Image(oncast: "exclamationmark.triangle")
                .foregroundStyle(.orange)
                .help(message)
        }
    }
}
