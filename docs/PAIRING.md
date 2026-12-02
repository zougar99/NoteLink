# Pairing

Local pairing between a Windows host and Android clients. No cloud.

## Token

Random per-device pairing token generated locally; revocable. Notifications/secrets
not required. Tokens are stored locally. Never logged. 

## QR pairing

Payload scheme: `noteink://pair?token=XXXX`. Optional `host` + `port`. Generate on
host, scan on client. `PairingService.parseQrPayload` validates scheme `noteink`,
host `pair`, non-empty `token`.

## Discovery + manual IP

- mDNS / Bonjour `_notelink._tcp.local` (`MdnsDiscovery`).
- Manual IP fallback: enter host IP + port + token.

## Auth

WebSocket `?token=`, REST `Authorization: Bearer`. Unknown token -> `401`. 
Revocation removes the paired device. (Rate limiting on sensitive endpoints.)

Android needs `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`,
`CHANGE_WIFI_MULTICAST_STATE`, `POST_NOTIFICATIONS`, and cleartext traffic for LAN.
