import Foundation

final class TunnelLogger {
    static var defaultDirectory: URL {
        ConfigStore.defaultDirectory.appendingPathComponent("logs", isDirectory: true)
    }

    let directory: URL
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
        queue.async { [directory] in
            do {
                try FileManager.default.createDirectory(
                    at: directory, withIntermediateDirectories: true)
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
}
