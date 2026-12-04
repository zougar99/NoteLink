# Security

NoteLink is a local-first application: no cloud, no account, no telemetry. This
page states exactly what is protected today and what is not, so nothing is
overstated.

## What is implemented

- **Pairing token required** for every endpoint: REST, WebSocket and media
  (`Authorization: Bearer <token>` or `?token=`). Missing/wrong tokens get
  `401`; a successful auth resets the failure counter.
- **Brute-force lockout**: after 40 failed authentications within one minute the
  host answers `429 Too Many Requests` (with `Retry-After`) until the window
  resets.
- **Constant-time token comparison** in the host authorization callback.
- **Token regeneration**: the Connected Devices screen can generate a new token,
  which restarts the host and drops every connected device.
- **Payload limits**:
  - WebSocket frames over 256 K characters are dropped.
  - Note ids must be non-empty and ≤ 64 chars; titles ≤ 500; content ≤ 2 M chars.
  - Media uploads over 512 MB are rejected with `413`.
- **Input handling**: malformed JSON is rejected and logged; media ids are
  resolved through the database (no path concatenation from client input);
  filenames used for temp files are sanitised.
- **Local network only**: the host binds `0.0.0.0` on your LAN; nothing is sent
  to the internet. Windows Firewall prompts on first run.

## What is NOT implemented (do not assume otherwise)

- **No transport encryption (no TLS/HTTPS).** Token and data travel in plain text
  on the local network. Do not use on untrusted/shared Wi-Fi.
- **Token storage** is the app's local preferences file (protected by the OS user
  profile ACL). It is not stored in a hardware-backed keystore.
- **No per-device pairing approval dialog**: knowing the token is the approval.
  Revoke by regenerating the token.
- **No per-device tokens** (one shared token for all clients).
- **Uploads are chunked** (256 KB) into a temp file and imported on finish; the
  whole file is not held in memory. The 512 MB cap still applies.
- APK is **debug-signed**; Play Store signing is not configured.

## Threat model

Protects against: other devices on the LAN without the token, accidental exposure
of the API, malformed/oversized payloads, brute-force token guessing.

Does not protect against: an attacker who can read the token from this machine,
traffic sniffing on the LAN, a compromised OS account.
