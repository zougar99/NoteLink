import 'package:flutter/material.dart';

/// Top level destinations of the NoteLink shell.
enum AppSection {
  home,
  notes,
  pinned,
  favorites,
  archive,
  trash,
  inbox,
  images,
  audio,
  files,
  tags,
  activity,
  notifications,
  transfers,
  devices,
  search,
  settings;

  String get title {
    switch (this) {
      case AppSection.home:
        return 'Home';
      case AppSection.notes:
        return 'All Notes';
      case AppSection.pinned:
        return 'Pinned';
      case AppSection.favorites:
        return 'Favorites';
      case AppSection.archive:
        return 'Archive';
      case AppSection.trash:
        return 'Recently Deleted';
      case AppSection.inbox:
        return 'Smart Inbox';
      case AppSection.images:
        return 'Images';
      case AppSection.audio:
        return 'Audio';
      case AppSection.files:
        return 'Files';
      case AppSection.tags:
        return 'Tags & Categories';
      case AppSection.activity:
        return 'Activity';
      case AppSection.notifications:
        return 'Notifications';
      case AppSection.transfers:
        return 'Transfers';
      case AppSection.devices:
        return 'Connected Devices';
      case AppSection.search:
        return 'Search';
      case AppSection.settings:
        return 'Settings';
    }
  }

  String get subtitle {
    switch (this) {
      case AppSection.home:
        return 'Your workspace at a glance';
      case AppSection.notes:
        return 'Everything you have written';
      case AppSection.pinned:
        return 'Kept at the top of your workspace';
      case AppSection.favorites:
        return 'Notes you starred';
      case AppSection.archive:
        return 'Hidden from the main lists';
      case AppSection.trash:
        return 'Deleted notes can still be restored';
      case AppSection.inbox:
        return 'Incoming media waiting to be filed';
      case AppSection.images:
        return 'Photos and screenshots stored locally';
      case AppSection.audio:
        return 'Voice notes and recordings';
      case AppSection.files:
        return 'Documents and attachments';
      case AppSection.tags:
        return 'Labels and folders without a rigid tree';
      case AppSection.activity:
        return 'A chronological log of what changed';
      case AppSection.notifications:
        return 'What arrived and what needs attention';
      case AppSection.transfers:
        return 'Media moving between your devices';
      case AppSection.devices:
        return 'Sync over your local Wi-Fi';
      case AppSection.search:
        return 'Search everything stored locally';
      case AppSection.settings:
        return 'Appearance, data and about';
    }
  }

  IconData get icon {
    switch (this) {
      case AppSection.home:
        return Icons.space_dashboard_outlined;
      case AppSection.notes:
        return Icons.sticky_note_2_outlined;
      case AppSection.pinned:
        return Icons.push_pin_outlined;
      case AppSection.favorites:
        return Icons.star_outline_rounded;
      case AppSection.archive:
        return Icons.inventory_2_outlined;
      case AppSection.trash:
        return Icons.delete_outline_rounded;
      case AppSection.inbox:
        return Icons.move_to_inbox_outlined;
      case AppSection.images:
        return Icons.photo_library_outlined;
      case AppSection.audio:
        return Icons.graphic_eq_rounded;
      case AppSection.files:
        return Icons.folder_open_outlined;
      case AppSection.tags:
        return Icons.sell_outlined;
      case AppSection.activity:
        return Icons.history_rounded;
      case AppSection.notifications:
        return Icons.notifications_none_rounded;
      case AppSection.transfers:
        return Icons.swap_horiz_rounded;
      case AppSection.devices:
        return Icons.devices_other_rounded;
      case AppSection.search:
        return Icons.search_rounded;
      case AppSection.settings:
        return Icons.tune_rounded;
    }
  }

  /// Sections listed in the primary sidebar (settings sits at the bottom).
  static const List<AppSection> primary = <AppSection>[
    AppSection.home,
    AppSection.notes,
    AppSection.pinned,
    AppSection.favorites,
    AppSection.archive,
    AppSection.trash,
    AppSection.inbox,
    AppSection.images,
    AppSection.audio,
    AppSection.files,
    AppSection.tags,
    AppSection.activity,
    AppSection.notifications,
    AppSection.transfers,
    AppSection.devices,
  ];
}

/// Note list scopes used by the shared notes browser.
enum NoteScope { all, pinned, favorites, archive, trash }

extension AppSectionX on AppSection {
  NoteScope? get scope {
    switch (this) {
      case AppSection.notes:
        return NoteScope.all;
      case AppSection.pinned:
        return NoteScope.pinned;
      case AppSection.favorites:
        return NoteScope.favorites;
      case AppSection.archive:
        return NoteScope.archive;
      case AppSection.trash:
        return NoteScope.trash;
      case AppSection.home:
      case AppSection.inbox:
      case AppSection.images:
      case AppSection.audio:
      case AppSection.files:
      case AppSection.tags:
      case AppSection.activity:
      case AppSection.notifications:
      case AppSection.transfers:
      case AppSection.devices:
      case AppSection.search:
      case AppSection.settings:
        return null;
    }
  }
}
