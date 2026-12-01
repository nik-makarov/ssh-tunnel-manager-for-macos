# SSH Tunnel Manager for macOS

Manage SSH port forwards from the menu bar using the system SSH client, your
keys and `~/.ssh/config`.

## Install with Homebrew

The formula builds the app on your Mac. You need Apple Silicon, macOS 13+ and
Swift 6+ from Xcode or Command Line Tools. These commands install and launch the
app after the first release.

```sh
brew install nik-makarov/tap/ssh-tunnel-manager
open "$(brew --prefix ssh-tunnel-manager)/SSH Tunnel Manager for macOS.app"
```

Use `brew upgrade ssh-tunnel-manager` to update.

## Build from a checkout

```sh
make run      # Build and open the app
make test     # Run unit tests
make package  # Write the executable, app ZIP and SHA-256 checksums to dist/
```

To install, move `dist/SSH Tunnel Manager for macOS.app` to `/Applications`.

## Forward a port

1. Connect to your SSH host once in Terminal to verify its host key. The app uses key-based authentication in batch mode.
2. Open **Settings…** and click **+**. Name the tunnel, then set **SSH Host** to your SSH alias or `user@hostname`.
3. For a web service on the SSH server’s port 8080, keep the defaults of `127.0.0.1` and `8080` on both sides. Click **Save**, then **Start**.
4. Open `http://127.0.0.1:8080` on your Mac. Click the tunnel in the menu bar to stop it.

**Auto Start** starts a tunnel when the app opens. **Auto Reconnect** retries
dropped connections. Use **Remote Command** to run a command on the server
while the tunnel is open.

## Configuration and logs

Settings, including SSH options and remote commands, are saved as plain text in
`~/Library/Application Support/SSHTunnelManager/tunnels.json`. Keep credentials out of these fields.
**Open Logs** shows tunnel events, local ports, error categories and exit codes.
Older entries in `.log` and `.log.1` files may contain full SSH commands and raw SSH error output.

## Releases

Pushing a `vX.Y.Z` tag runs the tests, publishes a source archive to GitHub Releases
and updates the formula in `nik-makarov/homebrew-tap`. Set the Actions secret
`HOMEBREW_TAP_TOKEN` in this repository with write access to the tap’s contents.
