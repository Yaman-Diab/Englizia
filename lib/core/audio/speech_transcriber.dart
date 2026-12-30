import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:englizia/core/audio/pcm_sound.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/audio/voice_recorder.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';

/// What the cloud made of a recording.
sealed class Transcription {
  const Transcription();
}

/// [text] was heard; [secondsLeft] of today's cloud time are left.
final class Transcribed extends Transcription {
  const Transcribed(this.text, {this.secondsLeft});

  final String text;
  final double? secondsLeft;
}

/// Not heard. [forNow]: the cloud won't take this learner's voice for a
/// while (off, not for this account or lesson, the day's or month's limit),
/// so the phone hears the next tries; otherwise only this one was lost.
final class NotTranscribed extends Transcription {
  const NotTranscribed({required this.forNow});

  final bool forNow;
}

abstract interface class SpeechTranscriber {
  Future<Transcription> transcribe(Recording recording, SpeechTarget target);

  /// The same for sound kept in memory, as [PcmSound] has it.
  Future<Transcription> transcribeSound(Uint8List pcm, SpeechTarget target);
}

/// `POST /api/v1/app/speech/transcriptions` (contract §6.13): the sound and
/// what it is of. The server keeps the sound in memory only, then forgets it.
final class ApiSpeechTranscriber implements SpeechTranscriber {
  const ApiSpeechTranscriber(this._client);

  final ApiClient _client;

  /// The server's limit on a recording's length: a conversation's is longer.
  static Duration longestOf(SpeechTarget target) =>
      target.conversationId == null
      ? const Duration(seconds: 30)
      : const Duration(seconds: 60);

  /// The refusals that last, whichever way the voice goes.
  static const forNow = {
    'speech.cloud_off',
    'speech.account_not_allowed',
    'speech.kids_mode',
    'speech.daily_limit',
    'speech.monthly_budget',
    'speech.not_speaking',
  };

  @override
  Future<Transcription> transcribe(Recording recording, SpeechTarget target) =>
      _send(
        () => MultipartFile.fromFile(
          recording.file.toFilePath(),
          filename: 'try.m4a',
          contentType: DioMediaType('audio', 'mp4'),
        ),
        recording.length,
        target,
      );

  @override
  Future<Transcription> transcribeSound(Uint8List pcm, SpeechTarget target) {
    // A moment over the limit would have the server refuse it all.
    final most = longestOf(target).inSeconds * PcmSound.bytesPerSecond;
    final sound = pcm.length > most ? Uint8List.sublistView(pcm, 0, most) : pcm;
    return _send(
      () async => MultipartFile.fromBytes(
        PcmSound.wav(sound),
        filename: 'try.wav',
        contentType: DioMediaType('audio', 'wav'),
      ),
      PcmSound.lengthOf(sound),
      target,
    );
  }

  Future<Transcription> _send(
    Future<MultipartFile> Function() audio,
    Duration length,
    SpeechTarget target,
  ) async {
    final ms = length.inMilliseconds.clamp(1, longestOf(target).inMilliseconds);
    try {
      final data = asJsonMap(
        await _client.post(
          ApiEndpoints.speechTranscriptions,
          data: FormData.fromMap({
            'audio': await audio(),
            'durationMs': '$ms',
            'conversationId': ?target.conversationId,
            'lessonVersionId': ?target.lessonVersionId,
            'questionVersionId': ?target.questionVersionId,
            'itemId': ?target.itemId,
          }),
        ),
      );
      final seconds = data.readDouble('remainingSecondsToday');
      return Transcribed(data.readString('text') ?? '', secondsLeft: seconds);
    } on ApiException catch (error) {
      AppLogger.info('The cloud did not hear it: ${error.code}');
      return NotTranscribed(forNow: forNow.contains(error.code));
    } on Exception catch (error) {
      AppLogger.info('The cloud could not be reached: $error');
      return const NotTranscribed(forNow: false);
    }
  }
}
