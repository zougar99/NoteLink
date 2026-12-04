import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_version.dart';
import '../design/tokens.dart';
import '../domain/entities/note.dart';
import '../domain/entities/transfer.dart';
import '../features/activity/activity_screen.dart';
import '../features/audio/audio_screen.dart';
import '../features/devices/devices_screen.dart';
import '../features/files/files_screen.dart';
import '../features/home/home_screen.dart';
import '../features/images/images_screen.dart';
import '../features/inbox/inbox_screen.dart';
import '../features/notes/note_editor_screen.dart';
import '../features/notes/notes_screen.dart';
import '../features/notes/quick_capture.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/search/search_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/tags/tags_screen.dart';
import '../features/transfers/transfers_screen.dart';
import '../providers/app_providers.dart';
import '../providers/update_provider.dart';
import '../services/sync_controller.dart';
import '../services/update_service.dart';
import 'sections.dart';

/// Focus node for the global search field, shared with keyboard shortcuts.
final Provider<FocusNode> searchFocusNodeProvider = Provider<FocusNode>((ref) {
  final FocusNode node = FocusNode(debugLabel: 'global-search');
  ref.onDispose(node.dispose);
  return node;
});

/// Desktop shell: sidebar navigation + top bar + animated content area.
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppSection section = ref.watch(currentSectionProvider);
    final double windowWidth = MediaQuery.sizeOf(context).width;
    final bool expanded = ref.watch(sidebarExpandedProvider) && windowWidth >= 820.0;
    final FocusNode searchFocus = ref.watch(searchFocusNodeProvider);

    if (windowWidth < 820.0) {
      return _MobileShell(section: section);
    }

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () => openNoteEditor(context),
        const SingleActivator(LogicalKeyboardKey.keyN, control: true, shift: true): () =>
            showQuickCapture(context, ref),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): searchFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.comma, control: true): () =>
            ref.read(currentSectionProvider.notifier).state = AppSection.settings,
        for (final AppSection item in AppSection.primary.take(8))
          SingleActivator(
            _digitFor(item),
            control: true,
          ): () => ref.read(currentSectionProvider.notifier).state = item,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: Row(
            children: <Widget>[
              _Sidebar(expanded: expanded),
              VerticalDivider(width: 1.0, color: Theme.of(context).dividerColor),
              Expanded(
                child: Column(
                  children: <Widget>[
                    _TopBar(searchFocus: searchFocus),
                    const _UpdateBanner(),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: AppMotion.base,
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        transitionBuilder: (Widget child, Animation<double> animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0.0, 0.012),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: KeyedSubtree(
                          key: ValueKey<AppSection>(section),
                          child: AppShell.buildSection(section),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static LogicalKeyboardKey _digitFor(AppSection section) {
    final int index = AppSection.primary.indexOf(section);
    return switch (index) {
      0 => LogicalKeyboardKey.digit1,
      1 => LogicalKeyboardKey.digit2,
      2 => LogicalKeyboardKey.digit3,
      3 => LogicalKeyboardKey.digit4,
      4 => LogicalKeyboardKey.digit5,
      5 => LogicalKeyboardKey.digit6,
      6 => LogicalKeyboardKey.digit7,
      _ => LogicalKeyboardKey.digit8,
    };
  }

  static Widget buildSection(AppSection section) {
    if (section == AppSection.home) {
      return const HomeScreen();
    }
    if (section == AppSection.settings) {
      return const SettingsScreen();
    }
    if (section == AppSection.tags) {
      return const TagsScreen();
    }
    if (section == AppSection.activity) {
      return const ActivityScreen();
    }
    if (section == AppSection.inbox) {
      return const InboxScreen();
    }
    if (section == AppSection.images) {
      return const ImagesScreen();
    }
    if (section == AppSection.audio) {
      return const AudioScreen();
    }
    if (section == AppSection.files) {
      return const FilesScreen();
    }
    if (section == AppSection.devices) {
      return const DevicesScreen();
    }
    if (section == AppSection.notifications) {
      return const NotificationsScreen();
    }
    if (section == AppSection.transfers) {
      return const TransfersScreen();
    }
    if (section == AppSection.search) {
      return const SearchScreen();
    }
    final NoteScope? scope = section.scope;
    return NotesScreen(scope: scope ?? NoteScope.all);
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.expanded});

  final bool expanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppSection current = ref.watch(currentSectionProvider);
    final List<Note> all = ref.watch(allNotesProvider).valueOrNull ?? const <Note>[];
    final int inboxCount = ref.watch(inboxMediaProvider).valueOrNull?.length ?? 0;
    final int imageCount = ref.watch(imagesProvider).valueOrNull?.length ?? 0;
    final int audioCount = ref.watch(audioProvider).valueOrNull?.length ?? 0;
    final int fileCount = ref.watch(filesProvider).valueOrNull?.length ?? 0;
    final SyncState syncState = ref.watch(syncControllerProvider);
    final int unreadCount = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    int countFor(AppSection section) {
      switch (section) {
        case AppSection.notes:
        case AppSection.home:
          return all.where((Note n) => !n.isDeleted && !n.isArchived).length;
        case AppSection.pinned:
          return all.where((Note n) => !n.isDeleted && !n.isArchived && n.isPinned).length;
        case AppSection.favorites:
          return all.where((Note n) => !n.isDeleted && !n.isArchived && n.isFavorite).length;
        case AppSection.archive:
          return all.where((Note n) => !n.isDeleted && n.isArchived).length;
        case AppSection.trash:
          return all.where((Note n) => n.isDeleted).length;
        case AppSection.inbox:
          return inboxCount;
        case AppSection.images:
          return imageCount;
        case AppSection.audio:
          return audioCount;
        case AppSection.files:
          return fileCount;
        case AppSection.tags:
        case AppSection.activity:
          return 0;
        case AppSection.search:
          return 0;
        case AppSection.notifications:
          return unreadCount;
        case AppSection.transfers:
          return syncState.transfers
              .where((TransferEntry item) => item.status == TransferStatus.active)
              .length;
        case AppSection.devices:
          return syncState.clients;
        case AppSection.settings:
          return 0;
      }
    }

    return AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.standard,
      width: expanded ? 244.0 : 76.0,
      color: theme.scaffoldBackgroundColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Brand(expanded: expanded),
          const SizedBox(height: AppSpacing.xs),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              children: <Widget>[
                for (int index = 0; index < AppSection.primary.length; index++) ...<Widget>[
                  if (index == 6) _GroupLabel(label: 'Library', expanded: expanded),
                  if (index == 10) _GroupLabel(label: 'Organize', expanded: expanded),
                  _NavItem(
                    section: AppSection.primary[index],
                    expanded: expanded,
                    selected: current == AppSection.primary[index],
                    count: countFor(AppSection.primary[index]),
                    onTap: () => ref.read(currentSectionProvider.notifier).state = AppSection.primary[index],
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              children: <Widget>[
                _StorageHint(expanded: expanded),
                const SizedBox(height: AppSpacing.xs),
                _NavItem(
                  section: AppSection.settings,
                  expanded: expanded,
                  selected: current == AppSection.settings,
                  count: 0,
                  onTap: () => ref.read(currentSectionProvider.notifier).state = AppSection.settings,
                ),
                if (expanded)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs, left: AppSpacing.sm),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 6.0,
                          height: 6.0,
                          decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6.0),
                        Text('v$appVersion', style: theme.textTheme.labelSmall),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({required this.label, required this.expanded});

  final String label;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    if (!expanded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Divider(height: 1.0),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.md, AppSpacing.sm, 4.0),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 0.8),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.expanded});

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          expanded ? AppSpacing.md : AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 34.0,
              height: 34.0,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(AppRadius.sm + 2.0),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.35),
                    blurRadius: 14.0,
                    offset: const Offset(0.0, 4.0),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Text(
                'N',
                style: TextStyle(color: Colors.white, fontSize: 17.0, fontWeight: FontWeight.w700),
              ),
            ),
            if (expanded) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('NoteLink', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium),
                    Text('Local-first workspace', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.section,
    required this.expanded,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final AppSection section;
  final bool expanded;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Widget item = AnimatedContainer(
      duration: AppMotion.fast,
      margin: const EdgeInsets.symmetric(vertical: 1.0),
      decoration: BoxDecoration(
        color: selected ? scheme.primary.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: selected ? scheme.primary.withValues(alpha: 0.28) : Colors.transparent,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: expanded ? AppSpacing.sm : 0.0,
            vertical: AppSpacing.sm - 1.0,
          ),
          child: Row(
            mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                section.icon,
                size: 19.0,
                color: selected ? scheme.primary : theme.iconTheme.color,
              ),
              if (expanded) ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    section.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: selected ? theme.textTheme.titleSmall?.color : null,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (count > 0)
                  Text(
                    '$count',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: selected ? scheme.primary : theme.textTheme.labelSmall?.color,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );

    return Tooltip(
      message: expanded ? '' : section.title,
      waitDuration: const Duration(milliseconds: 350),
      child: item,
    );
  }
}

class _StorageHint extends StatelessWidget {
  const _StorageHint({required this.expanded});

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Icon(Icons.storage_outlined, size: 18.0, color: theme.iconTheme.color),
      );
    }
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.storage_outlined, size: 16.0, color: theme.iconTheme.color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text('Stored on this device', style: theme.textTheme.labelSmall),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.searchFocus});

  final FocusNode searchFocus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final bool expanded = ref.watch(sidebarExpandedProvider);
    final String query = ref.watch(searchQueryProvider);
    final int unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool showStatus = constraints.maxWidth >= 720.0;
        return Container(
          height: 64.0,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            border: Border(bottom: BorderSide(color: theme.dividerColor)),
          ),
          child: Row(
            children: <Widget>[
              IconButton(
                tooltip: expanded ? 'Collapse sidebar' : 'Expand sidebar',
                onPressed: () => ref.read(sidebarExpandedProvider.notifier).state = !expanded,
                icon: Icon(expanded ? Icons.menu_open_rounded : Icons.menu_rounded, size: 20.0),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460.0),
                    child: SizedBox(
                      height: 40.0,
                      child: TextField(
                        focusNode: searchFocus,
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface),
                        decoration: InputDecoration(
                          hintText: 'Search notes…   Ctrl+F',
                          hintMaxLines: 1,
                          isDense: true,
                          prefixIcon: const Icon(Icons.search_rounded, size: 18.0),
                          suffixIcon: query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close_rounded, size: 16.0),
                                  onPressed: () {
                                    ref.read(searchQueryProvider.notifier).state = '';
                                    searchFocus.unfocus();
                                    if (ref.read(currentSectionProvider) == AppSection.search) {
                                      ref.read(currentSectionProvider.notifier).state =
                                          ref.read(previousSectionProvider);
                                    }
                                  },
                                ),
                          contentPadding: const EdgeInsets.symmetric(vertical: 8.0),
                        ),
                        onChanged: (String value) {
                          ref.read(searchQueryProvider.notifier).state = value;
                          final AppSection current = ref.read(currentSectionProvider);
                          if (value.trim().isNotEmpty && current != AppSection.search) {
                            ref.read(previousSectionProvider.notifier).state = current;
                            ref.read(currentSectionProvider.notifier).state = AppSection.search;
                          } else if (value.trim().isEmpty && current == AppSection.search) {
                            ref.read(currentSectionProvider.notifier).state =
                                ref.read(previousSectionProvider);
                          }
                        },
                      ),
                    ),
                  ),
                ),
              ),
              if (showStatus) ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6.0),
                  decoration: BoxDecoration(
                    color: theme.cardTheme.color,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.lock_outline_rounded, size: 13.0, color: AppPalette.success),
                      const SizedBox(width: 6.0),
                      Text('Local only', style: theme.textTheme.labelSmall),
                    ],
                  ),
                ),
              ],
              const SizedBox(width: AppSpacing.sm),
              IconButton(
                tooltip: 'Quick capture (Ctrl+Shift+N)',
                onPressed: () => showQuickCapture(context, ref),
                icon: const Icon(Icons.bolt_rounded, size: 20.0),
              ),
              IconButton(
                tooltip: 'Notifications',
                onPressed: () =>
                    ref.read(currentSectionProvider.notifier).state = AppSection.notifications,
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: const Icon(Icons.notifications_none_rounded, size: 20.0),
                ),
              ),
              FilledButton.icon(
                onPressed: () => openNoteEditor(context),
                icon: const Icon(Icons.add_rounded, size: 18.0),
                label: const Text('New note'),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Mobile-first shell used below 820 px: bottom navigation, drawer and FAB.
class _MobileShell extends ConsumerStatefulWidget {
  const _MobileShell({required this.section});

  final AppSection section;

  @override
  ConsumerState<_MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends ConsumerState<_MobileShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  static const List<AppSection> _tabs = <AppSection>[
    AppSection.home,
    AppSection.notes,
    AppSection.inbox,
    AppSection.images,
  ];

  @override
  Widget build(BuildContext context) {
    final int index = _tabs.indexOf(widget.section);
    final int selected = index >= 0 ? index : _tabs.length;
    final int unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        title: Text(widget.section.title, style: theme.textTheme.titleMedium),
        actions: <Widget>[
          IconButton(
            tooltip: 'Search',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (BuildContext context) => const SearchPage()),
            ),
            icon: const Icon(Icons.search_rounded, size: 21.0),
          ),
          IconButton(
            tooltip: 'Quick capture',
            onPressed: () => showQuickCapture(context, ref),
            icon: const Icon(Icons.bolt_rounded, size: 21.0),
          ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () =>
                ref.read(currentSectionProvider.notifier).state = AppSection.notifications,
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_none_rounded, size: 21.0),
            ),
          ),
          const SizedBox(width: 4.0),
        ],
      ),
      drawer: const _MobileDrawer(),
      body: AnimatedSwitcher(
        duration: AppMotion.base,
        child: KeyedSubtree(
          key: ValueKey<AppSection>(widget.section),
          child: AppShell.buildSection(widget.section),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'New note',
        onPressed: () => openNoteEditor(context),
        child: const Icon(Icons.add_rounded),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (int value) {
          if (value == _tabs.length) {
            _scaffoldKey.currentState?.openDrawer();
            return;
          }
          ref.read(currentSectionProvider.notifier).state = _tabs[value];
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.space_dashboard_outlined),
            selectedIcon: Icon(Icons.space_dashboard),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.sticky_note_2_outlined),
            selectedIcon: Icon(Icons.sticky_note_2),
            label: 'Notes',
          ),
          NavigationDestination(
            icon: Icon(Icons.move_to_inbox_outlined),
            selectedIcon: Icon(Icons.move_to_inbox),
            label: 'Inbox',
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            selectedIcon: Icon(Icons.photo_library),
            label: 'Images',
          ),
          NavigationDestination(icon: Icon(Icons.menu_rounded), label: 'More'),
        ],
      ),
    );
  }
}

class _MobileDrawer extends ConsumerWidget {
  const _MobileDrawer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppSection current = ref.watch(currentSectionProvider);

    void select(AppSection section) {
      ref.read(currentSectionProvider.notifier).state = section;
      Navigator.of(context).pop();
    }

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 32.0,
                    height: 32.0,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'N',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('NoteLink', style: theme.textTheme.titleMedium),
                        Text(
                          'Your Notes. Your Media.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            for (final AppSection section in AppSection.primary)
              ListTile(
                dense: true,
                selected: current == section,
                leading: Icon(section.icon, size: 20.0),
                title: Text(section.title),
                onTap: () => select(section),
              ),
            const Divider(),
            ListTile(
              dense: true,
              selected: current == AppSection.settings,
              leading: const Icon(Icons.tune_rounded, size: 20.0),
              title: const Text('Settings'),
              onTap: () => select(AppSection.settings),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpdateBanner extends ConsumerWidget {
  const _UpdateBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UpdateState state = ref.watch(updateControllerProvider);
    if (!state.shouldShowBanner) {
      return const SizedBox.shrink();
    }
    final UpdateInfo info = state.availableUpdate!;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Material(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.system_update_rounded,
              size: 18.0,
              color: scheme.onPrimaryContainer,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'NoteLink v${info.latestVersion} is available (current: v$appVersion)',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () =>
                  UpdateService.openUrl(info.downloadUrlForCurrentPlatform),
              child: const Text('Download'),
            ),
            IconButton(
              tooltip: 'Dismiss',
              icon: Icon(
                Icons.close_rounded,
                size: 18.0,
                color: scheme.onPrimaryContainer,
              ),
              onPressed: () =>
                  ref.read(updateControllerProvider.notifier).dismissBanner(),
            ),
          ],
        ),
      ),
    );
  }
}

