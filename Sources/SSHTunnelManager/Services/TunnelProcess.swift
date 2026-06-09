import Foundation

/// Wraps a single `/usr/bin/ssh -N -L ...` process.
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
        var args = ["-N", "-o", "BatchMode=yes"]
        args += config.extraSshOptions
        args += [
            "-L",
            "\(config.localHost):\(config.localPort):\(config.remoteHost):\(config.remotePort)",
            config.sshHost,
        ]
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
}
