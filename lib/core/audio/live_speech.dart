import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:englizia/core/audio/pcm_sound.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';

/// How a sentence heard live ended.
sealed class LiveOutcome {
  const LiveOutcome();
}

/// The server's final [text]; empty when nothing was said. [secondsLeft] of
/// today's cloud time are left.
final class LiveHeard extends LiveOutcome {
  const LiveHeard(this.text, {this.secondsLeft});

  final String text;
  final double? secondsLeft;
}

/// The server takes no live words now, for the reason in [code].
final class LiveRefused extends LiveOutcome {
  const LiveRefused(this.code);

  final String code;
}

/// The line or the service broke; [words] had been heard until then.
final class LiveLost extends LiveOutcome {
  const LiveLost(this.words);

  final String words;
}

/// The learner's words while they speak.
abstract interface class LiveSpeech {
  /// Sends [sound] (as [PcmSound] has it, from the press on) until it ends or
  /// the server hears the learner stop, after [silence]. [onWords] gets the
  /// whole text so far each time, whose earlier words may change; [onEnded]
  /// says the server heard the end, so the microphone can close.
  Future<LiveOutcome> hear(
    String conversationId,
    Stream<Uint8List> sound, {
    required Duration silence,
    required void Function(String words) onWords,
    required void Function() onEnded,
  });

  /// The conversation is over: its connection closes.
  Future<void> release();
}

/// `GET /api/v1/app/speech/live` as a WebSocket (contract §6.22 (2), backend
/// N-39): one connection for a whole conversation, opened at its first
/// sentence. The sound goes as μ-law, 16 KB a second.
final class SocketLiveSpeech implements LiveSpeech {
  SocketLiveSpeech(
    this._client, {
    this.openTimeout = const Duration(seconds: 4),
    this.finalTimeout = const Duration(seconds: 10),
  });

  final ApiClient _client;

  /// No connection by then: the sentence goes another way.
  final Duration openTimeout;

  /// The server's last words come 8 s after the end at most.
  final Duration finalTimeout;

  /// 100 ms: the longest one message should be.
  static const _frame = PcmSound.bytesPerSecond ~/ 10;

  WebSocket? _socket;
  String? _of;
  Future<WebSocket>? _opening;
  _Sentence? _sentence;
  var _count = 0;

  @override
  Future<LiveOutcome> hear(
    String conversationId,
    Stream<Uint8List> sound, {
    required Duration silence,
    required void Function(String words) onWords,
    required void Function() onEnded,
  }) async {
    _sentence?.lose();
    final sentence = _sentence = _Sentence('u${_count++}', onWords, onEnded);
    // What is said while the connection opens waits here.
    final waiting = <Object>[];
    // Kept for the next sentence, and closed by [release].
    // ignore: close_sinks
    WebSocket? open;
    void send(Object message) =>
        open == null ? waiting.add(message) : open.add(message);

    Timer? patience;
    final listening = sound.listen(
      (pcm) {
        if (sentence.ended) return;
        for (var at = 0; at < pcm.length; at += _frame) {
          send(
            PcmSound.muLaw(
              Uint8List.sublistView(pcm, at, math.min(at + _frame, pcm.length)),
            ),
          );
        }
      },
      onDone: () {
        if (!sentence.ended) send(jsonEncode(const {'type': 'stop'}));
        patience = Timer(finalTimeout, sentence.lose);
      },
    );
    try {
      // ignore: close_sinks
      final socket = await _connection(conversationId);
      // Let go while it opened: only a sentence after it may use it.
      if (sentence.ended) {
        if (_sentence == null || _sentence == sentence) await release();
        return await sentence.outcome;
      }
      socket.add(
        jsonEncode({
          'type': 'start',
          'utteranceId': sentence.id,
          'autoStop': true,
          'silenceMs': silence.inMilliseconds.clamp(800, 5000),
        }),
      );
      waiting.forEach(socket.add);
      waiting.clear();
      open = socket;
      return await sentence.outcome;
    } on ApiException catch (error) {
      AppLogger.info('No live words: ${error.code}');
      return LiveRefused(error.code ?? '');
    } on Exception catch (error) {
      AppLogger.info('No live words: $error');
      return const LiveLost('');
    } finally {
      patience?.cancel();
      unawaited(listening.cancel());
      if (_sentence == sentence) _sentence = null;
    }
  }

  Future<WebSocket> _connection(String conversationId) async {
    // ignore: close_sinks
    final kept = _socket;
    if (_of == conversationId) {
      if (kept != null) return kept;
      if (_opening case final opening?) return opening;
    }
    _socket = null;
    unawaited(kept?.close(WebSocketStatus.normalClosure));
    _of = conversationId;
    final opening = _opening = _open(conversationId);
    try {
      return await opening;
    } finally {
      if (_opening == opening) _opening = null;
    }
  }

  Future<WebSocket> _open(String conversationId) async {
    // ignore: close_sinks
    final socket = await _client.openSocket(
      ApiEndpoints.speechLive,
      query: {
        'conversationId': conversationId,
        'codec': 'mulaw',
        'sampleRate': PcmSound.rate,
      },
      timeout: openTimeout,
    );
    socket
      // A line that died without a word is found out.
      ..pingInterval = const Duration(seconds: 20)
      ..listen(
        _onMessage,
        onError: (Object _) {},
        onDone: () {
          if (_socket != socket) return;
          _socket = null;
          _sentence?.lose();
        },
      );
    return _socket = socket;
  }

  void _onMessage(Object? message) {
    final sentence = _sentence;
    if (message is! String || sentence == null) return;
    final Map<String, Object?> json;
    try {
      json = asJsonMap(jsonDecode(message));
    } on FormatException {
      return;
    }
    // Words of a sentence before this one aren't this one's.
    final of = json.readString('utteranceId');
    if (of != null && of != sentence.id) return;
    switch (json.readString('type')) {
      case 'partial':
        sentence.partial(json.readString('text') ?? '');
      case 'speech_stopped':
        sentence.end();
      case 'final':
        sentence.finish(
          LiveHeard(
            json.readString('text') ?? '',
            secondsLeft: json.readDouble('remainingSecondsToday'),
          ),
        );
      case 'cancelled':
        sentence.lose();
      case 'error':
        switch (json.readString('code')) {
          // A frame it couldn't read: the sentence goes on.
          case 'speech.audio_format' || 'validation.failed':
            break;
          case 'speech.provider_failed' || null:
            sentence.lose();
          case final code:
            sentence.finish(LiveRefused(code));
        }
    }
  }

  @override
  Future<void> release() async {
    final socket = _socket;
    _socket = null;
    _of = null;
    _sentence?.lose();
    await socket?.close(WebSocketStatus.normalClosure);
  }
}

final class _Sentence {
  _Sentence(this.id, this._onWords, this._onEnded);

  final String id;
  final void Function(String words) _onWords;
  final void Function() _onEnded;
  final _outcome = Completer<LiveOutcome>();
  var _words = '';

  /// The server listens to no more of it.
  var ended = false;

  Future<LiveOutcome> get outcome => _outcome.future;

  void partial(String words) {
    if (_outcome.isCompleted) return;
    _words = words;
    _onWords(words);
  }

  void end() {
    if (ended) return;
    ended = true;
    _onEnded();
  }

  void finish(LiveOutcome outcome) {
    ended = true;
    if (!_outcome.isCompleted) _outcome.complete(outcome);
  }

  void lose() => finish(LiveLost(_words));
}
