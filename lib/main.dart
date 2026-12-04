import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/device.dart';
import 'data/database/app_database.dart';
import 'data/storage/media_store.dart';
import 'providers/app_providers.dart';
import 'services/local_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final SharedPreferences sharedPreferences = await SharedPreferences.getInstance();
  await DeviceIdentity.init(sharedPreferences);
  final AppDatabase appDatabase = AppDatabase();
  final MediaStore mediaStore = await MediaStore.open();

  try {
    await LocalNotificationService.instance.initialize();
  } catch (_) {
    // Notifications are optional; keep the app functional if unsupported.
  }

  runApp(
    ProviderScope(
      overrides: <Override>[
        appDatabaseProvider.overrideWithValue(appDatabase),
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
        mediaStoreProvider.overrideWithValue(mediaStore),
      ],
      child: const NoteLinkApp(),
    ),
  );
}
