import AppKit
import SwiftUI

@main
struct SSHTunnelManagerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var manager = TunnelManager.shared

    var body: some Scene {
        MenuBarExtra {
            MenuContent()
                .environmentObject(manager)
        } label: {
            Image(systemName: manager.menuBarSymbol)
        }

        Window("SSH Tunnel Manager", id: "settings") {
            SettingsView()
                .environmentObject(manager)
        }
        .windowResizability(.contentSize)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Menubar-only app: no Dock icon. LSUIElement covers the bundled app;
        // this also hides the icon when running unbundled via `swift run`.
        NSApp.setActivationPolicy(.accessory)
        TunnelManager.shared.autoStartTunnels()
    }

    func applicationWillTerminate(_ notification: Notification) {
        TunnelManager.shared.terminateAllForQuit()
    }
}
