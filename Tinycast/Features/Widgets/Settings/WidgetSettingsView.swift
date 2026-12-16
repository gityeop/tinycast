import SwiftUI

struct WidgetSettingsView: View {
    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(AppSettings.self) private var settings
    @State private var removal = WidgetRemovalTarget()
    @State private var selected: String?
    @State private var query = ""
    @State private var city = ""
    @FocusState private var previewFocused: Bool
    @FocusState private var focusedOption: String?

    private var options: [WidgetOption] {
        widgets.options.filter { WidgetSearch.matches(query, id: $0.id, title: $0.title) }
    }

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                Toggle("Show cards in search", isOn: Binding(
                    get: { !settings.widgetsHidden }, set: { settings.widgetsHidden = !$0 }))
                Picker("Rows", selection: Binding(get: { settings.widgetTwoRows }, set: { enabled in
                    widgets.setTwoRows(enabled)
                    selected = widgets.layout.ids.first
                })) {
                    Text("1 Row").tag(false)
                    Text("2 Rows").tag(true)
                }.pickerStyle(.segmented).labelsHidden()
                preview
                if let selected, widgets.layout.ids.contains(selected) {
                    controls(selected)
                        .background(removal)
                        .dropDestination(for: String.self) { ids, _ in
                            if let id = ids.first, widgets.layout.ids.contains(id) { add(id) }
                        }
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
                SettingsFilterField(prompt: "Search widgets…", query: $query)
                if options.isEmpty {
                    Text("No matches for “\(query)”.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                ForEach(options) { option in
                    let added = widgets.layout.ids.contains(option.id)
                    HStack {
                        Label(option.title, systemImage: added ? "checkmark.circle.fill" : option.symbol)
                            .foregroundStyle(added ? Color.accentColor : .primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if added || (option.enabled && !widgets.layout.full) { add(option.id) }
                            }
                        if !option.enabled {
                            Button("Enable in Settings…") { widgets.configure(option.id) }
                        }
                        if added || option.enabled {
                            Button(added ? "Remove" : "Add") { add(option.id) }
                                .disabled(!added && widgets.layout.full)
                        }
                    }
                    .contentShape(Rectangle())
                    .draggable(option.id)
                    .focusable()
                    .focused($focusedOption, equals: option.id)
                    .onKeyPress(keys: [.return, .space]) { _ in
                        if added || (option.enabled && !widgets.layout.full) { add(option.id) }
                        return .handled
                    }
                    .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                        let ids = options.map(\.id)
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
                Text("Widgets")
            }
            FeatureCommandsSection(owner: .widgets, anchor: .widgetCommands)
        }
        .formStyle(.grouped)
        .releasesFocusOnOutsideClick()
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
        WidgetRow(editing: true, removal: removal, highlight: selected, select: { id in
            selected = id
            previewFocused = true
        })
        .focusable()
        .focused($previewFocused)
        .focusEffectDisabled()
        .onDeleteCommand {
            if !widgets.draggingCard, let selected, widgets.layout.ids.contains(selected) { add(selected) }
        }
        .onKeyPress(phases: .down) { press in
            if widgets.draggingCard { return .handled }
            guard let id = selected, widgets.layout.ids.contains(id) else { return .ignored }
            let flags = press.modifiers.intersection([.command, .shift, .option, .control])
            switch press.key {
            case .leftArrow, .rightArrow:
                let step = press.key == .leftArrow ? -1 : 1
                if flags == [.command, .option] {
                    widgets.move(id, by: step)
                } else {
                    selected = widgets.layout.horizontal(from: id, step: step)
                }
            case .upArrow, .downArrow:
                guard let next = widgets.layout.vertical(from: id, step: press.key == .upArrow ? -1 : 1)
                else { return .ignored }
                selected = next
            case .tab: focusedOption = options.first?.id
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
            Spacer()
            if let option, option.settings != .widgets {
                Button("Settings…") { widgets.configure(id) }
            }
            Button("Remove") { add(id) }
        }.buttonStyle(.bordered)
    }
}
