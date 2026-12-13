import SwiftUI

extension WidgetCoordinator {
    func nativePage(_ slot: WidgetLayout.Slot, page: Int) -> WidgetPage {
        let core = core
        func command(_ id: CommandID) -> PopoverMenuItem {
            .init(title: id.name, systemImage: "arrow.up.right") { core.launcherCoordinator.runCommand(id, reveal: true) }
        }
        switch slot.id {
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
                    let time = Text(context.date, style: .time).font(.title2.weight(.medium)).monospacedDigit()
                    let date = Text(context.date, format: .dateTime.weekday().month().day())
                    if slot.units >= 4 {
                        HStack {
                            time
                            Spacer(minLength: 4)
                            if slot.units >= 6 {
                                Text(context.date, format: .dateTime.weekday(.wide).month(.wide).day().year())
                                    .foregroundStyle(.secondary)
                            } else {
                                date.foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        VStack(spacing: 2) {
                            time
                            date.foregroundStyle(.secondary)
                        }
                    }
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
            }, [command(.searchQuicklinks), command(.createQuicklink)], "No visible links")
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
                return PopoverMenuItem(title: day + time + "  " + event.title, systemImage: "calendar") {
                    core.calendarCoordinator.openInCalendar(event)
                }
            }, actions, core.calendarStore.access == .granted ? "Nothing scheduled" : "Allow Calendar access")
        case "chats":
            return list(slot, page, core.chatHistory.conversations.pinnedFirst.prefix(12).map { chat in
                PopoverMenuItem(title: chat.displayTitle, systemImage: "bubble.left") {
                    core.paletteCoordinator.hidePalette(restoreFocus: false)
                    core.aiChatCoordinator.showWindow()
                    core.aiChatCoordinator.openChat(id: chat.id)
                }
            }, [command(.aiChat)], "No saved chats")
        case "usage":
            let limits = core.chatGPTSubscription.rateLimits
            let windows = [limits?.primary, limits?.secondary].compactMap { $0 }
            return WidgetPage(actions: [.init(title: "AI Settings", systemImage: "gear") { self.configure("usage") }]) { _ in
                AnyView(VStack(alignment: .leading, spacing: 3) {
                    if windows.isEmpty { Text("No limit data") }
                    ForEach(windows.indices, id: \.self) { index in
                        let window = windows[index]
                        let label = window.durationMinutes.map { "\($0 / 60)h · " } ?? ""
                        Text("\(label)\(window.remainingPercent)% left")
                        ProgressView(value: Double(window.remainingPercent), total: 100)
                    }
                })
            }
        case "weather":
            return WidgetPage(actions: [
                .init(title: "Change City or Units", systemImage: "location") { self.configure("weather") },
                .init(title: "Visit Open-Meteo", systemImage: "globe") {
                    NSWorkspace.shared.open(URL(string: "https://open-meteo.com/")!)
                }
            ]) { _ in AnyView(WeatherReading(weather: self.weather, units: slot.units)) }
        case "player": return player()
        case "focus":
            let running = (focusEnd?.timeIntervalSinceNow ?? 0) > 0
            return WidgetPage(actions: [
                .init(title: running ? "Stop Timer" : "Start 25 Minutes", systemImage: running ? "stop" : "play") {
                    self.focusEnd = running ? nil : Date().addingTimeInterval(1500)
                }
            ]) { _ in
                AnyView(TimelineView(.periodic(from: .now, by: 1)) { context in
                    let seconds = max(0, Int(self.focusEnd?.timeIntervalSince(context.date) ?? 1500))
                    VStack(alignment: .leading) {
                        Text(String(format: "%02d:%02d", seconds / 60, seconds % 60)).font(.title2.monospacedDigit())
                        ProgressView(value: Double(seconds), total: 1500)
                    }
                })
            }
        default: return WidgetPage { _ in AnyView(Text("Loading…")) }
        }
    }

    private func player() -> WidgetPage {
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
            AnyView(VStack(alignment: .leading, spacing: 4) {
                Text(self.playback.title.isEmpty ? "System audio" : self.playback.title).fontWeight(.medium)
                if !self.playback.artist.isEmpty { Text(self.playback.artist).foregroundStyle(.secondary) }
                HStack(spacing: 16) {
                    ForEach([previous, toggle, next], id: \.title) { action in
                        if case .symbol(let name) = action.icon {
                            Button(action: action.action) { Image(systemName: name) }.help(action.title)
                        }
                    }
                }
            }.buttonStyle(.plain))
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
            AnyView(HStack(spacing: 10) {
                if visible.isEmpty { Text(empty).foregroundStyle(.secondary) }
                ForEach(0..<((visible.count + 2) / 3), id: \.self) { column in
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach((3 * column)..<min(3 * column + 3, visible.count), id: \.self) { i in
                            Button(action: visible[i].action) {
                                HStack(spacing: 3) {
                                    Text(visible[i].title).truncationMode(.tail)
                                    if visible.count > 1 { Spacer(minLength: 0) }
                                    if let hints, hints + i < 10 {
                                        Text("⌘\((hints + i + 1) % 10)").font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .contentShape(Rectangle())
                            }.buttonStyle(.plain).help(visible[i].title)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            })
        }
    }
}

private struct WeatherReading: View {
    let weather: WidgetWeather
    let units: Int

    var body: some View {
        if let forecast = weather.forecast, let place = weather.place {
            HStack(spacing: 6) {
                VStack(alignment: .leading) {
                    Label("\(Int(forecast.current.temperature_2m.rounded()))°", systemImage: forecast.current.symbol)
                        .font(.title2)
                    Text(place.name)
                }
                ForEach(forecast.hourly.time.indices.dropFirst().prefix(units / 2 - 1), id: \.self) { i in
                    Spacer(minLength: 0)
                    VStack {
                        Text(Date(timeIntervalSince1970: forecast.hourly.time[i]), format: .dateTime.hour())
                            .foregroundStyle(.secondary)
                        Text("\(Int(forecast.hourly.temperature_2m[i].rounded()))°")
                    }
                }
            }
        } else {
            Text(weather.status)
        }
    }
}
