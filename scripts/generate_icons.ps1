#!/usr/bin/env pwsh
# Generate app icons from assets/logo.svg.
# Requires `flutter_launcher_icons` and `flutter_native_splash` in dev_dependencies.
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")
flutter pub run flutter_launcher_icons
flutter pub run flutter_native_splash:create
