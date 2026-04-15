# Build iPhone App Equivalent to Synodown

You are Ralph Orchestrator. Build a production-ready iOS mobile app (iPhone-first) that replicates and improves the functionality of this project:
https://github.com/stargriv/synodown

## Goal
Create an iPhone app that allows me to:
1. Connect to a Synology NAS.
2. Trigger safe NAS shutdown.
3. Manage predefined Docker Compose projects (start all, stop all, start one, stop one, check status).
4. View real-time operation status and logs.
5. Use a secure, mobile-friendly UX with confirmations and safeguards.

The app must provide the same practical outcomes as Synodown's web interface + CLI, but optimized for iOS.

## Implementation Strategy
1. Read and analyze the Synodown repository and infer all required flows and commands.
2. Build a secure architecture suitable for mobile:
	 - Preferred: iOS app + lightweight backend API (or gateway) that stores/uses secrets server-side.
	 - Acceptable: direct NAS connection from app only if security controls are clearly implemented.
3. Produce complete code, setup, tests, and run instructions.

## Tech Choices
- iOS app: Swift + SwiftUI, iOS 17+ target.
- Networking: URLSession + async/await.
- Local secure storage: Keychain.
- State management: ObservableObject / Swift Concurrency.
- Backend (if used): choose a minimal, maintainable stack and justify choice.

If you choose a different stack, justify it and still meet all acceptance criteria.

## Required Features
### 1) NAS Connection & Configuration
- Config fields:
	- Host/IP
	- Port (default 5000)
	- HTTPS toggle
	- Username
	- Password
	- SSH fallback toggle
	- SSH port (default 22)
- Save non-sensitive preferences in app storage.
- Store credentials/tokens securely in Keychain.
- "Test Connection" action with clear success/failure output.

### 2) Shutdown Flow
- Prominent "Shutdown NAS" action.
- Mandatory confirmation modal with explicit warning.
- Use DSM Web API first.
- If enabled and API fails, fallback to SSH method.
- Show progress states: authenticating, sending command, verifying response, completed/failed.

### 3) Docker Project Management
- Support predefined projects similar to Synodown examples (iot, jellyfin, arr-project, watchtower) but allow editing list in settings.
- Actions:
	- Start all projects
	- Stop all projects
	- Start specific project
	- Stop specific project
	- Refresh project status
- Show project state badges and last operation result.

### 4) Real-Time Feedback
- Activity log screen with timestamped entries.
- Real-time status updates during long operations.
- Clear, user-friendly error messages (network/auth/API/permissions).

### 5) UX Requirements
- iPhone-optimized responsive layout.
- Simple dashboard with:
	- Connection status card
	- Shutdown section
	- Project controls section
	- Logs/status section
- Use destructive styling for shutdown and stop-all actions.
- Require confirmation for destructive operations.
- Accessibility: Dynamic Type support, VoiceOver labels, sufficient color contrast.

### 6) Security Requirements
- Never hardcode credentials.
- Never log plaintext passwords.
- Support certificate validation strategy and document how self-signed certs are handled.
- Add basic brute-force mitigation on backend (if backend is used).
- Document threat model and security tradeoffs.

## API/Command Behavior Mapping
Mirror Synodown behavior including:
- Shutdown via DSM API.
- SSH fallback shutdown path.
- Project operations equivalent to list/start/stop/status flows.

If exact endpoints or command details are ambiguous, inspect source and implement best-effort parity, then document assumptions.

## Non-Functional Requirements
- Robust error handling and retry strategy for transient failures.
- Structured logging.
- Clean architecture and modular code.
- Unit tests for core service logic.
- UI tests for critical user flows (shutdown confirmation and project actions).

## Deliverables
Provide all of the following:
1. Full source code for app (and backend if used).
2. README with local setup, configuration, and run instructions.
3. Environment/config examples.
4. Test suite and test run instructions.
5. Short architecture decision record (why this architecture was chosen).
6. Security notes and operational limitations.

## Definition of Done
The solution is done only when:
1. iOS app builds and runs on simulator and physical iPhone.
2. A user can configure NAS settings and validate connection.
3. A user can perform confirmed shutdown successfully.
4. A user can start/stop projects and view statuses.
5. Real-time feedback/logging is visible during operations.
6. Tests pass and README instructions are complete.

## Execution Instructions for Ralph
1. First output a concise implementation plan.
2. Then generate code incrementally with clear file structure.
3. After coding, run tests and fix failures.
4. Finally provide a quickstart checklist for deployment and iPhone testing.

Work autonomously and do not skip security and testing tasks.
