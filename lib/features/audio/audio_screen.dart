import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../core/formatting.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/media.dart';
import '../../providers/app_providers.dart';
import '../media/media_actions.dart';

/// Audio Studio: record, play, seek, change speed and manage recordings.
class AudioScreen extends ConsumerStatefulWidget {
  const AudioScreen({super.key});

  @override
  ConsumerState<AudioScreen> createState() => _AudioScreenState();
}

class _AudioScreenState extends ConsumerState<AudioScreen> {
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<void>? _completeSub;
  StreamSubscription<Amplitude>? _amplitudeSub;
  Timer? _ticker;

  bool _recording = false;
  bool _recordPaused = false;
  bool _starting = false;
  Duration _elapsed = Duration.zero;
  String? _recordingPath;
  final List<double> _levels = <double>[];

  String? _activeId;
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _rate = 1.0;

  @override
  void initState() {
    super.initState();
    final service = ref.read(audioServiceProvider);
    _positionSub = service.positionStream.listen((Duration value) {
      if (mounted && _activeId != null) {
        setState(() => _position = value);
      }
    });
    _durationSub = service.durationStream.listen((Duration value) {
      if (mounted && _activeId != null && value > Duration.zero) {
        setState(() => _duration = value);
      }
    });
    _stateSub = service.stateStream.listen((PlayerState state) {
      if (mounted && _activeId != null) {
        setState(() => _playing = state == PlayerState.playing);
      }
    });
    _completeSub = service.completeStream.listen((_) {
      if (mounted) {
        setState(() {
          _playing = false;
          _position = Duration.zero;
        });
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _amplitudeSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _stateSub?.cancel();
    _completeSub?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Recording
  // ---------------------------------------------------------------------------

  Future<void> _startRecording() async {
    if (_starting) {
      return;
    }
    setState(() => _starting = true);
    try {
      final service = ref.read(audioServiceProvider);
      final bool allowed = await service.hasPermission();
      if (!allowed) {
        if (mounted) {
          AppToast.show(context, 'Microphone access was not granted.', kind: ToastKind.error);
        }
        return;
      }
      final Directory temp = await getTemporaryDirectory();
      final String name = 'rec_${DateTime.now().millisecondsSinceEpoch}.m4a';
      final String path = p.join(temp.path, name);
      await service.startRecording(path);
      if (!mounted) {
        return;
      }
      setState(() {
        _recording = true;
        _recordPaused = false;
        _elapsed = Duration.zero;
        _levels.clear();
        _recordingPath = path;
      });
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(milliseconds: 200), (Timer timer) {
        if (!mounted || _recordPaused) {
          return;
        }
        setState(() => _elapsed += const Duration(milliseconds: 200));
      });
      await _amplitudeSub?.cancel();
      _amplitudeSub = service.amplitudes().listen((Amplitude amplitude) {
        if (!mounted) {
          return;
        }
        final double level = ((amplitude.current + 60.0) / 60.0).clamp(0.05, 1.0);
        setState(() {
          _levels.add(level);
          if (_levels.length > 64) {
            _levels.removeAt(0);
          }
        });
      });
    } catch (error) {
      if (mounted) {
        AppToast.show(context, 'Could not start recording: $error', kind: ToastKind.error);
      }
    } finally {
      if (mounted) {
        setState(() => _starting = false);
      }
    }
  }

  Future<void> _toggleRecordPause() async {
    final service = ref.read(audioServiceProvider);
    if (_recordPaused) {
      await service.resumeRecording();
    } else {
      await service.pauseRecording();
    }
    if (mounted) {
      setState(() => _recordPaused = !_recordPaused);
    }
  }

  Future<void> _finishRecording({required bool save}) async {
    _ticker?.cancel();
    await _amplitudeSub?.cancel();
    _amplitudeSub = null;
    final String? path = await ref.read(audioServiceProvider).stopRecording();
    final Duration captured = _elapsed;
    if (mounted) {
      setState(() {
        _recording = false;
        _recordPaused = false;
        _elapsed = Duration.zero;
        _levels.clear();
      });
    }
    final String? filePath = path ?? _recordingPath;
    _recordingPath = null;
    if (filePath == null) {
      return;
    }
    final File file = File(filePath);
    try {
      if (!save) {
        if (await file.exists()) {
          await file.delete();
        }
        return;
      }
      if (!await file.exists()) {
        return;
      }
      await ref.read(mediaRepositoryProvider).importFile(
            file,
            kind: MediaKind.audio,
            durationMs: captured.inMilliseconds,
          );
      await file.delete();
      if (mounted) {
        AppToast.show(context, 'Recording saved', kind: ToastKind.success);
      }
    } catch (error) {
      if (mounted) {
        AppToast.show(context, 'Could not save the recording: $error', kind: ToastKind.error);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Playback
  // ---------------------------------------------------------------------------

  Future<void> _togglePlayback(MediaItem item) async {
    final service = ref.read(audioServiceProvider);
    if (_activeId == item.id) {
      if (_playing) {
        await service.pause();
      } else {
        await service.resume();
      }
      return;
    }
    setState(() {
      _activeId = item.id;
      _position = Duration.zero;
      _duration = Duration(milliseconds: item.durationMs ?? 0);
      _rate = 1.0;
      _playing = true;
    });
    await service.playFile(item.absolutePath);
  }

  Future<void> _seekTo(Duration position) async {
    await ref.read(audioServiceProvider).seek(position);
  }

  Future<void> _setRate(double rate) async {
    await ref.read(audioServiceProvider).setRate(rate);
    if (mounted) {
      setState(() => _rate = rate);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<MediaItem> items = ref.watch(audioProvider).valueOrNull ?? const <MediaItem>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.sm),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Audio Studio', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 2.0),
                    Text(
                      _recording
                          ? 'Recording… ${_format(_elapsed)}'
                          : '${items.length} recording${items.length == 1 ? '' : 's'} · stored locally',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (_recording) ...<Widget>[
                _RecordingBadge(paused: _recordPaused),
                const SizedBox(width: AppSpacing.sm),
                IconButton(
                  tooltip: _recordPaused ? 'Resume recording' : 'Pause recording',
                  onPressed: _toggleRecordPause,
                  icon: Icon(_recordPaused ? Icons.play_arrow_rounded : Icons.pause_rounded),
                ),
                IconButton(
                  tooltip: 'Stop and save',
                  onPressed: () => _finishRecording(save: true),
                  icon: const Icon(Icons.stop_circle_outlined),
                ),
                IconButton(
                  tooltip: 'Discard recording',
                  onPressed: () => _finishRecording(save: false),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ] else
                FilledButton.icon(
                  onPressed: _starting ? null : _startRecording,
                  icon: const Icon(Icons.mic_none_rounded, size: 18.0),
                  label: Text(_starting ? 'Starting…' : 'Record'),
                ),
            ],
          ),
        ),
        if (_recording)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: _Waveform(levels: _levels, paused: _recordPaused),
          ),
        Expanded(
          child: items.isEmpty
              ? EmptyState(
                  icon: Icons.graphic_eq_rounded,
                  title: 'No recordings yet',
                  message: 'Record a voice note, a meeting or an idea. Audio stays on this device and can be attached to notes.',
                  actionLabel: 'Start recording',
                  onAction: _startRecording,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.xl),
                  itemCount: items.length,
                  separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (BuildContext context, int index) {
                    final MediaItem item = items[index];
                    final bool active = _activeId == item.id;
                    return _AudioRow(
                      item: item,
                      active: active,
                      playing: active && _playing,
                      position: active ? _position : Duration.zero,
                      duration: active && _duration > Duration.zero
                          ? _duration
                          : Duration(milliseconds: item.durationMs ?? 0),
                      rate: _rate,
                      onToggle: () => _togglePlayback(item),
                      onSeek: _seekTo,
                      onRate: _setRate,
                      onAction: (String action) => _handle(context, ref, item, action),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _handle(BuildContext context, WidgetRef ref, MediaItem item, String action) async {
    switch (action) {
      case 'attach':
        await MediaActions.attachToNote(context, ref, item);
      case 'open':
        await MediaActions.openWithSystem(context, item);
      case 'favorite':
        await MediaActions.toggleFavorite(context, ref, item);
      case 'rename':
        await MediaActions.rename(context, ref, item);
      case 'delete':
        if (item.id == _activeId) {
          await ref.read(audioServiceProvider).stop();
          if (!mounted) {
            return;
          }
          setState(() {
            _activeId = null;
            _playing = false;
          });
        }
        if (!context.mounted) {
          return;
        }
        await MediaActions.delete(context, ref, item);
    }
  }

  static String _format(Duration value) {
    final int minutes = value.inMinutes;
    final int seconds = value.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}

class _RecordingBadge extends StatefulWidget {
  const _RecordingBadge({required this.paused});

  final bool paused;

  @override
  State<_RecordingBadge> createState() => _RecordingBadgeState();
}

class _RecordingBadgeState extends State<_RecordingBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        FadeTransition(
          opacity: Tween<double>(begin: 0.35, end: 1.0).animate(_controller),
          child: Container(
            width: 9.0,
            height: 9.0,
            decoration: const BoxDecoration(color: AppPalette.danger, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 6.0),
        Text(
          widget.paused ? 'Paused' : 'REC',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppPalette.danger,
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}

class _Waveform extends StatelessWidget {
  const _Waveform({required this.levels, required this.paused});

  final List<double> levels;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 30.0,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          for (final double level in levels)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.0),
                child: Container(
                  height: 24.0 * level,
                  decoration: BoxDecoration(
                    color: paused ? scheme.onSurface.withValues(alpha: 0.2) : scheme.primary,
                    borderRadius: BorderRadius.circular(1.0),
                  ),
                ),
              ),
            ),
          if (levels.length < 64) const Spacer(),
        ],
      ),
    );
  }
}

class _AudioRow extends StatelessWidget {
  const _AudioRow({
    required this.item,
    required this.active,
    required this.playing,
    required this.position,
    required this.duration,
    required this.rate,
    required this.onToggle,
    required this.onSeek,
    required this.onRate,
    required this.onAction,
  });

  final MediaItem item;
  final bool active;
  final bool playing;
  final Duration position;
  final Duration duration;
  final double rate;
  final VoidCallback onToggle;
  final ValueChanged<Duration> onSeek;
  final ValueChanged<double> onRate;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double maxSeconds = duration.inMilliseconds == 0 ? 1.0 : duration.inMilliseconds.toDouble();
    final double value = position.inMilliseconds.clamp(0, maxSeconds).toDouble();

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: active ? theme.colorScheme.primary.withValues(alpha: 0.4) : theme.dividerColor,
        ),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                tooltip: playing ? 'Pause' : 'Play',
                onPressed: onToggle,
                icon: Icon(
                  playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                  size: 30.0,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 4.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      '${_fmt(duration)} · ${item.sizeLabel} · ${formatNoteDate(item.createdAt)}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              if (item.isFavorite)
                const Padding(
                  padding: EdgeInsets.only(right: 4.0),
                  child: Icon(Icons.star_rounded, size: 14.0, color: AppPalette.warning),
                ),
              PopupMenuButton<String>(
                tooltip: 'Actions',
                iconSize: 18.0,
                onSelected: onAction,
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  if (item.noteId == null)
                    const PopupMenuItem<String>(value: 'attach', child: Text('Attach to note')),
                  const PopupMenuItem<String>(value: 'open', child: Text('Open with system app')),
                  PopupMenuItem<String>(
                    value: 'favorite',
                    child: Text(item.isFavorite ? 'Remove favorite' : 'Add to favorites'),
                  ),
                  const PopupMenuItem<String>(value: 'rename', child: Text('Rename')),
                  const PopupMenuDivider(),
                  const PopupMenuItem<String>(value: 'delete', child: Text('Remove')),
                ],
              ),
            ],
          ),
          if (active)
            Padding(
              padding: const EdgeInsets.only(left: 8.0, right: 8.0, bottom: 4.0),
              child: Row(
                children: <Widget>[
                  Text(_fmt(position), style: theme.textTheme.labelSmall),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3.0,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.0),
                      ),
                      child: Slider(
                        min: 0.0,
                        max: maxSeconds,
                        value: value,
                        onChanged: (double seconds) =>
                            onSeek(Duration(milliseconds: seconds.round())),
                      ),
                    ),
                  ),
                  Text(_fmt(duration), style: theme.textTheme.labelSmall),
                  const SizedBox(width: AppSpacing.xs),
                  PopupMenuButton<double>(
                    tooltip: 'Playback speed',
                    padding: EdgeInsets.zero,
                    onSelected: onRate,
                    itemBuilder: (BuildContext context) => <PopupMenuEntry<double>>[
                      for (final double speed in <double>[0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                        PopupMenuItem<double>(
                          value: speed,
                          child: Text('${speed}x', style: TextStyle(fontWeight: speed == rate ? FontWeight.w700 : null)),
                        ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: theme.dividerColor),
                      ),
                      child: Text('${rate}x', style: theme.textTheme.labelSmall),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _fmt(Duration value) {
    final int minutes = value.inMinutes;
    final int seconds = value.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}
