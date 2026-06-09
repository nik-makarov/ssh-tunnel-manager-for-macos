enum TunnelStatus: Equatable {
    case stopped
    case starting
    case running
    case reconnecting
    case error(TunnelError)

    var emoji: String {
        switch self {
        case .stopped: return "🔌"
        case .starting: return "⏳"
        case .reconnecting: return "🔄"
        case .running: return "🔗"
        case .error: return "⚠️"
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
