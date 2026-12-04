import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/data/storage/media_store.dart';
import 'package:note_link/features/notes/quick_capture.dart';
import 'package:note_link/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('quickCaptureTitle uses the first line and truncates', () {
    expect(quickCaptureTitle('Buy milk\neggs'), 'Buy milk');
    expect(quickCaptureTitle('   '), 'Quick note');
    final String title = quickCaptureTitle('x' * 100);
    expect(title.length, lessThanOrEqualTo(61));
    expect(title.endsWith('…'), isTrue);
  });

  testWidgets('quick capture dialog saves the typed text', (WidgetTester tester) async {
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
        child: MaterialApp(
          home: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? child) {
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showQuickCapture(context, ref),
                    child: const Text('Open quick capture'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open quick capture'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Quick note'), findsOneWidget);

    await tester.enterText(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)),
      'Captured from the quick dialog',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // The save completed before the toast is shown.
    expect(find.text('Note captured'), findsOneWidget);

    // Drain the toast timer before tearing the tree down.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
    await db.close();
  });
}
