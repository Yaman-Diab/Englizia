import 'dart:async';
import 'dart:typed_data';

import 'package:englizia/core/audio/hush.dart';
import 'package:englizia/core/audio/live_speech.dart';
import 'package:englizia/core/audio/pcm_sound.dart';
import 'package:englizia/core/audio/record_voice_recorder.dart';
import 'package:englizia/core/audio/speech_listener.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/audio/speech_transcriber.dart';
import 'package:englizia/core/audio/voice_recorder.dart';
import 'package:englizia/core/audio/voice_stream.dart';

/// `system/config`'s `speechToText` (A20.10), for this learner now.
final class CloudSpeech {
  const CloudSpeech({
    this.on = false,
    this.fallbackToDevice = true,
    this.conversations = false,
    this.live = false,
  });

  /// `mode: cloud`, and a full account of a grown learner: never a guest, a
  /// trial or a child (contract §6.13 (1), NFR-05).
  final bool on;

  /// `cloudFallbackToDevice`: when the cloud fails, the phone hears the
  /// next try.
  final bool fallbackToDevice;

  /// The server hears an AI conversation too (N-39: `conversation` is in the
  /// answer).
  final bool conversations;

  /// `conversation.liveTranscription`: its words come while they are said.
  final bool live;
}

/// The learner's try to the cloud's speech to text when the panel says so
/// (FR-A18-01), else to the phone's engine. A try in the cloud is recorded,
/// stops after the same silence, goes once to the server, and its file
/// stays on the phone until the next try, for «قارن». A child's never does.
///
/// A conversation's words come while they are said ([LiveSpeech], ADR 35), the
/// sound kept in memory until they are final. When that way breaks, the same
/// sound is sent whole, so the learner never says a sentence twice for it.
final class CloudSpeechListener implements SpeechListener {
  CloudSpeechListener({
    required SpeechListener device,
    required VoiceRecorder recorder,
    required SpeechTranscriber transcriber,
    required Future<CloudSpeech> Function() settings,
    required Future<bool> Function() online,
    required LiveSpeech live,
    required VoiceStream voice,
    this.tail = const Duration(milliseconds: 300),
    this.rest = const Duration(minutes: 2),
  }) : _device = device,
       _recorder = recorder,
       _transcriber = transcriber,
       _settings = settings,
       _online = online,
       _live = live,
       _voice = voice;

  final SpeechListener _device;
  final VoiceRecorder _recorder;
  final SpeechTranscriber _transcriber;
  final Future<CloudSpeech> Function() _settings;
  final Future<bool> Function() _online;
  final LiveSpeech _live;
  final VoiceStream _voice;

  /// The press comes on the last word: this much more is heard after it.
  final Duration tail;

  /// After a failure the phone hears the tries for this long: each one the
  /// cloud loses is a sentence the learner says again.
  final Duration rest;

  /// The cloud refused this learner for now: the phone hears the rest of
  /// this run.
  var _refused = false;

  /// The server gives no live words in this run: a conversation is recorded.
  var _liveOff = false;

  /// Runs while the cloud is left alone after a failure.
  Timer? _resting;

  var _lost = false;

  Recording? _last;
  Completer<void>? _stopped;

  /// The microphone of the sentence before, still closing.
  Future<void>? _closing;
  var _onDevice = false;
  var _isLive = false;

  /// Its screen closed while it was said: the sentence goes nowhere.
  var _released = false;

  @override
  Recording? get lastTry => _last;

  @override
  bool get lost => _lost;

  @override
  Future<String?> listen({
    required Duration silence,
    required Duration limit,
    required void Function(double level) onLevel,
    SpeechTarget? target,
    void Function(String words)? onWords,
    void Function()? onEnded,
  }) async {
    await _closing;
    await _forget();
    _lost = false;
    final settings = await _settings();
    final attempt = _Try(silence, limit, onLevel, onWords, onEnded);
    final conversation = target?.conversationId;
    final cloud =
        target != null &&
        !target.kids &&
        settings.on &&
        (conversation == null || settings.conversations) &&
        !_refused &&
        !(_resting?.isActive ?? false) &&
        // Without a connection the whole sentence would be recorded for
        // nothing.
        (!settings.fallbackToDevice || await _online());
    if (!cloud) return _onPhone(attempt);
    return conversation != null && settings.live && !_liveOff
        ? _spoken(attempt, target, conversation, settings)
        : _recorded(attempt, target, settings);
  }

  Future<String?> _recorded(
    _Try attempt,
    SpeechTarget target,
    CloudSpeech settings,
  ) async {
    final stopped = _stopped = Completer<void>();
    final hush = _hush(attempt.silence, stopped);
    final started = await _recorder.start(
      onLevel: (level) {
        attempt.onLevel(level);
        hush.hear(level);
      },
    );
    if (!started) {
      _stopped = null;
      return _onPhone(attempt);
    }
    final longest = ApiSpeechTranscriber.longestOf(target);
    final timeout = Timer(
      attempt.limit < longest ? attempt.limit : longest,
      hush.end,
    );
    await stopped.future;
    timeout.cancel();
    hush.cancel();
    _stopped = null;
    attempt.onEnded?.call();
    final recording = await _recorder.stop();
    if (recording == null) return '';
    if (!hush.spoke) {
      await _recorder.delete(recording);
      return '';
    }
    _last = recording;
    final heard = await _transcriber.transcribe(recording, target);
    // Nothing plays a conversation's sentence again.
    if (target.conversationId != null) await _forget();
    return _textOf(heard, settings);
  }

  /// A conversation's sentence, its words on the screen as they are said.
  Future<String?> _spoken(
    _Try attempt,
    SpeechTarget target,
    String conversation,
    CloudSpeech settings,
  ) async {
    final stopped = _stopped = Completer<void>();
    _isLive = true;
    _released = false;
    final microphone = await _voice.start();
    if (microphone == null) {
      _stopped = null;
      _isLive = false;
      return _onPhone(attempt);
    }
    // The server hears the end; this is for when it doesn't.
    final hush = _hush(attempt.silence * 2, stopped);
    final kept = BytesBuilder(copy: false);
    final sound = StreamController<Uint8List>();
    final hearing = microphone.listen((pcm) {
      kept.add(pcm);
      sound.add(pcm);
      final level = RecordVoiceRecorder.levelOf(PcmSound.peak(pcm));
      attempt.onLevel(level);
      hush.hear(level);
    }, onError: (Object _) => hush.end());
    final timeout = Timer(attempt.limit, hush.end);
    final closed = _closing = stopped.future.then((_) async {
      timeout.cancel();
      hush.cancel();
      _stopped = null;
      _isLive = false;
      attempt.onEnded?.call();
      await _voice.stop();
      await hearing.cancel();
      unawaited(sound.close());
    });

    final outcome = await _live.hear(
      conversation,
      sound.stream,
      silence: attempt.silence,
      onWords: (words) => attempt.onWords?.call(words),
      onEnded: hush.end,
    );
    var words = '';
    switch (outcome) {
      case LiveHeard(:final text, :final secondsLeft):
        hush.end();
        await closed;
        if (secondsLeft != null && secondsLeft <= 0) _refused = true;
        return text;
      case LiveRefused(:final code)
          when ApiSpeechTranscriber.forNow.contains(code):
        final still = !stopped.isCompleted;
        hush.end();
        await closed;
        if (settings.fallbackToDevice) {
          _refused = true;
          // Refused as the learner began: the phone hears the rest.
          if (still) return _onPhone(attempt);
        }
        _lost = true;
        return '';
      case LiveRefused(:final code):
        if (code != 'speech.live_busy') _liveOff = true;
      case LiveLost(words: final heard):
        words = heard;
    }
    if (_released) hush.end();
    // The learner may still be speaking: heard to the end, then sent whole.
    hush.silence = attempt.silence;
    await closed;
    if (_released || !hush.spoke && words.isEmpty) return '';
    final text = _textOf(
      await _transcriber.transcribeSound(kept.takeBytes(), target),
      settings,
    );
    if (text.isNotEmpty || words.isEmpty) return text;
    _lost = false;
    return words;
  }

  String _textOf(Transcription heard, CloudSpeech settings) {
    switch (heard) {
      case Transcribed(:final text, :final secondsLeft):
        if (secondsLeft != null && secondsLeft <= 0) _refused = true;
        return text;
      case NotTranscribed(:final forNow):
        _lost = true;
        if (settings.fallbackToDevice) {
          if (forNow) {
            _refused = true;
          } else {
            _resting?.cancel();
            _resting = Timer(rest, () {});
          }
        }
        return '';
    }
  }

  Hush _hush(Duration silence, Completer<void> stopped) => Hush(
    silence: silence,
    onEnd: () {
      if (!stopped.isCompleted) stopped.complete();
    },
  );

  Future<String?> _onPhone(_Try attempt) async {
    _onDevice = true;
    try {
      return await _device.listen(
        silence: attempt.silence,
        limit: attempt.limit,
        onLevel: attempt.onLevel,
        onWords: attempt.onWords,
        onEnded: attempt.onEnded,
      );
    } finally {
      _lost = _device.lost;
      _onDevice = false;
    }
  }

  @override
  Future<void> stop() async {
    if (_onDevice) return _device.stop();
    final stopped = _stopped;
    if (stopped == null) return;
    if (_isLive) await Future<void>.delayed(tail);
    if (!stopped.isCompleted) stopped.complete();
  }

  @override
  Future<void> release() {
    _released = true;
    return _live.release();
  }

  Future<void> _forget() async {
    final last = _last;
    _last = null;
    if (last != null) await _recorder.delete(last);
  }
}

/// What a try is listened to with.
final class _Try {
  const _Try(
    this.silence,
    this.limit,
    this.onLevel,
    this.onWords,
    this.onEnded,
  );

  final Duration silence;
  final Duration limit;
  final void Function(double level) onLevel;
  final void Function(String words)? onWords;
  final void Function()? onEnded;
}
