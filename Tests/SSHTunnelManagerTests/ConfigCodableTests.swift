import Foundation
import Testing

@testable import SSHTunnelManager

@Suite struct ConfigCodableTests {
    // Example tunnel definitions using the original JSON format.
    static let sampleJSON = """
        [
          {
            "id": "grafana",
            "name": "Grafana",
            "enabled": true,
            "sshHost": "bastion.example.org",
            "localHost": "127.0.0.1",
            "localPort": 3000,
            "remoteHost": "127.0.0.1",
            "remotePort": 3000,
            "type": "local",
            "autoStart": true,
            "autoReconnect": true,
            "extraSshOptions": [
              "-o", "ExitOnForwardFailure=yes",
              "-o", "ServerAliveInterval=30",
              "-o", "ServerAliveCountMax=3"
            ]
          },
          {
            "id": "postgres",
            "name": "PostgreSQL",
            "enabled": true,
            "sshHost": "bastion.example.org",
            "localHost": "127.0.0.1",
            "localPort": 5433,
            "remoteHost": "127.0.0.1",
            "remotePort": 5432,
            "type": "local",
            "autoStart": false,
            "autoReconnect": true,
            "extraSshOptions": [
              "-o", "ExitOnForwardFailure=yes"
            ]
          }
        ]
        """

    @Test func decodesSpecSample() throws {
        let tunnels = try JSONDecoder().decode(
            [TunnelConfig].self, from: Data(Self.sampleJSON.utf8))
        #expect(tunnels.count == 2)
        let grafana = tunnels[0]
        #expect(grafana.id == "grafana")
        #expect(grafana.name == "Grafana")
        #expect(grafana.sshHost == "bastion.example.org")
        #expect(grafana.localPort == 3000)
        #expect(grafana.remotePort == 3000)
        #expect(grafana.type == .local)
        #expect(grafana.autoStart)
        #expect(grafana.autoReconnect)
        #expect(grafana.extraSshOptions.count == 6)
        #expect(tunnels[1].localPort == 5433)
        #expect(!tunnels[1].autoStart)
    }

    @Test func roundTripsThroughStore() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("sshtm-tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = ConfigStore(directory: dir)
        let tunnels = try JSONDecoder().decode(
            [TunnelConfig].self, from: Data(Self.sampleJSON.utf8))
        try store.save(tunnels)
        let loaded = try store.load()
        #expect(loaded == tunnels)
    }

    @Test func loadReturnsEmptyWhenFileMissing() throws {
        let store = ConfigStore(
            directory: FileManager.default.temporaryDirectory
                .appendingPathComponent("sshtm-missing-\(UUID().uuidString)"))
        #expect(try store.load() == [])
    }
}
