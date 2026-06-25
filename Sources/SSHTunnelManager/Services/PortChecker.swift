import Darwin
import Foundation

enum PortChecker {
    /// Returns true if something accepts TCP connections on host:port.
    ///
    /// The host is resolved with getaddrinfo, so `localhost`, IPv4 and IPv6 literals all
    /// work and the correct address family is used (the old version forced 127.0.0.1 for
    /// anything that was not an IPv4 literal). Each candidate address is probed with a
    /// non-blocking connect bounded by `timeout`, so an unreachable host can never block
    /// the caller for the OS default (~75s).
    static func isListening(host: String, port: Int, timeout: TimeInterval = 1) -> Bool {
        guard port > 0, port <= 65535 else { return false }

        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        var info: UnsafeMutablePointer<addrinfo>?
        let node = host.isEmpty ? "127.0.0.1" : host
        guard getaddrinfo(node, String(port), &hints, &info) == 0, let head = info else {
            return false
        }
        defer { freeaddrinfo(info) }

        var candidate: UnsafeMutablePointer<addrinfo>? = head
        while let ai = candidate {
            if tryConnect(ai.pointee, timeout: timeout) { return true }
            candidate = ai.pointee.ai_next
        }
        return false
    }

    private static func tryConnect(_ ai: addrinfo, timeout: TimeInterval) -> Bool {
        let fd = socket(ai.ai_family, ai.ai_socktype, ai.ai_protocol)
        guard fd >= 0 else { return false }
        defer { close(fd) }

        let flags = fcntl(fd, F_GETFL, 0)
        _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

        if connect(fd, ai.ai_addr, ai.ai_addrlen) == 0 {
            return true  // connected immediately (typical for loopback)
        }
        guard errno == EINPROGRESS else { return false }

        var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
        let millis = Int32(max(1, timeout * 1000))
        guard poll(&pfd, 1, millis) > 0 else { return false }

        var sockError: Int32 = 0
        var len = socklen_t(MemoryLayout<Int32>.size)
        guard getsockopt(fd, SOL_SOCKET, SO_ERROR, &sockError, &len) == 0 else { return false }
        return sockError == 0
    }
}
