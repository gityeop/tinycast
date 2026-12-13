import SwiftUI

struct WidgetSettingsView: View {
    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(AppSettings.self) private var settings
    @State private var selected: String?
    @State private var city = ""
    @FocusState private var previewFocused: Bool
    @FocusState private var focusedOption: String?

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                Toggle("Show cards in empty search", isOn: Binding(
                    get: { !settings.widgetsHidden }, set: { settings.widgetsHidden = !$0 }))
                if widgets.layout.slots.isEmpty {
                    Label("Choose up to four cards below", systemImage: "plus.rectangle.on.rectangle")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 80)
                        .contentShape(Rectangle())
                        .dropDestination(for: String.self) { ids, _ in
                            if let id = ids.first, widgets.options.contains(where: { $0.id == id && $0.enabled }) {
                                add(id)
                            }
                        }
                } else {
                    preview
                    if let selected, widgets.layout.ids.contains(selected) {
                        controls(selected)
                            .dropDestination(for: String.self) { ids, _ in
                                if let id = ids.first, widgets.layout.ids.contains(id) { add(id) }
                            }
                    }
                }
            } header: {
                Text("Launcher preview")
            } footer: {
                if widgets.layout.hasAdjustableWidths {
                    Text("Drag a curved handle or gap between cards to resize. "
                        + "Drag a card to reorder or drop it on the controls to remove.")
                } else {
                    Text("Add at least two cards to resize. Use ↑ in full search or ↓ in compact search.")
                }
            }
            WidgetDateSettings()
            if widgets.layout.ids.contains("recent") {
                Section {
                    Toggle("Include Downloads", isOn: $settings.widgetDownloadsEnabled)
                    if settings.widgetDownloadsEnabled && widgets.recentFiles.downloadsDenied {
                        Button("Open Files & Folders Privacy Settings") { widgets.openFilesPrivacy() }
                    }
                } header: {
                    Text("Recent Files")
                } footer: {
                    Text("Shows files opened in the last 30 days. Enabling Downloads lets macOS ask for folder access.")
                }
            }
            if widgets.layout.ids.contains("weather") {
                Section {
                    HStack {
                        TextField("City", text: $city).onSubmit(saveCity)
                        Button("Apply", action: saveCity).disabled(city == settings.weatherCity)
                    }
                    Picker("Temperature", selection: $settings.weatherFahrenheit) {
                        Text("Celsius").tag(false)
                        Text("Fahrenheit").tag(true)
                    }.pickerStyle(.segmented)
                } header: {
                    Text("City Forecast")
                } footer: {
                    Text("Oncast sends the city to [Open-Meteo](https://open-meteo.com/) for weather data.")
                }
            }
            Section {
                ForEach(widgets.options) { option in
                    let added = widgets.layout.ids.contains(option.id)
                    HStack {
                        Label(option.title, systemImage: added ? "checkmark.circle.fill" : option.symbol)
                            .foregroundStyle(added ? Color.accentColor : .primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if added || (option.enabled && widgets.layout.slots.count < 4) { add(option.id) }
                            }
                        if !option.enabled {
                            Button("Enable in Settings…") { widgets.configure(option.id) }
                        }
                        if added || option.enabled {
                            Button(added ? "Remove" : "Add") { add(option.id) }
                                .disabled(!added && widgets.layout.slots.count == 4)
                        }
                    }
                    .contentShape(Rectangle())
                    .draggable(option.id)
                    .focusable()
                    .focused($focusedOption, equals: option.id)
                    .onKeyPress(keys: [.return, .space]) { _ in
                        if added || (option.enabled && widgets.layout.slots.count < 4) { add(option.id) }
                        return .handled
                    }
                    .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                        let ids = widgets.options.map(\.id)
                        guard let i = ids.firstIndex(of: option.id) else { return .ignored }
                        let next = i + (press.key == .upArrow ? -1 : 1)
                        if ids.indices.contains(next) { focusedOption = ids[next] }
                        return .handled
                    }
                    .onKeyPress(.tab) {
                        guard !widgets.layout.slots.isEmpty else { return .ignored }
                        previewFocused = true
                        return .handled
                    }
                }
            } header: {
                Text(widgets.layout.slots.count == 4 ? "All four spaces in use" : "Available cards")
            }
            FeatureCommandsSection(owner: .widgets, anchor: .widgetCommands)
        }
        .formStyle(.grouped)
        .onAppear {
            selected = widgets.layout.ids.first
            city = settings.weatherCity
        }
    }

    private func saveCity() {
        settings.weatherCity = city.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func add(_ id: String) {
        widgets.toggle(id)
        selected = widgets.layout.ids.contains(id) ? id : widgets.layout.ids.first
    }

    private var preview: some View {
        WidgetRow(editing: true, highlight: selected, select: { id in
            selected = id
            previewFocused = true
        })
        .focusable()
        .focused($previewFocused)
        .focusEffectDisabled()
        .onDeleteCommand {
            if !widgets.resizing, let selected, widgets.layout.ids.contains(selected) { add(selected) }
        }
        .onKeyPress(phases: .down) { press in
            if widgets.resizing { return .handled }
            let ids = widgets.layout.ids
            guard let id = selected, let index = ids.firstIndex(of: id) else { return .ignored }
            let flags = press.modifiers.intersection([.command, .shift, .option, .control])
            switch press.key {
            case .leftArrow, .rightArrow:
                let step = press.key == .leftArrow ? -1 : 1
                if flags == [.command, .option] {
                    widgets.move(id, by: step)
                } else {
                    selected = ids[(index + ids.count + step) % ids.count]
                }
            case .tab: focusedOption = widgets.options.first?.id
            case .delete, .deleteForward, "\u{7f}", "\u{8}": add(id)
            case "-", "=", "+":
                guard flags.contains(.command) else { return .ignored }
                widgets.resize(id, by: press.key == "-" ? -1 : 1)
            default: return .ignored
            }
            return .handled
        }
    }

    private func controls(_ id: String) -> some View {
        let option = widgets.options.first { $0.id == id }
        return HStack {
            Text(option?.title ?? "Unavailable").lineLimit(1).fontWeight(.medium)
            ForEach([-1, 1], id: \.self) { delta in
                let left = delta < 0
                Button { widgets.move(id, by: delta) } label: {
                    Image(systemName: left ? "arrow.left" : "arrow.right")
                }
                .disabled(id == (left ? widgets.layout.ids.first : widgets.layout.ids.last))
                .help(left ? "Move left (⌥⌘←)" : "Move right (⌥⌘→)")
            }
            ForEach([-1, 1], id: \.self) { delta in
                Button { widgets.resize(id, by: delta) } label: {
                    Image(systemName: delta < 0 ? "minus" : "plus")
                }
                .disabled(!widgets.layout.canResize(id, by: delta))
                .help(delta < 0 ? "Narrow (⌘−)" : "Widen (⌘+)")
            }
            Spacer()
            if let option, option.settings != .widgets {
                Button("Settings…") { widgets.configure(id) }
            }
            Button("Remove") { add(id) }
        }.buttonStyle(.bordered)
    }
}
