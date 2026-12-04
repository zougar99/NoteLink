import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/dao/templates_dao.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/domain/entities/note_template.dart';

void main() {
  test('built-in templates are complete', () {
    expect(kBuiltInTemplates, hasLength(7));
    for (final NoteTemplate template in kBuiltInTemplates) {
      expect(template.isBuiltIn, isTrue);
      expect(template.name.trim(), isNotEmpty);
      expect(template.content.trim(), isNotEmpty);
      expect(template.id.startsWith('builtin-'), isTrue);
    }
  });

  test('combineTemplates puts built-ins first', () {
    const NoteTemplate custom = NoteTemplate(
      id: 'custom-1',
      name: 'Aaa custom',
      title: '',
      content: '- custom',
    );
    final List<NoteTemplate> combined = combineTemplates(<NoteTemplate>[custom]);
    expect(combined.first.isBuiltIn, isTrue);
    expect(combined.last.id, 'custom-1');
    expect(combined, hasLength(kBuiltInTemplates.length + 1));
  });

  test('custom templates persist and delete', () async {
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    final TemplatesDao dao = TemplatesDao(db);

    final NoteTemplate created = await dao.add(
      name: 'Daily standup',
      title: 'Standup — ',
      content: '## Done\n\n- \n\n## Next\n\n- [ ] ',
    );
    List<NoteTemplate> stored = await dao.watchCustom().first;
    expect(stored, hasLength(1));
    expect(stored.single.name, 'Daily standup');
    expect(stored.single.isBuiltIn, isFalse);
    expect(stored.single.preview, contains('Done'));

    await dao.delete(created.id);
    stored = await dao.watchCustom().first;
    expect(stored, isEmpty);

    await db.close();
  });
}
