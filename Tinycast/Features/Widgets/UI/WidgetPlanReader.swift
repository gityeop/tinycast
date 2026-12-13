import SwiftUI

@MainActor @Observable
final class WidgetPlanReader {
    var claude = WidgetPlan.Read.notConnected
    var loading = false
    var refreshID = 0
    var lastKey = ""
    var checkedAt: Date?
}

extension WidgetCoordinator {
    private var hasClaude: Bool {
        settings.aiEnabled && core.aiSettings.enabledInstalledProviders.contains(.claude)
            && core.installedAI.status(for: .claude).isReady
    }

    private var hasCodex: Bool {
        settings.aiEnabled && core.aiSettings.enabledInstalledProviders.contains(.codex)
            && core.chatGPTSubscription.isConnected && core.chatGPTSubscription.account != nil
    }

    func planKey(active: Bool) -> String {
        guard active, settings.aiEnabled else { return "" }
        return "\(hasCodex):\(hasClaude):\(planReader.refreshID)"
    }

    func observePlans() async {
        let key = planKey(active: true)
        if key != planReader.lastKey {
            planReader.lastKey = key
            planReader.checkedAt = nil
            planReader.claude = .notConnected
        }
        while !Task.isCancelled && (hasClaude || hasCodex) {
            if let checked = planReader.checkedAt {
                let delay = 300 + checked.timeIntervalSinceNow
                if delay > 0 {
                    do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                }
            }
            guard !Task.isCancelled, key == planKey(active: true) else { return }
            planReader.loading = true
            if hasClaude {
                let response = await core.installedAI.claudePlanUsage()
                guard !Task.isCancelled, key == planKey(active: true) else { return }
                planReader.claude = WidgetPlan.claude(response)
            }
            if hasCodex { await core.chatGPTSubscription.refreshRateLimits() }
            guard !Task.isCancelled else { return }
            planReader.loading = false
            planReader.checkedAt = .now
        }
    }

    func limitsPage(_ slot: WidgetLayout.Slot, page: Int) -> WidgetPage {
        let limits = core.chatGPTSubscription.rateLimits
        let windows = [limits?.primary, limits?.secondary].compactMap { $0 }.map { window in
            let minutes = window.durationMinutes
            let label = minutes.map { $0 % 1440 == 0 ? "\($0 / 1440)d" : $0 % 60 == 0 ? "\($0 / 60)h" : "\($0)m" }
            return WidgetPlan.Window(label: label ?? "Plan", remaining: window.remainingPercent, reset: window.resetsAt)
        }
        let plans = WidgetPlan.visible(
            codex: hasCodex ? WidgetPlan(name: "Codex", windows: windows) : nil,
            claude: hasClaude ? planReader.claude : .notConnected)
        let count = slot.units >= 6 ? 1 : max(1, plans.count)
        let visible = count == 1 ? plans : [plans[min(page, count - 1)]]
        let pending = core.installedAI.status(for: .claude).phase == .checking
            || core.chatGPTSubscription.phase == .starting || ((hasClaude || hasCodex) && planReader.loading)
        let configure = PopoverMenuItem(title: "AI Settings", systemImage: "gear") { self.configure(slot.id) }
        let refresh = PopoverMenuItem(title: "Refresh Limits", systemImage: "arrow.clockwise") {
            self.planReader.refreshID += 1
        }
        return WidgetPage(actions: hasCodex || hasClaude ? [refresh, configure] : [configure], pages: count) { _ in
            AnyView(WidgetLimits(plans: visible, loading: pending, units: slot.units))
        }
    }
}
