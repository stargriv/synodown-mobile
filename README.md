# SynoDown Mobile

SynoDown Mobile is an iPhone-first SwiftUI client for safely controlling a Synology NAS. It mirrors the practical Synodown flows from the upstream web app and CLI: DSM connection testing, confirmed shutdown, Docker Compose project control, and timestamped activity logging.

## Architecture

- **iOS app**: SwiftUI, async/await, Keychain-backed secrets, editable project presets, real-time progress updates.
- **Shared core**: `SynoCore`, a Swift package that implements DSM authentication, shutdown, Docker project listing, start, stop, progress reporting, and transient retry handling for safe DSM reads.
- **Optional SSH gateway**: a tiny FastAPI service used only when DSM API shutdown fails and SSH fallback is enabled.

See `Docs/ADR-001-architecture.md` and `Docs/security.md` for the rationale and tradeoffs.

## Repository layout

| Path | Purpose |
| --- | --- |
| `Sources/SynoCore` | Reusable DSM client logic and domain models |
| `Tests/SynoCoreTests` | Swift package tests for DSM flow parity |
| `SynoDownApp` | SwiftUI iPhone app |
| `SynoDownAppUITests` | Critical UI flow tests |
| `backend` | Optional SSH fallback gateway |
| `Config/synodown-config.example.json` | Example non-sensitive app configuration |

## Quickstart

1. Install full Xcode 16+ and XcodeGen if they are not already available.
   If `xcodebuild` still points at Command Line Tools, switch the active developer directory to the full Xcode app first:
   ```bash
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   ```
2. Generate the project:
   ```bash
   xcodegen generate
   ```
3. Open `SynoDown.xcodeproj` in Xcode.
4. Select the `SynoDown` scheme and an iPhone simulator or device.
5. Build and run.
6. Enter your NAS host, DSM username, and password in **Settings**, then tap **Save Settings**.
7. Tap **Test Connection** on the dashboard.

## iPhone app behavior mapping

### DSM connection test

- Logs in with `SYNO.API.Auth`.
- Confirms the DSM session can be established.
- Logs out immediately after the check.
- Retries transient network failures and 408/429/5xx responses on safe GET requests with exponential backoff.

### Shutdown flow

1. Authenticates with DSM.
2. Tries the same shutdown candidates as the upstream project:
   - `SYNO.Core.System.shutdown`
   - `SYNO.Core.System.Utilization.shutdown`
   - `SYNO.DSM.System.shutdown`
3. If all API attempts fail and SSH fallback is enabled, calls the optional gateway.
4. Streams progress messages into the app log.

### Docker project management

- Lists projects with `SYNO.Docker.Project.list`.
- Starts a project with `start_stream` using the quoted project ID format discovered upstream, then falls back to `start`.
- Stops a project with quoted-ID `stop`, then falls back to plain `stop`.
- Shows preferred projects even when DSM omits them.

### Container Manager control

- Stops Container Manager with `SYNO.Core.Package.Control.stop` (`version=1`) and package id `ContainerManager`.
- Uses a compatibility fallback id `Docker` for older package naming.

## Optional SSH gateway setup

1. Create a virtual environment:
   ```bash
   python3 -m venv .venv
   source .venv/bin/activate
   pip install -r backend/requirements.txt
   ```
2. Copy the sample environment:
   ```bash
   cp backend/.env.example backend/.env
   ```
3. Set a strong `SYNODOWN_GATEWAY_API_KEY`. The gateway refuses shutdown requests until this is configured.
4. Make sure the gateway host already trusts the NAS SSH host key, or set `SYNODOWN_GATEWAY_KNOWN_HOSTS` to a dedicated `known_hosts` file.
5. Run the service:
   ```bash
   uvicorn backend.app:app --host 0.0.0.0 --port 8081
   ```
6. In the app's **SSH fallback** section, enable fallback, enter the gateway URL, and save the API key.

## Validation commands

### Swift core

```bash
swift test
```

### SSH gateway

```bash
PYTHONPATH=. pytest backend/tests -q
```

### UI tests

Run from Xcode or with full Xcode installed:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
xcodebuild test \
  -project SynoDown.xcodeproj \
  -scheme SynoDown \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

## Accessibility and UX highlights

- iPhone-focused dashboard with connection, shutdown, project, and log sections.
- Destructive actions use confirmation dialogs and destructive button styling.
- SwiftUI system colors and typography preserve Dynamic Type and VoiceOver-friendly semantics.
- The dashboard avoids firing a failing refresh on first launch before credentials exist, and connection tests now show an explicit failed state.

## Deployment checklist

1. Install full Xcode and generate the project.
2. Replace the placeholder bundle identifier and development team in `project.yml`.
3. Configure a trusted NAS certificate or accept TOFU only on a trusted local network.
4. Deploy the SSH gateway only if you need SSH fallback.
5. Test on a simulator, then on a physical iPhone against a non-production NAS before wider use.
