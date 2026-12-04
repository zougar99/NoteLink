import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/note_template.dart';
import '../database/app_database.dart';

/// Persistence for user-created note templates (built-ins are constants).
class TemplatesDao {
  TemplatesDao(this.database);

  final AppDatabase database;

  static const Uuid _uuid = Uuid();

  NoteTemplate _toTemplate(NoteTemplateRow row) {
    return NoteTemplate(
      id: row.id,
      name: row.name,
      title: row.title,
      content: row.content,
    );
  }

  Stream<List<NoteTemplate>> watchCustom() {
    final query = database.select(database.noteTemplates)
      ..orderBy([(t) => OrderingTerm.asc(t.sortOrder), (t) => OrderingTerm.asc(t.name)]);
    return query.watch().map(
          (List<NoteTemplateRow> rows) => rows.map(_toTemplate).toList(growable: false),
        );
  }

  Future<NoteTemplate> add({
    required String name,
    required String title,
    required String content,
  }) async {
    final NoteTemplate template = NoteTemplate(
      id: _uuid.v4(),
      name: name.trim(),
      title: title,
      content: content,
    );
    await database.into(database.noteTemplates).insert(
          NoteTemplatesCompanion.insert(
            id: template.id,
            name: template.name,
            title: template.title,
            content: template.content,
            createdAt: Value<DateTime?>(DateTime.now()),
          ),
        );
    return template;
  }

  Future<void> delete(String id) {
    return (database.delete(database.noteTemplates)..where((t) => t.id.equals(id))).go();
  }

  Future<List<NoteTemplate>> getAll() async {
    final List<NoteTemplateRow> rows = await (database.select(database.noteTemplates)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
    return rows.map(_toTemplate).toList(growable: false);
  }

  Future<void> upsert(NoteTemplate template) {
    return database.into(database.noteTemplates).insertOnConflictUpdate(
          NoteTemplatesCompanion.insert(
            id: template.id,
            name: template.name,
            title: template.title,
            content: template.content,
            createdAt: Value<DateTime?>(DateTime.now()),
          ),
        );
  }
}

/// Merges templates received from another device.
///
/// Matching is by id first and by case-insensitive name second, so two devices
/// that created the same template independently do not end up with duplicates.
Future<int> mergeTemplatesInto(TemplatesDao dao, List<NoteTemplate> incoming) async {
  final List<NoteTemplate> local = await dao.getAll();
  final Map<String, NoteTemplate> byId = <String, NoteTemplate>{
    for (final NoteTemplate template in local) template.id: template,
  };
  final Set<String> names = local.map((NoteTemplate t) => t.name.toLowerCase()).toSet();
  int merged = 0;
  for (final NoteTemplate template in incoming) {
    final String name = template.name.trim();
    if (name.isEmpty || template.id.isEmpty) {
      continue;
    }
    final NoteTemplate? existing = byId[template.id];
    if (existing != null) {
      if (existing.name == name && existing.title == template.title && existing.content == template.content) {
        continue;
      }
      await dao.upsert(template);
      byId[template.id] = template;
      merged++;
      continue;
    }
    if (names.contains(name.toLowerCase())) {
      continue;
    }
    await dao.upsert(template);
    byId[template.id] = template;
    names.add(name.toLowerCase());
    merged++;
  }
  return merged;
}

/// Built-in templates first, then the user's own, alphabetically.
List<NoteTemplate> combineTemplates(List<NoteTemplate> custom) {
  return <NoteTemplate>[
    ...kBuiltInTemplates,
    ...custom,
  ];
}
