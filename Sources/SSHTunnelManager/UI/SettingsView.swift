import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var manager: TunnelManager
    @State private var selectedID: String?

    var body: some View {
        HSplitView {
            sidebar
                .frame(minWidth: 200, maxWidth: 280)
            detail
                .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 680, minHeight: 460)
        .onAppear {
            if selectedID == nil { selectedID = manager.tunnels.first?.id }
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $selectedID) {
                ForEach(manager.tunnels) { tunnel in
                    HStack {
                        StatusIcon(status: manager.status(of: tunnel.id))
                        Text(tunnel.name)
                        Spacer()
                    }
                    .tag(tunnel.id)
                }
            }
            .listStyle(.sidebar)

            Divider()
            HStack(spacing: 8) {
                Button {
                    let tunnel = TunnelConfig.makeNew()
                    manager.add(tunnel)
                    selectedID = tunnel.id
                } label: {
                    Image(systemName: "plus")
                }
                Button {
                    if let id = selectedID {
                        manager.delete(id: id)
                        selectedID = manager.tunnels.first?.id
                    }
                } label: {
                    Image(systemName: "minus")
                }
                .disabled(selectedID == nil)
                Spacer()
            }
            .buttonStyle(.borderless)
            .padding(8)

            Divider()
            LaunchAtLoginToggle()
                .padding(8)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let id = selectedID, let tunnel = manager.tunnels.first(where: { $0.id == id }) {
            TunnelFormView(tunnel: tunnel)
                .id(tunnel.id)
        } else {
            VStack {
                Text("Select a tunnel or add a new one")
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct LaunchAtLoginToggle: View {
    @State private var enabled = LoginItemManager.isEnabled
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Launch app at login", isOn: $enabled)
                .onChange(of: enabled) { newValue in
                    do {
                        try LoginItemManager.setEnabled(newValue)
                        errorMessage = nil
                    } catch {
                        errorMessage = error.localizedDescription
                        enabled = LoginItemManager.isEnabled
                    }
                }
            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
    }
}

private struct TunnelFormView: View {
    @EnvironmentObject private var manager: TunnelManager
    @Environment(\.dismiss) private var dismiss

    @State private var original: TunnelConfig
    @State private var draft: TunnelConfig
    @State private var localPortText: String
    @State private var remotePortText: String
    @State private var extraOptionsText: String
    @State private var validationError: String?
    @State private var testInProgress = false
    @State private var testResult: String?

    init(tunnel: TunnelConfig) {
        _original = State(initialValue: tunnel)
        _draft = State(initialValue: tunnel)
        _localPortText = State(initialValue: String(tunnel.localPort))
        _remotePortText = State(initialValue: String(tunnel.remotePort))
        _extraOptionsText = State(initialValue: tunnel.extraSshOptions.joined(separator: " "))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            Form {
                TextField("Name", text: $draft.name)
                TextField("SSH Host", text: $draft.sshHost)
                    .help("Host alias from ~/.ssh/config or user@hostname")
                TextField("Local Host", text: $draft.localHost)
                TextField("Local Port", text: $localPortText)
                TextField("Remote Host", text: $draft.remoteHost)
                TextField("Remote Port", text: $remotePortText)
                TextField("Extra SSH Options", text: $extraOptionsText)
                    .help("Space-separated, e.g. -o ServerAliveInterval=30")
                TextField("Remote Command", text: $draft.remoteCommand)
                    .help(
                        "Optional. Runs on the remote host for the tunnel's lifetime, "
                            + "e.g. kubectl port-forward service/example 3000:80. "
                            + "Forced PTY (-tt) makes it die when the tunnel stops.")
                Toggle("Enabled", isOn: $draft.enabled)
                Toggle("Auto Start", isOn: $draft.autoStart)
                Toggle("Auto Reconnect", isOn: $draft.autoReconnect)
            }
            .padding()

            if let validationError {
                Text(validationError)
                    .foregroundColor(.red)
                    .padding(.horizontal)
            }
            if let testResult {
                Text(testResult)
                    .foregroundColor(testResult == "Connection OK" ? .green : .red)
                    .padding(.horizontal)
            }

            Spacer()
            Divider()
            footer
        }
    }

    private var header: some View {
        HStack {
            let status = manager.status(of: original.id)
            StatusIcon(status: status)
            Text(status.label)
            Spacer()
            Button(status.isActive ? "Stop" : "Start") {
                manager.toggle(original)
            }
            Button("View Log") {
                let url = manager.logger.logFileURL(for: original.id)
                if !FileManager.default.fileExists(atPath: url.path) {
                    manager.logger.log(tunnelID: original.id, "Log created")
                }
                NSWorkspace.shared.open(url)
            }
        }
        .padding(10)
    }

    private var footer: some View {
        HStack {
            Button("Test Connection") {
                testInProgress = true
                testResult = nil
                let host = draft.sshHost
                Task {
                    let error = await TunnelManager.testConnection(host: host)
                    testResult = error ?? "Connection OK"
                    testInProgress = false
                }
            }
            .disabled(testInProgress || draft.sshHost.isEmpty)
            if testInProgress {
                ProgressView()
                    .controlSize(.small)
            }
            Spacer()
            Button("Revert") {
                draft = original
                localPortText = String(original.localPort)
                remotePortText = String(original.remotePort)
                extraOptionsText = original.extraSshOptions.joined(separator: " ")
                validationError = nil
            }
            .disabled(!hasChanges)
            Button("Close") { dismiss() }
            Button("Save") { save() }
                .keyboardShortcut(.defaultAction)
                .disabled(!hasChanges)
        }
        .padding(10)
    }

    private var hasChanges: Bool {
        assembled() != original
    }

    private func assembled() -> TunnelConfig? {
        guard let localPort = Int(localPortText), (1...65535).contains(localPort),
            let remotePort = Int(remotePortText), (1...65535).contains(remotePort)
        else { return nil }
        var config = draft
        config.localPort = localPort
        config.remotePort = remotePort
        config.extraSshOptions = extraOptionsText.split(separator: " ").map(String.init)
        return config.trimmed()
    }

    private func save() {
        guard let config = assembled() else {
            validationError = "Ports must be numbers between 1 and 65535"
            return
        }
        guard !config.name.isEmpty, !config.sshHost.isEmpty else {
            validationError = "Name and SSH Host are required"
            return
        }
        for host in [config.sshHost, config.localHost, config.remoteHost]
        where host.contains(where: \.isWhitespace) {
            validationError = "Host fields must not contain spaces"
            return
        }
        validationError = nil
        manager.update(config)
        // Keep the window open; reset the baseline so "Save" disables until further edits.
        original = config
        draft = config
    }
}
