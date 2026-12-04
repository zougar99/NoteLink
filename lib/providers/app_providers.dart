import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/sections.dart';
import '../data/dao/attachments_dao.dart';
import '../data/dao/note_links_dao.dart';
import '../data/dao/note_meta_dao.dart';
import '../data/dao/notes_dao.dart';
import '../data/dao/notifications_dao.dart';
import '../data/dao/templates_dao.dart';
import '../data/database/app_database.dart';
import '../data/repositories/app_repository_impl.dart';
import '../data/repositories/media_repository.dart';
import '../data/storage/media_store.dart';
import '../domain/entities/media.dart';
import '../domain/entities/note.dart';
import '../domain/entities/notification.dart';
import '../domain/entities/organization.dart';
import '../domain/entities/note_template.dart';
import '../domain/repositories/note_repository.dart';
import '../services/audio_service.dart';
import '../services/backup_service.dart';
import '../services/local_notification_service.dart';
import '../services/sync_controller.dart';

/// Drift database, overridden in app bootstrap with a concrete instance.
final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('Overridden in app bootstrap');
});

/// Shared preferences, overridden in app bootstrap.
final Provider<SharedPreferences> sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Overridden in app bootstrap');
});

final Provider<NotesDao> notesDaoProvider = Provider<NotesDao>((ref) {
  return NotesDao(ref.watch(appDatabaseProvider));
});

final Provider<NoteMetaDao> noteMetaDaoProvider = Provider<NoteMetaDao>((ref) {
  return NoteMetaDao(ref.watch(appDatabaseProvider));
});

final Provider<NoteLinksDao> noteLinksDaoProvider = Provider<NoteLinksDao>((ref) {
  return NoteLinksDao(ref.watch(appDatabaseProvider), ref.watch(notesDaoProvider));
});

/// Managed media folder, overridden in app bootstrap.
final Provider<MediaStore> mediaStoreProvider = Provider<MediaStore>((ref) {
  throw UnimplementedError('Overridden in app bootstrap');
});

final Provider<AttachmentsDao> attachmentsDaoProvider = Provider<AttachmentsDao>((ref) {
  return AttachmentsDao(ref.watch(appDatabaseProvider), ref.watch(mediaStoreProvider));
});

final Provider<MediaRepository> mediaRepositoryProvider = Provider<MediaRepository>((ref) {
  return MediaRepository(
    dao: ref.watch(attachmentsDaoProvider),
    store: ref.watch(mediaStoreProvider),
    meta: ref.watch(noteMetaDaoProvider),
  );
});

final Provider<NoteRepository> noteRepositoryProvider = Provider<NoteRepository>((ref) {
  return AppRepositoryImpl(
    database: ref.watch(appDatabaseProvider),
    dao: ref.watch(notesDaoProvider),
    meta: ref.watch(noteMetaDaoProvider),
    links: ref.watch(noteLinksDaoProvider),
  );
});

final Provider<LocalNotificationService> localNotificationServiceProvider =
    Provider<LocalNotificationService>((ref) => LocalNotificationService.instance);

/// Native audio recorder + player, disposed with the provider container.
final Provider<AudioService> audioServiceProvider = Provider<AudioService>((ref) {
  final AudioService service = AudioService();
  ref.onDispose(service.dispose);
  return service;
});

final Provider<BackupService> backupServiceProvider = Provider<BackupService>((ref) => BackupService());

final Provider<NotificationsDao> notificationsDaoProvider = Provider<NotificationsDao>((ref) {
  return NotificationsDao(ref.watch(appDatabaseProvider));
});

final Provider<TemplatesDao> templatesDaoProvider = Provider<TemplatesDao>((ref) {
  return TemplatesDao(ref.watch(appDatabaseProvider));
});

/// User-created note templates (built-ins are constants).
final StreamProvider<List<NoteTemplate>> customTemplatesProvider =
    StreamProvider<List<NoteTemplate>>((ref) {
  return ref.watch(templatesDaoProvider).watchCustom();
});

/// In-app notifications, newest first.
final StreamProvider<List<AppNotification>> notificationsProvider =
    StreamProvider<List<AppNotification>>((ref) {
  return ref.watch(notificationsDaoProvider).watchAll();
});

final StreamProvider<int> unreadNotificationsProvider = StreamProvider<int>((ref) {
  return ref.watch(notificationsDaoProvider).watchUnreadCount();
});

/// Owns the local sync host/client.
final StateNotifierProvider<SyncController, SyncState> syncControllerProvider =
    StateNotifierProvider<SyncController, SyncState>((ref) => SyncController(ref));

/// Active notes (not archived, not deleted), pinned first.
final StreamProvider<List<Note>> notesProvider = StreamProvider<List<Note>>((ref) {
  return ref.watch(noteRepositoryProvider).watchActiveNotes();
});

final StreamProvider<List<Note>> archivedNotesProvider = StreamProvider<List<Note>>((ref) {
  return ref.watch(noteRepositoryProvider).watchArchivedNotes();
});

final StreamProvider<List<Note>> trashedNotesProvider = StreamProvider<List<Note>>((ref) {
  return ref.watch(noteRepositoryProvider).watchDeletedNotes();
});

/// Every known note, including archived and trashed ones.
final StreamProvider<List<Note>> allNotesProvider = StreamProvider<List<Note>>((ref) {
  return ref.watch(noteRepositoryProvider).watchAllNotes();
});

/// Tags with their live note counts.
final StreamProvider<List<Tag>> tagsProvider = StreamProvider<List<Tag>>((ref) {
  return ref.watch(noteMetaDaoProvider).watchTagsWithCount();
});

/// Categories with their live note counts.
final StreamProvider<List<Category>> categoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(noteMetaDaoProvider).watchCategoriesWithCount();
});

/// Tags attached to one note.
final StreamProviderFamily<List<Tag>, String> noteTagsProvider =
    StreamProvider.family<List<Tag>, String>((ref, String noteId) {
  return ref.watch(noteMetaDaoProvider).watchTagsForNote(noteId);
});

/// Revisions of one note, newest first.
final StreamProviderFamily<List<NoteRevision>, String> revisionsProvider =
    StreamProvider.family<List<NoteRevision>, String>((ref, String noteId) {
  return ref.watch(noteMetaDaoProvider).watchRevisions(noteId);
});

/// Activity timeline, newest first.
final StreamProvider<List<ActivityEvent>> activityProvider = StreamProvider<List<ActivityEvent>>((ref) {
  return ref.watch(noteMetaDaoProvider).watchActivities();
});

/// Stored images, newest first.
final StreamProvider<List<MediaItem>> imagesProvider = StreamProvider<List<MediaItem>>((ref) {
  return ref.watch(mediaRepositoryProvider).watch(kind: MediaKind.image);
});

/// Stored audio recordings, newest first.
final StreamProvider<List<MediaItem>> audioProvider = StreamProvider<List<MediaItem>>((ref) {
  return ref.watch(mediaRepositoryProvider).watch(kind: MediaKind.audio);
});

/// Stored documents and other files, newest first.
final StreamProvider<List<MediaItem>> filesProvider = StreamProvider<List<MediaItem>>((ref) {
  return ref.watch(mediaRepositoryProvider).watch(kind: MediaKind.file);
});

/// Media that has not been filed into a note yet (Smart Inbox).
final StreamProvider<List<MediaItem>> inboxMediaProvider = StreamProvider<List<MediaItem>>((ref) {
  return ref.watch(mediaRepositoryProvider).watch(unfiled: true);
});

/// Media attached to one note.
final StreamProviderFamily<List<MediaItem>, String> noteMediaProvider =
    StreamProvider.family<List<MediaItem>, String>((ref, String noteId) {
  return ref.watch(attachmentsDaoProvider).watchForNote(noteId);
});

/// Notes linked from one note.
final StreamProviderFamily<List<Note>, String> linkedNotesProvider =
    StreamProvider.family<List<Note>, String>((ref, String noteId) {
  return ref.watch(noteLinksDaoProvider).watchLinkedNotes(noteId);
});

/// Notes that link to one note (backlinks).
final StreamProviderFamily<List<Note>, String> backlinksProvider =
    StreamProvider.family<List<Note>, String>((ref, String noteId) {
  return ref.watch(noteLinksDaoProvider).watchBacklinks(noteId);
});

/// Currently selected shell destination.
final StateProvider<AppSection> currentSectionProvider =
    StateProvider<AppSection>((ref) => AppSection.home);

/// Section shown before the user started searching (restored when cleared).
final StateProvider<AppSection> previousSectionProvider =
    StateProvider<AppSection>((ref) => AppSection.home);

/// Global search query typed in the top bar, consumed by the notes browser.
final StateProvider<String> searchQueryProvider = StateProvider<String>((ref) => '');

/// Whether the sidebar is expanded (desktop) or collapsed to an icon rail.
final StateProvider<bool> sidebarExpandedProvider = StateProvider<bool>((ref) => true);

/// Emits a single note, used by the editor.
final FutureProviderFamily<Note?, String> noteByIdProvider =
    FutureProvider.family<Note?, String>((ref, String id) {
  return ref.watch(noteRepositoryProvider).getNote(id);
});
