import 'dart:async';

import 'package:englizia/core/audio/speech_listener.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/audio/speech_transcriber.dart';
import 'package:englizia/core/audio/voice_recorder.dart';

/// `system/config`'s `speechToText` (A20.10), for this learner now.
final class CloudSpeech {
  const CloudSpeech({this.on = false, this.fallbackToDevice = true});

  /// `mode: cloud`, and a full account of a grown learner: never a guest, a
  /// trial or a child (contract §6.13 (1), NFR-05).
  final bool on;

  /// `cloudFallbackToDevice`: when the cloud fails, the phone hears the
  /// next try.
  final bool fallbackToDevice;
}

/// The learner's try to the cloud's speech to text when the panel says so
/// (FR-A18-01), else to the phone's engine. A try in the cloud is recorded,
/// stops after the same silence, goes once to the server, and its file
/// stays on the phone until the next try, for «قارن». A child's never does.
final class CloudSpeechListener implements SpeechListener {
  CloudSpeechListener({
    required SpeechListener device,
    required VoiceRecorder recorder,
    required SpeechTranscriber transcriber,
    required Future<CloudSpeech> Function() settings,
    this.voiced = .3,
    this.quiet = .18,
  }) : _device = device,
       _recorder = recorder,
       _transcriber = transcriber,
       _settings = settings;

  final SpeechListener _device;
  final VoiceRecorder _recorder;
  final SpeechTranscriber _transcriber;
  final Future<CloudSpeech> Function() _settings;

  /// A level above which the learner is speaking.
  final double voiced;

  /// A level under which the room is quiet again.
  final double quiet;

  /// The cloud refused this learner for now: the phone hears the rest of
  /// this run.
  var _refused = false;

  /// The cloud failed once: the phone hears the next try.
  var _deviceNext = false;

  Recording? _last;
  Completer<void>? _stopped;
  var _onDevice = false;

  @override
  Recording? get lastTry => _last;

  @override
  Future<String?> listen({
    required Duration silence,
    required Duration limit,
    required void Function(double level) onLevel,
    SpeechTarget? target,
  }) async {
    await _forget();
    final settings = await _settings();
    final cloud =
        target != null &&
        !target.kids &&
        settings.on &&
        !_refused &&
        !_deviceNext;
    _deviceNext = false;
    if (!cloud) return _onPhone(silence, limit, onLevel);

    final stopped = _stopped = Completer<void>();
    var spoke = false;
    Timer? hush;
    void end() {
      if (!stopped.isCompleted) stopped.complete();
    }

    final started = await _recorder.start(
      onLevel: (level) {
        onLevel(level);
        if (level >= voiced) {
          spoke = true;
          hush?.cancel();
          hush = null;
        } else if (spoke && level < quiet) {
          hush ??= Timer(silence, end);
        }
      },
    );
    if (!started) {
      _stopped = null;
      return _onPhone(silence, limit, onLevel);
    }
    final cap = limit < ApiSpeechTranscriber.longest
        ? limit
        : ApiSpeechTranscriber.longest;
    final timeout = Timer(cap, end);
    await stopped.future;
    timeout.cancel();
    hush?.cancel();
    _stopped = null;
    final recording = await _recorder.stop();
    if (recording == null) return '';
    if (!spoke) {
      await _recorder.delete(recording);
      return '';
    }
    _last = recording;
    switch (await _transcriber.transcribe(recording, target)) {
      case Transcribed(:final text, :final secondsLeft):
        if (secondsLeft != null && secondsLeft <= 0) _refused = true;
        return text;
      case NotTranscribed(:final forNow):
        if (settings.fallbackToDevice) {
          if (forNow) {
            _refused = true;
          } else {
            _deviceNext = true;
          }
        }
        return '';
    }
  }

  Future<String?> _onPhone(
    Duration silence,
    Duration limit,
    void Function(double level) onLevel,
  ) async {
    _onDevice = true;
    try {
      return await _device.listen(
        silence: silence,
        limit: limit,
        onLevel: onLevel,
      );
    } finally {
      _onDevice = false;
    }
  }

  @override
  Future<void> stop() async {
    if (_onDevice) return _device.stop();
    final stopped = _stopped;
    if (stopped != null && !stopped.isCompleted) stopped.complete();
  }

  Future<void> _forget() async {
    final last = _last;
    _last = null;
    if (last != null) await _recorder.delete(last);
  }
}
