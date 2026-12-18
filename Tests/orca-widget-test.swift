import Foundation

@main
struct OrcaWidgetTest {
    @MainActor static func main() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let command = folder.appending(path: "orca")
        let ready = folder.appending(path: "ready")
        let script = """
        #!/bin/sh
        test -f "\(ready.path)" || exit 1
        case "$1 $2" in
          "bot list") sleep 3; echo '{"result":{"bots":[{"id":"one","name":"One"}]}}' ;;
          "bot item") sleep 3; echo '{"result":{"botId":"one","botName":"One","items":[]}}' ;;
          "worktree ps") echo '{"result":{"worktrees":[]}}' ;;
          *) exit 1 ;;
        esac
        """
        try script.write(to: command, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: command.path)
        setenv("ORCA_CLI_COMMAND", command.path, 1)

        let monitor = OrcaWidgetMonitor()
        monitor.show(true)
        try await wait {
            if case .unavailable = monitor.content { return true }
            return false
        }
        monitor.show(false)
        monitor.show(true)
        precondition(monitor.content == nil)
        try await wait {
            if case .unavailable = monitor.content { return true }
            return false
        }
        // Only local commands recover, and the two sequential calls exceed five seconds.
        try Data().write(to: ready)
        try await wait {
            guard case let .bots(_, roster) = monitor.content else { return false }
            return roster.map(\.id) == ["one"]
        }
        monitor.show(false)
    }

    @MainActor private static func wait(until condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(15)
        while !condition() {
            precondition(ContinuousClock.now < deadline, "Orca widget did not reach expected state")
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}
