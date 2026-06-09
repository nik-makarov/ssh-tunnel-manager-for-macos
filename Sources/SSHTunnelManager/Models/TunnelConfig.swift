import Foundation

enum TunnelType: String, Codable {
    case local
}

struct TunnelConfig: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var enabled: Bool
    var sshHost: String
    var localHost: String
    var localPort: Int
    var remoteHost: String
    var remotePort: Int
    var type: TunnelType
    var autoStart: Bool
    var autoReconnect: Bool
    var extraSshOptions: [String]

    /// Trims accidental whitespace around text fields — pasted hosts and IPs
    /// often carry spaces or newlines.
    func trimmed() -> TunnelConfig {
        let ws = CharacterSet.whitespacesAndNewlines
        var config = self
        config.name = name.trimmingCharacters(in: ws)
        config.sshHost = sshHost.trimmingCharacters(in: ws)
        config.localHost = localHost.trimmingCharacters(in: ws)
        config.remoteHost = remoteHost.trimmingCharacters(in: ws)
        config.extraSshOptions = extraSshOptions
            .map { $0.trimmingCharacters(in: ws) }
            .filter { !$0.isEmpty }
        return config
    }

    static func makeNew() -> TunnelConfig {
        TunnelConfig(
            id: UUID().uuidString.lowercased(),
            name: "New Tunnel",
            enabled: true,
            sshHost: "",
            localHost: "127.0.0.1",
            localPort: 8080,
            remoteHost: "127.0.0.1",
            remotePort: 8080,
            type: .local,
            autoStart: false,
            autoReconnect: true,
            extraSshOptions: [
                "-o", "ExitOnForwardFailure=yes",
                "-o", "ServerAliveInterval=30",
                "-o", "ServerAliveCountMax=3",
            ]
        )
    }
}
