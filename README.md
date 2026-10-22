# SSH Tunnel Manager for macOS

Menu bar app for managing SSH local port forwarding tunnels without a terminal.
Uses the system `/usr/bin/ssh`, so authentication goes through your existing
`~/.ssh/config`, ssh-agent and keys — the app never stores secrets.

## Features

- Start/stop tunnels from the menu bar with live status icons (SF Symbols: checkmark = running, hourglass = starting, circling arrows = reconnecting, stop circle = stopped, warning triangle = error)
- Local port forwarding (`ssh -N -L`), Start All / Stop All
- Auto-start tunnels on app launch, auto-reconnect with exponential backoff
- Settings window: add/edit/delete tunnels, test connection, launch at login
- Per-tunnel logs in `~/Library/Application Support/SSHTunnelManager/logs/`
- Config stored as JSON in `~/Library/Application Support/SSHTunnelManager/tunnels.json`

## Requirements

- macOS 13+
- Apple Silicon (arm64)
- Swift 6.0+ from Xcode or Xcode Command Line Tools (required only for building)

## Build & Run

```bash
make test     # unit tests
make bundle   # Apple Silicon .app in dist/, ad-hoc signed
make package  # executable, .app ZIP and SHA-256 checksums in dist/
make run      # build and launch
```

Note: ssh runs in batch mode, so hosts must authenticate via keys/ssh-agent
(no password prompts).

## Build artifacts

`make package` writes the Apple Silicon executable, app bundle ZIP and
SHA-256 checksums to `dist/`.
