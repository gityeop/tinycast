import Foundation
import Observation
import os

@MainActor @Observable
final class OrcaWidgetMonitor {
    private(set) var content: [OrcaWidget: OrcaWidget.Content] = [:]
    private(set) var pictures: [String: OrcaBotPicture] = [:]
    @ObservationIgnored private var tasks: [OrcaWidget: Task<Void, Never>] = [:]
    @ObservationIgnored private var nextCheck: [OrcaWidget: ContinuousClock.Instant] = [:]
    @ObservationIgnored private var remoteTask: Task<Void, Never>?
    @ObservationIgnored private var nextRemote: ContinuousClock.Instant?
    @ObservationIgnored private var hosts: [String] = []
    @ObservationIgnored private var feeds: [String: Snapshot] = [:]

    private struct Snapshot: Sendable {
        let feed: OrcaWidget.BotFeed
        let pictures: [String: OrcaBotPicture]
        let received = ContinuousClock.now
    }

    func show(_ ids: [String]) {
        if ids.contains(OrcaWidget.needsYou.rawValue) {
            if remoteTask == nil { observePeers() }
        } else {
            remoteTask?.cancel()
            remoteTask = nil
        }
        for widget in OrcaWidget.allCases {
            guard ids.contains(widget.rawValue) else {
                tasks.removeValue(forKey: widget)?.cancel()
                continue
            }
            guard tasks[widget] == nil else { continue }
            tasks[widget] = Task { [weak self] in
                while !Task.isCancelled {
                    do {
                        if let next = self?.nextCheck[widget] { try await Task.sleep(until: next, clock: .continuous) }
                        let next = ContinuousClock.now + .seconds(20)
                        let value = try await OrcaWidgetCLI().read(widget)
                        if case .needsYou(let items, let roster) = value {
                            let pictures = await OrcaBotPicture.load(ids: Set(roster.map(\.id)), assets: OrcaBotPicture.assets)
                            try Task.checkCancellation()
                            self?.feeds["local"] = Snapshot(feed: .init(roster: roster, items: items), pictures: pictures)
                            self?.publishBots()
                        } else {
                            try Task.checkCancellation()
                            self?.content[widget] = value
                        }
                        self?.nextCheck[widget] = next
                    } catch {
                        guard !Task.isCancelled else { return }
                        Logger().error("Orca widget: \(String(describing: error), privacy: .private)")
                        self?.content[widget] = .unavailable
                        if widget == .needsYou {
                            self?.feeds["local"] = nil
                            self?.publishBots()
                        }
                        self?.nextCheck[widget] = .now + .seconds(20)
                    }
                }
            }
        }
    }

    private func observePeers() {
        publishBots()
        remoteTask = Task { [weak self] in
            while !Task.isCancelled {
                if let next = self?.nextRemote {
                    do { try await Task.sleep(until: next, clock: .continuous) } catch { return }
                }
                let next = ContinuousClock.now + .seconds(20)
                do {
                    let cli = try OrcaWidgetCLI()
                    let hosts = try await cli.paired()
                    try Task.checkCancellation()
                    self?.hosts = hosts
                    self?.publishBots()
                    let assets = OrcaBotPicture.assets
                    await withTaskGroup(of: (String, Snapshot?).self) { group in
                        for host in hosts {
                            group.addTask {
                                do {
                                    let feed = try await cli.remoteBots(on: host)
                                    let pictures = await OrcaBotPicture.remote(feed.roster, assets: assets)
                                    return (host, Snapshot(feed: feed, pictures: pictures))
                                } catch {
                                    return (host, nil)
                                }
                            }
                        }
                        for await (host, snapshot) in group {
                            guard !Task.isCancelled else { return }
                            if let snapshot {
                                self?.feeds[host] = snapshot
                                self?.publishBots()
                            }
                        }
                    }
                } catch {
                    guard !Task.isCancelled else { return }
                    self?.publishBots()
                }
                if !Task.isCancelled { self?.nextRemote = next }
            }
        }
    }

    private func publishBots() {
        let now = ContinuousClock.now
        feeds = feeds.filter { id, snapshot in
            id == "local" || (hosts.contains(id) && now - snapshot.received < .seconds(35))
        }
        let sources = (["local"] + hosts).compactMap { feeds[$0] }
        pictures = sources.reduce(into: [:]) { $0.merge($1.pictures) { first, _ in first } }
        if !sources.isEmpty {
            content[.needsYou] = OrcaWidget.BotFeed.combine(sources.map(\.feed))
        } else if content[.needsYou] != nil {
            content[.needsYou] = .unavailable
        }
    }

    isolated deinit {
        for task in tasks.values { task.cancel() }
        remoteTask?.cancel()
    }
}
