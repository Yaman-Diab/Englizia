import 'dart:async';
import 'dart:typed_data';

import 'package:englizia/core/audio/pcm_sound.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:record/record.dart';

/// The microphone as it speaks, for the live words: nothing is written to a
/// file. Screens never use it; `CloudSpeechListener` does.
abstract interface class VoiceStream {
  /// The sound from now on, as [PcmSound] has it; null when the phone can't.
  Future<Stream<Uint8List>?> start();

  /// Stops the microphone; the stream ends after its last sound.
  Future<void> stop();
}

/// [VoiceStream] on `record`.
final class RecordVoiceStream implements VoiceStream {
  AudioRecorder? _recorder;

  @override
  Future<Stream<Uint8List>?> start() async {
    try {
      final recorder = _recorder ??= AudioRecorder();
      if (!await recorder.hasPermission(request: false)) return null;
      return await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: PcmSound.rate,
          numChannels: 1,
          noiseSuppress: true,
        ),
      );
    } on Object catch (error) {
      AppLogger.warning('The microphone did not stream: $error');
      return null;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _recorder?.stop();
    } on Object catch (error) {
      AppLogger.warning('The microphone did not stop: $error');
    }
  }
}
