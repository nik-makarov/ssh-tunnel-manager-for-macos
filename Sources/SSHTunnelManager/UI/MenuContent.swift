import AppKit
import SwiftUI

struct MenuContent: View {
    @EnvironmentObject private var manager: TunnelManager
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let visibleTunnels = manager.tunnels.filter(\.enabled)

        if visibleTunnels.isEmpty {
            Text("No tunnels configured")
        } else {
            ForEach(visibleTunnels) { tunnel in
                let status = manager.status(of: tunnel.id)
                Button {
                    manager.toggle(tunnel)
                } label: {
                    Label("\(tunnel.name) — \(status.label)", systemImage: status.symbolName)
                }
            }
        }

        Divider()

        Button("Start All") { manager.startAll() }
        Button("Stop All") { manager.stopAll() }

        Divider()

        Button("Settings…") {
            openWindow(id: "settings")
            NSApp.activate(ignoringOtherApps: true)
        }
        Button("Open Logs") {
            try? FileManager.default.createDirectory(
                at: manager.logger.directory, withIntermediateDirectories: true)
            NSWorkspace.shared.open(manager.logger.directory)
        }

        Divider()

        Button("Quit") {
            NSApp.terminate(nil)
        }
    }
}
