# Install

## Android

1. Download `NoteLink-android.apk` (release) or build: `flutter build apk --release`.
2. Transfer APK to device. Enable "Install unknown apps" for the source. Install.
3. Grant notification permission. Connect to the same Wi-Fi as the Windows host.
   Pair via QR / token or manual IP. Port `8080` must not be blocked by firewall.

## Windows (portable)

1. Download `NoteLink-windows-portable.zip` or build `flutter build windows --release`.
2. Unzip. Run `NoteLink.exe`. No installer needed. Data is stored in the app support
   directory; nothing is sent to the internet.

## Windows (installer)

CI packages a portable bundle; an installer can be produced with Inno Setup / MSIX
wrapping `build/windows/x64/runner/Release`. The app name is `NoteLink`,
binary `NoteLink.exe`. 

## Windows sync host + firewall

Windows host listens on `0.0.0.0:8080`. Allow `NoteLink.exe` through Windows
Defender Firewall on private networks. No internet access is required.

## Build from source

See [BUILD.md](BUILD.md). Flutter 3.50.1 stable. Enable Windows Developer Mode /
run elevated for symlinks.
