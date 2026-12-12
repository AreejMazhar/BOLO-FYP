import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../core/errors/app_exception.dart';

enum MicPermission { granted, denied, permanentlyDenied }

/// Records mono 16 kHz WAV into the app's temporary directory. Files are deleted after
/// submission or discard; nothing is kept on the device long-term.
class RecordingService {
  RecordingService({AudioRecorder? recorder}) : _recorder = recorder ?? AudioRecorder();
  final AudioRecorder _recorder;
  String? _currentPath;

  static const maxDuration = Duration(seconds: 12);

  Stream<double> amplitude() => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 120))
      .map((a) => ((a.current + 50) / 50).clamp(0.0, 1.0).toDouble());

  /// Asks for microphone access only when recording is about to begin.
  Future<MicPermission> ensurePermission() async {
    var status = await Permission.microphone.status;
    if (status.isGranted) return MicPermission.granted;
    status = await Permission.microphone.request();
    if (status.isGranted) return MicPermission.granted;
    if (status.isPermanentlyDenied) return MicPermission.permanentlyDenied;
    return MicPermission.denied;
  }

  Future<void> start() async {
    try {
      final dir = await getTemporaryDirectory();
      _currentPath = '${dir.path}/bolo_attempt_${DateTime.now().millisecondsSinceEpoch}.wav';
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1),
        path: _currentPath!,
      );
    } catch (e) {
      throw AppException('Recording could not start. Please try again.', code: 'record_start', cause: e);
    }
  }

  Future<String?> stop() async {
    try {
      final path = await _recorder.stop();
      return path ?? _currentPath;
    } catch (e) {
      throw AppException('Recording could not be saved.', code: 'record_stop', cause: e);
    }
  }

  Future<void> cancel() async {
    try {
      await _recorder.cancel();
    } catch (_) {}
  }

  static Future<void> discard(String? path) async {
    if (path == null) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  Future<void> dispose() => _recorder.dispose();
}
