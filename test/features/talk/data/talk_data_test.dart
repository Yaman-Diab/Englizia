import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/talk/data/datasources/talk_remote_data_source.dart';
import 'package:englizia/features/talk/data/models/server_talk.dart';
import 'package:englizia/features/talk/data/models/talk_model.dart';
import 'package:englizia/features/talk/data/repositories/talk_repository_impl.dart';
import 'package:englizia/features/talk/domain/entities/talk.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_http_adapter.dart';
import '../../../helpers/fake_talk_repository.dart';
import 'talk_answers.dart';

Map<String, Object?> _data(String name) =>
    asJsonMap(ApiClient.unwrap(apiFixture(name)));

/// The server: what it was sent, what it answers, and whether it is reached.
class _Remote implements TalkRemoteDataSource {
  bool offline = false;
  ApiException? turnError;
  var over = false;
  final started = <Map<String, Object?>>[];
  final turns = <Map<String, Object?>>[];
  final finished = <(String, bool)>[];
  final read = <String>[];
  final runs = <List<Map<String, Object?>>>[];

  void _reach() {
    if (offline) throw const NetworkException('connectionError');
  }

  @override
  Future<TalkHomeModel> getHome() async {
    _reach();
    return TalkHomeModel(homeFromServer(_data('app_conversations')));
  }

  @override
  Future<ScenarioModel> getScenario(String lessonId) async {
    _reach();
    return ScenarioModel(
      scenarioFromServer(_data('app_lesson_conversation_ai')),
    );
  }

  @override
  Future<String> start(Map<String, Object?> request) async {
    started.add(request);
    _reach();
    return 's1';
  }

  @override
  Future<TalkReplyModel> say(
    String conversationId,
    Map<String, Object?> request,
  ) async {
    turns.add(request);
    _reach();
    if (turnError case final error?) throw error;
    return TalkReplyModel(replyFromServer(turnAnswer(canContinue: !over)));
  }

  @override
  Future<TalkNotesModel> finish(
    String conversationId, {
    required bool unavailable,
  }) async {
    _reach();
    finished.add((conversationId, unavailable));
    return TalkNotesModel(notesFromServer(sessionAnswer()));
  }

  @override
  Future<TalkNotesModel> notes(String conversationId) async {
    _reach();
    read.add(conversationId);
    return TalkNotesModel(notesFromServer(sessionAnswer()));
  }

  @override
  Future<int> sendRuns(
    List<Map<String, Object?>> runs, {
    required DateTime sentAt,
  }) async {
    _reach();
    this.runs.add(runs);
    return runs.length;
  }
}

void main() {
  group('the data source', () {
    late FakeHttpAdapter adapter;
    late TalkRemoteDataSourceImpl remote;
    late Map<String, Object?> Function(RequestOptions) answer;

    setUp(() {
      answer = (options) => switch (options.path) {
        '/api/v1/app/enrollments' => apiFixture('app_enrollments_one'),
        '/api/v1/app/lessons/$demoLesson' => apiFixture(
          'app_lesson_conversation_ai',
        ),
        '/api/v1/app/sync' => apiFixture('app_sync_conversation'),
        '/api/v1/app/conversations' => apiFixture('app_conversation_start'),
        '/api/v1/app/conversations/$demoSession/turns' => apiFixture(
          'app_conversation_turn',
        ),
        '/api/v1/app/conversations/$demoSession/finish' => apiFixture(
          'app_conversation_finish',
        ),
        final path when path.startsWith('/api/v1/app/enrollments/') =>
          apiFixture('app_conversations'),
        _ => apiFixture('app_conversation_get'),
      };
      adapter = FakeHttpAdapter(
        (options) => FakeResponse(200, body: answer(options)),
      );
      remote = TalkRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
        ),
        host: 'https://api.test',
      );
    });

    List<String> sent() => [
      for (final request in adapter.requests)
        '${request.method} ${request.path}',
    ];

    test('the tab is the active track\'s list; with no track, empty', () async {
      final home = (await remote.getHome()).toEntity();
      expect(home.units, hasLength(1));
      expect(sent().first, 'GET /api/v1/app/enrollments');
      expect(
        sent().last,
        matches(r'^GET /api/v1/app/enrollments/[0-9a-f-]+/conversations$'),
      );

      adapter.requests.clear();
      answer = (_) => apiFixture('app_enrollments_empty');
      expect((await remote.getHome()).toEntity().units, isEmpty);
      expect(sent(), hasLength(1));
    });

    test('a scenario is its lesson, and the track\'s list says how it '
        'starts', () async {
      final scenario = (await remote.getScenario(demoLesson)).toEntity();

      expect(scenario.kind, TalkKind.written);
      expect(scenario.standIn, isTrue);
      expect(sent(), [
        'GET /api/v1/app/lessons/$demoLesson',
        'GET /api/v1/app/system/config',
        'GET /api/v1/app/enrollments/$demoTrack/conversations',
      ]);
      // A server that makes no voices (`conversation.voice`) says nothing
      // of them.
      expect(scenario.aiVoice, isFalse);
    });

    test('an AI conversation: where the contract says, read as the dev '
        'server answers', () async {
      final id = await remote.start({'clientSessionId': 'c1'});
      final reply = await remote.say(id, {'clientTurnId': 't1'});
      final ended = await remote.finish(id, unavailable: false);
      await remote.finish(id, unavailable: true);
      final read = await remote.notes(id);

      expect(id, demoSession);
      expect(reply.toEntity().tasksDone, {'m1'});
      expect(ended.toEntity().notes, hasLength(2));
      // Read again, the session has the same notes, its points given once.
      expect(read.toEntity().notes, ended.toEntity().notes);
      expect(sent(), [
        'POST /api/v1/app/conversations',
        'POST /api/v1/app/conversations/$demoSession/turns',
        'POST /api/v1/app/conversations/$demoSession/finish',
        'POST /api/v1/app/conversations/$demoSession/finish',
        'GET /api/v1/app/conversations/$demoSession',
      ]);
      expect(adapter.requests[2].data, {'reason': 'learner'});
      expect(adapter.requests[3].data, {'reason': 'ai_unavailable'});
    });

    test('a full account\'s list has the day\'s AI conversations', () async {
      final base = answer;
      answer = (options) => options.path.startsWith('/api/v1/app/enrollments/')
          ? apiFixture('app_conversations_ai_quota')
          : base(options);

      final home = (await remote.getHome()).toEntity();

      expect((home.quotaLeft, home.quotaTotal), (2, 3));
    });

    test('a turn after the end is refused as the dev server does', () {
      final refusing = TalkRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = FakeHttpAdapter(
              (_) => FakeResponse(
                409,
                body: apiFixture('app_conversation_turn_finished'),
              ),
            ),
        ),
        host: 'https://api.test',
      );

      expect(
        refusing.say(demoSession, {'clientTurnId': 't9'}),
        throwsA(
          isA<ApiException>().having(
            (error) => error.code,
            'code',
            ApiErrorCodes.conversationFinished,
          ),
        ),
      );
    });

    test('written runs go through the sync, and a repeat is answered '
        'too', () async {
      final at = DateTime.utc(2026, 12, 14, 13);
      final runs = [
        {'clientRunId': 'r1'},
      ];
      final answered = await remote.sendRuns(runs, sentAt: at);
      answer = (_) => apiFixture('app_sync_conversation_duplicate');
      final again = await remote.sendRuns(runs, sentAt: at);

      expect((answered, again), (1, 1));
      expect(adapter.requests.first.data, {
        'sentAt': '2026-12-14T13:00:00.000Z',
        'attempts': <Object?>[],
        'conversations': runs,
      });
    });
  });

  group('the repository', () {
    late _Remote remote;
    late SettingsStorageService settings;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = SettingsStorageService(await SharedPreferences.getInstance());
      remote = _Remote();
    });

    TalkRepositoryImpl repository() => TalkRepositoryImpl(
      remote,
      settings,
      now: () => DateTime.utc(2026, 12, 14, 13),
    );

    Scenario standIn() => ScenarioModel(
      scenarioFromServer(
        _data('app_lesson_conversation_ai'),
        start: const {'mode': 'fallback', 'reason': 'ai_off'},
      ),
    ).toEntity();

    test('the scenarios are kept, and show offline', () async {
      await repository().getHome();
      remote.offline = true;

      final result = await repository().getHome();

      expect((result as Ok<TalkHome>).value.units, hasLength(1));
    });

    test('offline with nothing kept, it says so', () async {
      remote.offline = true;

      final result = await repository().getHome();

      expect((result as Err<TalkHome>).failure, isA<NetworkFailure>());
    });

    test('a start with no answer is asked again as the same conversation; '
        'the next one is another', () async {
      final subject = repository();
      final scenario = mockScenario();
      remote.offline = true;
      await subject.start(scenario);
      remote.offline = false;
      final result = await subject.start(scenario);
      await subject.start(scenario);

      expect((result as Ok<String>).value, 's1');
      final ids = [for (final r in remote.started) r['clientSessionId']];
      expect(ids[0], ids[1]);
      expect(ids[2], isNot(ids[0]));
      expect(remote.started.first['lessonId'], scenario.id);
    });

    test('a turn sent again keeps its id; the next has its own', () async {
      final subject = repository();
      remote.offline = true;
      await subject.say('s1', turn: 0, text: 'Hi', via: SaidVia.mic);
      remote.offline = false;
      await subject.say('s1', turn: 0, text: 'Hi', via: SaidVia.mic);
      await subject.say('s1', turn: 1, text: 'Bye', via: SaidVia.keyboard);

      final ids = [for (final turn in remote.turns) turn['clientTurnId']];
      expect(ids[0], ids[1]);
      expect(ids[2], isNot(ids[0]));
      expect(
        [for (final turn in remote.turns) turn['spoken']],
        [true, true, false],
      );
    });

    test('one the learner ends is ended; one the server ended is '
        'read', () async {
      final subject = repository();
      await subject.say('s1', turn: 0, text: 'Hi', via: SaidVia.mic);
      await subject.finish('s1');
      remote.over = true;
      await subject.say('s2', turn: 0, text: 'Hi', via: SaidVia.mic);
      await subject.finish('s2');

      expect(remote.finished, [('s1', false)]);
      expect(remote.read, ['s2']);
    });

    Future<Result<TalkReply?>> refused(
      TalkRepositoryImpl subject,
      int status,
      String code,
    ) {
      remote.turnError = ApiException(statusCode: status, code: code);
      return subject.say('s1', turn: 0, text: 'Hi', via: SaidVia.mic);
    }

    test('the assistant turned off on the way: it can\'t go on, and it ends '
        'for that', () async {
      final subject = repository();

      final reply = await refused(subject, 422, ApiErrorCodes.aiOff);
      await subject.finish('s1');

      expect((reply as Ok<TalkReply?>).value, isNull);
      expect(remote.finished, [('s1', true)]);
    });

    test('a turn after its end: the summary is read', () async {
      final subject = repository();

      final reply = await refused(
        subject,
        409,
        ApiErrorCodes.conversationFinished,
      );
      await subject.finish('s1');

      expect((reply as Ok<TalkReply?>).value, isNull);
      expect(remote.read, ['s1']);
    });

    test('the assistant failing once is a failure to try again', () async {
      final reply = await refused(repository(), 503, 'ai.provider_failed');

      expect((reply as Err<TalkReply?>).failure, isA<ServerFailure>());
    });

    test('a written run waits for the connection, then goes once', () async {
      final subject = repository();
      remote.offline = true;
      await subject.addRun(standIn(), tasksDone: {'m1', 'm2'});
      await subject.sendPending();
      expect(remote.runs, isEmpty);

      remote.offline = false;
      await repository().sendPending();
      await repository().sendPending();

      final run = remote.runs.single.single;
      expect(run['clientRunId'], isNotNull);
      expect({...run}..remove('clientRunId'), {
        'lessonVersionId': demoVersion,
        'mode': 'fallback',
        'missionsDone': ['m1', 'm2'],
        'finishedAt': '2026-12-14T13:00:00.000Z',
      });
    });

    test('a run waiting goes before the list is read, so it counts', () async {
      final subject = repository();
      remote.offline = true;
      await subject.addRun(mockWrittenScenario(), tasksDone: {'t_price'});
      await subject.sendPending();
      remote.offline = false;

      await repository().getHome();

      expect(remote.runs.single.single['mode'], 'scripted');
    });

    test('signing out forgets them', () async {
      final subject = repository();
      await subject.getHome();
      remote.offline = true;
      await subject.addRun(standIn(), tasksDone: {'m1'});
      await subject.sendPending();

      await settings.clearAccountData();

      expect(subject.keptHome, isNull);
      expect(settings.talkOutbox, isNull);
    });
  });

  test('the mock\'s files have the app\'s shape', () {
    final scenarios = asJsonMap(
      jsonDecode(File(TalkFakeDataSource.scenariosAsset).readAsStringSync()),
    );
    for (final json in scenarios.values) {
      final scenario = ScenarioModel(asJsonMap(json)).toEntity();
      expect(scenario.opening, hasLength(1));
      expect(
        scenario.script,
        scenario.kind == TalkKind.written ? isNotEmpty : isEmpty,
      );
    }
    expect(mockTalkHome().units, hasLength(3));
  });
}
