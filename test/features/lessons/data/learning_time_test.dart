import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/datasources/learning_time_remote_data_source.dart';
import 'package:englizia/features/lessons/data/repositories/learning_time_repository_impl.dart';
import 'package:englizia/features/lessons/domain/repositories/learning_time_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_http_adapter.dart';

/// The server: what it was sent, and whether it can be reached.
class _Remote implements LearningTimeRemoteDataSource {
  bool offline = false;
  bool tooLarge = false;
  Future<void>? gate;
  final batches = <List<Map<String, Object?>>>[];

  @override
  Future<int> sendActivity(
    List<Map<String, Object?>> entries, {
    required DateTime sentAt,
  }) async {
    await gate;
    if (offline) throw const NetworkException('connectionError');
    if (tooLarge && entries.length > 1) {
      throw const ApiException(
        statusCode: 413,
        code: ApiErrorCodes.syncBatchTooLarge,
      );
    }
    batches.add(entries);
    return entries.length;
  }
}

void main() {
  group('the time, as the dev server took it (2026-12-03)', () {
    test('it goes through the sync with no answers, and each stretch is '
        'answered for: taken, or refused for its seconds', () async {
      final adapter = FakeHttpAdapter(
        (_) => FakeResponse(200, body: apiFixture('app_sync_activity')),
      );
      final source = LearningTimeRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
        ),
      );

      final answered = await source.sendActivity([
        {'clientActivityId': 'a1', 'kind': 'lesson', 'seconds': 61},
      ], sentAt: DateTime.utc(2026, 12, 3, 4, 40));

      final request = adapter.requests.single;
      expect(request.path, '/api/v1/app/sync');
      expect(request.data, {
        'sentAt': '2026-12-03T04:40:00.000Z',
        'attempts': const <Object?>[],
        'activity': [
          {'clientActivityId': 'a1', 'kind': 'lesson', 'seconds': 61},
        ],
      });
      expect(answered, 8);
      // What it said of the eight tried: no seconds, less than none and five
      // hours refused; an hour, and any day, taken.
      final said = [
        for (final result in asJsonMap(
          ApiClient.unwrap(apiFixture('app_sync_activity')),
        ).readList('activity')!)
          asJsonMap(result).readString('status'),
      ];
      expect(said, [
        'rejected',
        'rejected',
        'rejected',
        'accepted',
        'accepted',
        'accepted',
        'accepted',
        'accepted',
      ]);
    });
  });

  group('the repository', () {
    late _Remote remote;
    late SettingsStorageService settings;
    late LearningTimeRepositoryImpl repository;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = SettingsStorageService(await SharedPreferences.getInstance());
      remote = _Remote();
      repository = LearningTimeRepositoryImpl(
        remote,
        settings,
        now: () => DateTime.utc(2026, 12, 3, 9),
      );
    });

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    List<Object?> waiting() =>
        jsonDecode(settings.learningTimeOutbox ?? '[]') as List<Object?>;

    test(
      'a stretch goes by its kind, its seconds and an id of its own',
      () async {
        await repository.add(
          LearningKind.wordReview,
          const Duration(seconds: 95, milliseconds: 700),
        );
        await settle();

        final sent = remote.batches.single.single;
        expect(sent['clientActivityId'], isNotEmpty);
        expect(sent['kind'], 'word_review');
        expect(sent['seconds'], 95);
        expect(sent['endedAt'], '2026-12-03T09:00:00.000Z');
        expect(waiting(), isEmpty);
      },
    );

    test('says whether any still waits: the server’s day counts only '
        'what reached it', () async {
      expect(repository.waiting, isFalse);
      remote.offline = true;

      await repository.add(LearningKind.lesson, const Duration(seconds: 30));
      await repository.sendPending();
      expect(repository.waiting, isTrue);

      remote.offline = false;
      await repository.sendPending();
      expect(repository.waiting, isFalse);
    });

    test('each kind by the server’s name for it', () async {
      remote.offline = true;
      for (final kind in LearningKind.values) {
        await repository.add(kind, const Duration(seconds: 5));
      }

      expect(waiting().map((entry) => asJsonMap(entry)['kind']), [
        'lesson',
        'word_review',
        'mistake_bank',
        'shadowing',
        'unit_test',
        'placement',
      ]);
    });

    test('less than a second is nothing; more than an hour goes as '
        'stretches the server takes', () async {
      remote.offline = true;
      await repository.add(
        LearningKind.lesson,
        const Duration(milliseconds: 900),
      );
      expect(waiting(), isEmpty);

      await repository.add(LearningKind.lesson, const Duration(seconds: 7300));

      expect(waiting().map((entry) => asJsonMap(entry)['seconds']), [
        3600,
        3600,
        100,
      ]);
      expect(
        waiting().map((entry) => asJsonMap(entry)['clientActivityId']).toSet(),
        hasLength(3),
      );
    });

    test('offline it waits, and those waiting go together', () async {
      remote.offline = true;
      await repository.add(LearningKind.lesson, const Duration(seconds: 30));
      await repository.add(LearningKind.shadowing, const Duration(seconds: 20));
      await settle();
      expect(remote.batches, isEmpty);

      remote.offline = false;
      await repository.sendPending();

      expect(remote.batches.single, hasLength(2));
      expect(waiting(), isEmpty);
    });

    test('too many at once: half of them, then the rest', () async {
      remote.offline = true;
      for (var i = 0; i < 4; i++) {
        await repository.add(LearningKind.lesson, const Duration(seconds: 9));
      }
      await settle();
      remote
        ..offline = false
        ..tooLarge = true;

      await repository.sendPending();

      expect(remote.batches.map((batch) => batch.length), [1, 1, 1, 1]);
      expect(waiting(), isEmpty);
    });

    test('sending waits for a stretch still being kept', () async {
      final keeping = repository.add(
        LearningKind.lesson,
        const Duration(seconds: 40),
      );

      await repository.sendPending();

      expect(remote.batches.expand((batch) => batch), hasLength(1));
      await keeping;
    });

    test('signing out forgets what waits', () async {
      remote.offline = true;
      await repository.add(LearningKind.lesson, const Duration(seconds: 30));

      await settings.clearAccountData();

      expect(settings.learningTimeOutbox, isNull);
    });
  });
}
