import 'dart:async';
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
import 'package:englizia/features/lessons/data/content_reports.dart';
import 'package:englizia/features/lessons/data/datasources/concept_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/concept_model.dart';
import 'package:englizia/features/lessons/data/models/server_mistake_bank.dart';
import 'package:englizia/features/lessons/data/repositories/concept_repository_impl.dart';
import 'package:englizia/features/lessons/domain/entities/concept.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/explanation.dart';
import 'package:englizia/features/lessons/domain/services/concept_stations.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_content_reports.dart';
import '../../../helpers/fake_http_adapter.dart';

/// A real answer of the dev server's (`test/fixtures/api`), whole.
Object? _body(String name) =>
    jsonDecode(File('test/fixtures/api/$name.json').readAsStringSync());

Map<String, Object?> _live(String name) =>
    asJsonMap(ApiClient.unwrap(_body(name)));

/// The mock's bank, in the app's own shape.
Map<String, Object?> _mock() => asJsonMap(
  ApiClient.unwrap(
    jsonDecode(File(ConceptFakeDataSource.asset).readAsStringSync()),
  ),
);

/// The dev server's bank with its first concept silent, as a child's or one
/// of a track with the bank's screens off would come: the server had none to
/// show on the day it was tried.
Map<String, Object?> _withSilent() {
  final json = _live('app_mistake_bank');
  final first = asJsonMap(json.readList('due')!.first);
  json
    ..['due'] = json.readList('due')!.skip(1).toList()
    ..['silent'] = [
      {
        'conceptId': first['conceptId'],
        'trackId': first['trackId'],
        'station': 1,
        'question': first['question'],
      },
    ];
  return json;
}

ConceptBank _liveBank() => ConceptBankModel(
  conceptBankFromServer(_live('app_mistake_bank')),
).toEntity();

/// The server: what it holds, what it was sent, and whether it can be reached.
class _Remote implements ConceptRemoteDataSource {
  Map<String, Object?> bank = _mock();
  bool offline = false;
  int? refuses;
  String? refusedCode;
  final batches = <List<Map<String, Object?>>>[];

  /// Holds the bank's answer back until it completes.
  Completer<void>? gate;

  void _reach() {
    if (offline) throw const NetworkException('connectionError');
    if (refuses case final status?) {
      throw ApiException(statusCode: status, code: refusedCode);
    }
  }

  @override
  Future<ConceptBankModel> getBank() async {
    if (offline) throw const NetworkException('connectionError');
    final answer = ConceptBankModel(bank);
    await gate?.future;
    return answer;
  }

  @override
  Future<List<ConceptReviewResult>> sendReviews(
    List<Map<String, Object?>> reviews, {
    required DateTime sentAt,
  }) async {
    _reach();
    batches.add(reviews);
    return [
      for (final _ in reviews) const ConceptReviewResult(status: 'accepted'),
    ];
  }
}

void main() {
  group('the model', () {
    test('the mock’s bank parses, each with a question of another '
        'template', () {
      final bank = ConceptBankModel(_mock()).toEntity();

      expect(bank.due, hasLength(3));
      expect(bank.later, hasLength(2));
      expect(bank.mastered, hasLength(7));
      final first = bank.due.first;
      expect(first.stations, 0);
      expect(first.repeats, 3);
      expect(first.wrongAnswer, 'She go to school every day.');
      expect(first.example.where((part) => part.strong).single.text, 'goes');
      expect(first.question, isA<FillTypedExercise>());
      expect(bank.due[1].question, isA<MultipleChoiceExercise>());
      expect(bank.due[2].question, isA<FillChoicesExercise>());
      expect(bank.later.first.dueAt, isNotNull);
      expect(bank.rule, const StationRule(), reason: 'it names none');
      expect(bank.reports, isTrue);
    });

    test('one that can’t be read is left out, and the rest stay; a '
        'question that can’t be read leaves its card', () {
      final json = _mock();
      final due = [...json.readList('due')!];
      due[0] = {...asJsonMap(due[0])}..remove('ar');
      due[1] = {...asJsonMap(due[1]), 'stations': 9};
      due[2] = {
        ...asJsonMap(due[2]),
        'question': {'id': 'q', 'template': 'nothingKnown'},
      };

      final bank = ConceptBankModel({...json, 'due': due}).toEntity();

      expect(bank.due, hasLength(2));
      expect(bank.due.first.stations, 4);
      expect(bank.due.last.question, isNull);
    });
  });

  group('the server’s bank (the dev server’s own answers, 2026-12-01)', () {
    test('today’s concepts with their questions in the lessons’ own '
        'shape', () {
      final bank = _liveBank();

      expect(bank.due, hasLength(2));
      final articles = bank.due.first;
      expect(articles.id, '01a1f24f-eca9-7052-b613-88228c52567b');
      expect(articles.arabic, 'a وan');
      expect(articles.english, 'A and an');
      expect(articles.why, isNull, reason: 'none written');
      expect(articles.stations, 0);
      expect(articles.repeats, 1);
      expect(articles.wrongAnswer, isNull, reason: 'a choice shows none');
      expect(articles.wrongFrom, 'اختبار الوحدة');
      expect(
        articles.example.map((part) => part.text).join(),
        'It is an apple.',
      );
      expect(articles.example.any((part) => part.strong), isFalse);
      final choice = articles.question! as MultipleChoiceExercise;
      expect(choice.id, '01a1f24f-f49a-7fd4-969e-c255225ac8e5');
      expect(choice.options.map((option) => option.text).toSet(), {'an', 'a'});

      final pronouns = bank.due.last;
      expect(pronouns.wrongAnswer, 'They is my friends.');
      expect(pronouns.question, isA<FillChoicesExercise>());
      expect(bank.rule, const StationRule());
    });

    test('an example’s words marked by their places', () {
      final json = _live('app_mistake_bank');
      final first = asJsonMap(json.readList('due')!.first);
      first['example'] = {
        'textEn': 'She goes to school.',
        'highlight': [1],
      };

      final bank = ConceptBankModel(conceptBankFromServer(json)).toEntity();

      final strong = bank.due.first.example.where((part) => part.strong);
      expect(strong.single.text.trim(), 'goes');
    });

    test('a silent concept’s question, for a lesson of its track', () {
      final bank = ConceptBankModel(
        conceptBankFromServer(_withSilent()),
      ).toEntity();

      expect(bank.due, hasLength(1), reason: 'shown nowhere');
      final silent = bank.silent.single;
      expect(silent.conceptId, '01a1f24f-eca9-7052-b613-88228c52567b');
      expect(silent.trackId, '01a1f24f-ea3e-7693-b3a7-a60061ac9a53');
      expect(silent.question, isA<MultipleChoiceExercise>());
    });

    test('those answered, later: their days, by name', () {
      final bank = ConceptBankModel(
        conceptBankFromServer(_live('app_mistake_bank_later')),
      ).toEntity();

      expect(bank.due, isEmpty);
      expect(bank.later.map((name) => name.english), [
        'Subject pronouns',
        'A and an',
      ]);
      expect(bank.later.first.dueAt, DateTime(2026, 12, 2));
    });

    test('the server’s own schedule, when it names one', () {
      final json = _live('app_mistake_bank');
      json['stations'] = {
        'days': [2, 4, 8, 16, 32],
        'wrongBackTo': [1, 1, 2, 2, 3],
      };

      final rule = ConceptBankModel(
        conceptBankFromServer(json),
      ).toEntity().rule;

      expect(rule.days, [2, 4, 8, 16, 32]);
      expect(rule.wrongBackTo, [1, 1, 2, 2, 3]);
    });

    test('what it said of five answers: two taken, three refused', () {
      final results = [
        for (final item in _live(
          'app_sync_mistake_reviews',
        ).readList('reviews')!)
          ConceptReviewResult.fromJson(asJsonMap(item)),
      ];

      expect(results.map((r) => r.status), [
        'accepted',
        'accepted',
        'rejected',
        'rejected',
        'rejected',
      ]);
      expect(results.skip(2).map((r) => r.errorCode), [
        'mistake_bank.concept_not_found',
        'mistake_bank.not_due',
        'mistake_bank.question_not_for_concept',
      ]);
      final again = ConceptReviewResult.fromJson(
        asJsonMap(_live('app_sync_mistake_repeat').readList('reviews')!.single),
      );
      expect(again.status, 'duplicate', reason: 'sending again is harmless');
    });
  });

  group('the stations', () {
    test('a right answer passes a station and waits the next one’s days; '
        'the fifth masters it', () {
      final first = outcomeOf(0, correct: true);
      expect(first.kind, OutcomeKind.step);
      expect(first.to, 1);
      expect(first.wait, 3, reason: 'the server’s: due three days later');

      final step = outcomeOf(1, correct: true);
      expect(step.to, 2);
      expect(step.wait, 7);

      final mastered = outcomeOf(4, correct: true);
      expect(mastered.kind, OutcomeKind.mastered);
      expect(mastered.wait, isNull);
    });

    test('wrong at the first two starts over tomorrow', () {
      for (final passed in [0, 1]) {
        final again = outcomeOf(passed, correct: false);
        expect(again.to, 0);
        expect(again.startsOver, isTrue);
        expect(again.wait, 1);
      }
    });

    test('wrong later goes back two stations, and comes back tomorrow', () {
      final again = outcomeOf(3, correct: false);

      expect(again.to, 1);
      expect(again.startsOver, isFalse);
      expect(again.wait, 1, reason: 'the server makes it due the next day');
    });

    test('by the bank’s own rule', () {
      const rule = StationRule(
        days: [2, 4, 8, 16, 32],
        wrongBackTo: [1, 1, 2, 2, 3],
      );

      expect(outcomeOf(0, correct: true, rule: rule).wait, 4);
      expect(outcomeOf(2, correct: false, rule: rule).to, 1);
    });
  });

  group('the data source', () {
    late FakeHttpAdapter adapter;
    late ConceptRemoteDataSourceImpl remote;
    late Object? config;

    setUp(() {
      config = _body('app_system_config');
      adapter = FakeHttpAdapter(
        (options) => FakeResponse(
          200,
          body: switch (options.path) {
            '/api/v1/app/mistake-bank' => _body('app_mistake_bank'),
            '/api/v1/app/sync' => _body('app_sync_mistake_reviews'),
            '/api/v1/app/system/config' => config,
            _ => {'statusCode': 200},
          },
        ),
      );
      remote = ConceptRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
        ),
      );
    });

    test('the bank, put in the app’s own shape', () async {
      final bank = (await remote.getBank()).toEntity();

      expect(adapter.requests.map((r) => r.path).toSet(), {
        '/api/v1/app/mistake-bank',
        '/api/v1/app/system/config',
      });
      expect(bank.due, hasLength(2));
      // The dev server has the explanations off.
      expect(bank.due.map((concept) => concept.explainEnabled).toSet(), {
        false,
      });
    });

    test('«اشرح لي» is as the panel has it, asked once', () async {
      config = {
        'statusCode': 200,
        'data': {
          'aiEnabled': {'explain': true},
        },
      };

      await remote.getBank();
      final bank = await remote.getBank();

      expect(bank.toEntity().due.map((c) => c.explainEnabled).toSet(), {true});
      expect(
        bank.toEntity(explains: false).due.map((c) => c.explainEnabled).toSet(),
        {false},
      );
      expect(
        adapter.requests.where((r) => r.path == '/api/v1/app/system/config'),
        hasLength(1),
      );
    });

    test('the bank opens without its switches', () async {
      config = {'statusCode': 200, 'data': 'unreadable'};

      final bank = (await remote.getBank()).toEntity();

      expect(bank.due, hasLength(2));
      expect(bank.due.first.explainEnabled, isFalse);
    });

    test('answers go through the sync with no lesson’s', () async {
      final results = await remote.sendReviews([
        {'clientAttemptId': 'a1'},
      ], sentAt: DateTime.utc(2026, 12, 1, 16));

      final request = adapter.requests.single;
      expect(request.path, '/api/v1/app/sync');
      expect(request.data, {
        'sentAt': '2026-12-01T16:00:00.000Z',
        'attempts': const <Object?>[],
        'reviews': [
          {'clientAttemptId': 'a1'},
        ],
      });
      expect(results, hasLength(5));
    });
  });

  group('the repository', () {
    late _Remote remote;
    late FakeReportsRemote reports;
    late SettingsStorageService settings;
    late bool trial;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = SettingsStorageService(await SharedPreferences.getInstance());
      remote = _Remote();
      reports = FakeReportsRemote();
      trial = false;
    });

    ConceptRepositoryImpl repository() => ConceptRepositoryImpl(
      remote,
      settings,
      reports: ContentReports(reports, settings, isTrial: () => trial),
      now: () => DateTime.utc(2026, 12, 1, 9),
    );

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test(
      'the concepts and their questions are kept, and read offline',
      () async {
        await repository().getBank();
        remote.offline = true;

        final result = await repository().getBank();

        final bank = (result as Ok<ConceptBank>).value;
        expect(bank.due, hasLength(3));
        expect(bank.due.first.question, isNotNull);
      },
    );

    test('offline with nothing kept, it says so', () async {
      remote.offline = true;

      final result = await repository().getBank();

      expect((result as Err<ConceptBank>).failure, isA<NetworkFailure>());
    });

    test(
      'an answer goes in the server’s terms, under an id of its own, '
      'and its concept leaves today’s list until the server has it',
      () async {
        remote.bank = conceptBankFromServer(_live('app_mistake_bank'));
        final subject = repository();
        await subject.getBank();
        final articles = subject.keptBank!.due.first;
        remote.offline = true;

        final outcome = await subject.answer(
          articles,
          const ChoiceDraft('a'),
          correct: true,
        );
        await settle();

        expect(outcome.kind, OutcomeKind.step);
        expect(outcome.wait, 3);
        expect(remote.batches, isEmpty);
        expect(
          subject.keptBank!.due.map((c) => c.id),
          isNot(contains(articles.id)),
        );

        remote.offline = false;
        await subject.sendPending();
        await settle();
        final sent = remote.batches.single.single;
        expect(sent['clientAttemptId'], isNotEmpty);
        expect(sent['conceptId'], articles.id);
        expect(sent['questionVersionId'], articles.question!.id);
        expect(sent['answer'], {'optionId': 'a'});
        expect(sent['hintsUsed'], 0);
        expect(sent['clientCreatedAt'], '2026-12-01T09:00:00.000Z');
        expect(settings.conceptsOutbox, '[]');
      },
    );

    test('answered, a concept changes place in the bank kept on the phone, '
        'and stays there once its answer has gone', () async {
      remote.bank = conceptBankFromServer(_live('app_mistake_bank'));
      final subject = repository();
      await subject.getBank();
      final [articles, pronouns] = subject.keptBank!.due;

      await subject.answer(articles, const ChoiceDraft('a'), correct: true);
      await subject.answer(
        pronouns,
        const SlotsDraft([WordChip(id: 'is', text: 'is')]),
        correct: false,
      );
      await settle();
      await subject.sendPending();
      await settle();

      expect(settings.conceptsOutbox, '[]');
      // The app started again, with no word from the server since.
      final kept = repository().keptBank!;
      expect(kept.due, isEmpty);
      // Wrong comes back the next day; right at the first station, in three.
      expect(
        [for (final name in kept.later) (name.id, name.dueAt)],
        [
          (pronouns.id, DateTime(2026, 12, 2)),
          (articles.id, DateTime(2026, 12, 4)),
        ],
      );
      expect(kept.later.first.arabic, pronouns.arabic);
      expect(kept.mastered, isEmpty);
    });

    test('the fifth station passed: among the mastered', () async {
      final json = _live('app_mistake_bank');
      final due = json.readList('due')!;
      json['due'] = [
        {...asJsonMap(due.first), 'stationsDone': 4},
        ...due.skip(1),
      ];
      remote.bank = conceptBankFromServer(json);
      final subject = repository();
      await subject.getBank();
      final articles = subject.keptBank!.due.first;

      final outcome = await subject.answer(
        articles,
        const ChoiceDraft('a'),
        correct: true,
      );
      await settle();

      expect(outcome.kind, OutcomeKind.mastered);
      final kept = repository().keptBank!;
      expect(kept.due, hasLength(1));
      expect(kept.later, isEmpty);
      expect(kept.mastered.single.id, articles.id);
    });

    test('answered while the bank was on its way: its answer, read before, '
        'doesn\u2019t bring the concept back', () async {
      remote.bank = conceptBankFromServer(_live('app_mistake_bank'));
      final subject = repository();
      await subject.getBank();
      final articles = subject.keptBank!.due.first;

      remote.gate = Completer<void>();
      final read = subject.getBank();
      await settle();
      await subject.answer(articles, const ChoiceDraft('a'), correct: true);
      await settle();
      expect(settings.conceptsOutbox, '[]', reason: 'gone before the answer');
      remote.gate!.complete();
      final bank = ((await read) as Ok<ConceptBank>).value;

      expect(bank.due.map((c) => c.id), isNot(contains(articles.id)));
      final kept = repository().keptBank!;
      expect(kept.due.map((c) => c.id), isNot(contains(articles.id)));
      expect(kept.later.single.id, articles.id);
    });

    test('answers waiting go together, in their order', () async {
      remote.bank = conceptBankFromServer(_live('app_mistake_bank'));
      final subject = repository();
      await subject.getBank();
      final [articles, pronouns] = subject.keptBank!.due;
      remote.offline = true;
      await subject.answer(articles, const ChoiceDraft('a'), correct: true);
      await subject.answer(
        pronouns,
        const SlotsDraft([WordChip(id: 'is', text: 'is')]),
        correct: false,
      );
      await settle();

      remote.offline = false;
      await subject.sendPending();
      await settle();

      final batch = remote.batches.single;
      expect(batch.map((review) => review['conceptId']), [
        articles.id,
        pronouns.id,
      ]);
      expect(batch.last['answer'], {
        'gaps': ['is'],
      });
    });

    test('too many at once: half of them, then the rest', () async {
      remote.bank = conceptBankFromServer(_live('app_mistake_bank'));
      final subject = repository();
      await subject.getBank();
      final [articles, pronouns] = subject.keptBank!.due;
      remote.offline = true;
      await subject.answer(articles, const ChoiceDraft('a'), correct: true);
      await subject.answer(
        pronouns,
        const SlotsDraft([WordChip(id: 'am', text: 'am')]),
        correct: false,
      );
      await settle();
      remote
        ..offline = false
        ..refuses = 413
        ..refusedCode = ApiErrorCodes.syncBatchTooLarge;

      await subject.sendPending();
      await settle();

      expect(remote.batches, isEmpty, reason: 'each half refused too');
      remote.refuses = null;
      await subject.sendPending();
      await settle();
      expect(remote.batches.single, hasLength(2));
    });

    test('a report goes with the concept and its question', () async {
      final subject = repository();
      await subject.getBank();
      final first = subject.keptBank!.due.first;

      await subject.report(
        first,
        ProblemReason.question,
        const TextDraft('plays'),
      );
      await settle();

      expect(reports.sent.single, {
        'clientReportId': isNotEmpty,
        'reason': 'question_error',
        'questionVersionId': first.question!.id,
        'conceptId': first.id,
        'answer': {'text': 'plays'},
      });
    });

    test('an explanation is asked with the concept, once its question is '
        'answered and gone from the bank', () async {
      remote.bank = conceptBankFromServer(_live('app_mistake_bank'));
      final subject = repository();
      await subject.getBank();
      final concept = subject.keptBank!.due.first;
      const wrong = ChoiceDraft('a');
      await subject.answer(concept, wrong, correct: false);
      await settle();

      expect(
        subject.explainRequestOf(
          ExplainRequest(
            questionId: concept.question!.id,
            draft: wrong,
            conceptId: concept.id,
          ),
        ),
        {
          'questionVersionId': concept.question!.id,
          'conceptId': concept.id,
          'answer': {'optionId': 'a'},
        },
      );
    });

    test('an account the AI doesn’t explain to is offered none', () async {
      final subject = ConceptRepositoryImpl(
        remote,
        settings,
        explains: () => false,
      );

      await subject.getBank();
      final of = [
        for (final concept in subject.keptBank!.due) concept.explainEnabled,
      ];

      expect(of, isNotEmpty);
      expect(of, everyElement(isFalse));
      expect(repository().keptBank!.due.first.explainEnabled, isTrue);
    });

    test('a trial account is offered no report', () async {
      trial = true;
      final subject = repository();

      expect((await subject.getBank() as Ok<ConceptBank>).value.reports, false);
      expect(subject.keptBank!.reports, isFalse);
    });

    test('one refused for good is dropped', () async {
      final subject = repository();
      await subject.getBank();
      remote.refuses = 410;

      final first = subject.keptBank!.due.first;
      await subject.answer(first, const TextDraft('plays'), correct: false);
      await settle();

      expect(settings.conceptsOutbox, '[]');
    });

    test('an answer kept by an earlier version is let go', () async {
      await settings.setConceptsOutbox(
        jsonEncode([
          {
            'kind': 'answer',
            'conceptId': 'c1',
            'request': {'answerId': 'a1', 'correct': true},
          },
        ]),
      );

      await repository().sendPending();
      await settle();

      expect(remote.batches, isEmpty);
      expect(settings.conceptsOutbox, '[]');
    });

    test('a silent question of its track; answered, it goes as a '
        'concept’s answer and leaves the bank kept, for good', () async {
      remote.bank = conceptBankFromServer(_withSilent());
      final subject = repository();
      await subject.getBank();
      const track = '01a1f24f-ea3e-7693-b3a7-a60061ac9a53';

      expect(subject.silentFor('another track'), isEmpty);
      final silent = subject.silentFor(track).single;
      remote.offline = true;
      await subject.answerSilent(silent, const ChoiceDraft('a'), hinted: true);
      await settle();

      expect(subject.silentFor(track), isEmpty);
      expect(repository().silentFor(track), isEmpty, reason: 'kept so');

      remote.offline = false;
      await subject.sendPending();
      await settle();
      final sent = remote.batches.single.single;
      expect(sent['conceptId'], silent.conceptId);
      expect(sent['questionVersionId'], silent.question.id);
      expect(sent['answer'], {'optionId': 'a'});
      expect(sent['hintsUsed'], 1);
    });

    test('a report on a silent question, made once it is answered, names '
        'its concept and the answer', () async {
      remote.bank = conceptBankFromServer(_withSilent());
      final subject = repository();
      await subject.getBank();
      final silent = subject.keptBank!.silent.single;

      await subject.answerSilent(silent, const ChoiceDraft('a'));
      await subject.reportSilent(
        silent,
        ProblemReason.alsoRight,
        const ChoiceDraft('a'),
      );
      await settle();

      expect(reports.sent.single, {
        'clientReportId': isNotEmpty,
        'reason': 'answer_also_correct',
        'questionVersionId': silent.question.id,
        'conceptId': silent.conceptId,
        'answer': {'optionId': 'a'},
      });
    });

    test('signing out forgets them', () async {
      final subject = repository();
      await subject.getBank();

      await settings.clearAccountData();

      expect(subject.keptBank, isNull);
    });
  });
}
