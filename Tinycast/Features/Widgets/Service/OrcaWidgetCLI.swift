import Foundation

struct OrcaWidgetCLI: Sendable {
    private let executable: URL
    private let environment: [String: String]
    private struct Status: Decodable, Sendable {
        struct Runtime: Decodable, Sendable { let runtimeId: String }
        let runtime: Runtime
    }

    init(environment: [String: String] = ProcessInfo.processInfo.environment) throws {
        var environment = environment
        let paths = (environment["PATH"] ?? "").split(separator: ":").map(String.init)
            + ["/usr/local/bin", "/opt/homebrew/bin", "/Applications/Orca.app/Contents/Resources/bin", "/usr/bin", "/bin"]
        environment["PATH"] = paths.joined(separator: ":")
        self.environment = environment
        if let command = environment["ORCA_CLI_COMMAND"], !command.isEmpty {
            executable = URL(filePath: command)
        } else {
            guard let path = paths.first(where: { FileManager.default.isExecutableFile(atPath: $0 + "/orca") })
            else { throw CocoaError(.fileNoSuchFile) }
            executable = URL(filePath: path).appending(path: "orca")
        }
    }

    func paired() async throws -> [String] {
        try await bounded {
            async let status: Status = query(["status"])
            let data = try await run(["environment", "list"])
            let hosts = try OrcaWidget.decode(OrcaWidget.Environments.self, from: data)
            return try await hosts.paired(excluding: status.runtime.runtimeId)
        }
    }

    func remoteBots(on host: String) async throws -> OrcaWidget.BotFeed {
        try await bounded {
            async let work: OrcaWidget.Workspaces = query(["worktree", "ps", "--agent-wait", "--limit", "10000"], on: host)
            let bots: OrcaWidget.Bots = try await query(["bot", "list"], on: host)
            var roster = bots.owned
            let ids = roster.map(\.id)
            async let items = inbox(ids, on: host)
            let active = try await Set(work.worktrees.compactMap { tree in
                tree.agents.contains { $0.activity == .working } ? tree.bot : nil
            })
            for index in roster.indices {
                roster[index].environment = host
                roster[index].working = roster[index].name.map(active.contains) == true
            }
            return try await OrcaWidget.BotFeed(roster: roster, items: items)
        }
    }

    func read(_ widget: OrcaWidget) async throws -> OrcaWidget.Content {
        switch widget {
        case .agents:
            let list: OrcaWidget.Workspaces = try await query(["worktree", "ps", "--agent-wait", "--limit", "10000"])
            return .agents(list.agents)
        case .needsYou:
            let bots: OrcaWidget.Bots = try await query(["bot", "list"])
            let roster = bots.owned
            return .needsYou(try await inbox(roster.map(\.id), on: "local"), roster: roster)
        case .automations:
            async let list: OrcaWidget.Automations = query(["automations", "list"])
            async let history: OrcaWidget.History = query(["automations", "runs", "--limit", "3"])
            return try await list.content(history: history, now: .now)
        }
    }

    func open(_ destination: OrcaWidget.Destination) async throws {
        guard case .chat(let bot, let id, let host) = destination else {
            for command in destination.commands { _ = try await run(command) }
            return
        }
        _ = try await run(["window", "focus", "main"])
        do {
            try await bounded {
                var target = destination
                if id == nil {
                    let list: OrcaWidget.Chats = try await query(["bot", "chats", "--bot", bot], on: host)
                    target = try list.home(of: bot, environment: host)
                }
                for command in target.commands.dropFirst() { _ = try await run(command) }
            }
        } catch where host != "local" {
            // The local Orca window is already in front, even if its peer went offline.
            return
        }
    }

    private func inbox(_ bots: [String], on host: String) async throws -> [OrcaWidget.Item] {
        try await withThrowingTaskGroup(of: [OrcaWidget.Item].self) { group in
            var items: [OrcaWidget.Item] = []
            // The CLI scopes item lists to one bot. Bound the number of simultaneous processes.
            for (index, bot) in bots.enumerated() {
                if index >= 3, let batch = try await group.next() { items += batch }
                try Task.checkCancellation()
                group.addTask { try await requests(bot: bot, on: host) }
            }
            for try await batch in group { items += batch }
            return items
        }
    }

    private func requests(bot: String, on host: String) async throws -> [OrcaWidget.Item] {
        let list = ["bot", "item", "list", "--bot", bot, "--status", "needs-you", "--limit", "100"]
        var items: [OrcaWidget.Item] = []
        var cursor: String?
        repeat {
            let page: OrcaWidget.Inbox = try await query(list + (cursor.map { ["--cursor", $0] } ?? []), on: host)
            items += page.requests(at: .now, environment: host)
            cursor = page.nextCursor
        } while cursor != nil
        return items
    }

    private func query<Value: Decodable & Sendable>(_ arguments: [String], on host: String = "local") async throws -> Value {
        let data = try await run(arguments + ["--environment", host])
        return try OrcaWidget.decode(Value.self, from: data)
    }

    private func bounded<Value: Sendable>(_ operation: @escaping @Sendable () async throws -> Value) async throws -> Value {
        try await withThrowingTaskGroup(of: Value.self) { group in
            group.addTask(operation: operation)
            group.addTask {
                try await Task.sleep(for: .seconds(5))
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
    }

    private struct ExitError: Error {
        let status: Int32
    }

    @concurrent private func run(_ arguments: [String]) async throws -> Data {
        try Task.checkCancellation()
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments + ["--json"]
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let output = Pipe()
        process.standardOutput = output
        let exit = try process.runObservingExit()
        return try await withTaskCancellationHandler {
            let data = output.fileHandleForReading.readDataToEndOfFile()
            exit.wait()
            try Task.checkCancellation()
            guard process.terminationStatus == 0 else { throw ExitError(status: process.terminationStatus) }
            return data
        } onCancel: {
            if process.isRunning { process.terminate() }
        }
    }
}
