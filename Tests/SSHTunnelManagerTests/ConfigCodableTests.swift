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

    @Test func decodesLegacyConfiguration() throws {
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
        // Legacy configs predate remoteCommand — it must default to empty, not fail decoding.
        #expect(grafana.remoteCommand == "")
        #expect(tunnels[1].localPort == 5433)
        #expect(!tunnels[1].autoStart)
    }

    @Test func decodesConfigurationsWithUnknownFields() throws {
        let original = Data(Self.sampleJSON.utf8)
        let decoder = JSONDecoder()
        let expected = try decoder.decode([TunnelConfig].self, from: original)
        var records = try #require(JSONSerialization.jsonObject(with: original) as? [[String: Any]])
        records[0]["additionalOptions"] = ["timeout": 15]

        let extended = try JSONSerialization.data(withJSONObject: records)
        #expect(try decoder.decode([TunnelConfig].self, from: extended) == expected)
    }

    @Test func decodesRemoteCommandWhenPresent() throws {
        let json = """
            [{
              "id": "grafana", "name": "Grafana", "enabled": true, "sshHost": "bastion.example.org",
              "localHost": "127.0.0.1", "localPort": 3000,
              "remoteHost": "127.0.0.1", "remotePort": 3000,
              "type": "local", "autoStart": true, "autoReconnect": true,
              "extraSshOptions": [],
              "remoteCommand": "kubectl port-forward service/example 3000:80"
            }]
            """
        let tunnels = try JSONDecoder().decode([TunnelConfig].self, from: Data(json.utf8))
        #expect(tunnels[0].remoteCommand == "kubectl port-forward service/example 3000:80")
    }

    @Test func remoteCommandSurvivesRoundTrip() throws {
        var tunnel = TunnelConfig.makeNew()
        tunnel.remoteCommand = "kubectl port-forward service/example 3000:80"
        let data = try JSONEncoder().encode([tunnel])
        let decoded = try JSONDecoder().decode([TunnelConfig].self, from: data)
        #expect(decoded == [tunnel])
        #expect(decoded[0].remoteCommand == tunnel.remoteCommand)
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
