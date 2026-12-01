# SSH Tunnel Manager

Manage SSH port forwards from the menu bar using the system SSH client, your
keys and `~/.ssh/config`.

## Install with Homebrew

Homebrew builds the app from source and installs it in `/Applications`. You
need Apple Silicon, macOS 13+ and Swift 6+ from Xcode or Command Line Tools.

```sh
brew install --cask nik-makarov/tap/ssh-tunnel-manager
open -a "SSH Tunnel Manager"
```

Use `brew upgrade --cask ssh-tunnel-manager` to update. If you installed the
previous formula, run `brew update` and then the install command above. Your
tunnel settings stay in Application Support.

## Build from a checkout

```sh
make run      # Build and open the app
make test     # Run unit tests
make package  # Write the executable, app ZIP and SHA-256 checksums to dist/
```

To install, move `dist/SSH Tunnel Manager.app` to `/Applications`.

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

CI tests and builds each new commit on the first-parent history of `main`,
including documentation changes. Each passing commit gets a GitHub release
with a source archive and a SHA-256 checksum in the Homebrew cask.
Pull requests run the same checks.

The commit that sets `VERSION` gets that version. Each subsequent mainline
commit increments the patch number by one. To start a new series, set
`VERSION` to a version above the latest release. Rerunning a job reuses the
commit's version and can finish an interrupted tap update.

The release job uses the `HOMEBREW_TAP_TOKEN` Actions secret in this repository
to update `Casks/ssh-tunnel-manager.rb` in `nik-makarov/homebrew-tap`.
