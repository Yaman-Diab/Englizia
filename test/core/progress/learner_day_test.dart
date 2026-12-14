import 'dart:async';

import 'package:dio/dio.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/learner_day_interceptor.dart';
import 'package:englizia/core/progress/learner_day.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';

const _morning = ServerDay(
  localDate: '2026-12-06',
  learningSeconds: 120,
  goalMinutes: 10,
  goalMet: false,
  xp: 4,
);

const _later = ServerDay(
  localDate: '2026-12-06',
  learningSeconds: 640,
  goalMinutes: 10,
  goalMet: true,
  xp: 6,
);

const _streak = {
  'current': 1,
  'longest': 1,
  'freezes': {'available': 1, 'max': 3, 'nextGrantOn': '2026-12-12'},
  'lastEvent': null,
};

void main() {
  group('the learner’s day', () {
    late LearnerDay day;

    setUp(() => day = LearnerDay());

    test('is the server’s last word, with the streak beside it', () {
      day.read(_morning, streak: {..._streak, 'current': 0});
      day.read(_later, streak: _streak);

      expect(day.today, _later);
      expect(day.today?.minutes, 10);
      expect(day.streak?['current'], 1);
      expect(day.said, 2);
    });

    test('a reply behind what is kept arrived late, and is left out', () {
      day
        ..read(_later, streak: _streak)
        ..read(_morning, streak: {..._streak, 'current': 0});

      expect(day.today, _later);
      expect(day.streak?['current'], 1);
      expect(day.said, 1);
    });

    test('a later day replaces it, whatever its numbers; an earlier one '
        'doesn’t', () {
      const tomorrow = ServerDay(
        localDate: '2026-12-07',
        learningSeconds: 0,
        goalMinutes: 10,
        goalMet: false,
        xp: 0,
      );

      day
        ..read(_later)
        ..read(tomorrow)
        ..read(_later);

      expect(day.today, tomorrow);
    });

    test('a reply with no streak keeps the one known', () {
      day
        ..read(_morning, streak: _streak)
        ..read(_later);

      expect(day.streak, _streak);
    });

    test('the same word again changes nothing', () {
      day
        ..read(_later, streak: _streak)
        ..read(_later, streak: {..._streak});

      expect(day.said, 1);
    });

    test('a goal that changed is read, its day’s numbers the same', () {
      const raised = ServerDay(
        localDate: '2026-12-06',
        learningSeconds: 640,
        goalMinutes: 15,
        goalMet: false,
        xp: 6,
      );

      day
        ..read(_later)
        ..read(raised);

      expect(day.today, raised);
    });

    test('an account that leaves takes its day with it', () {
      day
        ..read(_later, streak: _streak)
        ..forget();

      expect(day.today, isNull);
      expect(day.streak, isNull);
      expect(day.epoch, 1);
    });
  });

  group('read from the server’s answers', () {
    late LearnerDay day;
    late Map<String, FutureOr<FakeResponse>> answers;
    late ApiClient client;
    late Completer<void> reached;

    setUp(() {
      day = LearnerDay();
      answers = {};
      reached = Completer<void>();
      client = ApiClient(
        Dio(BaseOptions(baseUrl: 'https://api.test'))
          ..httpClientAdapter = FakeHttpAdapter((request) {
            if (!reached.isCompleted) reached.complete();
            return answers[request.path]!;
          })
          ..interceptors.add(LearnerDayInterceptor(day)),
      );
    });

    void answer(String path, String fixture) =>
        answers[path] = FakeResponse(200, body: apiFixture(fixture));

    test('a sync’s reply, as the dev server gave it (2026-12-06): the goal '
        'met and the streak’s first day', () async {
      answer('/sync', 'app_sync_goal_met');

      await client.post('/sync');

      expect(
        day.today,
        const ServerDay(
          localDate: '2026-12-06',
          learningSeconds: 640,
          goalMinutes: 10,
          goalMet: true,
          xp: 0,
        ),
      );
      expect(day.streak, _streak);
    });

    test('a word review’s and the summary’s carry them the same', () async {
      answer('/reviews', 'app_word_bank_reviews_empty');
      answer('/summary', 'app_progress_summary_before_goal');

      await client.get('/summary');
      expect(day.today?.learningSeconds, 0);
      expect(day.streak?['current'], 0);

      await client.post('/reviews');
      expect(day.today?.goalMet, isTrue);
      expect(day.streak?['current'], 1);
    });

    test('an AI conversation’s summary carries them, where the document has '
        'them', () async {
      final sync = (apiFixture('app_sync_goal_met')['data']! as Map)
          .cast<String, Object?>();
      answers['/finish'] = FakeResponse(
        200,
        body: {
          'statusCode': 200,
          'data': {
            'id': 's1',
            'summary': {'today': sync['today'], 'streak': sync['streak']},
          },
        },
      );

      await client.post('/finish');

      expect(day.today?.learningSeconds, 640);
      expect(day.streak, _streak);
    });

    test('an answer whose `today` is a date says nothing of the day', () async {
      answer('/review-today', 'app_review_today');

      await client.get('/review-today');

      expect(day.today, isNull);
      expect(day.said, 0);
    });

    test('a streak with no day beside it isn’t read: nothing says which is '
        'the later', () async {
      answer('/profile', 'app_me_profile_streak');

      await client.get('/profile');

      expect(day.streak, isNull);
    });

    test('an answer to a request of the account before isn’t this one’s '
        'day', () async {
      final gate = Completer<FakeResponse>();
      answers['/sync'] = gate.future;

      final sent = client.post('/sync');
      await reached.future;
      day.forget();
      gate.complete(FakeResponse(200, body: apiFixture('app_sync_goal_met')));
      await sent;

      expect(day.today, isNull);
    });
  });
}
