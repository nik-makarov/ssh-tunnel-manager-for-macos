enum TunnelStatus: Equatable {
    case stopped
    case starting
    case running
    case reconnecting
    case error(TunnelError)

    var symbolName: String {
        switch self {
        case .stopped: return "stop.circle.fill"
        case .starting: return "hourglass"
        case .reconnecting: return "arrow.triangle.2.circlepath"
        case .running: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        }
    }

    var label: String {
        switch self {
        case .stopped: return "Stopped"
        case .starting: return "Starting"
        case .running: return "Running"
        case .reconnecting: return "Reconnecting"
        case .error(let err): return err.message
        }
    }

    var isActive: Bool {
        switch self {
        case .starting, .running, .reconnecting: return true
        case .stopped, .error: return false
        }
    }
}
