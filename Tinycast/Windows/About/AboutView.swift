import AppKit
import OSLog
import SwiftUI

struct AboutView: View {
    @Environment(AppCore.self) private var core

    private static var version: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "Version \(short) (\(build))"
    }

    // Cached, and read from the bundle: the app icon is generic until LaunchServices registers.
    @MainActor private static let appIcon: NSImage = {
        if let name = Bundle.main.infoDictionary?["CFBundleIconFile"] as? String,
            let url = Bundle.main.url(forResource: name, withExtension: "icns"),
            let image = NSImage(contentsOf: url)
        {
            return image
        }
        return NSApp.applicationIconImage
    }()

    private static let iconSize: CGFloat = 88
    private static let supportTile: CGFloat = 30

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    hero
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.lg)
                }
                .settingsAnchor(.aboutAbout)
                links
                support
            }
            .formStyle(.grouped)
            .settingsScrollTarget(.about)

            // Outside the form, so the copyright stays pinned to the bottom edge.
            footer
                .padding(.bottom, Theme.Spacing.xxl)
        }
    }

    private var hero: some View {
        VStack(spacing: Theme.Spacing.xl) {
            Image(nsImage: Self.appIcon)
                .resizable()
                .interpolation(.high)
                .frame(width: Self.iconSize, height: Self.iconSize)
                .shadow(color: .black.opacity(0.35), radius: 12, y: 6)

            VStack(spacing: Theme.Spacing.sm) {
                Text(Bundle.main.appDisplayName)
                    .font(.title.weight(.bold))
                Text(Self.version)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.vertical, Theme.Spacing.xs / 2)
                    .background(
                        Capsule().fill(Theme.Colors.cardFill)
                    )
                    .overlay(
                        Capsule().strokeBorder(Theme.Colors.cardStroke, lineWidth: 1)
                    )
                Button {
                    core.updateCoordinator.checkForUpdates()
                } label: {
                    SettingsRowTitle(.aboutAbout, "Check for Updates")
                }
                .buttonStyle(.link)
                .font(.caption)
            }

            Text("A native macOS launcher.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var links: some View {
        Section {
            ForEach(AboutLink.all) { link in
                AboutLinkRow(link: link)
            }
        } header: {
            SettingsSectionHeader(.aboutLinks)
        }
    }

    private var support: some View {
        Section {
            HStack(spacing: Theme.Spacing.xl) {
                // Brand is a fixed hue, so an alpha on it holds up in both appearances.
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.Colors.brand.opacity(0.16))
                    .frame(width: Self.supportTile, height: Self.supportTile)
                    .overlay(
                        Image(oncast: "heart.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.Colors.brand)
                    )
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    SettingsRowTitle(.aboutLinks, "Support Oncast")
                        .font(.body.weight(.medium))
                    Text("Support development by Sang Yeop Lim.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Theme.Spacing.lg)
                Button("Support Oncast…") { core.supportCoordinator.showSupport() }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.Colors.brand)
            }
            .padding(.vertical, Theme.Spacing.xs)
        }
    }

    private var footer: some View {
        Text("© 2026 Sang Yeop Lim · Released under AGPL-3.0")
            .font(.caption2)
            .foregroundStyle(.tertiary)
    }
}

/// One external destination in the About "Links" card.
private struct AboutLink: Identifiable {
    enum Glyph {
        case symbol(String)
        /// A brand mark from the asset catalog; SF Symbols ships no such logo.
        case brand(String)
    }

    let id: String
    let glyph: Glyph
    let title: String
    let detail: String
    let destination: Destination

    enum Destination {
        case website(URL)
        case document(String)
    }

    func open() throws {
        let url: URL
        switch destination {
        case .website(let address):
            url = address
        case .document(let path):
            guard let resource = Bundle.main.resourceURL?.appendingPathComponent(path),
                FileManager.default.fileExists(atPath: resource.path)
            else { throw CocoaError(.fileNoSuchFile) }
            url = resource
        }
        guard NSWorkspace.shared.open(url) else { throw CocoaError(.fileReadUnknown) }
    }

    static let all: [AboutLink] = [
        AboutLink(
            id: "website", glyph: .symbol("globe"), title: "Website",
            detail: "byyeop.com",
            destination: .website(URL(string: "https://byyeop.com")!)),
        AboutLink(
            id: "github", glyph: .brand("BrandGitHub"), title: "GitHub",
            detail: "Oncast repository",
            destination: .website(URL(string: "https://github.com/gityeop/tinycast")!)),
        AboutLink(
            id: "source", glyph: .symbol("chevron.left.forwardslash.chevron.right"), title: "Source Code & Terms",
            detail: "How to get this version's source",
            destination: .document("SOURCE_CODE.md")),
        AboutLink(
            id: "license", glyph: .symbol("doc.text"), title: "Open Source License",
            detail: "AGPL-3.0-or-later",
            destination: .document("LICENSE")),
        AboutLink(
            id: "notices", glyph: .symbol("text.book.closed"), title: "Third-Party Notices",
            detail: "Lucide © 2026 Lucide Icons and Contributors (ISC) · Feather (MIT)",
            destination: .document("NOTICE.md")),
        AboutLink(
            id: "editor-licenses", glyph: .symbol("pencil.and.outline"), title: "Excalidraw Licenses",
            detail: "Editor, libraries and fonts",
            destination: .document("Excalidraw/THIRD-PARTY-LICENSES.txt")),
        AboutLink(
            id: "feedback", glyph: .symbol("bubble.left.and.bubble.right"), title: "Feedback",
            detail: "Issues and feedback",
            destination: .website(URL(string: "https://github.com/gityeop/tinycast/issues")!))
    ]
}

/// A row in the About "Links" card: glyph, title, destination and the arrow.
private struct AboutLinkRow: View {
    @Environment(AppCore.self) private var core
    let link: AboutLink

    @State private var hovered = false

    var body: some View {
        Button {
            do {
                try link.open()
            } catch {
                Logger(subsystem: "com.gityeop.tinycast", category: "About")
                    .error("Could not open \(link.id, privacy: .public): \(error.localizedDescription, privacy: .public)")
                core.showMessage("Couldn’t open this document or link.", tone: .danger)
            }
        } label: {
            LabeledContent {
                HStack(spacing: Theme.Spacing.sm) {
                    Text(link.detail)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                    Image(oncast: "arrow.up.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(hovered ? .secondary : .tertiary)
                }
            } label: {
                Label {
                    Text(link.title)
                } icon: {
                    glyph
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }

    @ViewBuilder
    private var glyph: some View {
        switch link.glyph {
        case .symbol(let name):
            Image(oncast: name)
                .font(.system(size: 13, weight: .medium))
        case .brand(let name):
            // Brand marks paint edge to edge, so they sit under the symbol box to match.
            Image(name)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 14, height: 14)
        }
    }
}
