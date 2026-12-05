import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_version.dart';
import '../services/local_notification_service.dart';
import '../services/update_service.dart';

@immutable
class UpdateState {
  const UpdateState({
    this.checking = false,
    this.checkedOnce = false,
    this.availableUpdate,
    this.dismissedVersion,
    this.lastCheckedAt,
    this.error,
  });

  final bool checking;
  final bool checkedOnce;
  final UpdateInfo? availableUpdate;
  final String? dismissedVersion;
  final DateTime? lastCheckedAt;
  final String? error;

  bool get hasUpdate => availableUpdate != null;

  bool get shouldShowBanner =>
      availableUpdate != null &&
      availableUpdate!.latestVersion != dismissedVersion;

  UpdateState copyWith({
    bool? checking,
    bool? checkedOnce,
    UpdateInfo? availableUpdate,
    bool clearUpdate = false,
    String? dismissedVersion,
    DateTime? lastCheckedAt,
    String? error,
    bool clearError = false,
  }) {
    return UpdateState(
      checking: checking ?? this.checking,
      checkedOnce: checkedOnce ?? this.checkedOnce,
      availableUpdate:
          clearUpdate ? null : (availableUpdate ?? this.availableUpdate),
      dismissedVersion: dismissedVersion ?? this.dismissedVersion,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class UpdateController extends StateNotifier<UpdateState> {
  UpdateController({UpdateService? service})
      : _service = service ?? UpdateService(),
        super(const UpdateState());

  final UpdateService _service;

  Future<UpdateInfo?> checkForUpdates({bool notifyIfAvailable = false}) async {
    if (state.checking) {
      return state.availableUpdate;
    }
    state = state.copyWith(checking: true, clearError: true);
    try {
      final UpdateInfo? info = await _service.checkForUpdate(appVersion);
      state = state.copyWith(
        checking: false,
        checkedOnce: true,
        availableUpdate: info,
        clearUpdate: info == null,
        lastCheckedAt: DateTime.now(),
      );
      if (info != null && notifyIfAvailable) {
        await LocalNotificationService.instance.show(
          id: 9001,
          title: 'NoteLink v${info.latestVersion} available',
          body: 'A new update is ready on GitHub Releases. Tap Settings → Updates to download.',
          channelId: 'updates',
        );
      }
      return info;
    } catch (e) {
      state = state.copyWith(
        checking: false,
        checkedOnce: true,
        lastCheckedAt: DateTime.now(),
        error: e.toString(),
      );
      return null;
    }
  }

  void dismissBanner() {
    final UpdateInfo? info = state.availableUpdate;
    if (info == null) return;
    state = state.copyWith(dismissedVersion: info.latestVersion);
  }
}

final StateNotifierProvider<UpdateController, UpdateState>
    updateControllerProvider =
    StateNotifierProvider<UpdateController, UpdateState>(
  (Ref ref) => UpdateController(),
);
