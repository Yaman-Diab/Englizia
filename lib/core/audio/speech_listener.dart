import 'dart:async';

import 'package:englizia/core/audio/hush.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/audio/voice_recorder.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Turns what the learner says into text, for a sentence to repeat. On the
/// phone only text comes out; with the cloud's speech to text the try is
/// recorded, sent once, and kept on the phone until the next one, for «قارن»
/// (S §7.5, §9). Screens depend on this interface, so the package and the
/// engine change in one place (ADR 13).
abstract interface class SpeechListener {
  /// Listens until [silence] passes, [limit] is reached or [stop] is called,
  /// and returns what it understood: empty when it heard nothing, null when the
  /// phone can't do this at all. [onLevel] gets the microphone's level, 0 to 1.
  /// [target] says what the try is of; only a try with one may go to the
  /// cloud. [onWords] gets the words so far while they are said, where the
  /// engine gives them; [onEnded] says it stopped listening, and what it heard
  /// is on its way.
  Future<String?> listen({
    required Duration silence,
    required Duration limit,
    required void Function(double level) onLevel,
    SpeechTarget? target,
    void Function(String words)? onWords,
    void Function()? onEnded,
  });

  /// Ends the listening now; what was heard so far still counts.
  Future<void> stop();

  /// The screen that spoke is closed: nothing stays open for its next try.
  Future<void> release();

  /// The last try's recording, when it was recorded; deleted at the next.
  Recording? get lastTry;

  /// The last try gave nothing because of the engine or the connection, not
  /// because nothing was said: the learner isn't told to speak up.
  bool get lost;
}

/// On the phone's own speech engine. It is told when the learner is done by
/// the voice as well as the words: an engine without a connection gives its
/// words late, and would be stopped in the middle of a sentence.
final class DeviceSpeechListener implements SpeechListener {
  DeviceSpeechListener([SpeechToText? speech])
    : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  Completer<String?>? _done;
  void Function(String words)? _onWords;
  void Function()? _onEnded;
  Hush? _hush;
  Timer? _finalWords;
  var _words = '';
  var _lost = false;

  /// English sentences, whatever the app's or the phone's language.
  static const _locale = 'en_US';

  /// The engines report roughly -2 to 10.
  static const _quietest = -2.0;
  static const _loudest = 10.0;

  /// The engine corrects and completes its words after it stops.
  static const _finalWait = Duration(milliseconds: 1500);

  /// With no new word for this many silences it ends, whatever the level: a
  /// loud room never reads as quiet.
  static const _wordless = 2.5;

  /// The engine heard, and there was nothing to understand.
  static const _nothingSaid = {'error_no_match', 'error_speech_timeout'};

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
    final done = _done = Completer<String?>();
    _words = '';
    _lost = false;
    _onWords = onWords;
    _onEnded = onEnded;
    try {
      final ready = await _speech.initialize(
        onStatus: (status) {
          if (status == SpeechToText.doneStatus) _wrapUp();
        },
        onError: (error) {
          AppLogger.info('Speech ended: ${error.errorMsg}');
          _lost = _words.isEmpty && !_nothingSaid.contains(error.errorMsg);
          _finish();
        },
      );
      if (!ready) {
        _done = null;
        return null;
      }
      // Stopped before the engine was ready.
      if (_finalWords != null || _done != done) return done.future;
      final hush = _hush = Hush(
        silence: silence,
        onEnd: () => unawaited(stop()),
      );
      await _speech.listen(
        onResult: _onResult,
        onSoundLevelChange: (reported) {
          final level = ((reported - _quietest) / (_loudest - _quietest)).clamp(
            0.0,
            1.0,
          );
          onLevel(level);
          if (_hush == hush) hush.hear(level);
        },
        listenOptions: SpeechListenOptions(
          listenFor: limit,
          pauseFor: silence * _wordless,
          localeId: _locale,
          listenMode: ListenMode.dictation,
          autoPunctuation: false,
          cancelOnError: true,
        ),
      );
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Speech recognition failed');
      _hush = null;
      _done = null;
      return null;
    }
    return done.future;
  }

  void _onResult(SpeechRecognitionResult result) {
    if (_done == null) return;
    final words = result.recognizedWords;
    if (words.isNotEmpty && words != _words) {
      _words = words;
      _hush?.words();
      _onWords?.call(words);
    }
    if (result.finalResult) _finish();
  }

  /// It stopped listening: its last words are still on their way.
  void _wrapUp() {
    if (_done == null || _finalWords != null) return;
    _hush?.cancel();
    _hush = null;
    _finalWords = Timer(_finalWait, _finish);
    _onEnded?.call();
  }

  void _finish() {
    _hush?.cancel();
    _hush = null;
    _finalWords?.cancel();
    _finalWords = null;
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) done.complete(_words);
  }

  @override
  Future<void> stop() async {
    _wrapUp();
    await _speech.stop();
  }

  @override
  Future<void> release() async {}

  /// The phone's engine records nothing.
  @override
  Recording? get lastTry => null;
}
