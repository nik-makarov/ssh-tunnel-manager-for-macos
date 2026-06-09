import Foundation
import Testing

@testable import SSHTunnelManager

@Suite struct TrimmingTests {
    @Test func trimsWhitespaceAroundTextFields() {
        var tunnel = TunnelConfig.makeNew()
        tunnel.name = "  Grafana "
        tunnel.sshHost = " 192.0.2.42\n"
        tunnel.localHost = "\t127.0.0.1 "
        tunnel.remoteHost = " localhost"
        tunnel.extraSshOptions = [" -o ", "ServerAliveInterval=30 ", "  "]

        let trimmed = tunnel.trimmed()
        #expect(trimmed.name == "Grafana")
        #expect(trimmed.sshHost == "192.0.2.42")
        #expect(trimmed.localHost == "127.0.0.1")
        #expect(trimmed.remoteHost == "localhost")
        #expect(trimmed.extraSshOptions == ["-o", "ServerAliveInterval=30"])
    }

    @Test func storeTrimsOnLoad() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("sshtm-trim-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }

        var tunnel = TunnelConfig.makeNew()
        tunnel.sshHost = " bastion.example.org "
        let store = ConfigStore(directory: dir)
        try store.save([tunnel])

        let loaded = try store.load()
        #expect(loaded.count == 1)
        #expect(loaded[0].sshHost == "bastion.example.org")
    }
}
