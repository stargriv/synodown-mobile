# Security notes

## Credential handling

- DSM passwords and gateway API keys are stored in iOS Keychain with `AfterFirstUnlockThisDeviceOnly`.
- Non-sensitive connection preferences are stored in `UserDefaults`.
- The app never writes plaintext passwords into the activity log.

## Threat model

- **Protected assets**: DSM credentials, gateway API keys, NAS availability, Docker project state, and the trusted certificate fingerprints stored on-device.
- **Primary attackers**: someone on the same network attempting TLS interception, someone with access to the gateway endpoint attempting brute-force or replayed shutdown requests, and anyone with temporary access to the phone while it is unlocked.
- **Trust boundaries**: the iPhone trusts DSM over HTTPS, optionally trusts a first-seen self-signed certificate in TOFU mode, and only sends SSH credentials to the gateway after DSM shutdown fails and fallback is enabled.
- **Main mitigations**: Keychain-backed secrets, no plaintext password logging, default system certificate validation, TOFU certificate pinning for self-signed deployments, API-key protection on the gateway, sliding-window rate limiting, and strict SSH host key verification.
- **Residual risks**: TOFU cannot detect a malicious first connection, an unlocked device can still exercise saved credentials, and the optional gateway adds a network-exposed component that must be deployed behind HTTPS and restricted to trusted clients.

## Certificate validation

- **System trust** uses normal platform certificate validation and is the safest option.
- **Trust on first use** stores the first observed server certificate fingerprint for the NAS host. Later changes are rejected.
- TOFU is useful for self-signed DSM certificates on private networks, but the very first connection still requires trusting the local network path.

## SSH fallback gateway

- Protect the gateway with a long random API key over HTTPS.
- The gateway refuses shutdown requests until `SYNODOWN_GATEWAY_API_KEY` is explicitly configured.
- The included gateway applies a sliding-window rate limiter to slow brute-force attempts.
- The gateway rejects unknown SSH host keys. Preload the NAS host key in the service account's `known_hosts`, or point `SYNODOWN_GATEWAY_KNOWN_HOSTS` at a curated host key file.
- Restrict network access to trusted devices or a VPN where possible.
- The gateway uses password-based SSH only for the explicit shutdown action.

## Operational limitations

- The repository does not include mobile MDM policies, jailbreak detection, or remote wipe.
- UI tests are included, but they require full Xcode and an iOS simulator to execute.
- SSH fallback depends on the gateway being reachable when DSM API shutdown fails.
