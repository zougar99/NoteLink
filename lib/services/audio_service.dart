import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';

/// Thin wrapper around the native recorder and player.
///
/// Keeping this in one place makes the audio screen testable in structure and
/// avoids scattering plugin calls through the UI.
class AudioService {
  AudioService();

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  // ---------------------------------------------------------------------------
  // Recording
  // ---------------------------------------------------------------------------

  Future<bool> hasPermission() => _recorder.hasPermission();

  Future<void> startRecording(String path) {
    return _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
        numChannels: 1,
      ),
      path: path,
    );
  }

  Future<void> pauseRecording() => _recorder.pause();

  Future<void> resumeRecording() => _recorder.resume();

  Future<String?> stopRecording() => _recorder.stop();

  Future<void> cancelRecording() async {
    await _recorder.stop();
  }

  /// Real microphone levels (dBFS) used to draw the live waveform bars.
  Stream<Amplitude> amplitudes() =>
      _recorder.onAmplitudeChanged(const Duration(milliseconds: 120));

  // ---------------------------------------------------------------------------
  // Playback
  // ---------------------------------------------------------------------------

  Stream<Duration> get positionStream => _player.onPositionChanged;
  Stream<Duration> get durationStream => _player.onDurationChanged;
  Stream<PlayerState> get stateStream => _player.onPlayerStateChanged;
  Stream<void> get completeStream => _player.onPlayerComplete;

  bool get isPlaying => _player.state == PlayerState.playing;

  Future<void> playFile(String path) async {
    await _player.stop();
    await _player.play(DeviceFileSource(path));
    await _player.setPlaybackRate(1.0);
  }

  Future<void> pause() => _player.pause();

  Future<void> resume() => _player.resume();

  Future<void> stop() => _player.stop();

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> setRate(double rate) => _player.setPlaybackRate(rate);

  Future<void> dispose() async {
    try {
      await _recorder.dispose();
    } catch (_) {
      // Ignore a recorder that was never started.
    }
    await _player.dispose();
  }
}
