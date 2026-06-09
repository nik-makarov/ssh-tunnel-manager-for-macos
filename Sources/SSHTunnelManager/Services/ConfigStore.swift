import Foundation

struct ConfigStore {
    static var defaultDirectory: URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SSHTunnelManager", isDirectory: true)
    }

    let directory: URL

    var fileURL: URL { directory.appendingPathComponent("tunnels.json") }

    init(directory: URL = ConfigStore.defaultDirectory) {
        self.directory = directory
    }

    func load() throws -> [TunnelConfig] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode([TunnelConfig].self, from: data).map { $0.trimmed() }
    }

    func save(_ tunnels: [TunnelConfig]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(tunnels)
        try data.write(to: fileURL, options: .atomic)
    }
}
