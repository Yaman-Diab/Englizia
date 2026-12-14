import 'package:dio/dio.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/me/data/datasources/profile_remote_data_source.dart';
import 'package:englizia/features/me/data/repositories/profile_repository_impl.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/fakes.dart';

/// The live account calls «أنا» and the settings make
/// (docs/api/openapi.json): enrollments by track, `/me` and `/me/learning`.
/// The server's switches, all [on] or all off.
Map<String, Object?> _all({required bool on}) => {
  for (final kind in ['goalReminder', 'streakRisk', 'teacherReply']) kind: on,
};

void main() {
  late FakeHttpAdapter adapter;
  late SettingsStorageService settings;
  late ProfileRepositoryImpl repository;

  Future<void> answer(FakeResponse Function() response) async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsStorageService(await SharedPreferences.getInstance());
    adapter = FakeHttpAdapter((_) => response());
    repository = ProfileRepositoryImpl(
      ProfileRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
        ),
      ),
      settings: settings,
      tokens: FakeTokenStorage(),
      devicePlatform: 'android',
    );
  }

  group('«أنا» from GET /api/v1/app/me/profile', () {
    test('the dev server\u2019s answer for a guest', () async {
      await answer(
        () => FakeResponse(200, body: apiFixture('app_me_profile_guest')),
      );

      final profile = switch (await repository.getProfile()) {
        Ok(:final value) => value,
        Err(:final failure) => fail('$failure'),
      };

      expect(adapter.requests.single.path, '/api/v1/app/me/profile');
      expect(profile.name, 'متعلّم');
      expect(profile.email, isNull);
      expect(profile.accountNumber, 'EZ-1011');
      expect(profile.lessonsDone, 1);
      expect(profile.learningDays, 1);
      final track = profile.tracks.single;
      expect(track.trackId, '01a1f24f-ea3e-7693-b3a7-a60061ac9a53');
      expect(track.enrollmentId, track.trackId);
      expect(track.audience, TrackAudience.self, reason: 'adult');
      expect((track.levelLabel, track.unit, track.units), ('A1', 1, 2));
      expect(track.unitCoverUrl, endsWith('.webp'));
      expect(track.active, isTrue);
      // Not built on the server yet: «أنا» draws its v0.1 frame.
      expect(profile.week, isNull);
      expect(profile.streak, isNull);
      expect(profile.points, isNull);
      expect(profile.placement, isNull);
    });

    test('the week and the points, as the dev server answered '
        '(2026-12-03): today is the phone\u2019s day', () async {
      SharedPreferences.setMockInitialValues({});
      final source = ProfileRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = FakeHttpAdapter(
              (_) => FakeResponse(200, body: apiFixture('app_me_profile_week')),
            ),
        ),
        now: () => DateTime(2026, 12, 2, 23, 50),
      );

      final profile = (await source.getProfile()).toEntity();

      expect(profile.points, const Points(total: 0, week: 0));
      final week = profile.week!;
      expect(week.goalMinutes, 10);
      expect(week.days.map((day) => day.date.day), [28, 29, 30, 1, 2, 3, 4]);
      expect(week.today, 4);
      expect(week.days[5].minutes, 63);
    });

    test('the streak and its freezes, as the dev server answered '
        '(2026-12-04)', () async {
      await answer(
        () => FakeResponse(200, body: apiFixture('app_me_profile_streak')),
      );

      final profile = switch (await repository.getProfile()) {
        Ok(:final value) => value,
        Err(:final failure) => fail('$failure'),
      };

      final streak = profile.streak!;
      expect((streak.current, streak.longest), (1, 1));
      expect((streak.freezes, streak.maxFreezes), (1, 3));
      expect(streak.nextFreezeWeekday, DateTime.saturday);
      expect(profile.week, isNotNull);
      expect(profile.lessonsDone, 2);
    });

    test('a school student\u2019s track reads as one', () async {
      final body = apiFixture('app_me_profile_guest');
      final tracks = (body['data']! as Map)['tracks'] as List;
      (tracks.single as Map)['audience'] = 'school_student';
      await answer(() => FakeResponse(200, body: body));

      final profile = (await repository.getProfile()) as Ok<Profile>;

      expect(profile.value.tracks.single.audience, TrackAudience.schoolStudent);
    });
  });

  group('enrollments, by their track', () {
    test('PUT /api/v1/app/enrollments/{trackId}/active', () async {
      await answer(() => const FakeResponse(200));
      expect(await repository.switchTrack('trk_emar'), isA<Ok<void>>());

      final request = adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/api/v1/app/enrollments/trk_emar/active');
    });

    test('the home kept on the phone goes with the track or the level left, '
        'and stays when the server refused', () async {
      await answer(() => const FakeResponse(200));
      await settings.setHome('{}');
      await repository.switchTrack('trk_emar');
      expect(settings.home, isNull);

      await settings.setHome('{}');
      await repository.changeLevel('trk_emar', 'lvl_2');
      expect(settings.home, isNull);

      await answer(() => const FakeResponse(500, body: {}));
      await settings.setHome('{}');
      expect(await repository.switchTrack('trk_emar'), isA<Err<void>>());
      expect(settings.home, '{}');
    });

    test('PUT /api/v1/app/enrollments/{trackId}/level', () async {
      await answer(() => const FakeResponse(200));
      await repository.changeLevel('trk_emar', 'lvl_emar_08');

      final request = adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/api/v1/app/enrollments/trk_emar/level');
      expect(request.data, {'levelId': 'lvl_emar_08'});
    });
  });

  group('the goal and the reminder', () {
    test('read from the account: the dev server answer', () async {
      await answer(() => FakeResponse(200, body: apiFixture('app_me_guest')));
      final result = await repository.getPreferences();

      expect(adapter.requests.single.path, '/api/v1/app/me');
      expect(
        (result as Ok<Preferences>).value,
        const Preferences(dailyGoalMinutes: 10, notifications: true),
      );
    });

    test('the reminder reads "HH:mm:ss"', () async {
      final me = apiFixture('app_me_guest');
      final user = {...me['data']! as Map<String, Object?>};
      user['reminderTime'] = '19:30:00';
      await answer(() => FakeResponse(200, body: {...me, 'data': user}));

      final preferences = (await repository.getPreferences() as Ok).value;
      expect(
        preferences,
        const Preferences(
          dailyGoalMinutes: 10,
          notifications: true,
          reminderHour: 19,
          reminderMinute: 30,
        ),
      );
    });

    test('PUT /api/v1/app/me/learning, the reminder as "HH:mm:ss"', () async {
      await answer(() => const FakeResponse(200));
      await repository.savePreferences(
        const Preferences(
          dailyGoalMinutes: 15,
          notifications: true,
          reminderHour: 8,
          reminderMinute: 5,
        ),
      );

      final request = adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/api/v1/app/me/learning');
      expect(request.data, {
        'dailyGoalMinutes': 15,
        'reminderTime': '08:05:00',
        'notifications': _all(on: true),
      });
    });

    test('no reminder is null', () async {
      await answer(() => const FakeResponse(200));
      await repository.savePreferences(
        const Preferences(dailyGoalMinutes: 5, notifications: true),
      );
      expect(adapter.requests.single.data, {
        'dailyGoalMinutes': 5,
        'reminderTime': null,
        'notifications': _all(on: true),
      });
    });

    test(
      'one switch for the server\'s three: off sends them all off',
      () async {
        await answer(() => const FakeResponse(200));
        await repository.savePreferences(
          const Preferences(dailyGoalMinutes: 10, notifications: false),
        );
        expect(
          (adapter.requests.single.data as Map)['notifications'],
          _all(on: false),
        );
      },
    );

    test('the switch is on while the server would send any of them', () async {
      Future<bool> read(Object? notifications) async {
        final me = apiFixture('app_me_guest');
        (me['data']! as Map<String, Object?>)['notifications'] = notifications;
        await answer(() => FakeResponse(200, body: me));
        final preferences = (await repository.getPreferences() as Ok).value;
        return (preferences as Preferences).notifications;
      }

      expect(await read(_all(on: false)), isFalse);
      expect(await read({..._all(on: false), 'teacherReply': true}), isTrue);
      expect(await read(null), isTrue, reason: 'an answer without them');
    });
  });
}
