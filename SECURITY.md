# Security Policy

## Scope & Privacy Posture
Cozy Farm Android is an offline-first 2D farming game:
- **Zero Android permissions** (`uses-permission` count: `0`).
- **Zero network calls, analytics, or ad SDKs**.
- Save data is stored strictly on-device inside Godot's `user://` sandbox (`allowBackup=false`).

## Reporting a Vulnerability
If you discover a security or privacy issue (for example, in save-code `COZYFARM1` parsing, APK packaging, or the static `site/` pages):
1. Please report it privately via GitHub Security Advisories on this repository rather than opening a public issue with exploit details.
2. Include clear reproduction steps, affected version, and expected vs. actual behavior.
3. Do not include personal data, private keys, or unrelated credentials in reports.
