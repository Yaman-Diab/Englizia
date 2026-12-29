import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:englizia/core/audio/voice_recorder.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// [VoiceRecorder] on `record` (owner's choice, 2026-12-29): mono AAC in an
/// m4a file in the phone's temporary folder, which the server's speech to
/// text takes, small enough for its 2 MB.
final class RecordVoiceRecorder implements VoiceRecorder {
  AudioRecorder? _recorder;
  StreamSubscription<Amplitude>? _levels;
  Stopwatch? _since;
  var _cleared = false;

  /// A quiet room reads about -60 dBFS, a voice near the phone about -15.
  static double levelOf(double dbfs) =>
      ((dbfs + 55) / 40).clamp(0.0, 1.0).toDouble();

  @override
  Future<bool> start({required void Function(double level) onLevel}) async {
    try {
      final recorder = _recorder ??= AudioRecorder();
      if (!await recorder.hasPermission(request: false)) return false;
      final folder = Directory(
        '${(await getTemporaryDirectory()).path}/recordings',
      );
      if (!_cleared) {
        // A try left by a run that ended suddenly goes before the first.
        _cleared = true;
        if (folder.existsSync()) await folder.delete(recursive: true);
      }
      await folder.create(recursive: true);
      final name = '${DateTime.now().microsecondsSinceEpoch}.m4a';
      await recorder.start(
        const RecordConfig(
          bitRate: 48000,
          sampleRate: 16000,
          numChannels: 1,
          noiseSuppress: true,
        ),
        path: '${folder.path}/$name',
      );
      _since = Stopwatch()..start();
      await _levels?.cancel();
      _levels = recorder
          .onAmplitudeChanged(const Duration(milliseconds: 100))
          .listen(
            (amplitude) => onLevel(levelOf(math.max(-160, amplitude.current))),
          );
      return true;
    } on Object catch (error) {
      AppLogger.warning('The recorder did not start: $error');
      return false;
    }
  }

  @override
  Future<Recording?> stop() async {
    await _levels?.cancel();
    _levels = null;
    final length = _since?.elapsed;
    _since = null;
    try {
      final path = await _recorder?.stop();
      if (path == null || length == null) return null;
      return Recording(Uri.file(path), length);
    } on Object catch (error) {
      AppLogger.warning('The recorder did not stop: $error');
      return null;
    }
  }

  @override
  Future<void> delete(Recording recording) async {
    try {
      final file = File.fromUri(recording.file);
      if (file.existsSync()) await file.delete();
    } on Object catch (error) {
      AppLogger.debug('A recording was not deleted: $error');
    }
  }
}
