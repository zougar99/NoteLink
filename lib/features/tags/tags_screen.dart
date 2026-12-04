import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/organization.dart';
import '../../providers/app_providers.dart';

/// Name + optional color returned by the create/rename dialogs.
class _NameColor {
  const _NameColor(this.name, this.color);
  final String name;
  final int? color;
}

const List<int?> _swatches = <int?>[
  null,
  0xFFE5484D,
  0xFF4C8DFF,
  0xFF22C55E,
  0xFFF59E0B,
  0xFF8B5CF6,
  0xFF14B8A6,
];

/// Manage categories and tags: create, rename, recolor and delete.
class TagsScreen extends ConsumerWidget {
  const TagsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final List<Category> categories = ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
    final List<Tag> tags = ref.watch(tagsProvider).valueOrNull ?? const <Tag>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Tags & categories', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 2.0),
              Text(
                'Categories group notes like folders. Tags can be combined freely and reused across notes.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool sideBySide = constraints.maxWidth >= 940.0;
              final Widget categoriesPanel = _Panel(
                title: 'Categories',
                subtitle: '${categories.length} categor${categories.length == 1 ? 'y' : 'ies'}',
                addLabel: 'New category',
                onAdd: () => _createCategory(context, ref),
                children: <Widget>[
                  if (categories.isEmpty)
                    const _PanelEmpty(icon: Icons.folder_outlined, message: 'No categories yet.')
                  else
                    for (final Category category in categories)
                      _MetaRow(
                        icon: Icons.folder_rounded,
                        color: category.color,
                        label: category.name,
                        count: category.noteCount,
                        onRename: () => _renameCategory(context, ref, category),
                        onDelete: () => _deleteCategory(context, ref, category),
                      ),
                ],
              );
              final Widget tagsPanel = _Panel(
                title: 'Tags',
                subtitle: '${tags.length} tag${tags.length == 1 ? '' : 's'}',
                addLabel: 'New tag',
                onAdd: () => _createTag(context, ref),
                children: <Widget>[
                  if (tags.isEmpty)
                    const _PanelEmpty(icon: Icons.sell_outlined, message: 'No tags yet.')
                  else
                    for (final Tag tag in tags)
                      _MetaRow(
                        icon: Icons.sell_rounded,
                        color: tag.color,
                        label: tag.name,
                        count: tag.noteCount,
                        onRename: () => _renameTag(context, ref, tag),
                        onDelete: () => _deleteTag(context, ref, tag),
                      ),
                ],
              );
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0.0, AppSpacing.xl, AppSpacing.xl),
                child: sideBySide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(child: categoriesPanel),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(child: tagsPanel),
                        ],
                      )
                    : Column(
                        children: <Widget>[
                          categoriesPanel,
                          const SizedBox(height: AppSpacing.md),
                          tagsPanel,
                        ],
                      ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _createCategory(BuildContext context, WidgetRef ref) async {
    final _NameColor? result = await _showNameDialog(context, title: 'New category', initial: '');
    if (result == null || result.name.isEmpty) {
      return;
    }
    await ref.read(noteMetaDaoProvider).createCategory(result.name, color: result.color);
    if (context.mounted) {
      AppToast.show(context, 'Category “${result.name}” created', kind: ToastKind.success);
    }
  }

  Future<void> _createTag(BuildContext context, WidgetRef ref) async {
    final _NameColor? result = await _showNameDialog(context, title: 'New tag', initial: '');
    if (result == null || result.name.isEmpty) {
      return;
    }
    await ref.read(noteMetaDaoProvider).createTag(result.name, color: result.color);
    if (context.mounted) {
      AppToast.show(context, 'Tag “${result.name}” created', kind: ToastKind.success);
    }
  }

  Future<void> _renameCategory(BuildContext context, WidgetRef ref, Category category) async {
    final _NameColor? result = await _showNameDialog(
      context,
      title: 'Edit category',
      initial: category.name,
      initialColor: category.color,
    );
    if (result == null) {
      return;
    }
    final meta = ref.read(noteMetaDaoProvider);
    if (result.name.isNotEmpty && result.name != category.name) {
      await meta.renameCategory(category.id, result.name);
    }
    if (result.color != category.color) {
      await meta.setCategoryColor(category.id, result.color);
    }
  }

  Future<void> _renameTag(BuildContext context, WidgetRef ref, Tag tag) async {
    final _NameColor? result = await _showNameDialog(
      context,
      title: 'Edit tag',
      initial: tag.name,
      initialColor: tag.color,
    );
    if (result == null) {
      return;
    }
    final meta = ref.read(noteMetaDaoProvider);
    if (result.name.isNotEmpty && result.name != tag.name) {
      await meta.renameTag(tag.id, result.name);
    }
    if (result.color != tag.color) {
      await meta.setTagColor(tag.id, result.color);
    }
  }

  Future<void> _deleteCategory(BuildContext context, WidgetRef ref, Category category) async {
    final bool confirmed = await AppDialog.confirm(
      context,
      title: 'Delete category?',
      message: 'The category “${category.name}” is removed. Its ${category.noteCount} note(s) stay, without a category.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) {
      return;
    }
    await ref.read(noteMetaDaoProvider).deleteCategory(category.id);
  }

  Future<void> _deleteTag(BuildContext context, WidgetRef ref, Tag tag) async {
    final bool confirmed = await AppDialog.confirm(
      context,
      title: 'Delete tag?',
      message: 'The tag “${tag.name}” is removed from ${tag.noteCount} note(s). The notes themselves stay.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) {
      return;
    }
    await ref.read(noteMetaDaoProvider).deleteTag(tag.id);
  }

  Future<_NameColor?> _showNameDialog(
    BuildContext context, {
    required String title,
    required String initial,
    int? initialColor,
  }) {
    final TextEditingController controller = TextEditingController(text: initial);
    int? color = initialColor;
    return showDialog<_NameColor>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setLocalState) {
            return AlertDialog(
              title: Text(title),
              content: SizedBox(
                width: 380.0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextField(
                      controller: controller,
                      autofocus: true,
                      decoration: const InputDecoration(hintText: 'Name'),
                      onSubmitted: (String value) =>
                          Navigator.of(dialogContext).pop(_NameColor(value.trim(), color)),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('Color', style: Theme.of(context).textTheme.labelMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      children: <Widget>[
                        for (final int? swatch in _swatches)
                          InkWell(
                            onTap: () => setLocalState(() => color = swatch),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            child: Container(
                              width: 26.0,
                              height: 26.0,
                              decoration: BoxDecoration(
                                color: swatch == null ? Theme.of(context).cardTheme.color : Color(swatch),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: color == swatch
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(context).dividerColor,
                                  width: color == swatch ? 2.0 : 1.0,
                                ),
                              ),
                              child: swatch == null
                                  ? Icon(Icons.block_rounded, size: 13.0, color: Theme.of(context).iconTheme.color)
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(_NameColor(controller.text.trim(), color)),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(controller.dispose);
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.subtitle,
    required this.addLabel,
    required this.onAdd,
    required this.children,
  });

  final String title;
  final String subtitle;
  final String addLabel;
  final VoidCallback onAdd;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: theme.textTheme.titleSmall),
                    Text(subtitle, style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 16.0),
                label: Text(addLabel),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ...children,
        ],
      ),
    );
  }
}

class _PanelEmpty extends StatelessWidget {
  const _PanelEmpty({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 22.0, color: theme.iconTheme.color),
          const SizedBox(height: AppSpacing.xs),
          Text(message, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.count,
    required this.onRename,
    required this.onDelete,
  });

  final IconData icon;
  final int? color;
  final String label;
  final int count;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 4.0),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 16.0, color: color == null ? theme.iconTheme.color : Color(color!)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
          ),
          Text('$count', style: theme.textTheme.labelSmall),
          const SizedBox(width: AppSpacing.xs),
          PopupMenuButton<String>(
            tooltip: 'Actions',
            iconSize: 18.0,
            padding: EdgeInsets.zero,
            onSelected: (String value) {
              if (value == 'rename') {
                onRename();
              } else {
                onDelete();
              }
            },
            itemBuilder: (BuildContext context) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'rename', child: Text('Edit')),
              PopupMenuItem<String>(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
    );
  }
}
