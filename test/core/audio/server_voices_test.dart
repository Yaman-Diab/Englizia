import 'dart:io';

import 'package:dio/dio.dart';
import 'package:englizia/core/audio/server_voices.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';

void main() {
  const host = 'https://api.test';
  const voice = '$host/api/v1/app/conversations/c1/turns/1/voice';
  late Directory folder;
  late FakeHttpAdapter adapter;
  late FakeResponse Function() answer;
  late ServerVoices voices;

  FakeResponse refusal(int status, String code) => FakeResponse(
    status,
    body: {
      'statusCode': status,
      'message': 'Refused',
      'data': null,
      'error': {'code': code, 'details': <Object?>[]},
      'traceId': 't',
    },
  );

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('voices');
    answer = () => const FakeResponse(200, body: 'OggS-sound');
    adapter = FakeHttpAdapter((_) => answer());
    voices = ServerVoices(
      Dio()..httpClientAdapter = adapter,
      host: host,
      folder: () async => folder,
    );
  });

  tearDown(() => folder.delete(recursive: true));

  test('only the server\'s voices are its own', () {
    expect(voices.owns(voice), isTrue);
    expect(
      voices.owns('$host/api/v1/app/lessons/l1/voice-lines/opening?v=1'),
      isTrue,
    );
    expect(voices.owns('$host/media/files/a.mp3'), isFalse);
    expect(voices.owns('https://other.test/api/v1/app/x/voice'), isFalse);
  });

  test(
    'a voice is fetched once, kept in a file and played from there',
    () async {
      final file = await voices.fetch(voice);

      expect(file, isNotNull);
      expect(await File.fromUri(file!).readAsString(), contains('OggS-sound'));
      expect(await voices.fetch(voice), file);
      expect(adapter.requests, hasLength(1));
    },
  );

  test('a server with no voices to give is left alone for a while', () async {
    answer = () => refusal(422, 'voice_line.unavailable');

    expect(await voices.fetch(voice), isNull);
    expect(await voices.fetch('$voice?pace=slow'), isNull);
    expect(adapter.requests, hasLength(1));
  });

  test('a voice that failed loses only that sentence', () async {
    answer = () => refusal(503, 'voice_line.failed');
    expect(await voices.fetch(voice), isNull);

    answer = () => const FakeResponse(200, body: 'OggS-next');
    expect(await voices.fetch('$voice?pace=slow'), isNotNull);
    expect(adapter.requests, hasLength(2));
  });
}
