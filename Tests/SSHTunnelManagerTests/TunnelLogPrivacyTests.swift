import Foundation
import Testing

@testable import SSHTunnelManager

@MainActor
@Suite struct TunnelLogPrivacyTests {
    @Test(arguments: [
        ("Permission denied", TunnelError.authenticationFailed, "Authentication failed (exit 255)"),
        ("Unknown failure", TunnelError.exitedUnexpectedly(exitCode: 255), "SSH exited with code 255"),
    ])
    func writesOnlyTunnelEvents(diagnostic: String, expectedError: TunnelError, exitEntry: String) async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        // SSH echoes an invalid Port value to stderr and exits before making a connection.
        let sshConfig = directory.appendingPathComponent("ssh_config")
        let invalidPort = "Port \"\(diagnostic) stderr-marker\"\n"
        try invalidPort.write(to: sshConfig, atomically: true, encoding: .utf8)

        let logger = TunnelLogger(directory: directory.appendingPathComponent("logs"))
        let manager = TunnelManager(store: ConfigStore(directory: directory), logger: logger)
        var tunnel = TunnelConfig.makeNew()
        tunnel.sshHost = "host-marker.invalid"
        tunnel.localPort = try #require((49152...65535).first {
            !PortChecker.isListening(host: "127.0.0.1", port: $0)
        })
        tunnel.extraSshOptions = ["-F", sshConfig.path, "-o", "SetEnv=TEST_VALUE=option-marker"]
        tunnel.remoteCommand = "echo command-marker"
        tunnel.autoReconnect = false
        manager.add(tunnel)
        manager.start(tunnel)
        defer { manager.terminateAllForQuit() }

        let file = logger.logFileURL(for: tunnel.id)
        let deadline = ContinuousClock.now + .seconds(5)
        var log = ""
        repeat {
            if FileManager.default.fileExists(atPath: file.path) {
                log = try String(contentsOf: file, encoding: .utf8)
            }
            if log.contains(exitEntry) { break }
            try await Task.sleep(for: .milliseconds(20))
        } while ContinuousClock.now < deadline

        #expect(manager.status(of: tunnel.id) == .error(expectedError))
        #expect(log.contains("Starting tunnel on local port \(tunnel.localPort)"))
        #expect(log.contains(exitEntry))
        for marker in ["option-marker", "command-marker", "stderr-marker", "host-marker"] {
            #expect(!log.contains(marker))
        }
    }
}
