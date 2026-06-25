import Foundation

final class TunnelLogger {
    static var defaultDirectory: URL {
        ConfigStore.defaultDirectory.appendingPathComponent("logs", isDirectory: true)
    }

    let directory: URL
    /// A noisy remote command (e.g. `kubectl port-forward` logs a line per connection)
    /// can grow a log without bound; rotate to a single `.1` backup past this size.
    private let maxBytes: UInt64 = 5 * 1024 * 1024
    private let queue = DispatchQueue(label: "ssh-tunnel-manager.logger")
    private let timestampFormatter: DateFormatter

    init(directory: URL = TunnelLogger.defaultDirectory) {
        self.directory = directory
        timestampFormatter = DateFormatter()
        timestampFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        timestampFormatter.locale = Locale(identifier: "en_US_POSIX")
    }

    func logFileURL(for tunnelID: String) -> URL {
        directory.appendingPathComponent("\(tunnelID).log")
    }

    func log(tunnelID: String, _ message: String) {
        let line = "[\(timestampFormatter.string(from: Date()))] \(message)\n"
        let url = logFileURL(for: tunnelID)
        queue.async { [directory, maxBytes] in
            do {
                try FileManager.default.createDirectory(
                    at: directory, withIntermediateDirectories: true)
                Self.rotateIfNeeded(url, maxBytes: maxBytes)
                if let handle = try? FileHandle(forWritingTo: url) {
                    defer { try? handle.close() }
                    try handle.seekToEnd()
                    try handle.write(contentsOf: Data(line.utf8))
                } else {
                    try Data(line.utf8).write(to: url)
                }
            } catch {
                NSLog("TunnelLogger failed to write log for \(tunnelID): \(error)")
            }
        }
    }

    /// When the log exceeds `maxBytes`, move it to a single `.1` backup (replacing any
    /// previous backup) so total log size stays bounded at ~2×maxBytes per tunnel.
    private static func rotateIfNeeded(_ url: URL, maxBytes: UInt64) {
        guard let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size]
            as? UInt64, size > maxBytes
        else { return }
        let backup = url.appendingPathExtension("1")
        try? FileManager.default.removeItem(at: backup)
        try? FileManager.default.moveItem(at: url, to: backup)
    }
}
