import Foundation

enum TunnelType: String, Codable {
    case local
}

struct TunnelConfig: Identifiable, Equatable {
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
    /// Optional command run on the remote host for the lifetime of the tunnel
    /// (e.g. `kubectl port-forward service/example 3000:80`). When set,
    /// ssh runs with a forced PTY (`-tt`) instead of `-N`, so sshd delivers SIGHUP to
    /// the command when the tunnel drops or is stopped — the remote forward dies with
    /// the tunnel instead of being left orphaned on the server.
    var remoteCommand: String

    /// Trims accidental whitespace around text fields — pasted hosts and IPs
    /// often carry spaces or newlines.
    func trimmed() -> TunnelConfig {
        let ws = CharacterSet.whitespacesAndNewlines
        var config = self
        config.name = name.trimmingCharacters(in: ws)
        config.sshHost = sshHost.trimmingCharacters(in: ws)
        config.localHost = localHost.trimmingCharacters(in: ws)
        config.remoteHost = remoteHost.trimmingCharacters(in: ws)
        config.remoteCommand = remoteCommand.trimmingCharacters(in: ws)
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
            ],
            remoteCommand: ""
        )
    }
}

// Codable is implemented by hand (in an extension, to keep the synthesized
// memberwise initializer) so that `remoteCommand` is optional on decode — existing
// tunnels.json files written before this field was added load without error.
extension TunnelConfig: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, name, enabled, sshHost, localHost, localPort, remoteHost, remotePort
        case type, autoStart, autoReconnect, extraSshOptions, remoteCommand
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        enabled = try c.decode(Bool.self, forKey: .enabled)
        sshHost = try c.decode(String.self, forKey: .sshHost)
        localHost = try c.decode(String.self, forKey: .localHost)
        localPort = try c.decode(Int.self, forKey: .localPort)
        remoteHost = try c.decode(String.self, forKey: .remoteHost)
        remotePort = try c.decode(Int.self, forKey: .remotePort)
        type = try c.decode(TunnelType.self, forKey: .type)
        autoStart = try c.decode(Bool.self, forKey: .autoStart)
        autoReconnect = try c.decode(Bool.self, forKey: .autoReconnect)
        extraSshOptions = try c.decode([String].self, forKey: .extraSshOptions)
        remoteCommand = try c.decodeIfPresent(String.self, forKey: .remoteCommand) ?? ""
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(enabled, forKey: .enabled)
        try c.encode(sshHost, forKey: .sshHost)
        try c.encode(localHost, forKey: .localHost)
        try c.encode(localPort, forKey: .localPort)
        try c.encode(remoteHost, forKey: .remoteHost)
        try c.encode(remotePort, forKey: .remotePort)
        try c.encode(type, forKey: .type)
        try c.encode(autoStart, forKey: .autoStart)
        try c.encode(autoReconnect, forKey: .autoReconnect)
        try c.encode(extraSshOptions, forKey: .extraSshOptions)
        try c.encode(remoteCommand, forKey: .remoteCommand)
    }
}
