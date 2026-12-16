import Foundation
import Observation
import os

@MainActor @Observable
final class OrcaWidgetMonitor {
    private(set) var content: [OrcaWidget: OrcaWidget.Content] = [:]
    private(set) var pictures: [String: OrcaBotPicture] = [:]
    @ObservationIgnored private var tasks: [OrcaWidget: Task<Void, Never>] = [:]
    @ObservationIgnored private var nextCheck: [OrcaWidget: ContinuousClock.Instant] = [:]

    func show(_ ids: [String]) {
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
                        let value = try await OrcaWidgetCLI().read(widget)
                        if case .needsYou(_, let roster) = value {
                            let pictures = await OrcaBotPicture.load(ids: Set(roster.map(\.id)), assets: OrcaBotPicture.assets)
                            try Task.checkCancellation()
                            self?.pictures = pictures
                        }
                        try Task.checkCancellation()
                        self?.content[widget] = value
                    } catch {
                        guard !Task.isCancelled else { return }
                        Logger().error("Orca widget: \(String(describing: error), privacy: .private)")
                        self?.content[widget] = .unavailable
                    }
                    self?.nextCheck[widget] = .now + .seconds(20)
                }
            }
        }
    }

    isolated deinit {
        for task in tasks.values { task.cancel() }
    }
}
