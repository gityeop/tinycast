import AppKit
import os

struct ExtensionWidget: Identifiable, Hashable {
    let owner: InstalledExtension
    let command: ExtensionCommand
    var id: String { "extension:\(owner.id)/\(command.name)" }
}

@MainActor @Observable
final class ExtensionWidgetSession: ExtensionRuntimeDelegate {
    let widget: ExtensionWidget
    private(set) var root: RenderNode?
    private(set) var issue: String?
    @ObservationIgnored private var execution: ExtensionMenuBarManager.Execution?
    @ObservationIgnored private var generation = ""
    @ObservationIgnored private var task: Task<Void, Never>?

    init(_ widget: ExtensionWidget) {
        self.widget = widget
    }

    func start(_ manager: ExtensionManager) {
        stop()
        issue = nil
        let owner = widget.owner
        let command = widget.command
        let schemas = owner.manifest.preferences + command.preferences
        let missing = manager.storage.missingRequiredPreferences(extension: owner.id, schemas: schemas)
        guard missing.isEmpty else {
            issue = "Set up in Extensions"
            return
        }
        let bundle = owner.directory.appendingPathComponent("widgets/\(command.name).js")
        let support = ExtensionCatalog.supportRoot().appendingPathComponent(ExtensionCatalog.safeName(owner.id))
        let context = ExtensionLaunchContext(
            extensionName: owner.id, extensionTitle: owner.title, commandName: command.name,
            commandMode: .view, assetsPath: owner.assetsPath, supportPath: support.path,
            preferences: manager.storage.resolvedPreferences(extension: owner.id, schemas: schemas),
            caches: manager.storage.caches(extension: owner.id), arguments: [:],
            fallbackText: nil, launchType: .background, isDarkAppearance: NSApp.effectiveAppearance.isDark)
        guard let execution = manager.scopedExecution(owner: owner, command: command, type: .background) else { return }
        self.execution = execution
        let runtime = execution.runtime
        runtime.setDelegate(self)
        let session = UUID().uuidString
        generation = session
        task = Task { [weak self, weak manager] in
            do {
                let (code, config) = try await Task.detached(priority: .utility) {
                    try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
                    let code = try String(contentsOf: bundle, encoding: .utf8)
                    return (code, ExtensionBootConfig.current(supportDirectory: support))
                }.value
                try Task.checkCancellation()
                try await runtime.boot(config: config)
                try Task.checkCancellation()
                await runtime.start(session: session, code: code, file: bundle, mode: .view, context: context)
                if let interval = command.interval, let manager {
                    try await Task.sleep(for: .seconds(interval))
                    self?.start(manager)
                }
            } catch is CancellationError {
                return
            } catch {
                self?.runtime(runtime, session: session, didFail: error.localizedDescription)
            }
        }
    }

    func stop() {
        generation = ""
        task?.cancel()
        task = nil
        execution?.stop()
        execution?.runtime.shutdown()
        execution = nil
    }

    func dispatch(_ handler: String) {
        guard let execution else { return }
        execution.enableInteraction()
        let session = generation
        Task { await execution.runtime.dispatch(session: session, handler: handler, payload: "[]") }
    }

    func runtime(_ runtime: ExtensionRuntime, session: String, didRender tree: RenderTree) {
        guard generation == session, let node = tree.activeRoot else { return }
        guard node.type.hasPrefix("Widget."), let loading = node.bool("isLoading") else {
            self.runtime(runtime, session: session, didFail: "Expected a Widget with isLoading")
            return
        }
        guard !loading else { return }
        var ids: Set<String> = []
        for item in node.children where item.node("actions") != nil {
            guard let id = item.string("id"), ids.insert(id).inserted else {
                self.runtime(runtime, session: session, didFail: "Widget actions require distinct item IDs")
                return
            }
        }
        root = node
        issue = nil
    }

    func runtime(_ runtime: ExtensionRuntime, session: String, didFail message: String) {
        guard generation == session else { return }
        Logger().error("Widget failed: \(message, privacy: .private)")
        root = nil
        issue = "Couldn’t refresh"
    }

    func runtime(_ runtime: ExtensionRuntime, session: String, navigationDepth: Int) {}
    func runtime(_ runtime: ExtensionRuntime, session: String, didFinish: Void) {}
    func runtime(_ runtime: ExtensionRuntime, log level: String, message: String) {
        Logger().debug("Widget: \(message, privacy: .private)")
    }
}
