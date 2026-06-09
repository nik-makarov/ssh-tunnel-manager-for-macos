import SwiftUI

struct StatusIcon: View {
    let status: TunnelStatus

    var body: some View {
        Image(systemName: status.symbolName)
            .foregroundColor(color)
    }

    private var color: Color {
        switch status {
        case .running: return .green
        case .starting, .reconnecting: return .orange
        case .stopped: return .secondary
        case .error: return .yellow
        }
    }
}
