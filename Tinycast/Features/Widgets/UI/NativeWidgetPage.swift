import SwiftUI

extension WidgetCoordinator {
    func nativePage(_ slot: WidgetLayout.Slot, page: Int) -> WidgetPage {
        let core = core
        func command(_ id: CommandID) -> PopoverMenuItem {
            .init(title: id.name, systemImage: "arrow.up.right") { core.launcherCoordinator.runCommand(id, reveal: true) }
        }
        switch slot.id {
        case OrcaWidget.id: return orcaPage(units: slot.units)
        case "recent": return recentPage(slot, page: page)
        case "system":
            let layout = WidgetSystem.Layout(units: slot.units, page: page)
            let monitor = PopoverMenuItem(title: "Open Activity Monitor", systemImage: "waveform.path.ecg") {
                core.paletteCoordinator.hidePalette()
                NSWorkspace.shared.open(URL(filePath: "/System/Applications/Utilities/Activity Monitor.app"))
            }
            guard let values = systemMonitor.snapshot?.readings else {
                return WidgetPage(actions: [monitor], pages: layout.pages, loadingLabel: "Measuring…") { _ in
                    AnyView(EmptyView())
                }
            }
            return WidgetPage(actions: [monitor], pages: layout.pages) { _ in
                let readings = Array(values[layout.visible])
                return AnyView(WidgetSystemGauges(readings: readings, units: slot.units))
            }
        case "world": return worldPage(slot, page: page)
        case "countdown": return countdownPage(slot, page: page)
        case "clock":
            return WidgetPage(actions: [
                .init(title: "Copy Time", systemImage: "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(Date().formatted(date: .omitted, time: .shortened), forType: .string)
                },
                .init(title: "Open Clock", systemImage: "clock") {
                    core.paletteCoordinator.hidePalette()
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Clock.app"))
                }
            ]) { _ in
                AnyView(TimelineView(.everyMinute) { context in
                    WidgetClock(date: context.date, units: slot.units)
                })
            }
        case "notes":
            return list(slot, page, core.notesStore.summaries.prefix(12).map { note in
                PopoverMenuItem(title: note.displayTitle, systemImage: "note.text") {
                    core.paletteCoordinator.hidePalette(restoreFocus: false)
                    core.notesCoordinator.openNote(note.id)
                }
            }, [command(.searchNotes), command(.createNote)], "No notes yet")
        case "links":
            let links = core.quicklinks.quicklinks.lazy.filter { $0.isEnabled && $0.showsInRootSearch }
            return list(slot, page, links.prefix(12).map { link in
                PopoverMenuItem(title: link.name, systemImage: "link") { core.quicklinkCoordinator.openQuicklink(id: link.id) }
            }, [command(.searchQuicklinks), command(.createQuicklink)], "No quicklinks")
        case "agenda", "next":
            let events = core.calendarCoordinator.agenda.prefix(slot.id == "next" ? 1 : 12)
            var actions = [command(.mySchedule), command(.createEvent)]
            if let first = events.first, first.link != nil {
                actions.insert(.init(title: "Join Meeting", systemImage: "video") {
                    core.calendarCoordinator.join(first)
                }, at: 0)
            }
            return list(slot, page, events.map { event in
                let day = Calendar.current.isDateInTomorrow(event.start) ? "Tomorrow " : ""
                let time = event.isAllDay ? "All day" : event.start.formatted(date: .omitted, time: .shortened)
                return PopoverMenuItem(title: event.title, icon: .symbol("calendar"), detail: day + time) {
                    core.calendarCoordinator.openInCalendar(event)
                }
            }, actions, core.calendarStore.access == .granted ? "No upcoming events" : "Allow Calendar access")
        case "chats":
            return list(slot, page, core.chatHistory.conversations.pinnedFirst.prefix(12).map { chat in
                PopoverMenuItem(title: chat.displayTitle, systemImage: "bubble.left") {
                    core.paletteCoordinator.hidePalette(restoreFocus: false)
                    core.aiChatCoordinator.showWindow()
                    core.aiChatCoordinator.openChat(id: chat.id)
                }
            }, [command(.aiChat)], "No saved AI chats")
        case "usage": return limitsPage(slot, page: page)
        case "weather":
            let waiting = weather.isUpdating && (weather.forecast == nil || weather.place == nil)
            return WidgetPage(actions: [
                .init(title: "Change City or Units", systemImage: "location") { self.configure("weather") },
                .init(title: "Visit Open-Meteo", systemImage: "globe") {
                    NSWorkspace.shared.open(URL(string: "https://open-meteo.com/")!)
                }
            ], loadingLabel: waiting ? weather.status : nil) { _ in
                if let forecast = self.weather.forecast, let place = self.weather.place {
                    return AnyView(WidgetForecast(forecast: forecast, city: place.name, units: slot.units))
                }
                return AnyView(WidgetStatus(text: self.weather.status))
            }
        case "player": return player(units: slot.units)
        case "focus":
            let running = (focusEnd?.timeIntervalSinceNow ?? 0) > 0
            return WidgetPage(actions: [
                .init(title: running ? "Stop Timer" : "Start 25 Minutes", systemImage: running ? "stop" : "play") {
                    self.focusEnd = running ? nil : Date().addingTimeInterval(1500)
                }
            ]) { _ in
                AnyView(TimelineView(.periodic(from: .now, by: 1)) { context in
                    let seconds = max(0, Int(self.focusEnd?.timeIntervalSince(context.date) ?? 1500))
                    WidgetCountdown(seconds: seconds, started: self.focusEnd != nil)
                })
            }
        default: return WidgetPage(loadingLabel: "Loading…") { _ in AnyView(EmptyView()) }
        }
    }

    private func player(units: Int) -> WidgetPage {
        func transport(_ id: SystemAction.ID, _ title: String, _ symbol: String) -> PopoverMenuItem {
            .init(title: title, systemImage: symbol) {
                Task {
                    do {
                        _ = try await SystemActionRunner.run(id, previousApp: nil)
                    } catch {
                        self.core.showMessage("Playback control unavailable", tone: .danger)
                    }
                }
            }
        }
        let toggle = transport(.playPause, "Play or Pause", playback.playing ? "pause.fill" : "play.fill")
        let previous = transport(.previousTrack, "Previous", "backward.fill")
        let next = transport(.nextTrack, "Next", "forward.fill")
        return WidgetPage(actions: [toggle, previous, next], playback: toggle.action) { _ in
            AnyView(WidgetTransport(
                title: self.playback.title, artist: self.playback.artist, controls: [previous, toggle, next], units: units))
        }
    }

    private func list(
        _ slot: WidgetLayout.Slot, _ page: Int, _ rows: [PopoverMenuItem],
        _ actions: [PopoverMenuItem], _ empty: String
    ) -> WidgetPage {
        let size = WidgetPageStyle.rows.capacity(units: slot.units)
        let count = WidgetPageStyle.rows.pages(units: slot.units, count: rows.count)
        let visible = Array(rows.dropFirst(min(page, count - 1) * size).prefix(size))
        return WidgetPage(actions: actions, items: visible.map { [$0] }, openFirstItem: true, pages: count) { hints in
            AnyView(WidgetItems(items: visible, empty: empty, hints: hints))
        }
    }
}
