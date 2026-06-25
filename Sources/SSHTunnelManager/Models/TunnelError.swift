import Foundation

enum TunnelError: Error, Equatable {
    case hostNotFound
    case authenticationFailed
    case hostKeyUnknown
    case portInUse
    case remoteServiceUnavailable
    case connectionTimeout
    case exitedUnexpectedly(exitCode: Int32)

    var message: String {
        switch self {
        case .hostNotFound:
            return "SSH host not found"
        case .authenticationFailed:
            return "Authentication failed"
        case .hostKeyUnknown:
            return "Unknown host key — connect once in Terminal to accept it"
        case .portInUse:
            return "Local port already in use"
        case .remoteServiceUnavailable:
            return "Remote service unavailable"
        case .connectionTimeout:
            return "Connection timeout"
        case .exitedUnexpectedly(let code):
            return "Tunnel exited unexpectedly (exit code \(code))"
        }
    }

    /// Errors that won't fix themselves on retry — auto-reconnect should give up
    /// instead of looping forever (e.g. bad host, bad credentials, unknown host key).
    var isPermanent: Bool {
        switch self {
        case .hostNotFound, .authenticationFailed, .hostKeyUnknown:
            return true
        case .portInUse, .remoteServiceUnavailable, .connectionTimeout, .exitedUnexpectedly:
            return false
        }
    }

    /// Maps ssh stderr output and exit code to a user-facing error.
    static func fromSSHOutput(_ stderr: String, exitCode: Int32) -> TunnelError {
        let s = stderr.lowercased()
        if s.contains("could not resolve hostname") || s.contains("no address associated") {
            return .hostNotFound
        }
        // Host-key problems need manual action (accept the key or clear known_hosts), so
        // they are reported separately from credential failures.
        if s.contains("host key verification failed")
            || s.contains("no matching host key")
            || s.contains("remote host identification has changed") {
            return .hostKeyUnknown
        }
        if s.contains("permission denied")
            || s.contains("authentication failed")
            || s.contains("no supported authentication methods") {
            return .authenticationFailed
        }
        if s.contains("address already in use") {
            return .portInUse
        }
        if s.contains("connection timed out") || s.contains("operation timed out") {
            return .connectionTimeout
        }
        if s.contains("connection refused")
            || s.contains("channel_setup_fwd_listener")
            || (s.contains("forward") && s.contains("failed")) {
            return .remoteServiceUnavailable
        }
        return .exitedUnexpectedly(exitCode: exitCode)
    }
}
