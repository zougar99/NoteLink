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
  testWidgets('NoteLinkApp renders the shell and creates a note', (WidgetTester tester) async {
    // Desktop-sized surface so the expanded sidebar and dashboard are visible.
    tester.view.physicalSize = const Size(1400.0, 900.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    // No media is imported in this test; the store only needs a valid root.
    final MediaStore mediaStore = MediaStore(root: Directory.systemTemp);

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          mediaStoreProvider.overrideWithValue(mediaStore),
        ],
        child: const NoteLinkApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.text('NoteLink'), findsWidgets);
    expect(find.text('Home'), findsWidgets);

    await tester.tap(find.widgetWithText(FilledButton, 'New note'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(NoteEditorScreen), findsOneWidget);

    final Finder titleField = find
        .descendant(of: find.byType(NoteEditorScreen), matching: find.byType(TextField))
        .first;
    await tester.enterText(titleField, 'My test note');
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byTooltip('Back to notes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(NoteEditorScreen), findsNothing);

    // Open the notes browser where the new note is the first grid item.
    await tester.tap(find.text('All Notes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('My test note'), findsWidgets);

    // Dispose the tree inside the test so Drift's stream-close timers run before
    // the test framework checks for pending timers.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
    await db.close();
  });
}
