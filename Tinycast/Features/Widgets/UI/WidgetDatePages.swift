import SwiftUI

extension WidgetCoordinator {
    func worldPage(_ slot: WidgetLayout.Slot, page: Int) -> WidgetPage {
        let zones = settings.worldClockCities.compactMap { TimeZone(identifier: $0) }
        let size = slot.units >= 6 ? 4 : slot.units == 2 ? 1 : 2
        let count = max(1, (zones.count + size - 1) / size)
        let visible = Array(zones.dropFirst(min(page, count - 1) * size).prefix(size))
        let actions = visible.map { zone in
            PopoverMenuItem(title: "Copy Time in " + WidgetCities.name(zone.identifier), systemImage: "doc.on.doc") {
                self.copyWidgetText(Date.now.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone)))
            }
        }
        let edit = PopoverMenuItem(title: "Choose Cities", systemImage: "globe") { self.configure(slot.id) }
        return WidgetPage(actions: actions.count == 1 ? [edit] : actions + [edit],
                          items: actions.map { [$0] }, pages: count) { hints in
            AnyView(TimelineView(.everyMinute) { tick in
                WidgetWorldTime(zones: visible, actions: actions, units: slot.units, now: tick.date, hints: hints)
            })
        }
    }

    func countdownPage(_ slot: WidgetLayout.Slot, page: Int) -> WidgetPage {
        let calendar = Calendar(identifier: .gregorian)
        let dates = settings.countdownDates.compactMap { WidgetMilestone(record: $0, calendar: calendar) }
            .sorted { $0.date < $1.date }
        let size = WidgetPageStyle.rows.capacity(units: slot.units)
        let count = WidgetPageStyle.rows.pages(units: slot.units, count: dates.count)
        let visible = Array(dates.dropFirst(min(page, count - 1) * size).prefix(size))
        let actions = visible.map { entry in
            PopoverMenuItem(title: "Copy Countdown · " + entry.title, systemImage: "doc.on.doc") {
                self.copyWidgetText(entry.title + " · " + entry.badge(from: .now, calendar: calendar))
            }
        }
        let edit = PopoverMenuItem(title: "Edit Dates", systemImage: "calendar") { self.configure(slot.id) }
        return WidgetPage(actions: actions.count == 1 ? [edit] : actions + [edit],
                          items: actions.map { [$0] }, pages: count) { hints in
            AnyView(TimelineView(.everyMinute) { tick in
                let items = visible.enumerated().map { index, day in
                    PopoverMenuItem(title: day.title, icon: .symbol("calendar"),
                                    detail: day.badge(from: tick.date, calendar: calendar), action: actions[index].action)
                }
                WidgetItems(items: items, empty: "Add a countdown", hints: hints)
            })
        }
    }

    func copyWidgetText(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
