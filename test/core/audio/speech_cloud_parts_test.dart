import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:englizia/core/audio/cloud_speech_settings.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/audio/speech_transcriber.dart';
import 'package:englizia/core/audio/voice_recorder.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/session/learner_audience.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/fakes.dart';

Map<String, Object?> _answer(int status, Object? data, {String? code}) => {
  'statusCode': status,
  'message': 'm',
  'data': data,
  'error': code == null ? null : {'code': code, 'details': <Object?>[]},
  'traceId': 't',
};

void main() {
  group('the cloud\'s speech to text', () {
    late Directory folder;
    late Recording recording;
    late FakeResponse Function() answer;
    late FakeHttpAdapter adapter;
    late ApiSpeechTranscriber transcriber;

    setUp(() async {
      folder = await Directory.systemTemp.createTemp('try');
      final file = File('${folder.path}/try.m4a')..writeAsBytesSync([0, 1, 2]);
      recording = Recording(file.uri, const Duration(milliseconds: 4200));
      answer = () => FakeResponse(
        200,
        body: _answer(200, {
          'text': 'Sara feeds the chickens before school.',
          'seconds': 4.2,
          'remainingSecondsToday': 175.8,
        }),
      );
      adapter = FakeHttpAdapter((_) => answer());
      transcriber = ApiSpeechTranscriber(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
        ),
      );
    });

    tearDown(() => folder.delete(recursive: true));

    test('the recording and what it is of, as the contract has them', () async {
      final heard = await transcriber.transcribe(
        recording,
        const SpeechTarget.question(
          lessonVersionId: 'v1',
          questionVersionId: 'q1',
        ),
      );

      expect(heard, isA<Transcribed>());
      heard as Transcribed;
      expect(heard.text, 'Sara feeds the chickens before school.');
      expect(heard.secondsLeft, 175.8);
      final request = adapter.requests.single;
      expect(request.path, '/api/v1/app/speech/transcriptions');
      final form = request.data! as FormData;
      expect(Map.fromEntries(form.fields), {
        'durationMs': '4200',
        'lessonVersionId': 'v1',
        'questionVersionId': 'q1',
      });
      expect(form.files.single.key, 'audio');
    });

    test('a conversation\'s sound from memory, as a WAV of a minute at '
        'most', () async {
      await transcriber.transcribeSound(
        Uint8List(32000 * 70),
        const SpeechTarget.conversation('c1'),
      );

      final form = adapter.requests.single.data! as FormData;
      expect(Map.fromEntries(form.fields), {
        'durationMs': '60000',
        'conversationId': 'c1',
      });
      final audio = form.files.single.value;
      expect(audio.contentType.toString(), 'audio/wav');
      expect(audio.length, 32000 * 60 + 44);
    });

    test('refusals that last say so; a failure is only this try', () async {
      Future<Transcription> refused(int status, String code) {
        answer = () =>
            FakeResponse(status, body: _answer(status, null, code: code));
        return transcriber.transcribe(
          recording,
          const SpeechTarget.sentence(lessonVersionId: 'v1', itemId: 's2'),
        );
      }

      for (final (status, code) in [
        (422, 'speech.cloud_off'),
        (403, 'speech.account_not_allowed'),
        (422, 'speech.kids_mode'),
        (429, 'speech.daily_limit'),
        (429, 'speech.monthly_budget'),
      ]) {
        expect(
          await refused(status, code),
          isA<NotTranscribed>().having((it) => it.forNow, code, isTrue),
        );
      }
      expect(
        await refused(503, 'speech.provider_failed'),
        isA<NotTranscribed>().having((it) => it.forNow, 'forNow', isFalse),
      );
      expect(
        Map.fromEntries((adapter.requests.last.data! as FormData).fields),
        containsPair('itemId', 's2'),
      );
    });
  });

  group('who the cloud may hear', () {
    late AppSessionController session;
    late LearnerAudience audience;
    late Map<String, Object?> config;
    late SettingsStorageService storage;
    late CloudSpeechSettings settings;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = SettingsStorageService(await SharedPreferences.getInstance());
      session = AppSessionController(
        tokens: FakeTokenStorage(),
        settings: storage,
      );
      audience = LearnerAudience();
      config = {
        'speechToText': {'mode': 'cloud', 'cloudFallbackToDevice': false},
      };
      settings = CloudSpeechSettings(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = FakeHttpAdapter(
              (_) => FakeResponse(200, body: _answer(200, config)),
            ),
        ),
        session,
        audience,
        storage,
      );
    });

    Future<void> signIn(AccountKind kind) => session.signIn(
      AuthTokens(accessToken: 'a', refreshToken: 'r', kind: kind),
    );

    test(
      'a grown learner\'s full account, when the panel says cloud',
      () async {
        await signIn(AccountKind.member);
        audience.kids.value = false;
        await settings.answer(yes: true);

        final read = await settings.read();
        expect(read.on, isTrue);
        expect(read.fallbackToDevice, isFalse);
      },
    );

    test('only after the learner said yes, asked once', () async {
      await signIn(AccountKind.member);
      audience.kids.value = false;
      const target = SpeechTarget.sentence(lessonVersionId: 'v', itemId: 's1');

      expect(await settings.needed(target), isTrue);
      expect((await settings.read()).on, isFalse);
      expect(await settings.needed(null), isFalse);
      expect(
        await settings.needed(
          const SpeechTarget.sentence(
            lessonVersionId: 'v',
            itemId: 's1',
            kids: true,
          ),
        ),
        isFalse,
      );

      await settings.answer(yes: false);
      expect(await settings.needed(target), isFalse);
      expect((await settings.read()).on, isFalse);

      // Taken back or given again in the settings, then a new account.
      await storage.setCloudSpeechConsent(on: true);
      expect((await settings.read()).on, isTrue);
      await storage.clearAccountData();
      expect(await settings.needed(target), isTrue);
    });

    test(
      'never a child, before home says otherwise, a guest or a trial',
      () async {
        await settings.answer(yes: true);
        await signIn(AccountKind.member);
        expect((await settings.read()).on, isFalse);

        audience.kids.value = false;
        await signIn(AccountKind.guest);
        expect((await settings.read()).on, isFalse);
        await signIn(AccountKind.trial);
        expect((await settings.read()).on, isFalse);
      },
    );

    test('no conversation from a server that doesn\'t hear them', () async {
      await signIn(AccountKind.member);
      audience.kids.value = false;
      expect(
        await settings.needed(const SpeechTarget.conversation('c1')),
        isFalse,
      );
      await settings.answer(yes: true);
      expect((await settings.read()).conversations, isFalse);
    });

    test('a conversation where the server hears them', () async {
      await signIn(AccountKind.member);
      audience.kids.value = false;
      const talk = SpeechTarget.conversation('c1');
      config = {
        'speechToText': {'mode': 'cloud'},
        'conversation': {'voice': true, 'liveTranscription': true},
      };
      expect(await settings.needed(talk), isTrue);
      await settings.answer(yes: true);
      final read = await settings.read();
      expect(read.conversations, isTrue);
      expect(read.live, isTrue);
    });

    test(
      'a yes given before conversations were heard is asked again',
      () async {
        await signIn(AccountKind.member);
        audience.kids.value = false;
        await (await SharedPreferences.getInstance()).setBool(
          'account.cloud_speech_consent',
          true,
        );
        const target = SpeechTarget.sentence(
          lessonVersionId: 'v',
          itemId: 's1',
        );
        expect(await settings.needed(target), isTrue);
      },
    );

    test('the panel on the phone\'s engine keeps it there', () async {
      config = {
        'speechToText': {'mode': 'device'},
      };
      await signIn(AccountKind.member);
      audience.kids.value = false;
      await settings.answer(yes: true);

      expect((await settings.read()).on, isFalse);
      expect(
        await settings.needed(
          const SpeechTarget.sentence(lessonVersionId: 'v', itemId: 's1'),
        ),
        isFalse,
      );
    });
  });
}
