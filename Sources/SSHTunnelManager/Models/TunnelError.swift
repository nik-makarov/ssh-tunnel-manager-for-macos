import Foundation

enum TunnelError: Error, Equatable {
    case hostNotFound
    case authenticationFailed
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

    /// Maps ssh stderr output and exit code to a user-facing error.
    static func fromSSHOutput(_ stderr: String, exitCode: Int32) -> TunnelError {
        let s = stderr.lowercased()
        if s.contains("could not resolve hostname") || s.contains("no address associated") {
            return .hostNotFound
        }
        if s.contains("permission denied")
            || s.contains("authentication failed")
            || s.contains("host key verification failed")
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
