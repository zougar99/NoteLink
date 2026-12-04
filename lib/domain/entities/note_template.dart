import 'package:flutter/foundation.dart';

/// A reusable starting point for a note.
@immutable
class NoteTemplate {
  const NoteTemplate({
    required this.id,
    required this.name,
    required this.title,
    required this.content,
    this.isBuiltIn = false,
  });

  final String id;
  final String name;
  final String title;
  final String content;
  final bool isBuiltIn;

  String get preview {
    final String text = content.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text.length <= 90 ? text : '${text.substring(0, 90)}…';
  }
}

/// Templates that ship with NoteLink (no database seeding required).
const List<NoteTemplate> kBuiltInTemplates = <NoteTemplate>[
  NoteTemplate(
    id: 'builtin-general',
    name: 'General note',
    title: '',
    content: '## Notes\n\n- \n\n## Next steps\n\n- [ ] ',
    isBuiltIn: true,
  ),
  NoteTemplate(
    id: 'builtin-meeting',
    name: 'Meeting notes',
    title: 'Meeting — ',
    content: '## Attendees\n\n- \n\n## Agenda\n\n1. \n\n## Decisions\n\n- \n\n'
        '## Action items\n\n- [ ] Owner — task\n',
    isBuiltIn: true,
  ),
  NoteTemplate(
    id: 'builtin-project',
    name: 'Project brief',
    title: 'Project — ',
    content: '## Goal\n\n\n## Scope\n\n- \n\n## Milestones\n\n- [ ] \n\n'
        '## Risks\n\n- \n',
    isBuiltIn: true,
  ),
  NoteTemplate(
    id: 'builtin-idea',
    name: 'Idea',
    title: 'Idea — ',
    content: '## The idea\n\n\n## Why it matters\n\n\n## First step\n\n- [ ] ',
    isBuiltIn: true,
  ),
  NoteTemplate(
    id: 'builtin-shopping',
    name: 'Shopping list',
    title: 'Shopping list',
    content: '- [ ] \n- [ ] \n- [ ] ',
    isBuiltIn: true,
  ),
  NoteTemplate(
    id: 'builtin-research',
    name: 'Research',
    title: 'Research — ',
    content: '## Question\n\n\n## Sources\n\n- \n\n## Findings\n\n\n'
        '## Conclusion\n\n',
    isBuiltIn: true,
  ),
  NoteTemplate(
    id: 'builtin-journal',
    name: 'Journal entry',
    title: 'Journal — ',
    content: '## Today\n\n\n## Grateful for\n\n- \n\n## Tomorrow\n\n- [ ] ',
    isBuiltIn: true,
  ),
];
