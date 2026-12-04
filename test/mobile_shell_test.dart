import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/app/app.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/data/storage/media_store.dart';
import 'package:note_link/features/notes/note_editor_screen.dart';
import 'package:note_link/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('mobile shell uses bottom navigation and a drawer', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400.0, 820.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          mediaStoreProvider.overrideWithValue(MediaStore(root: Directory.systemTemp)),
        ],
        child: const NoteLinkApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);

    // Switch to notes through the bottom bar.
    await tester.tap(
      find.descendant(of: find.byType(NavigationBar), matching: find.text('Notes')),
    );
    await tester.pumpAndSettle();
    expect(find.text('All notes'), findsWidgets);

    // The "More" destination opens the drawer with every section.
    await tester.tap(
      find.descendant(of: find.byType(NavigationBar), matching: find.text('More')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Connected Devices'), findsWidgets);
    expect(find.text('Smart Inbox'), findsWidgets);

    // Close the drawer, then open the editor on the narrow surface.
    await tester.tapAt(const Offset(380.0, 40.0));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back to notes'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
    await db.close();
  });
}
