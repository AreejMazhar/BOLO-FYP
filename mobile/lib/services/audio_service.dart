import 'package:just_audio/just_audio.dart';

/// Playback for reference pronunciations (asset or URL) and the child's own recording.
class AudioService {
  AudioService({AudioPlayer? player}) : _player = player ?? AudioPlayer();
  final AudioPlayer _player;

  Stream<bool> get playingStream =>
      _player.playerStateStream.map((s) => s.playing && s.processingState != ProcessingState.completed);

  /// Returns false when nothing can be played (missing source); never throws to the UI.
  Future<bool> playSource(String? source, {bool soundEnabled = true}) async {
    if (!soundEnabled || source == null || source.isEmpty) return false;
    try {
      await _player.stop();
      if (source.startsWith('http')) {
        await _player.setUrl(source);
      } else if (source.startsWith('assets/')) {
        await _player.setAsset(source);
      } else {
        await _player.setFilePath(source);
      }
      await _player.seek(Duration.zero);
      await _player.play();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Plays a source and completes when playback ends (or immediately if it cannot play).
  Future<bool> playAndWait(String? source, {bool soundEnabled = true}) async {
    final ok = await playSource(source, soundEnabled: soundEnabled);
    if (!ok) return false;
    try {
      await _player.playerStateStream.firstWhere((s) => s.processingState == ProcessingState.completed).timeout(const Duration(seconds: 20));
    } catch (_) {}
    return true;
  }

  Future<void> stop() => _player.stop();
  Future<void> dispose() => _player.dispose();
}
