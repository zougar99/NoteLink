# Install

## Android

The build produces an ARM64 release APK (most phones):

- `dist\NoteLink-android.apk` — release, ~21 MB, debug-signed (install manually)
- `build\app\outputs\flutter-apk\app-release.apk` — same build output

1. Transfer the APK to the phone (USB, cloud drive, or `adb install`).
2. Allow "Install unknown apps" for the file manager you use, then install.
3. Grant notification and microphone permissions when prompted.
4. Put the phone on the same Wi-Fi as the Windows PC.

## Windows (portable)

1. Build with `flutter build windows --release` (see [BUILD.md](BUILD.md)) or use
   the packaged output from `scripts/build_windows.ps1`.
2. Run `NoteLink.exe`. No installer is required. Data lives in the app support
   directory; nothing is sent to the internet.

## Windows (installer)

An installer can be produced with Inno Setup / MSIX wrapping
`build/windows/x64/runner/Release`. The app name is `NoteLink`, binary
`NoteLink.exe`.

## Connect Windows and Android

1. Launch NoteLink on Windows. The sync host starts automatically and listens on
   **`0.0.0.0:8080`**, or the next free port (8081, 8082, 8083, 8090) when another
   program already uses 8080 — the chosen port is shown next to every address.
   Allow `NoteLink.exe` through Windows Defender Firewall on **private** networks.
2. Open **Connected Devices** in NoteLink on Windows:
   - copy the **pairing token**,
   - note the address shown, e.g. `192.168.1.23:8080` or `192.168.1.23:8081`.
3. On Android open **Connected Devices**, enter that address (`IP` or `IP:port`) and
   the token, press **Connect**.
4. Notes and media are pulled from Windows and pending items are pushed from
   Android. While connected, edits on either side sync automatically; use
   **Pull changes** / **Push pending** / **Sync media** for a manual resync.

Notes:

- No internet or cloud is used; the phone and PC must be routable to each other
  (same router, or an access point bridged to it).
- AP isolation / guest networks block the connection. Manual IP is the supported
  pairing path in this version (mDNS discovery and QR pairing are planned).
- The Windows host token is stored locally and can be copied again any time from
  the Connected Devices screen.

## Build from source

See [BUILD.md](BUILD.md). Flutter 3.50.1 stable.
