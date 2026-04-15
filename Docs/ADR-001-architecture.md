# ADR-001: Direct DSM control with optional SSH gateway

## Status

Accepted

## Context

Synodown's upstream behavior is centered on Synology DSM Web API authentication, shutdown via several DSM API candidates, and Docker project management through `SYNO.Docker.Project`. On iPhone, DSM HTTPS calls are straightforward, but native password-based SSH fallback is not a good fit for a first-party iOS app without taking on extra binary dependencies and a larger attack surface.

## Decision

The app uses a shared Swift core module plus a SwiftUI iOS shell.

1. The app talks directly to DSM for connection testing, shutdown, and Docker project management.
2. NAS credentials are stored locally in Keychain and non-sensitive preferences in `UserDefaults`.
3. Optional SSH fallback is implemented through a minimal FastAPI gateway. The phone only contacts this service if DSM shutdown fails and the user explicitly enables fallback.
4. The gateway protects its single endpoint with an API key, a sliding-window rate limiter, and strict SSH host key verification.

## Consequences

### Positive

- Mirrors the upstream Synodown DSM behavior closely.
- Keeps the core NAS logic testable with Swift Package Manager.
- Avoids shipping a fragile SSH stack inside the mobile app.
- Supports self-signed NAS certificates through a trust-on-first-use mode.

### Negative

- SSH fallback requires deploying a tiny companion service.
- The gateway host must trust the NAS SSH host key ahead of time.
- TOFU certificate trust is less strict than a pinned or publicly trusted certificate chain.
