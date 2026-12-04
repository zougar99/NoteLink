# Build

Flutter **3.50.1 stable** (Dart 3.14.0).

```sh
C:\src\flutter\bin\flutter.bat pub get
dart run build_runner build
```

## Android

```sh
flutter build apk --release        # or: scripts/build_android.sh
```
Requires Android SDK + accepted licenses (`flutter doctor --android-licenses`).
Output: `build/app/outputs/flutter-apk/app-release.apk`. Package `com.note_link.app`.

## Windows

Requires Visual Studio 2022/2026 Build Tools + Windows 10/11 SDK.

```powershell
# Once after `flutter pub get`, and again whenever a native plugin is added:
powershell -ExecutionPolicy Bypass -File scripts/repair_windows_plugins.ps1

# Build (serialized compile + /FS avoids plugin PDB clashes)
$env:CMAKE_BUILD_PARALLEL_LEVEL = '1'
$env:CXXFLAGS = '/FS'
flutter build windows --debug      # or --release
```

Output: `build/windows/x64/runner/{Debug,Release}`. Packaging lives in
`scripts/build_windows.ps1`.

### Why the repair step exists

Flutter registers Windows plugins through symlinks in
`windows/flutter/ephemeral/.plugin_symlinks`, and regenerates
`windows/flutter/generated_plugins.cmake` + `generated_plugin_registrant.cc`.
Without Developer Mode (or an elevated terminal) symlink creation fails, Flutter
silently emits an **empty** registrant, and the app then throws
`MissingPluginException` at runtime (`path_provider`, `shared_preferences`,
`file_selector`, `record`, `audioplayers`).

`scripts/repair_windows_plugins.ps1`:

1. creates directory junctions for every Windows plugin,
2. rewrites the CMake plugin list and the C++ registrant using the known
   registration functions.

Re-run it after `flutter pub get` or after adding/removing a plugin. If a new
native plugin is added, add its registration function to the script.

### NuGet

`audioplayers_windows` and `record_windows` download NuGet packages (WIL). A
corrupt user-level `%APPDATA%\NuGet\NuGet.Config` breaks the build with
“Failed to install nuget package”. The file must be valid XML:

```xml
<?xml version="1.0" encoding="utf-8"?>
<configuration>
  <packageSources>
    <clear />
    <add key="nuget.org" value="https://api.nuget.org/v3/index.json" protocolVersion="3" />
  </packageSources>
</configuration>
```

## Icons + splash

`scripts/generate_icons.ps1` (flutter_launcher_icons + flutter_native_splash).
Source logo: `assets/logo.svg`. Splash: black background + app.

## CI

`.github/workflows/ci.yml`, `android.yml`, `windows.yml`, `release.yml`.
