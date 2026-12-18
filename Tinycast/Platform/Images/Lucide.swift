import AppKit
import SwiftUI
import Synchronization

/// Models and saved icon selections share the same keys across AppKit and SwiftUI.
enum Lucide {
    static let names = [
        "accessibility": "accessibility",
        "antenna.radiowaves.left.and.right": "radio",
        "antenna.radiowaves.left.and.right.slash": "radio-off",
        "apple.intelligence": "sparkles",
        "archivebox": "archive",
        "arrow.clockwise": "rotate-cw",
        "arrow.counterclockwise": "rotate-ccw",
        "arrow.down": "arrow-down",
        "arrow.down.circle": "circle-arrow-down",
        "arrow.down.doc": "file-down",
        "arrow.down.right.and.arrow.up.left": "minimize-2",
        "arrow.left": "arrow-left",
        "arrow.left.and.right": "move-horizontal",
        "arrow.left.arrow.right": "arrow-left-right",
        "arrow.right": "arrow-right",
        "arrow.triangle.2.circlepath": "refresh-cw",
        "arrow.turn.down.right": "corner-down-right",
        "arrow.up": "arrow-up",
        "arrow.up.and.down": "move-vertical",
        "arrow.up.arrow.down.circle": "arrow-down-up",
        "arrow.up.circle": "circle-arrow-up",
        "arrow.up.circle.fill": "circle-arrow-up",
        "arrow.up.forward.app": "external-link",
        "arrow.up.left.and.arrow.down.right": "maximize-2",
        "arrow.up.left.and.arrow.down.right.square": "maximize",
        "arrow.up.right": "arrow-up-right",
        "arrow.uturn.backward": "undo-2",
        "at": "at-sign",
        "backward.end": "skip-back",
        "backward.fill": "skip-back",
        "bell.slash": "bell-off",
        "bold": "bold",
        "bolt": "zap",
        "book": "book-open",
        "book.closed": "book",
        "bookmark": "bookmark",
        "brain": "brain",
        "briefcase": "briefcase",
        "bubble.left": "message-circle",
        "bubble.left.and.bubble.right": "messages-square",
        "bubble.left.and.text.bubble.right": "messages-square",
        "building.2": "building-2",
        "calendar": "calendar",
        "calendar.badge.clock": "calendar-clock",
        "calendar.badge.exclamationmark": "calendar-x",
        "calendar.badge.plus": "calendar-plus",
        "camera": "camera",
        "cart": "shopping-cart",
        "character.cursor.ibeam": "text-cursor-input",
        "chart.bar": "chart-column",
        "chart.line.uptrend.xyaxis": "chart-no-axes-combined",
        "checklist": "list-checks",
        "checkmark": "check",
        "checkmark.circle": "circle-check",
        "checkmark.circle.fill": "circle-check",
        "checkmark.seal": "badge-check",
        "checkmark.square.fill": "square-check",
        "chevron.backward": "chevron-left",
        "chevron.backward.2": "chevrons-left",
        "chevron.down": "chevron-down",
        "chevron.forward": "chevron-right",
        "chevron.forward.2": "chevrons-right",
        "chevron.left": "chevron-left",
        "chevron.left.forwardslash.chevron.right": "code",
        "chevron.right": "chevron-right",
        "chevron.up": "chevron-up",
        "circle": "circle",
        "circle.lefthalf.filled": "contrast",
        "clipboard": "clipboard",
        "clock": "clock",
        "clock.arrow.circlepath": "history",
        "clock.arrow.trianglehead.2.counterclockwise.rotate.90": "history",
        "cloud": "cloud",
        "cloud.bolt.rain.fill": "cloud-lightning",
        "cloud.fill": "cloud",
        "cloud.fog.fill": "cloud-fog",
        "cloud.rain.fill": "cloud-rain",
        "cloud.snow.fill": "cloud-snow",
        "cloud.sun": "cloud-sun",
        "cloud.sun.fill": "cloud-sun",
        "command": "command",
        "cpu": "cpu",
        "creditcard": "credit-card",
        "cube": "box",
        "curlybraces": "braces",
        "desktopcomputer": "monitor",
        "display": "monitor",
        "display.2": "monitor-smartphone",
        "doc": "file",
        "doc.badge.exclamationmark": "file-warning",
        "doc.badge.gearshape": "file-cog",
        "doc.on.clipboard": "clipboard-paste",
        "doc.on.doc": "copy",
        "doc.on.doc.fill": "copy",
        "doc.plaintext": "file-text",
        "doc.richtext": "file-type",
        "doc.text": "file-text",
        "doc.text.magnifyingglass": "file-search",
        "doc.text.viewfinder": "scan-text",
        "dollarsign": "dollar-sign",
        "door.left.hand.open": "door-open",
        "eject": "eject",
        "ellipsis": "ellipsis",
        "envelope": "mail",
        "exclamationmark": "circle-alert",
        "exclamationmark.triangle": "triangle-alert",
        "exclamationmark.triangle.fill": "triangle-alert",
        "externaldrive": "hard-drive",
        "externaldrive.connected.to.line.below": "network",
        "eye": "eye",
        "eye.circle": "eye",
        "eye.slash": "eye-off",
        "eye.slash.circle": "eye-off",
        "eyedropper": "pipette",
        "face.smiling": "smile",
        "film": "film",
        "flag": "flag",
        "flame": "flame",
        "folder": "folder",
        "forward.end": "skip-forward",
        "forward.fill": "skip-forward",
        "gamecontroller": "gamepad-2",
        "gauge.with.dots.needle.67percent": "gauge",
        "gear": "settings",
        "gearshape": "settings",
        "globe": "globe",
        "graduationcap": "graduation-cap",
        "hammer": "hammer",
        "headphones": "headphones",
        "heart": "heart",
        "heart.fill": "heart",
        "info": "info",
        "info.circle": "info",
        "internaldrive": "hard-drive",
        "italic": "italic",
        "key": "key",
        "keyboard": "keyboard",
        "ladybug": "bug",
        "laptopcomputer": "laptop",
        "leaf": "leaf",
        "lightbulb": "lightbulb",
        "link": "link",
        "link.badge.plus": "link-2",
        "list.bullet": "list",
        "list.bullet.clipboard": "clipboard-list",
        "list.bullet.rectangle": "corner-down-left",
        "list.dash.header.rectangle": "corner-down-left",
        "list.number": "list-ordered",
        "location": "map-pin",
        "lock": "lock",
        "lock.fill": "lock",
        "lock.shield": "shield-check",
        "macwindow": "app-window",
        "macwindow.and.cursorarrow": "app-window",
        "macwindow.badge.plus": "app-window-mac",
        "macwindow.on.rectangle": "panels-top-left",
        "magnifyingglass": "search",
        "map": "map",
        "megaphone": "megaphone",
        "menubar.rectangle": "menu",
        "message": "message-square",
        "mic.slash": "mic-off",
        "minus": "minus",
        "minus.circle": "circle-minus",
        "minus.magnifyingglass": "zoom-out",
        "moon": "moon",
        "moon.zzz": "moon",
        "music.note": "music",
        "network": "network",
        "note.text": "sticky-note",
        "note.text.badge.plus": "file-plus",
        "number.sign": "hash",
        "paintbrush": "paintbrush",
        "paperclip": "paperclip",
        "paperplane": "send",
        "party.popper": "party-popper",
        "pause.circle": "circle-pause",
        "pause.fill": "pause",
        "pawprint": "paw-print",
        "pencil": "pencil",
        "pencil.and.outline": "pencil",
        "person.2": "users",
        "person.crop.circle": "circle-user",
        "photo": "image",
        "pin": "pin",
        "pin.fill": "pin",
        "pin.slash": "pin-off",
        "pizza.slice": "pizza",
        "play": "play",
        "play.circle": "circle-play",
        "play.fill": "play",
        "play.rectangle": "square-play",
        "playpause": "circle-play",
        "plus": "plus",
        "plus.bubble": "message-square-plus",
        "plus.circle": "circle-plus",
        "plus.forwardslash.minus": "calculator",
        "plus.magnifyingglass": "zoom-in",
        "plus.rectangle.on.rectangle": "copy-plus",
        "plus.square.on.square": "copy-plus",
        "power": "power",
        "progress.indicator": "loader-circle",
        "puzzlepiece.extension": "puzzle",
        "questionmark": "circle-question-mark",
        "questionmark.bubble": "message-circle-question-mark",
        "questionmark.circle": "circle-question-mark",
        "questionmark.circle.fill": "circle-question-mark",
        "questionmark.square.dashed": "file-question-mark",
        "rectangle.3.group": "layout-dashboard",
        "rectangle.bottomhalf.filled": "panel-bottom",
        "rectangle.center.inset.filled": "align-center-horizontal",
        "rectangle.dashed.badge.record": "screen-share",
        "rectangle.inset.bottomleading.filled": "move-down-left",
        "rectangle.inset.bottomtrailing.filled": "move-down-right",
        "rectangle.inset.filled": "monitor",
        "rectangle.inset.topleading.filled": "move-up-left",
        "rectangle.inset.toptrailing.filled": "move-up-right",
        "rectangle.leadingthird.inset.filled": "panel-left-dashed",
        "rectangle.lefthalf.filled": "panel-left",
        "rectangle.lefthalf.inset.filled": "panel-left-open",
        "rectangle.on.rectangle.angled": "monitor",
        "rectangle.portrait.and.arrow.right": "log-out",
        "rectangle.righthalf.filled": "panel-right",
        "rectangle.righthalf.inset.filled": "panel-right-open",
        "rectangle.slash": "monitor-off",
        "rectangle.split.1x2": "rows-2",
        "rectangle.split.2x1": "columns-2",
        "rectangle.split.3x1": "columns-3",
        "rectangle.split.3x1.fill": "columns-3",
        "rectangle.stack": "layers",
        "rectangle.stack.badge.plus": "layers-plus",
        "rectangle.tophalf.filled": "panel-top",
        "rectangle.trailingthird.inset.filled": "panel-right-dashed",
        "scissors": "scissors",
        "server.rack": "server",
        "shippingbox": "package",
        "sidebar.left": "panel-left",
        "slider.horizontal.3": "sliders-horizontal",
        "sparkles": "sparkles",
        "speaker.minus": "volume-1",
        "speaker.plus": "volume-2",
        "speaker.slash": "volume-x",
        "speaker.slash.fill": "volume-x",
        "speaker.wave.1.fill": "volume-1",
        "speaker.wave.2": "volume-2",
        "speaker.wave.2.fill": "volume-2",
        "square": "square",
        "square.2.layers.3d": "layers-2",
        "square.and.arrow.down": "download",
        "square.and.arrow.up": "share",
        "square.and.pencil": "square-pen",
        "square.grid.2x2": "grid-2x2",
        "square.grid.3x3.square": "grid-3x3",
        "square.on.square": "copy",
        "squareroot": "radical",
        "squares.leading.rectangle": "panels-left-bottom",
        "star": "star",
        "star.slash": "star-off",
        "stop": "square",
        "stop.circle.fill": "circle-stop",
        "stop.fill": "square",
        "strikethrough": "strikethrough",
        "sun.max": "sun",
        "sun.max.fill": "sun",
        "switch.2": "settings-2",
        "tag": "tag",
        "terminal": "terminal",
        "text.append": "list-plus",
        "text.badge.checkmark": "spell-check",
        "text.book.closed": "book-text",
        "text.bubble": "message-square-text",
        "text.cursor": "text-cursor",
        "text.line.3.summary": "text-align-start",
        "text.magnifyingglass": "text-search",
        "text.page": "notebook-text",
        "text.quote": "quote",
        "textformat": "type",
        "textformat.size": "case-sensitive",
        "theatermasks": "drama",
        "timer": "timer",
        "translate": "languages",
        "trash": "trash-2",
        "trash.slash": "trash-off",
        "triangle": "triangle",
        "video": "video",
        "video.fill": "video",
        "video.slash": "video-off",
        "wand.and.sparkles": "wand-sparkles",
        "wand.and.stars": "wand-sparkles",
        "waveform": "audio-lines",
        "waveform.path.ecg": "activity",
        "wrench": "wrench",
        "wrench.and.screwdriver": "wrench",
        "xmark": "x",
        "xmark.circle": "circle-x",
        "xmark.circle.fill": "circle-x"
    ]

    static func asset(_ key: String) -> String {
        guard let name = names[key] else { preconditionFailure("Unmapped Oncast icon: \(key)") }
        return "lucide-" + name
    }

    static func resource(_ key: String) -> ImageResource {
        ImageResource(name: asset(key), bundle: .main)
    }

    static func image(_ key: String) -> NSImage {
        let name = asset(key)
        guard let image = NSImage(named: name) else { preconditionFailure("Missing icon: \(name)") }
        return image
    }
}

extension Image {
    init(oncast key: String) {
        self.init(Lucide.asset(key))
    }
}

struct LucideProgress: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { tick in
            let seconds = tick.date.timeIntervalSinceReferenceDate
            Image(oncast: "progress.indicator")
                .rotationEffect(.degrees(reduceMotion ? 0 : seconds.truncatingRemainder(dividingBy: 1) * 360))
        }
    }
}

extension Lucide {
    struct Glyph: Decodable, Sendable {
        let name: String
        let code: UInt16
        let terms: String
    }

    static let glyphs: [String: Glyph] = {
        let data = NSDataAsset(name: "LucideCatalog")!.data
        do {
            let records = try JSONDecoder().decode([Glyph].self, from: data)
            return Dictionary(uniqueKeysWithValues: records.map { ($0.name, $0) })
        } catch {
            preconditionFailure("Invalid Lucide catalog: \(error)")
        }
    }()

    private static let font = Mutex<CTFont>({
        let data = NSDataAsset(name: "LucideFont")!.data
        let font = CGFont(CGDataProvider(data: data as CFData)!)!
        return CTFontCreateWithGraphicsFont(font, 24, nil, nil)
    }())

    static let pickerNames = [
        "airplane": "plane", "alarm": "alarm-clock", "ant": "bug", "battery.100": "battery-full",
        "chart.pie": "chart-pie", "cup.and.saucer": "coffee", "cursorarrow.rays": "mouse-pointer-click",
        "drop": "droplet", "function": "square-function", "memorychip": "memory-stick",
        "number": "hash", "text.alignleft": "text-align-start", "tray.full": "inbox",
        "battery.0": "battery", "battery.25": "battery-low", "battery.50": "battery-medium",
        "battery.75": "battery-full", "bolt.slash": "zap-off", "person": "user",
        "person.3": "users", "sun.min": "sun", "paintpalette": "palette", "tag.slash": "tag",
        "paperplane.circle": "send", "cloud.sun.rain": "cloud-sun-rain", "folder.badge.plus": "folder-plus"
    ]

    /// The prefix keeps new choices distinct from system names such as "bolt" and "command".
    static func selection(_ stored: String) -> String {
        if stored.hasPrefix("lucide:") || bundled.contains(stored) { return stored }
        let base = stored.hasSuffix(".fill") ? String(stored.dropLast(5)) : stored
        let name = names[stored] ?? names[base] ?? pickerNames[base]
            ?? base.replacingOccurrences(of: ".", with: "-")
        return glyphs[name] == nil ? stored : "lucide:" + name
    }

    static let bundled = ["bluetooth", "BrandGitHub", "BrandDiscord", "BrandX"]

    static func selectedImage(_ stored: String) -> NSImage? {
        let key = selection(stored)
        if bundled.contains(key) { return NSImage(named: key) }
        guard key.hasPrefix("lucide:") else {
            return NSImage(systemSymbolName: stored, accessibilityDescription: nil)
        }
        let name = String(key.dropFirst("lucide:".count))
        guard var code = glyphs[name]?.code else { preconditionFailure("Missing Lucide glyph: \(name)") }
        let path = font.withLock { font in
            var glyph: CGGlyph = 0
            guard CTFontGetGlyphsForCharacters(font, &code, &glyph, 1),
                let path = CTFontCreatePathForGlyph(font, glyph, nil)
            else { preconditionFailure("Missing Lucide path: \(name)") }
            return path
        }
        return NSImage(size: NSSize(width: 24, height: 24), flipped: false) { _ in
            let context = NSGraphicsContext.current!.cgContext
            context.setFillColor(NSColor.white.cgColor)
            context.addPath(path)
            context.fillPath()
            return true
        }
    }
}
