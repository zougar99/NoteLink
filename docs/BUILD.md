# Build

Flutter **3.50.1 stable** (Dart 3.14.0). 

```sh
C:\src\flutter\bin\flutter.bat pub get
dart run build_runner build --delete-conflicting-outputs
```

## Android

```sh
flutter build apk --release        # or: scripts/build_android.sh
```
Requires Android SDK + accepted licenses (`flutter doctor --android-licenses`).
Output: `build/app/outputs/flutter-apk/app-release.apk`. Package `com.note_link.app`.

## Windows

```sh
flutter build windows --release    # or: scripts/build_windows.ps1
```
Requires Visual Studio 2022/2026 Build Tools + Windows 10 SDK. Output:
`build/windows/x64/runner/Release`. Portable zip + packaging in `scripts/build_windows.ps1`.

**Symlink support is required** for builds with plugins. On Windows, enable
Developer Mode or run from an elevated terminal. 

## Icons + splash

`scripts/generate_icons.ps1` (flutter_launcher_icons + flutter_native_splash).
Source logo: `assets/logo.svg`. Splash: black background + app.

## CI

`.github/workflows/ci.yml`, `android.yml`, `windows.yml`, `release.yml`.
