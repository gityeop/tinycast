import Foundation
import Observation
import os

@MainActor @Observable
final class OrcaWidgetMonitor {
    private(set) var content: OrcaWidget.Content?
    private(set) var pictures: [String: OrcaBotPicture] = [:]
    @ObservationIgnored private var localTask: Task<Void, Never>?
    @ObservationIgnored private var nextLocal: ContinuousClock.Instant?
    @ObservationIgnored private var remoteTask: Task<Void, Never>?
    @ObservationIgnored private var nextRemote: ContinuousClock.Instant?
    @ObservationIgnored private var hosts: [String] = []
    @ObservationIgnored private var feeds: [String: Snapshot] = [:]

    private struct Snapshot: Sendable {
        let feed: OrcaWidget.BotFeed
        let pictures: [String: OrcaBotPicture]
        let received = ContinuousClock.now
    }

    func show(_ visible: Bool) {
        guard visible else {
            localTask?.cancel()
            localTask = nil
            remoteTask?.cancel()
            remoteTask = nil
            return
        }
        guard localTask == nil else { return }
        if feeds["local"] == nil { nextLocal = nil }
        if case .unavailable = content { content = nil }
        observePeers()
        localTask = Task { [weak self] in
            var retry = 1
            while !Task.isCancelled {
                do {
                    if let next = self?.nextLocal { try await Task.sleep(until: next, clock: .continuous) }
                    let feed = try await OrcaWidgetCLI().bots(on: "local")
                    let pictures = await OrcaBotPicture.load(ids: Set(feed.roster.map(\.id)), assets: OrcaBotPicture.assets)
                    try Task.checkCancellation()
                    self?.feeds["local"] = Snapshot(feed: feed, pictures: pictures)
                    self?.nextLocal = .now + .seconds(20)
                    retry = 1
                } catch {
                    guard !Task.isCancelled else { return }
                    Logger().error("Orca widget: \(String(describing: error), privacy: .private)")
                    self?.feeds["local"] = nil
                    self?.content = .unavailable
                    self?.nextLocal = .now + .seconds(retry)
                    retry = min(retry * 2, 20)
                }
                self?.publishBots()
            }
        }
    }

    private func observePeers() {
        publishBots()
        remoteTask = Task { [weak self] in
            var retry = 1
            while !Task.isCancelled {
                if let next = self?.nextRemote {
                    do { try await Task.sleep(until: next, clock: .continuous) } catch { return }
                }
                var next = ContinuousClock.now + .seconds(20)
                do {
                    let cli = try OrcaWidgetCLI()
                    let hosts = try await cli.paired()
                    try Task.checkCancellation()
                    retry = 1
                    self?.hosts = hosts
                    self?.publishBots()
                    let app = OrcaBotPicture.app
                    let assets = OrcaBotPicture.assets
                    await withTaskGroup(of: (String, Snapshot?).self) { group in
                        for host in hosts {
                            group.addTask {
                                do {
                                    async let profiles = Self.profiles(cli, host: host, app: app)
                                    let feed = try await cli.bots(on: host)
                                    let pictures = await OrcaBotPicture.remote(feed.roster, profiles: profiles, assets: assets)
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
                    next = .now + .seconds(retry)
                    retry = min(retry * 2, 20)
                    self?.publishBots()
                }
                if !Task.isCancelled { self?.nextRemote = next }
            }
        }
    }

    nonisolated private static func profiles(_ cli: OrcaWidgetCLI, host: String,
                                             app: URL?) async -> [OrcaBotPicture.Profile] {
        guard let app else { return [] }
        do {
            return try await cli.profiles(on: host, app: app)
        } catch {
            if !Task.isCancelled { Logger().error("Orca avatars: \(String(describing: error), privacy: .private)") }
            return []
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
            content = OrcaWidget.BotFeed.combine(sources.map(\.feed))
        } else if content != nil {
            content = .unavailable
        }
    }

    isolated deinit {
        localTask?.cancel()
        remoteTask?.cancel()
    }
}
