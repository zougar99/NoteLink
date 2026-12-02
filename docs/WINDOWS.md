# Windows

Windows desktop app `NoteLink.exe`. 

- Window created in `windows/runner/main.cpp`; system notifications via
  flutter_local_notifications (WinRT toasts). 
- Windows sync host binds `0.0.0.0:8080`; allow through Windows Defender Firewall.
- No internet required.

## Minimize-to-tray (if practical)

The current scaffold sets `window.SetQuitOnClose(true)`. Minimize-to-tray is **not
wired** because it requires a native tray plugin (e.g. `window_manager` +
`system_tray` / `tray_manager`) which is not a current dependency. To enable on a
machine that has those plugins:

1. Add `window_manager`, `system_tray`, and `tray_manager` to `dev`/`dependencies`.
2. `window.SetQuitOnClose(false)` in `windows/runner/main.cpp`.
3. Register a tray icon with "Open" / "Quit"; on close, hide instead of quit;
   hide on minimize; keep sync server running in background.
4. Keep native notifications independent of tray visibility.

System notifications work regardless of tray. 
