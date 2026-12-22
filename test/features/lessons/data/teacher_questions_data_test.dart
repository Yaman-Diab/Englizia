import 'package:dio/dio.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/data/datasources/teacher_question_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/teacher_question_model.dart';
import 'package:englizia/features/lessons/data/repositories/teacher_question_repository_impl.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_http_adapter.dart';

/// A question as the server's document has it: `StudentQuestionItemDto`.
Map<String, Object?> _question({
  String id = 'sq1',
  String status = 'answered',
  String createdAt = '2026-12-10T08:00:00+00:00',
  bool canFollowUp = true,
  List<Map<String, Object?>>? messages,
}) => {
  'id': id,
  'lessonId': 'les',
  'status': status,
  'positionSeconds': 134,
  'createdAt': createdAt,
  'unread': true,
  'canFollowUp': canFollowUp,
  'messages':
      messages ??
      [_said('student', 'why?', null), _said('teacher', 'because', 'Samer')],
};

Map<String, Object?> _said(String from, String text, String? name) => {
  'id': 'm-$text',
  'from': from,
  'authorName': name,
  'text': text,
  'createdAt': '2026-12-10T09:00:00+00:00',
};

Map<String, Object?> _list({
  String? blockedBy,
  Map<String, Object?>? ban,
  List<Map<String, Object?>> items = const [],
}) => {
  'canAsk': blockedBy == null,
  'blockedBy': blockedBy,
  'ban': ban,
  'leftToday': 10,
  'maxLength': 500,
  'unreadCount': items.length,
  'items': items,
};

void main() {
  late List<FakeResponse> answers;
  late FakeHttpAdapter adapter;

  setUp(() {
    answers = [];
    adapter = FakeHttpAdapter((_) => answers.removeAt(0));
  });

  TeacherQuestionRepositoryImpl repository() => TeacherQuestionRepositoryImpl(
    TeacherQuestionRemoteDataSourceImpl(
      ApiClient(
        Dio(BaseOptions(baseUrl: 'https://api.example.com'))
          ..httpClientAdapter = adapter,
      ),
    ),
  );

  FakeResponse ok(Object? data) =>
      FakeResponse(200, body: {'statusCode': 200, 'data': data});

  group('a lesson’s questions', () {
    test('the dev server’s answer to a guest: none, and why', () async {
      answers.add(
        FakeResponse(
          200,
          body: apiFixture('app_lesson_student_questions_guest'),
        ),
      );

      final result = await repository().list('les');

      expect(adapter.requests.single.method, 'GET');
      expect(
        adapter.requests.single.path,
        '/api/v1/app/lessons/les/student-questions',
      );
      expect(
        (result as Ok<LessonQuestions>).value,
        const LessonQuestions(
          maxLength: 500,
          block: AskBlock.account,
          leftToday: 10,
        ),
      );
    });

    test('a question is read with its whole thread', () {
      final question = lessonQuestionsFromJson(
        _list(items: [_question()]),
      ).items.single;

      expect(question.id, 'sq1');
      expect(question.text, 'why?');
      expect(question.status, QuestionStatus.answered);
      expect(question.videoPosition, const Duration(seconds: 134));
      expect(question.askedAt.toUtc(), DateTime.utc(2026, 12, 10, 8));
      expect(question.unread, isTrue);
      expect(question.canFollowUp, isTrue);
      final reply = question.replies.single;
      expect(reply.from, QuestionAuthor.teacher);
      expect(reply.authorName, 'Samer');
      expect(reply.text, 'because');
    });

    test('the newest comes first, whatever order they came in', () {
      final questions = lessonQuestionsFromJson(
        _list(
          items: [
            _question(id: 'old', createdAt: '2026-12-01T08:00:00Z'),
            _question(id: 'new', createdAt: '2026-12-09T08:00:00Z'),
          ],
        ),
      );

      expect(questions.items.map((q) => q.id), ['new', 'old']);
    });

    test('why asking is closed, and until when', () {
      LessonQuestions closed(String why, [String? until]) =>
          lessonQuestionsFromJson(
            _list(blockedBy: why, ban: until == null ? null : {'until': until}),
          );

      expect(closed('daily_limit').block, AskBlock.dailyLimit);
      expect(closed('not_available').block, AskBlock.unavailable);
      expect(closed('account_not_allowed').block, AskBlock.account);
      expect(closed('banned').block, AskBlock.banned);
      expect(closed('banned').bannedUntil, isNull);
      expect(
        closed('banned', '2026-12-21T00:00:00Z').bannedUntil?.toUtc(),
        DateTime.utc(2026, 12, 21),
      );
      expect(
        closed('something_new').block,
        AskBlock.unavailable,
        reason: 'a reason this version doesn’t know still closes the field',
      );
    });

    test('a thread with nothing in it is refused, not shown empty', () async {
      answers.add(ok(_list(items: [_question(messages: [])])));

      expect(await repository().list('les'), isA<Err<LessonQuestions>>());
    });
  });

  group('asking', () {
    OutgoingMessage message({String? questionId, Duration? at}) =>
        OutgoingMessage(
          id: 'c1',
          text: 'why?',
          writtenAt: DateTime(2026),
          videoPosition: at,
          questionId: questionId,
        );

    test('a new question carries its own id and where the video was', () async {
      answers.add(ok(_question(status: 'waiting')));

      final result = await repository().send(
        'les',
        message(at: const Duration(seconds: 134, milliseconds: 700)),
      );

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/app/lessons/les/student-questions');
      expect(request.data, {
        'clientQuestionId': 'c1',
        'text': 'why?',
        'positionSeconds': 134,
      });
      expect((result as Ok<TeacherQuestion>).value.id, 'sq1');
    });

    test('one asked before the video began says no position', () async {
      answers.add(ok(_question()));

      await repository().send('les', message());

      expect(adapter.requests.single.data, {
        'clientQuestionId': 'c1',
        'text': 'why?',
        'positionSeconds': null,
      });
    });

    test('a follow-up goes to its question, under its own id', () async {
      answers.add(ok(_question(status: 'waiting', canFollowUp: false)));

      final result = await repository().send('les', message(questionId: 'sq1'));

      final request = adapter.requests.single;
      expect(request.path, '/api/v1/app/student-questions/sq1/messages');
      expect(request.data, {'clientMessageId': 'c1', 'text': 'why?'});
      expect(
        (result as Ok<TeacherQuestion>).value.status,
        QuestionStatus.waiting,
      );
    });

    test('the dev server’s refusal of a guest comes with its code', () async {
      answers.add(
        FakeResponse(
          403,
          body: apiFixture('app_lesson_student_question_refused'),
        ),
      );

      final result = await repository().send('les', message());

      final failure = (result as Err<TeacherQuestion>).failure;
      expect(failure, isA<ForbiddenFailure>());
      expect(failure.code, 'student_question.account_not_allowed');
    });

    test('opening them is told, with nothing to send', () async {
      answers.add(
        FakeResponse(
          200,
          body: apiFixture('app_lesson_student_questions_seen'),
        ),
      );

      final result = await repository().seen('les');

      expect(result, isA<Ok<void>>());
      expect(adapter.requests.single.method, 'POST');
      expect(
        adapter.requests.single.path,
        '/api/v1/app/lessons/les/student-questions/seen',
      );
    });
  });

  group('«أسئلتي»', () {
    test('the dev server’s answer with none asked', () async {
      answers.add(
        FakeResponse(200, body: apiFixture('app_student_questions_empty')),
      );

      final result = await repository().mine();

      expect(adapter.requests.single.path, '/api/v1/app/student-questions');
      expect(adapter.requests.single.query, {'page': 1, 'pageSize': 20});
      final questions = (result as Ok<AskedQuestions>).value;
      expect(questions.items, isEmpty);
      expect(questions.hasMore, isFalse);
    });

    test('a page is read with what is left after it', () async {
      answers.add(
        ok({
          'unreadCount': 3,
          'items': [
            {
              'id': 'sq1',
              'lessonId': 'les',
              'lessonTitleAr': 'title',
              'text': 'why?',
              'status': 'hidden',
              'lastMessageAt': '2026-12-10T09:00:00Z',
              'unread': true,
            },
          ],
          'currentPage': 2,
          'pageSize': 20,
          'totalItems': 41,
          'totalPages': 3,
        }),
      );

      final result = await repository().mine(page: 2);

      expect(adapter.requests.single.query['page'], 2);
      final questions = (result as Ok<AskedQuestions>).value;
      expect(questions.unread, 3);
      expect(questions.hasMore, isTrue);
      final question = questions.items.single;
      expect(question.lessonId, 'les');
      expect(question.lessonTitle, 'title');
      expect(question.status, QuestionStatus.hidden);
      expect(question.unread, isTrue);
    });
  });

  group('the mock', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late TeacherQuestionFakeDataSource mock;

    setUp(
      () => mock = TeacherQuestionFakeDataSource(
        rootBundle,
        latency: Duration.zero,
      ),
    );

    test('keeps what is asked and followed, in both lists', () async {
      final before = (await mock.list('les')).items.length;

      await mock.ask('les', {'clientQuestionId': 'c1', 'text': 'why?'});
      await mock.followUp('q_mine_1', {
        'clientMessageId': 'c2',
        'text': 'and?',
      });

      final lesson = await mock.list('les');
      expect(lesson.items, hasLength(before + 1));
      expect(lesson.items.first.text, 'why?');
      final followed = lesson.items.singleWhere((q) => q.id == 'q_mine_1');
      expect(followed.messages.last.text, 'and?');
      expect(followed.canFollowUp, isFalse);
      expect((await mock.mine(page: 1)).items, hasLength(before + 1));
    });

    test('a reply is new until the questions are opened', () async {
      expect((await mock.mine(page: 1)).unread, 1);

      await mock.seen('les');

      expect((await mock.mine(page: 1)).unread, 0);
      expect((await mock.list('les')).unread, 0);
    });
  });
}
