import SwiftUI

@MainActor @Observable
final class WidgetPlanReader {
    private(set) var plans: [WidgetPlan] = []
    private(set) var loading = true
    private(set) var refreshID = 0
    @ObservationIgnored private var checkedAt: Date?
    @ObservationIgnored private var pending: Task<[WidgetPlan], Never>?

    func refresh() {
        checkedAt = nil
        refreshID += 1
    }

    func observe(core: AppCore) async {
        while !Task.isCancelled {
            if let checkedAt {
                let delay = 300 + checkedAt.timeIntervalSinceNow
                if delay > 0 {
                    do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                    continue
                }
            }
            loading = true
            // Settings and search can show the same card at once.
            if pending == nil {
                pending = Task {
                    let path = core.aiSettings.override(for: .claude).commandPath
                    async let response = core.installedAI.claudePlanUsage(commandPath: path)
                    let codex = await Self.codex(core: core)
                    let claude = await WidgetPlan.claude(response)
                    return WidgetPlan.visible(codex: codex, claude: claude)
                }
            }
            if let pending {
                plans = await pending.value
                self.pending = nil
                checkedAt = .now
                loading = false
            }
        }
    }

    private static func codex(core: AppCore) async -> WidgetPlan? {
        let path = core.aiSettings.override(for: .codex).commandPath
        do {
            guard let limits = try await core.chatGPTSubscription.widgetRateLimits(commandPath: path) else { return nil }
            let windows = [limits.primary, limits.secondary].compactMap { $0 }.map { window in
                let label = window.durationMinutes.map {
                    $0 % 1440 == 0 ? "\($0 / 1440)d" : $0 % 60 == 0 ? "\($0 / 60)h" : "\($0)m"
                }
                return WidgetPlan.Window(label: label ?? "Plan", remaining: Double(window.remainingPercent),
                                         reset: window.resetsAt)
            }
            return WidgetPlan(name: "Codex", windows: windows)
        } catch {
            return WidgetPlan(name: "Codex", windows: [])
        }
    }
}

extension WidgetCoordinator {
    func observePlans() async {
        await planReader.observe(core: core)
    }

    func limitsPage(_ slot: WidgetLayout.Slot, page: Int) -> WidgetPage {
        let plans = planReader.plans
        let together = slot.units >= 4 && WidgetPlan.periods(in: plans).count <= 2
        let count = together ? 1 : max(1, plans.count)
        let visible = count == 1 ? plans : [plans[min(page, count - 1)]]
        let configure = PopoverMenuItem(title: "AI Settings", systemImage: "gear") { self.configure(slot.id) }
        let refresh = PopoverMenuItem(title: "Refresh Limits", systemImage: "arrow.clockwise") {
            self.planReader.refresh()
        }
        return WidgetPage(actions: [refresh, configure], pages: count,
                          loadingLabel: visible.isEmpty && planReader.loading ? "Checking…" : nil) { _ in
            AnyView(WidgetLimits(plans: visible, loading: self.planReader.loading, units: slot.units))
        }
    }
}
