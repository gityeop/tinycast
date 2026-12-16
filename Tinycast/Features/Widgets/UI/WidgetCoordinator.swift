import SwiftUI
import Carbon

struct WidgetOption: Identifiable {
    let id: String
    let title: String
    let symbol: String
    var enabled = true
    var settings: SettingsTab = .widgets
}

@MainActor
struct WidgetPage {
    var actions: [PopoverMenuItem] = []
    var items: [[PopoverMenuItem]] = []
    var focusIDs: [String] = []
    var focusedItemID: String?
    var openFirstItem = false
    var pages = 1
    var playback: (() -> Void)?
    let render: (_ hints: Int?) -> AnyView

    var focusIndex: Int? {
        focusedItemID.flatMap { focusIDs.firstIndex(of: $0) } ?? focusIDs.indices.first
    }

    var menu: [PopoverMenuItem] {
        if let focusIndex, let item = items[focusIndex].first { return [item] + actions }
        if openFirstItem, let first = items.first?.first {
            return [.init(title: "Open First Item", systemImage: "arrow.up.right", action: first.action)] + actions
        }
        if items.count == 1 { return items[0] + actions }
        return actions
    }
}

@MainActor @Observable
final class WidgetCoordinator {
    unowned let core: AppCore
    let planReader = WidgetPlanReader()
    let recentFiles = WidgetRecentFiles()
    var fileRefresh = 0
    let systemMonitor = WidgetSystemMonitor()
    let orca = OrcaWidgetMonitor()
    let weather = WidgetWeather()
    let playback = WidgetPlayback()
    var focusEnd: Date?
    var selected: String? {
        didSet { if oldValue != selected { focusedItemID = nil } }
    }
    private(set) var focusedItemID: String?
    var optionHeld = false
    var draggingCard = false
    var launcherMoving = false
    private(set) var turns: [String: WidgetPaging.Turn] = [:]
    private var sessions: [String: ExtensionWidgetSession] = [:]
    @ObservationIgnored private var surfaces: Set<String> = []
    var settings: AppSettings { core.settings }

    init(core: AppCore) { self.core = core }

    var layout: WidgetGrid {
        get {
            let first = WidgetLayout(settings.widgetLayout)!
            guard settings.widgetTwoRows else { return WidgetGrid(rows: [first]) }
            if settings.widgetDoubleLayout.isEmpty { return WidgetGrid.split(first) }
            return WidgetGrid(rows: settings.widgetDoubleLayout.map { WidgetLayout($0)! })
        }
        set {
            if settings.widgetTwoRows {
                settings.widgetDoubleLayout = newValue.records
            } else {
                settings.widgetLayout = newValue.rows[0].records
            }
        }
    }

    func setTwoRows(_ enabled: Bool) {
        if enabled && settings.widgetDoubleLayout.isEmpty {
            settings.widgetDoubleLayout = WidgetGrid.split(WidgetLayout(settings.widgetLayout)!).records
        }
        settings.widgetTwoRows = enabled
        selected = nil
        turns = [:]
    }

    var extensions: [ExtensionWidget] {
        core.extensions.installed.flatMap { owner in
            owner.manifest.widgets.map { ExtensionWidget(owner: owner, command: $0) }
        }
    }

    var options: [WidgetOption] {
        [
            WidgetOption(id: "recent", title: "Recent Files", symbol: "doc.on.doc"),
            WidgetOption(id: "system", title: "System", symbol: "cpu"),
            WidgetOption(id: OrcaWidget.id, title: "Orca Bots", symbol: "questionmark.bubble"),
            WidgetOption(id: "clock", title: "Local Time", symbol: "clock"),
            WidgetOption(id: "world", title: "World Clock", symbol: "globe"),
            WidgetOption(id: "countdown", title: "Countdown", symbol: "calendar.badge.clock"),
            WidgetOption(id: "weather", title: "City Forecast", symbol: "cloud.sun"),
            WidgetOption(id: "player", title: "Playback", symbol: "music.note"),
            WidgetOption(id: "focus", title: "Focus Timer", symbol: "timer"),
            WidgetOption(id: "agenda", title: "Agenda", symbol: "calendar",
                         enabled: settings.calendarEnabled, settings: .calendar),
            WidgetOption(id: "next", title: "Up Next", symbol: "calendar.badge.clock",
                         enabled: settings.calendarEnabled, settings: .calendar),
            WidgetOption(id: "notes", title: "Recent Notes", symbol: "note.text",
                         enabled: settings.notesEnabled, settings: .notes),
            WidgetOption(id: "links", title: "Quicklinks", symbol: "link",
                         enabled: settings.quicklinksEnabled, settings: .quicklinks),
            WidgetOption(id: "chats", title: "AI Chats", symbol: "bubble.left.and.bubble.right",
                         enabled: settings.aiEnabled, settings: .ai),
            WidgetOption(id: "usage", title: "AI Limits", symbol: "gauge.with.dots.needle.67percent",
                         settings: .ai)
        ] + extensions.map {
            WidgetOption(id: $0.id, title: $0.command.title, symbol: "puzzlepiece.extension", settings: .extensions)
        }
    }

    var available: WidgetGrid {
        layout.available(in: Set(options.filter(\.enabled).map(\.id)))
    }

    var visibleRows: Int {
        guard core.palette.mode == .launcher, !settings.widgetsHidden, settings.hasWidgets else { return 0 }
        return launcherMoving ? layout.rows.count : available.rows.count
    }

    var visible: Bool { visibleRows > 0 }

    func loadNotes() async {
        guard settings.notesEnabled else { return }
        _ = await core.notesStore.start()
    }

    func updateSessions(surface: String, visible: Bool) {
        if visible { surfaces.insert(surface) } else { surfaces.remove(surface) }
        orca.show(!surfaces.isEmpty && layout.ids.contains(OrcaWidget.id))
        let active = surfaces.isEmpty ? [] : extensions.filter { layout.ids.contains($0.id) }
        for (id, session) in sessions where !active.contains(session.widget) {
            session.stop()
            sessions[id] = nil
        }
        for widget in active where sessions[widget.id] == nil {
            let session = ExtensionWidgetSession(widget)
            sessions[widget.id] = session
            session.start(core.extensions)
        }
    }

    func page(_ slot: WidgetLayout.Slot, at index: Int? = nil) -> WidgetPage {
        let page = index ?? turns[slot.id]?.to ?? 0
        if let session = sessions[slot.id] {
            return session.page(units: slot.units, page: page, manager: core.extensions)
        }
        return nativePage(slot, page: page)
    }

    var current: WidgetPage? {
        guard let selected, visible, let slot = available.slots.first(where: { $0.id == selected }) else { return nil }
        return page(slot)
    }

    func toggle(_ id: String) {
        let adding = !layout.ids.contains(id)
        layout.toggle(id)
        if adding { settings.widgetsHidden = false }
        if selected == id { selected = nil }
        turns = [:]
    }

    func move(_ id: String, by delta: Int) {
        layout.move(id, by: delta)
    }

    func resize(_ id: String, by delta: Int) {
        var next = layout
        next.resize(id, by: delta)
        applyWidths(next)
    }

    func drop(_ id: String, in row: Int, onto target: String?) {
        let adding = !layout.ids.contains(id)
        layout.drop(id, in: row, onto: target)
        if adding && layout.ids.contains(id) { settings.widgetsHidden = false }
        turns = [:]
    }

    func applyMove(_ preview: WidgetGrid) {
        guard preview != layout else { return }
        layout = preview
        turns = [:]
    }

    func applyWidths(_ next: WidgetGrid) {
        guard next != layout else { return }
        layout = next
        turns = turns.filter { id, turn in
            guard let slot = next.slots.first(where: { $0.id == id }) else { return false }
            return turn.to < page(slot).pages
        }
    }

    func configure(_ id: String) {
        core.paletteCoordinator.hidePalette(restoreFocus: false)
        if let widget = extensions.first(where: { $0.id == id }) {
            core.extensionCoordinator.showExtensionSettings(for: widget.owner)
        } else {
            core.settingsCoordinator.showSettings(tab: options.first(where: { $0.id == id })?.settings ?? .widgets)
        }
    }

    func menu(for id: String, page: WidgetPage) -> PopoverMenuContent {
        var items = page.menu
        let title = options.first { $0.id == id }?.title
        if page.pages > 1 {
            items.append(.init(title: "Previous Page", systemImage: "chevron.left", shortcut: "⇧⇥") {
                self.changePage(id, delta: -1, total: page.pages)
            })
            items.append(.init(title: "Next Page", systemImage: "chevron.right", shortcut: "⇥") {
                self.changePage(id, delta: 1, total: page.pages)
            })
        }
        for delta in [-1, 1] {
            let left = delta < 0
            var moved = layout
            moved.move(id, by: delta)
            if moved != layout {
                items.append(.init(title: left ? "Shift Left" : "Shift Right",
                                   systemImage: left ? "arrow.left" : "arrow.right",
                                   shortcut: left ? "⌥⌘←" : "⌥⌘→") { self.move(id, by: delta) })
            }
            if layout.canResize(id, by: delta) {
                items.append(.init(title: left ? "Narrow Card" : "Widen Card",
                                   systemImage: left ? "minus" : "plus",
                                   shortcut: left ? "⌘−" : "⌘+") { self.resize(id, by: delta) })
            }
        }
        items.append(.init(title: "Card Settings", systemImage: "slider.horizontal.3",
                           startsSection: true, shortcut: "⇧⌘,") { self.configure(id) })
        items.append(.init(title: "Edit Widgets", systemImage: "rectangle.3.group") { self.configure("") })
        items.append(.init(title: "Hide Widgets", systemImage: "eye.slash") { self.settings.widgetsHidden = true })
        items.append(.init(title: "Remove Card", systemImage: "minus.circle", shortcut: "⌃X") { self.toggle(id) })
        return PopoverMenuContent(header: title, items: items)
    }

    func changePage(_ id: String, delta: Int, total: Int) {
        guard !draggingCard, total > 1 else { return }
        turns[id] = WidgetPaging.Turn(after: turns[id]?.to ?? 0, step: delta, count: total)
    }

    private func focus(_ id: String?, in grid: WidgetGrid, trailing: Bool = false) {
        selected = id
        guard let slot = grid.slots.first(where: { $0.id == id }) else { return }
        let ids = page(slot).focusIDs
        focusedItemID = trailing ? ids.last : ids.first
    }

    func handle(_ event: NSEvent, fromMenu: Bool = false, actions: () -> Void) -> Bool {
        if draggingCard { return true }
        let vm = core.palette
        guard visible, !vm.isComposing, fromMenu || !vm.menuOpen,
              !vm.isEditingField, !vm.isControlListOpen else { return false }
        let flags = event.modifierFlags.intersection([.option, .command, .control, .shift])
        guard !fromMenu || flags.contains(.command) || flags.contains(.control) else { return false }
        let key = Int(event.keyCode)
        let collapsed = core.paletteCoordinator.paletteIsCollapsed
        let grid = available
        let position = FavoriteSlots.index(forKeyCode: event.keyCode)
        if flags == [.command, .option], let index = position {
            let items = grid.slots.flatMap { page($0).items }
            guard items.indices.contains(index) else { return false }
            items[index].first?.action()
            return true
        }
        guard let id = selected, let slot = grid.slots.first(where: { $0.id == id }) else {
            if flags.isEmpty && ((key == kVK_UpArrow && !collapsed && vm.selection == 0)
                || (key == kVK_DownArrow && collapsed)) {
                let entry = collapsed ? grid.rows.first : grid.rows.last
                if let first = entry?.slots.first { focus(first.id, in: grid) }
                return true
            }
            return false
        }
        let card = page(slot)
        switch (flags, key) {
        case ([], kVK_LeftArrow), ([], kVK_RightArrow):
            let delta = key == kVK_LeftArrow ? -1 : 1
            if let item = card.focusIndex, card.focusIDs.indices.contains(item + delta) {
                focusedItemID = card.focusIDs[item + delta]
            } else {
                focus(grid.horizontal(from: id, step: delta), in: grid, trailing: delta < 0)
            }
        case ([], kVK_DownArrow), (.command, kVK_DownArrow):
            if flags.isEmpty, let below = grid.vertical(from: id, step: 1) {
                focus(below, in: grid)
            } else {
                selected = nil
                vm.selection = 0
                if collapsed { core.paletteCoordinator.expandFromCompact() }
            }
        case ([], kVK_UpArrow):
            focus(grid.vertical(from: id, step: -1), in: grid)
        case ([], kVK_Escape):
            selected = nil
            core.paletteCoordinator.hidePalette()
        case ([], kVK_Return), ([], kVK_ANSI_KeypadEnter): card.menu.first?.action()
        case ([], kVK_Space) where card.playback != nil: card.playback?()
        case (.command, kVK_ANSI_K): actions()
        case ([.command, .shift], kVK_ANSI_Comma): configure(id)
        case ([], kVK_Tab), (.shift, kVK_Tab):
            guard card.pages > 1 else { return false }
            changePage(id, delta: flags.contains(.shift) ? -1 : 1, total: card.pages)
        case ([.command, .shift], kVK_DownArrow), ([.command, .shift], kVK_UpArrow):
            changePage(id, delta: key == kVK_UpArrow ? -1 : 1, total: card.pages)
        case ([.command, .option], kVK_LeftArrow), ([.command, .option], kVK_RightArrow):
            move(id, by: key == kVK_LeftArrow ? -1 : 1)
        case (.command, kVK_ANSI_Minus): resize(id, by: -1)
        case (.command, kVK_ANSI_Equal), ([.command, .shift], kVK_ANSI_Equal): resize(id, by: 1)
        case (.control, kVK_ANSI_X): toggle(id)
        default:
            guard flags == .command, let item = position else { return false }
            if card.items.indices.contains(item) { card.items[item].first?.action() }
        }
        return true
    }
}
