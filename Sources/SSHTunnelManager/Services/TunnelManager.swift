import Foundation

@MainActor
final class TunnelManager: ObservableObject {
    static let shared = TunnelManager()

    @Published private(set) var tunnels: [TunnelConfig] = []
    @Published private(set) var statuses: [String: TunnelStatus] = [:]

    let store: ConfigStore
    let logger: TunnelLogger

    private var processes: [String: TunnelProcess] = [:]
    private var userStops: Set<String> = []
    private var reconnectAttempts: [String: Int] = [:]
    private var pendingReconnects: [String: Task<Void, Never>] = [:]
    private var stabilityResets: [String: Task<Void, Never>] = [:]
    /// Tunnels whose start was killed for not opening the port in time — distinguishes a
    /// startup timeout (which should still auto-reconnect) from a user-requested stop.
    private var startupTimeouts: Set<String> = []
    /// Tunnels stopped only to be restarted with a changed config (see `restart`).
    private var pendingRestarts: Set<String> = []

    private static let startupTimeout: TimeInterval = 10
    /// A remote command (e.g. kubectl port-forward) needs longer to come up than a bare
    /// forward — it has to start a process and reach the cluster before the port opens.
    private static let remoteCommandStartupTimeout: TimeInterval = 30
    private static let stableRunInterval: TimeInterval = 30

    /// Exponential reconnect backoff capped at 60s. Pure function for testability.
    nonisolated static func reconnectDelay(attempt: Int) -> TimeInterval {
        min(60, pow(2, Double(max(1, attempt))))
    }

    /// SF Symbol for the menu-bar icon, reflecting the worst current state across
    /// enabled tunnels (error beats everything; otherwise the plain network glyph).
    var menuBarSymbol: String {
        let enabled = tunnels.filter(\.enabled)
        let hasError = enabled.contains {
            if case .error = status(of: $0.id) { return true } else { return false }
        }
        return hasError ? "exclamationmark.triangle.fill" : "network"
    }

    init(store: ConfigStore = ConfigStore(), logger: TunnelLogger = TunnelLogger()) {
        self.store = store
        self.logger = logger
        do {
            tunnels = try store.load()
        } catch {
            NSLog("Failed to load tunnel config: \(error)")
            tunnels = []
        }
    }

    func status(of id: String) -> TunnelStatus {
        statuses[id] ?? .stopped
    }

    // MARK: - Lifecycle

    func autoStartTunnels() {
        for tunnel in tunnels where tunnel.enabled && tunnel.autoStart {
            start(tunnel)
        }
    }

    func toggle(_ tunnel: TunnelConfig) {
        if status(of: tunnel.id).isActive {
            stop(tunnel.id)
        } else {
            start(tunnel)
        }
    }

    func start(_ tunnel: TunnelConfig) {
        guard processes[tunnel.id] == nil, pendingReconnects[tunnel.id] == nil else { return }
        userStops.remove(tunnel.id)
        reconnectAttempts[tunnel.id] = nil

        if PortChecker.isListening(host: tunnel.localHost, port: tunnel.localPort) {
            statuses[tunnel.id] = .error(.portInUse)
            logger.log(
                tunnelID: tunnel.id,
                "Not starting: local port \(tunnel.localPort) is already in use")
            return
        }
        launch(tunnel, reconnecting: false)
    }

    func stop(_ id: String) {
        pendingReconnects[id]?.cancel()
        pendingReconnects[id] = nil
        stabilityResets[id]?.cancel()
        stabilityResets[id] = nil
        reconnectAttempts[id] = nil
        startupTimeouts.remove(id)

        if let process = processes[id] {
            userStops.insert(id)
            logger.log(tunnelID: id, "Stopping (requested by user)")
            process.terminate()
        } else if statuses[id]?.isActive == true {
            statuses[id] = .stopped
        }
    }

    func startAll() {
        for tunnel in tunnels where tunnel.enabled && !status(of: tunnel.id).isActive {
            start(tunnel)
        }
    }

    func stopAll() {
        for tunnel in tunnels where status(of: tunnel.id).isActive {
            stop(tunnel.id)
        }
    }

    /// Synchronously terminates all ssh processes; used when the app quits so children
    /// (and, for `-tt` tunnels, their remote commands) don't outlive the app.
    func terminateAllForQuit() {
        for (id, process) in processes {
            userStops.insert(id)
            logger.log(tunnelID: id, "Stopping: application is quitting")
            process.terminateSynchronously()
        }
    }

    // MARK: - Configuration CRUD

    func add(_ tunnel: TunnelConfig) {
        tunnels.append(tunnel)
        persist()
    }

    func update(_ tunnel: TunnelConfig) {
        guard let index = tunnels.firstIndex(where: { $0.id == tunnel.id }) else { return }
        let wasActive = status(of: tunnel.id).isActive
        tunnels[index] = tunnel
        persist()
        // Apply the new config to a live tunnel by restarting it; a stopped tunnel just
        // picks up the change next time it starts.
        if wasActive { restart(tunnel) }
    }

    /// Stops and re-launches a tunnel with its latest config. If a process is running, the
    /// relaunch happens from the termination handler once it has actually exited.
    private func restart(_ tunnel: TunnelConfig) {
        if processes[tunnel.id] != nil {
            pendingRestarts.insert(tunnel.id)
            stop(tunnel.id)
        } else {
            stop(tunnel.id)
            start(tunnel)
        }
    }

    func delete(id: String) {
        stop(id)
        tunnels.removeAll { $0.id == id }
        statuses[id] = nil
        persist()
    }

    private func persist() {
        do {
            try store.save(tunnels)
        } catch {
            NSLog("Failed to save tunnel config: \(error)")
        }
    }

    // MARK: - Process management

    private func launch(_ tunnel: TunnelConfig, reconnecting: Bool) {
        let process = TunnelProcess(config: tunnel)
        process.onStderr = { [logger] chunk in
            // A forced PTY (-tt) injects carriage returns; strip them and skip blank chunks.
            let cleaned = chunk.replacingOccurrences(of: "\r", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            logger.log(tunnelID: tunnel.id, "ssh: \(cleaned)")
        }
        process.onTermination = { [weak self] exitCode, stderr in
            Task { @MainActor in
                self?.handleTermination(of: tunnel, exitCode: exitCode, stderr: stderr)
            }
        }

        statuses[tunnel.id] = reconnecting ? .reconnecting : .starting
        logger.log(
            tunnelID: tunnel.id,
            "Starting: ssh \(TunnelProcess.arguments(for: tunnel).joined(separator: " "))")
        do {
            try process.start()
        } catch {
            statuses[tunnel.id] = .error(.exitedUnexpectedly(exitCode: -1))
            logger.log(tunnelID: tunnel.id, "Failed to launch ssh: \(error.localizedDescription)")
            return
        }
        processes[tunnel.id] = process
        waitForPort(tunnel)
    }

    /// Polls the local port until it is listening. Status becomes
    /// .running on success; on timeout the process is killed with a
    /// connection-timeout error.
    private func waitForPort(_ tunnel: TunnelConfig) {
        let timeout = tunnel.remoteCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? Self.startupTimeout : Self.remoteCommandStartupTimeout
        Task { @MainActor in
            let deadline = Date().addingTimeInterval(timeout)
            while Date() < deadline {
                guard let process = processes[tunnel.id], process.isRunning else {
                    return  // exited; handleTermination reports the error
                }
                let listening = await Task.detached {
                    PortChecker.isListening(host: tunnel.localHost, port: tunnel.localPort)
                }.value
                if listening {
                    statuses[tunnel.id] = .running
                    logger.log(
                        tunnelID: tunnel.id,
                        "Tunnel is up: \(tunnel.localHost):\(tunnel.localPort) -> \(tunnel.sshHost) -> \(tunnel.remoteHost):\(tunnel.remotePort)")
                    scheduleStabilityReset(for: tunnel.id)
                    return
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
            if let process = processes[tunnel.id], process.isRunning {
                // Mark as a startup timeout (not a user stop) so auto-reconnect still
                // applies — a remote command may just be slow to come up.
                startupTimeouts.insert(tunnel.id)
                statuses[tunnel.id] = .error(.connectionTimeout)
                logger.log(
                    tunnelID: tunnel.id,
                    "Local port \(tunnel.localPort) did not open within \(Int(timeout))s, killing ssh")
                process.terminate()
            }
        }
    }

    /// Resets the reconnect backoff after the tunnel has been stable for a while.
    private func scheduleStabilityReset(for id: String) {
        stabilityResets[id]?.cancel()
        stabilityResets[id] = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(Self.stableRunInterval * 1_000_000_000))
            guard !Task.isCancelled else { return }
            if statuses[id] == .running {
                reconnectAttempts[id] = nil
            }
            stabilityResets[id] = nil
        }
    }

    private func handleTermination(of tunnel: TunnelConfig, exitCode: Int32, stderr: String) {
        processes[tunnel.id] = nil
        stabilityResets[tunnel.id]?.cancel()
        stabilityResets[tunnel.id] = nil
        logger.log(tunnelID: tunnel.id, "ssh exited with code \(exitCode)")

        if userStops.contains(tunnel.id) {
            userStops.remove(tunnel.id)
            // A stop issued only to apply a config change: relaunch with the latest config.
            if pendingRestarts.remove(tunnel.id) != nil {
                statuses[tunnel.id] = .stopped
                if let current = tunnels.first(where: { $0.id == tunnel.id }), current.enabled {
                    start(current)
                }
                return
            }
            // Keep an error status (e.g. connection timeout) set before the kill.
            if statuses[tunnel.id]?.isActive != false {
                statuses[tunnel.id] = .stopped
            }
            return
        }

        // A startup timeout carries no useful stderr; report it as a connection timeout.
        let error: TunnelError =
            startupTimeouts.remove(tunnel.id) != nil
            ? .connectionTimeout
            : TunnelError.fromSSHOutput(stderr, exitCode: exitCode)
        logger.log(tunnelID: tunnel.id, "Exit reason: \(error.message)")

        // Use the latest config: it may have changed since the process started.
        let current = tunnels.first { $0.id == tunnel.id } ?? tunnel
        if current.autoReconnect, current.enabled, !error.isPermanent {
            scheduleReconnect(current, lastError: error)
        } else {
            statuses[tunnel.id] = .error(error)
            if error.isPermanent {
                logger.log(
                    tunnelID: tunnel.id,
                    "Not reconnecting: \(error.message) won't be fixed by retrying")
            }
        }
    }

    private func scheduleReconnect(_ tunnel: TunnelConfig, lastError: TunnelError) {
        let attempt = (reconnectAttempts[tunnel.id] ?? 0) + 1
        reconnectAttempts[tunnel.id] = attempt
        let delay = Self.reconnectDelay(attempt: attempt)
        statuses[tunnel.id] = .reconnecting
        logger.log(
            tunnelID: tunnel.id,
            "Reconnecting in \(Int(delay))s after error: \(lastError.message) (attempt \(attempt))")

        pendingReconnects[tunnel.id] = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            pendingReconnects[tunnel.id] = nil
            guard !userStops.contains(tunnel.id) else { return }
            guard let current = tunnels.first(where: { $0.id == tunnel.id }), current.enabled
            else {
                statuses[tunnel.id] = .stopped
                return
            }
            // Don't relaunch into "address already in use": if the local port is still
            // held (previous ssh winding down, or another process), back off and retry.
            let busy = await Task.detached {
                PortChecker.isListening(host: current.localHost, port: current.localPort)
            }.value
            if busy {
                logger.log(
                    tunnelID: current.id,
                    "Local port \(current.localPort) still in use; delaying reconnect")
                scheduleReconnect(current, lastError: .portInUse)
                return
            }
            launch(current, reconnecting: true)
        }
    }

    // MARK: - Connection test (Settings)

    /// Returns nil on success, otherwise a user-facing error message.
    nonisolated static func testConnection(host: String) async -> String? {
        guard !host.isEmpty else { return "SSH host is empty" }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
        process.arguments = [
            "-o", "BatchMode=yes", "-o", "ConnectTimeout=5", host, "exit",
        ]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        let stderrPipe = Pipe()
        process.standardError = stderrPipe

        return await withCheckedContinuation { continuation in
            process.terminationHandler = { proc in
                let data = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                let stderr = String(data: data, encoding: .utf8) ?? ""
                if proc.terminationStatus == 0 {
                    continuation.resume(returning: nil)
                } else {
                    let error = TunnelError.fromSSHOutput(
                        stderr, exitCode: proc.terminationStatus)
                    continuation.resume(returning: error.message)
                }
            }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(returning: error.localizedDescription)
            }
        }
    }
}
