import SwiftUI

struct WidgetDateSettings: View {
    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(AppSettings.self) private var settings
    @State private var search = ""
    @State private var title = ""
    @State private var date = Date()
    @State private var editing: String?
    private let calendar = Calendar(identifier: .gregorian)

    var body: some View {
        if widgets.layout.ids.contains("world") {
            Section("World Clock") {
                ForEach(settings.worldClockCities, id: \.self) { id in
                    HStack {
                        Text(WidgetCities.name(id))
                        Spacer()
                        Text(id).foregroundStyle(.secondary)
                        Button("Remove") { settings.worldClockCities.removeAll { $0 == id } }
                            .disabled(settings.worldClockCities.count == 2)
                    }
                }
                if settings.worldClockCities.count < 4 {
                    TextField("Add city", text: $search, prompt: Text("Find a time zone city"))
                    if !search.isEmpty {
                        ForEach(matches, id: \.self) { id in
                            Button("Add \(id.replacingOccurrences(of: "_", with: " "))") {
                                settings.worldClockCities.append(id)
                                search = ""
                            }
                        }
                        if matches.isEmpty { Text("No matching time zones").foregroundStyle(.secondary) }
                    }
                }
                Text("Keep two to four cities. Add a new city before removing one of the last two.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        if widgets.layout.ids.contains("countdown") {
            Section("Countdown") {
                ForEach(settings.countdownDates, id: \.self) { record in
                    if let day = WidgetMilestone(record: record, calendar: calendar) {
                        HStack {
                            Text(day.title).lineLimit(1)
                            Spacer()
                            Text(day.date, style: .date).foregroundStyle(.secondary)
                            Button("Edit") { editing = record; title = day.title; date = day.date }
                            Button("Remove") {
                                settings.countdownDates.removeAll { $0 == record }
                                if editing == record { clear() }
                            }
                        }
                    }
                }
                if settings.countdownDates.count < 12 || editing != nil {
                    TextField("Name", text: $title, prompt: Text("Milestone"))
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    HStack {
                        if editing != nil { Button("Cancel", action: clear) }
                        Spacer()
                        Button(editing == nil ? "Add Date" : "Save Date", action: save)
                            .disabled(candidate.title.isEmpty ||
                                settings.countdownDates.contains(candidate.record(calendar: calendar)))
                    }
                }
            }
        }
    }

    private var matches: [String] {
        let query = search.replacingOccurrences(of: " ", with: "_")
        return Array(TimeZone.knownTimeZoneIdentifiers.lazy.filter {
            $0.localizedCaseInsensitiveContains(query) && !settings.worldClockCities.contains($0)
        }.prefix(6))
    }

    private var candidate: WidgetMilestone { WidgetMilestone(title: title, date: date) }

    private func save() {
        let record = candidate.record(calendar: calendar)
        if let editing, let index = settings.countdownDates.firstIndex(of: editing) {
            settings.countdownDates[index] = record
        } else {
            settings.countdownDates.append(record)
        }
        clear()
    }

    private func clear() {
        title = ""
        date = .now
        editing = nil
    }
}
