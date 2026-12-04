import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/theme.dart';
import '../providers/settings_provider.dart';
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
  @override
  void initState() {
    super.initState();
    ref.read(shareIntentServiceProvider).start();
    // Keeps the reminder checker alive for the session.
    ref.read(reminderServiceProvider);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
