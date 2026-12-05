import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/theme.dart';
import '../providers/settings_provider.dart';
import '../providers/update_provider.dart';
import '../services/app_lock_service.dart';
import '../services/reminder_service.dart';
import '../services/share_intent_service.dart';
import 'shell.dart';

/// Root navigator key so services can route without a BuildContext.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Root widget of NoteLink.
class NoteLinkApp extends ConsumerWidget {
  const NoteLinkApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppSettings settings = ref.watch(settingsProvider);
    final Color accent = AppTheme.accentByKey(settings.accentKey).color;
    return MaterialApp(
      title: 'NoteLink',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(accent),
      darkTheme: AppTheme.dark(accent),
      themeMode: settings.themeMode,
      navigatorKey: navigatorKey,
      home: const _ShareIntentBootstrap(child: AppShell()),
    );
  }
}

/// Starts the Android share-sheet listener once the provider scope exists.
class _ShareIntentBootstrap extends ConsumerStatefulWidget {
  const _ShareIntentBootstrap({required this.child});

  final Widget child;

  @override
  ConsumerState<_ShareIntentBootstrap> createState() => _ShareIntentBootstrapState();
}

class _ShareIntentBootstrapState extends ConsumerState<_ShareIntentBootstrap> {
  final AppLockService _lockService = AppLockService();
  final TextEditingController _pinController = TextEditingController();
  bool _locked = false;
  bool _checkingLock = true;
  String? _pinError;

  @override
  void initState() {
    super.initState();
    _checkPinLock();
    ref.read(shareIntentServiceProvider).start();
    // Keeps the reminder checker alive for the session.
    ref.read(reminderServiceProvider);
    // Check GitHub Releases for a newer version of NoteLink.
    Future<void>.microtask(() {
      ref
          .read(updateControllerProvider.notifier)
          .checkForUpdates(notifyIfAvailable: true);
    });
  }

  Future<void> _checkPinLock() async {
    final bool enabled = await _lockService.isPinEnabled();
    if (mounted) {
      setState(() {
        _locked = enabled;
        _checkingLock = false;
      });
    }
  }

  Future<void> _unlock() async {
    final bool ok = await _lockService.verifyPin(_pinController.text.trim());
    if (!mounted) return;
    if (ok) {
      setState(() {
        _locked = false;
        _pinError = null;
      });
    } else {
      setState(() => _pinError = 'Incorrect PIN');
    }
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingLock) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_locked) {
      return Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320.0),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.lock_rounded, size: 48.0),
                  const SizedBox(height: 16.0),
                  Text(
                    'NoteLink Locked',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16.0),
                  TextField(
                    controller: _pinController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    onSubmitted: (_) => _unlock(),
                    decoration: InputDecoration(
                      labelText: 'Enter PIN',
                      errorText: _pinError,
                    ),
                  ),
                  const SizedBox(height: 12.0),
                  FilledButton(
                    onPressed: _unlock,
                    child: const Text('Unlock'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return widget.child;
  }
}
