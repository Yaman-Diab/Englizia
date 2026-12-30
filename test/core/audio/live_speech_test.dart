import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:englizia/core/audio/live_speech.dart';
import 'package:englizia/core/audio/pcm_sound.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/network/upgrade_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

/// `speech/live` on this computer: what the app sends is kept, and the test
/// answers.
class _Server {
  _Server._(this._http);

  static Future<_Server> start() async {
    final server = _Server._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    );
    server._http.listen(server._answer);
    return server;
  }

  final HttpServer _http;
  final asked = <HttpRequest>[];
  final sockets = <WebSocket>[];
  final commands = <Map<String, Object?>>[];
  var sound = 0;
  var closed = 0;

  /// Refuses the next connections with this.
  (int, String)? refusal;

  /// Never answers.
  var silent = false;

  String get url => 'http://127.0.0.1:${_http.port}';

  Future<void> _answer(HttpRequest request) async {
    asked.add(request);
    if (silent) return;
    if (refusal case (final status, final code)?) {
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(
          jsonEncode({
            'statusCode': status,
            'message': 'm',
            'data': null,
            'error': {'code': code, 'details': <Object?>[]},
            'traceId': 't',
          }),
        );
      await request.response.close();
      return;
    }
    final socket = await WebSocketTransformer.upgrade(request);
    sockets.add(socket);
    socket.listen((message) {
      if (message is String) {
        commands.add((jsonDecode(message) as Map).cast<String, Object?>());
      } else {
        sound += (message as List<int>).length;
      }
    }, onDone: () => closed++);
    say({'type': 'ready', 'remainingSecondsToday': 175.8, 'maxSeconds': 60});
  }

  void say(Map<String, Object?> message) =>
      sockets.last.add(jsonEncode(message));

  Future<void> stop() => _http.close(force: true);
}

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(done(), isTrue);
}

void main() {
  late _Server server;
  late ApiClient client;
  late SocketLiveSpeech live;
  late StreamController<Uint8List> sound;
  late List<String> words;
  var ended = 0;

  setUp(() async {
    server = await _Server.start();
    final dio = Dio(BaseOptions(baseUrl: server.url));
    dio.httpClientAdapter = UpgradeAdapter(dio.httpClientAdapter);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) =>
            handler.next(options..headers['Authorization'] = 'Bearer token'),
      ),
    );
    client = ApiClient(dio);
    live = SocketLiveSpeech(
      client,
      openTimeout: const Duration(milliseconds: 400),
      finalTimeout: const Duration(milliseconds: 200),
    );
    sound = StreamController<Uint8List>();
    words = [];
    ended = 0;
  });

  tearDown(() async {
    await live.release();
    await server.stop();
  });

  Future<LiveOutcome> hear([StreamController<Uint8List>? of]) => live.hear(
    'c1',
    (of ?? sound).stream,
    silence: const Duration(seconds: 2),
    onWords: words.add,
    onEnded: () => ended++,
  );

  test('a sentence: asked for signed in, its first sound kept while the '
      'connection opens, its words, its end, its last words', () async {
    final heard = hear();
    // 250 ms, said before the server was reached: three messages.
    sound.add(Uint8List(8000));
    await _until(() => server.sound == 4000);

    final asked = server.asked.single;
    expect(asked.uri.path, '/api/v1/app/speech/live');
    expect(asked.uri.queryParameters, {
      'conversationId': 'c1',
      'codec': 'mulaw',
      'sampleRate': '16000',
    });
    expect(asked.headers.value('authorization'), 'Bearer token');
    final start = server.commands.single;
    expect(start, containsPair('type', 'start'));
    expect(start, containsPair('silenceMs', 2000));
    final id = start['utteranceId'];

    server
      ..say({'type': 'started', 'utteranceId': id})
      ..say({'type': 'partial', 'utteranceId': 'old', 'text': 'Not mine'})
      ..say({'type': 'partial', 'utteranceId': id, 'text': 'My name'})
      ..say({'type': 'partial', 'utteranceId': id, 'text': 'My name is Rami'})
      ..say({'type': 'speech_stopped', 'utteranceId': id, 'reason': 'pause'});
    await _until(() => ended == 1);
    expect(words, ['My name', 'My name is Rami']);
    // The server closed the ear: no `stop` for it.
    await sound.close();
    server.say({
      'type': 'final',
      'utteranceId': id,
      'text': 'My name is Rami.',
      'complete': true,
      'seconds': 3.4,
      'remainingSecondsToday': 172.4,
    });

    final outcome = await heard as LiveHeard;
    expect(outcome.text, 'My name is Rami.');
    expect(outcome.secondsLeft, 172.4);
    expect(server.commands, hasLength(1));
  });

  test('one connection for the conversation, closed when it is over', () async {
    for (var i = 0; i < 2; i++) {
      final of = StreamController<Uint8List>();
      final heard = hear(of);
      await _until(() => server.commands.length == i * 2 + 1);
      await of.close();
      await _until(() => server.commands.length == i * 2 + 2);
      expect(server.commands.last, {'type': 'stop'});
      server.say({
        'type': 'final',
        'utteranceId': server.commands[i * 2]['utteranceId'],
        'text': 'Line $i',
      });
      expect((await heard as LiveHeard).text, 'Line $i');
    }
    expect(server.asked, hasLength(1));

    await live.release();
    await _until(() => server.closed == 1);
  });

  test('refused before the connection, or for this sentence', () async {
    server.refusal = (422, 'speech.live_off');
    expect((await hear() as LiveRefused).code, 'speech.live_off');

    server.refusal = null;
    final heard = hear(StreamController());
    await _until(() => server.commands.isNotEmpty);
    server
      ..say({'type': 'error', 'code': 'speech.audio_format'})
      ..say({
        'type': 'error',
        'utteranceId': server.commands.single['utteranceId'],
        'code': 'speech.daily_limit',
        'retryAfterSeconds': 3600,
      });
    expect((await heard as LiveRefused).code, 'speech.daily_limit');
  });

  test('the line cut, the service failing, or no last words: what was heard '
      'stays', () async {
    Future<String> after(void Function(Object? id) breaks) async {
      final of = StreamController<Uint8List>();
      final sentences = server.commands.length;
      final heard = hear(of);
      await _until(() => server.commands.length > sentences);
      final id = server.commands.last['utteranceId'];
      server.say({'type': 'partial', 'utteranceId': id, 'text': 'I want'});
      await _until(() => words.isNotEmpty);
      words.clear();
      breaks(id);
      if (id == null) fail('no sentence');
      final outcome = await heard.timeout(
        const Duration(seconds: 2),
        onTimeout: () => fail('it never ended'),
      );
      return (outcome as LiveLost).words;
    }

    expect(
      await after(
        (id) => server.say({
          'type': 'error',
          'utteranceId': id,
          'code': 'speech.provider_failed',
        }),
      ),
      'I want',
    );
    expect(await after((_) => server.sockets.last.close()), 'I want');
    // The next sentence opens a connection again.
    expect(server.asked, hasLength(1));
    final of = StreamController<Uint8List>();
    final heard = hear(of);
    await _until(() => server.asked.length == 2);
    await of.close();
    expect((await heard as LiveLost).words, '');
  });

  test('a server that doesn\'t answer is left after a moment', () async {
    server.silent = true;
    expect(await hear(), isA<LiveLost>());
  });

  test('let go while it opens: nothing stays open', () async {
    final heard = hear();
    await live.release();
    expect(await heard, isA<LiveLost>());
    await _until(() => server.sockets.isEmpty || server.closed == 1);
  });

  test('the client: a refusal is an ApiException, no server a '
      'NetworkException, and other calls are as before', () async {
    server.refusal = (429, 'speech.live_busy');
    await expectLater(
      client.openSocket('/api/v1/app/speech/live'),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'speech.live_busy'),
      ),
    );
    await expectLater(client.get('/anything'), throwsA(isA<ApiException>()));
    await server.stop();
    await expectLater(
      client.openSocket('/api/v1/app/speech/live'),
      throwsA(isA<NetworkException>()),
    );
  });

  group('the sound', () {
    test('μ-law has G.711\'s values', () {
      Uint8List pcm(List<int> samples) =>
          Int16List.fromList(samples).buffer.asUint8List();
      expect(PcmSound.muLaw(pcm([0, -1, 32767, -32768])), [
        0xFF,
        0x7F,
        0x80,
        0x00,
      ]);
      expect(PcmSound.muLaw(pcm([1000, -1000])), [0xCE, 0x4E]);
    });

    test('its loudest moment, its length, and as a WAV file', () {
      final second = Int16List(16000)..[9] = -16384;
      final pcm = second.buffer.asUint8List();
      expect(PcmSound.peak(pcm), closeTo(-6.02, .01));
      expect(PcmSound.peak(Uint8List(100)), -160);
      expect(PcmSound.lengthOf(pcm), const Duration(seconds: 1));

      final wav = PcmSound.wav(pcm);
      expect(wav, hasLength(44 + 32000));
      expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
      expect(ascii.decode(wav.sublist(8, 16)), 'WAVEfmt ');
      final head = ByteData.sublistView(wav);
      expect(head.getUint32(24, Endian.little), 16000);
      expect(head.getUint32(40, Endian.little), 32000);
    });
  });
}
