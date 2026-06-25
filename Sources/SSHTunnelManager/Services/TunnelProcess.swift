import Foundation

/// Wraps a single `/usr/bin/ssh -L ...` process. By default the forward runs with `-N`
/// (no remote command). If the config carries a `remoteCommand`, ssh runs it under a
/// forced PTY (`-tt`) instead, so the command shares the tunnel's lifetime.
final class TunnelProcess {
    let config: TunnelConfig
    private let process = Process()
    private let stderrPipe = Pipe()
    private let stderrLock = NSLock()
    private var stderrBuffer = ""

    /// Called on an arbitrary thread when ssh exits: (exitCode, accumulated stderr).
    var onTermination: ((Int32, String) -> Void)?
    /// Called on an arbitrary thread for each chunk of stderr output.
    var onStderr: ((String) -> Void)?

    init(config: TunnelConfig) {
        self.config = config
    }

    var isRunning: Bool { process.isRunning }
    var pid: Int32 { process.processIdentifier }

    static func arguments(for config: TunnelConfig) -> [String] {
        let command = config.remoteCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        // `-N` for a pure forward; `-tt` (forced PTY) when running a remote command, so
        // sshd sends SIGHUP to it on disconnect/stop and it doesn't outlive the tunnel.
        var args = [command.isEmpty ? "-N" : "-tt", "-o", "BatchMode=yes"]
        args += config.extraSshOptions
        args += [
            "-L",
            "\(config.localHost):\(config.localPort):\(config.remoteHost):\(config.remotePort)",
            config.sshHost,
        ]
        if !command.isEmpty {
            args.append(command)
        }
        return args
    }

    func start() throws {
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
        process.arguments = Self.arguments(for: config)
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = stderrPipe

        stderrPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            guard let self, let chunk = String(data: data, encoding: .utf8) else { return }
            self.stderrLock.lock()
            self.stderrBuffer += chunk
            self.stderrLock.unlock()
            self.onStderr?(chunk)
        }

        process.terminationHandler = { [weak self] proc in
            guard let self else { return }
            // Give the readability handler a moment to drain remaining stderr.
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.2) {
                self.stderrLock.lock()
                let stderr = self.stderrBuffer
                self.stderrLock.unlock()
                self.onTermination?(proc.terminationStatus, stderr)
            }
        }

        try process.run()
    }

    /// SIGTERM, then SIGKILL after 3 seconds if ssh is still alive.
    func terminate() {
        guard process.isRunning else { return }
        let pid = process.processIdentifier
        process.terminate()
        DispatchQueue.global().asyncAfter(deadline: .now() + 3) { [weak self] in
            if self?.process.isRunning == true {
                kill(pid, SIGKILL)
            }
        }
    }

    /// SIGTERM, busy-wait up to `deadline` seconds, then SIGKILL — synchronously.
    /// Used on app quit, where a deferred async SIGKILL would never run because the
    /// process is already exiting and could leave an orphaned ssh child behind.
    func terminateSynchronously(deadline: TimeInterval = 2) {
        guard process.isRunning else { return }
        let pid = process.processIdentifier
        process.terminate()
        let end = Date().addingTimeInterval(deadline)
        while process.isRunning && Date() < end {
            usleep(50_000)
        }
        if process.isRunning {
            kill(pid, SIGKILL)
            process.waitUntilExit()
        }
    }
}
