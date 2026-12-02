import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/database/app_database.dart';
import 'features/notes/notes_list_screen.dart';
import 'providers/app_providers.dart';
import 'services/local_notification_service.dart';
import 'theme/app_theme.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final SharedPreferences sharedPreferences = await SharedPreferences.getInstance();
  final AppDatabase appDatabase = AppDatabase();

  try {
    await LocalNotificationService.instance.initialize();
  } catch (_) {
    // Notifications are optional; keep app functional if unsupported.
  }

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(appDatabase),
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const NoteLinkApp(),
    ),
  );
}

/// Root application widget for NoteLink.
class NoteLinkApp extends ConsumerWidget {
  const NoteLinkApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'NoteLink',
      debugShowCheckedModeBanner: false,
      theme: NoteLinkTheme.light(),
      darkTheme: NoteLinkTheme.dark(),
      themeMode: themeMode,
      navigatorKey: navigatorKey,
      home: const NotesListScreen(),
    );
  }
}
