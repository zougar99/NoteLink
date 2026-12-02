#!/usr/bin/env pwsh
# Build a release Windows bundle and a portable zip for NoteLink.
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter build windows --release
$bundle = "build/windows/x64/runner/Release"
$out = "dist/NoteLink-windows"
Remove-Item -Recurse -Force $out -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $out | Out-Null
Copy-Item -Recurse "$bundle/*" $out
Compress-Archive -Path $out -DestinationPath "dist/NoteLink-windows-portable.zip" -Force
Write-Host "Portable zip: dist/NoteLink-windows-portable.zip"
