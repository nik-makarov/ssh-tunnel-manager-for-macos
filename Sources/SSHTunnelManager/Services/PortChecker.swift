import Darwin
import Foundation

enum PortChecker {
    /// Returns true if something accepts TCP connections on host:port.
    /// Hostnames are not resolved; anything that is not a literal IPv4
    /// address falls back to 127.0.0.1 (tunnels listen locally).
    static func isListening(host: String, port: Int) -> Bool {
        guard port > 0, port <= 65535 else { return false }
        var ipv4 = in_addr()
        if inet_pton(AF_INET, host, &ipv4) != 1 {
            inet_pton(AF_INET, "127.0.0.1", &ipv4)
        }

        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }

        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = UInt16(port).bigEndian
        addr.sin_addr = ipv4

        let result = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        return result == 0
    }
}
