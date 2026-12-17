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
import 'package:englizia/features/lessons/data/datasources/explain_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/explanation_model.dart';
import 'package:englizia/features/lessons/data/repositories/explain_repository_impl.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/explanation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_http_adapter.dart';

const _fixture = 'test/fixtures/api/explanation_ok.json';

Map<String, Object?> _body() =>
    asJsonMap(jsonDecode(File(_fixture).readAsStringSync()));

Map<String, Object?> _data() => asJsonMap(ApiClient.unwrap(_body()));

const _request = ExplainRequest(
  questionId: 'Q1',
  lessonId: 'les_1',
  draft: ChoiceDraft('o1'),
  lessonExplanation: 'مع he/she/it نضيف s للفعل.',
);

/// What the repositories make of a request, the question opened in a lesson.
Map<String, Object?>? _asked(ExplainRequest request) => explainRequestToJson(
  questionId: request.questionId,
  answer: {'optionId': (request.draft as ChoiceDraft).optionId},
  lessonVersionId: 'lv',
);

/// The server: how many explanations are left, and whether it can be reached.
class _Remote implements ExplainRemoteDataSource {
  bool offline = false;
  ApiException? refuses;
  var left = 2;
  final asked = <Map<String, Object?>>[];
  final rated = <(String, Map<String, Object?>)>[];

  @override
  Future<ExplainModel> explain(Map<String, Object?> request) async {
    asked.add(request);
    if (offline) throw const NetworkException('connectionError');
    if (refuses case final refused?) throw refused;
    if (left <= 0) {
      return const ExplainModel({
        'status': 'quota_out',
        'explanation': null,
        'left': 0,
      });
    }
    return ExplainModel({..._data(), 'left': --left});
  }

  @override
  Future<void> rate(String explanationId, Map<String, Object?> request) async {
    if (offline) throw const NetworkException('connectionError');
    if (refuses case final refused?) throw refused;
    rated.add((explanationId, request));
  }
}

void main() {
  group('the model', () {
    test('the wrong word, the one put right, why, and an example', () {
      final outcome = ExplainModel(_data()).toEntity() as ExplainReady;
      final explanation = outcome.explanation;

      expect(outcome.left, 4);
      expect(explanation.yours.where((w) => w.marked).map((w) => w.text), [
        'go',
      ]);
      expect(explanation.right.where((w) => w.marked).map((w) => w.text), [
        'goes',
      ]);
      expect(explanation.why, isNotEmpty);
      expect(explanation.example, 'My brother plays football on Fridays.');
      // The server sends the example no voice.
      expect(explanation.exampleAudioUrl, isNull);
      expect(explanation.helpful, isNull);
    });

    test('one rated before says so', () {
      final data = _data();
      final rated = ExplainModel({
        ...data,
        'explanation': {...data.readMap('explanation')!, 'helpful': false},
      }).toEntity();

      expect((rated as ExplainReady).explanation.helpful, isFalse);
    });

    test('none left today', () {
      expect(
        const ExplainModel({
          'status': 'quota_out',
          'explanation': null,
          'left': 0,
        }).toEntity(),
        isA<ExplainQuotaOut>(),
      );
    });

    test('a question names the lesson’s version, or its concept', () {
      const answer = {'optionId': 'o1'};

      expect(
        explainRequestToJson(
          questionId: 'Q1',
          answer: answer,
          lessonVersionId: 'lv',
        ),
        {'questionVersionId': 'Q1', 'lessonVersionId': 'lv', 'answer': answer},
      );
      expect(
        explainRequestToJson(questionId: 'Q1', answer: answer, conceptId: 'c1'),
        {'questionVersionId': 'Q1', 'conceptId': 'c1', 'answer': answer},
      );
    });
  });

  group('as the dev server answers', () {
    ExplainReady read(String name) =>
        ExplainModel(asJsonMap(ApiClient.unwrap(apiFixture(name)))).toEntity()
            as ExplainReady;
    List<String> marked(List<ExplainWord> words) => [
      for (final word in words)
        if (word.marked) word.text,
    ];

    test('a choice: the wrong word, the right one, why and an example', () {
      final outcome = read('app_explanation_choice');
      final explanation = outcome.explanation;

      expect(outcome.left, 9);
      expect(marked(explanation.yours), ['am']);
      expect(marked(explanation.right), ['is']);
      expect(explanation.why, contains('He'));
      expect(explanation.example, 'He is happy.');
      expect(explanation.exampleAudioUrl, isNull);
      expect(explanation.helpful, isNull);
    });

    test('asked again: the same one, rated, and none more used', () {
      final first = read('app_explanation_choice');
      final again = read('app_explanation_asked_again');

      expect(again.explanation.id, first.explanation.id);
      expect(again.explanation.helpful, isTrue);
      expect(again.left, first.left);
    });

    test('a word order is explained word by word', () {
      final explanation = read('app_explanation_word_order').explanation;

      expect(marked(explanation.yours), ['is']);
      expect(marked(explanation.right), ['am']);
    });

    test('the other thumb after the first is refused, and the first '
        'stays', () async {
      var rated = 0;
      final adapter = FakeHttpAdapter((options) {
        if (!options.path.endsWith('rating')) {
          return FakeResponse(200, body: apiFixture('app_explanation_choice'));
        }
        return rated++ == 0
            ? FakeResponse(200, body: apiFixture('app_explanation_rating'))
            : FakeResponse(
                409,
                body: apiFixture('app_explanation_already_rated'),
              );
      });
      final subject = ExplainRepositoryImpl(
        ExplainRemoteDataSourceImpl(
          ApiClient(
            Dio(BaseOptions(baseUrl: 'https://api.test'))
              ..httpClientAdapter = adapter,
          ),
        ),
        requestOf: _asked,
        now: () => DateTime(2026, 12, 17, 10),
      );
      Future<Explanation> opened() async =>
          ((await subject.explain(_request) as Ok<ExplainOutcome>).value
                  as ExplainReady)
              .explanation;
      final given = await opened();

      await subject.rate(given.id, helpful: true);
      await subject.rate(given.id, helpful: false);

      expect(rated, 2);
      expect((await opened()).helpful, isTrue);
    });
  });

  group('the data source', () {
    test('POST where the contract says', () async {
      final adapter = FakeHttpAdapter(
        (options) => FakeResponse(
          200,
          body: options.path.endsWith('rating') ? {'statusCode': 200} : _body(),
        ),
      );
      final remote = ExplainRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
        ),
      );

      await remote.explain({'questionVersionId': 'Q1'});
      await remote.rate('ex_Q1', {'helpful': true});

      expect(adapter.requests.map((r) => '${r.method} ${r.path}'), [
        'POST /api/v1/app/explanations',
        'POST /api/v1/app/explanations/ex_Q1/rating',
      ]);
    });
  });

  group('the repository', () {
    late _Remote remote;
    late DateTime now;

    setUp(() {
      remote = _Remote();
      now = DateTime(2026, 11, 2, 10);
    });

    ExplainRepositoryImpl repository() =>
        ExplainRepositoryImpl(remote, requestOf: _asked, now: () => now);

    test('one asked for again comes at once, and counts nothing', () async {
      final subject = repository();

      final first = await subject.explain(_request);
      final again = await subject.explain(_request);

      expect((first as Ok<ExplainOutcome>).value, isA<ExplainReady>());
      final ready = (again as Ok<ExplainOutcome>).value as ExplainReady;
      expect(ready.fresh, isFalse);
      expect(ready.left, 1);
      expect(remote.asked, hasLength(1));
    });

    test(
      'another answer to the same question is another explanation',
      () async {
        final subject = repository();

        await subject.explain(_request);
        await subject.explain(
          const ExplainRequest(questionId: 'Q1', draft: ChoiceDraft('o3')),
        );

        expect(remote.asked, hasLength(2));
      },
    );

    test('none left: the server isn\'t asked again until tomorrow', () async {
      remote.left = 0;
      final subject = repository();

      await subject.explain(_request);
      final later = await subject.explain(
        const ExplainRequest(questionId: 'Q2', draft: ChoiceDraft('o1')),
      );
      expect((later as Ok<ExplainOutcome>).value, isA<ExplainQuotaOut>());
      expect(remote.asked, hasLength(1));

      now = now.add(const Duration(days: 1));
      remote.left = 3;
      final tomorrow = await subject.explain(
        const ExplainRequest(questionId: 'Q2', draft: ChoiceDraft('o1')),
      );
      expect((tomorrow as Ok<ExplainOutcome>).value, isA<ExplainReady>());
    });

    test('a failure is said, and asking again works', () async {
      final subject = repository();
      remote.offline = true;

      final failed = await subject.explain(_request);
      expect((failed as Err<ExplainOutcome>).failure, isA<NetworkFailure>());

      remote.offline = false;
      final again = await subject.explain(_request);
      expect((again as Ok<ExplainOutcome>).value, isA<ExplainReady>());
    });

    test('a question that is gone asks nothing', () async {
      final result = await ExplainRepositoryImpl(
        remote,
        requestOf: (_) => null,
      ).explain(_request);

      expect((result as Err<ExplainOutcome>).failure, isA<ValidationFailure>());
      expect(remote.asked, isEmpty);
    });

    test('the month’s budget used up is not the learner’s day', () async {
      final subject = repository();
      remote.refuses = const ApiException(
        statusCode: 429,
        code: ApiErrorCodes.aiMonthlyBudget,
        retryAfter: Duration(days: 12),
      );

      final refused = await subject.explain(_request);
      expect((refused as Err<ExplainOutcome>).failure, isA<RateLimitFailure>());

      // One of a mistake saved before still comes.
      remote.refuses = null;
      final saved = await subject.explain(_request);
      expect((saved as Ok<ExplainOutcome>).value, isA<ExplainReady>());
    });

    test('the thumbs go with the explanation, and are kept with it', () async {
      final subject = repository();
      Future<Explanation> opened() async =>
          ((await subject.explain(_request) as Ok<ExplainOutcome>).value
                  as ExplainReady)
              .explanation;
      final given = await opened();

      await subject.rate(given.id, helpful: false);

      final (id, request) = remote.rated.single;
      expect(id, given.id);
      expect(request, {'helpful': false});
      expect((await opened()).helpful, isFalse);
    });

    test('the thumbs that didn’t arrive can be given again', () async {
      final subject = repository();
      Future<bool?> helpful() async =>
          ((await subject.explain(_request) as Ok<ExplainOutcome>).value
                  as ExplainReady)
              .explanation
              .helpful;
      await helpful();
      final id = _data().readMap('explanation')!.readString('id')!;

      remote.offline = true;
      await subject.rate(id, helpful: true);
      expect(await helpful(), isNull);

      // Rated the other way on another phone: that one stays.
      remote
        ..offline = false
        ..refuses = const ApiException(
          statusCode: 409,
          code: 'explanation.already_rated',
        );
      await subject.rate(id, helpful: true);
      expect(await helpful(), isFalse);
    });
  });
}
