# Repairs Windows plugin wiring on machines that cannot create symlinks.
#
# Flutter needs symlink support to register plugins on Windows. Without
# Developer Mode it silently builds with no plugins, which shows up as
# MissingPluginException at runtime (path_provider, shared_preferences, audio,
# file picker, notifications).
#
# This script:
#   1. creates directory junctions in windows/flutter/ephemeral/.plugin_symlinks
#   2. rewrites windows/flutter/generated_plugins.cmake and
#      windows/flutter/generated_plugin_registrant.cc with the native plugins
#      that are actually present, using the known C++ registration names.
#
# Run it after `flutter pub get` / whenever you add a plugin, then build with:
#   $env:CMAKE_BUILD_PARALLEL_LEVEL='1'; $env:CXXFLAGS='/FS'
#   flutter build windows --no-pub
#
# The /FS + serialized build avoids C1041 (shared PDB) errors in plugins that
# compile many translation units in parallel.

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $projectRoot

$depsFile = Join-Path $projectRoot '.flutter-plugins-dependencies'
if (-not (Test-Path $depsFile)) {
    throw "Run 'flutter pub get' first: $depsFile is missing."
}

$deps = Get-Content $depsFile -Raw | ConvertFrom-Json
$windowsPlugins = @($deps.plugins.windows)
$linkRoot = Join-Path $projectRoot 'windows\flutter\ephemeral\.plugin_symlinks'
New-Item -ItemType Directory -Force -Path $linkRoot | Out-Null

foreach ($plugin in $windowsPlugins) {
    $target = Join-Path $linkRoot $plugin.name
    if (-not (Test-Path $target)) {
        cmd /c mklink /J "$target" "$($plugin.path)" | Out-Null
        Write-Host "linked $($plugin.name)"
    }
}

# Native plugins that need C++ registration (name -> registration function).
$registration = @{
    'audioplayers_windows' = 'AudioplayersWindowsPluginRegisterWithRegistrar'
    'file_selector_windows' = 'FileSelectorWindowsRegisterWithRegistrar'
    'record_windows'       = 'RecordWindowsPluginCApiRegisterWithRegistrar'
}
$headers = @{
    'audioplayers_windows' = 'audioplayers_windows/audioplayers_windows_plugin.h'
    'file_selector_windows' = 'file_selector_windows/file_selector_windows.h'
    'record_windows'       = 'record_windows/record_windows_plugin_c_api.h'
}

$native = @()
$ffi = @()
$ffiNames = @('flutter_local_notifications_windows', 'jni')
# Dart-only plugins (path_provider_windows, shared_preferences_windows, ...) have
# no windows/CMakeLists.txt and must not be linked; skip them entirely.
$nativeDirs = @($windowsPlugins | Where-Object { Test-Path (Join-Path $_.path 'windows\CMakeLists.txt') })
foreach ($plugin in $nativeDirs) {
    if ($registration.ContainsKey($plugin.name)) {
        $native += $plugin.name
    } elseif ($ffiNames -contains $plugin.name) {
        $ffi += $plugin.name
    } else {
        Write-Warning "Native plugin '$($plugin.name)' has no C++ registration mapping; add it to this script."
    }
}

$cmake = @"
#
# Generated file. Do not edit.
#

list(APPEND FLUTTER_PLUGIN_LIST
$(($native | ForEach-Object { "  $_" }) -join "`r`n")
)

list(APPEND FLUTTER_FFI_PLUGIN_LIST
$(($ffi | ForEach-Object { "  $_" }) -join "`r`n")
)

set(PLUGIN_BUNDLED_LIBRARIES)

foreach(plugin `${FLUTTER_PLUGIN_LIST})
  add_subdirectory(flutter/ephemeral/.plugin_symlinks/`${plugin}/windows plugins/`${plugin})
  target_link_libraries(`${BINARY_NAME} PRIVATE `${plugin}_plugin)
  list(APPEND PLUGIN_BUNDLED_LIBRARIES `$<TARGET_FILE:`${plugin}_plugin>)
  list(APPEND PLUGIN_BUNDLED_LIBRARIES `${`${plugin}_bundled_libraries})
endforeach(plugin)

foreach(ffi_plugin `${FLUTTER_FFI_PLUGIN_LIST})
  add_subdirectory(flutter/ephemeral/.plugin_symlinks/`${ffi_plugin}/windows plugins/`${ffi_plugin})
  list(APPEND PLUGIN_BUNDLED_LIBRARIES `${`${ffi_plugin}_bundled_libraries})
endforeach(ffi_plugin)
"@
Set-Content -Path (Join-Path $projectRoot 'windows\flutter\generated_plugins.cmake') -Value $cmake -Encoding UTF8

$includes = ($native | ForEach-Object { "#include <$($headers[$_])>" }) -join "`r`n"
$calls = ($native | ForEach-Object {
    "  $($registration[$_])(
      registry->GetRegistrarForPlugin(`"$($_)_plugin`"));"
}) -join "`r`n"

$registrant = @"
//
//  Generated file. Do not edit.
//

// clang-format off

#include "generated_plugin_registrant.h"

$includes

void RegisterPlugins(flutter::PluginRegistry* registry) {
$calls
}
"@
Set-Content -Path (Join-Path $projectRoot 'windows\flutter\generated_plugin_registrant.cc') -Value $registrant -Encoding UTF8

Write-Host "Native plugins: $($native -join ', ')"
Write-Host "FFI plugins:    $($ffi -join ', ')"
Write-Host 'Windows plugin wiring repaired. Build with CMAKE_BUILD_PARALLEL_LEVEL=1 and CXXFLAGS=/FS.'
