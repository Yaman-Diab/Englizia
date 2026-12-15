import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/content_reports.dart';
import 'package:englizia/features/lessons/data/datasources/content_report_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/content_report_model.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_content_reports.dart';
import '../../../helpers/fake_http_adapter.dart';

void main() {
  late FakeReportsRemote remote;
  late SettingsStorageService settings;
  late DateTime now;
  late bool trial;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsStorageService(await SharedPreferences.getInstance());
    remote = FakeReportsRemote();
    now = DateTime.utc(2026, 12, 14, 20);
    trial = false;
  });

  ContentReports reports() =>
      ContentReports(remote, settings, isTrial: () => trial, now: () => now);

  Future<void> report(
    ContentReports subject, [
    String questionId = 'qv1',
  ]) async {
    await subject.add(
      questionId: questionId,
      reason: ProblemReason.audio,
      answer: const {'optionId': 'a'},
      lessonVersionId: 'lv',
    );
    await pumpEventQueue();
  }

  List<Object?> waiting() =>
      jsonDecode(settings.reportsOutbox ?? '[]') as List<Object?>;

  test('each reason goes by the server’s name', () {
    expect(ProblemReason.values.map(reportReasonToJson), [
      'answer_also_correct',
      'audio_problem',
      'question_error',
      'translation_inaccurate',
      'other',
    ]);
  });

  test('a new report and one repeated are both taken, as the dev server '
      'answered (2026-12-14)', () async {
    final answers = [
      FakeResponse(201, body: apiFixture('app_content_report_created')),
      FakeResponse(200, body: apiFixture('app_content_report_repeated')),
    ];
    final adapter = FakeHttpAdapter((_) => answers.removeAt(0));
    final source = ContentReportRemoteDataSourceImpl(
      ApiClient(
        Dio(BaseOptions(baseUrl: 'https://api.test'))
          ..httpClientAdapter = adapter,
      ),
    );
    final request = contentReportToJson(
      reportId: 'r1',
      questionId: 'qv1',
      reason: ProblemReason.other,
      answer: const {'optionId': 'a'},
      lessonVersionId: 'lv',
    );

    await source.send(request);
    await source.send(request);

    expect(adapter.requests.map((r) => (r.method, r.path)).toSet(), {
      ('POST', '/api/v1/app/content-reports'),
    });
    expect(adapter.requests.first.data, {
      'clientReportId': 'r1',
      'reason': 'other',
      'questionVersionId': 'qv1',
      'lessonVersionId': 'lv',
      'answer': {'optionId': 'a'},
    });
  });

  test('offline it waits, and goes under the same id', () async {
    final subject = reports();
    remote.refuses = const NetworkException('connectionError');
    await report(subject);
    final kept = waiting().single! as Map;

    remote.refuses = null;
    await reports().sendPending();

    expect(remote.sent.single['clientReportId'], kept['clientReportId']);
    expect(waiting(), isEmpty);
  });

  test(
    'the day’s limit keeps them, and none is tried before it ends',
    () async {
      final subject = reports();
      remote.refuses = const ApiException(
        statusCode: 429,
        code: 'content_report.daily_limit',
        retryAfter: Duration(hours: 4),
      );
      await report(subject);
      await report(subject, 'qv2');
      await subject.sendPending();

      expect(remote.tries, 1);
      expect(waiting(), hasLength(2));

      remote.refuses = null;
      now = now.add(const Duration(hours: 4));
      await subject.sendPending();

      expect(remote.sent.map((r) => r['questionVersionId']), ['qv1', 'qv2']);
      expect(waiting(), isEmpty);
    },
  );

  test('another account has its own day', () async {
    final subject = reports();
    remote.refuses = const ApiException(
      statusCode: 429,
      retryAfter: Duration(hours: 4),
    );
    await report(subject);

    await settings.clearAccountData();
    subject.forget();
    remote.refuses = null;
    await report(subject, 'qv2');

    expect(remote.sent.single['questionVersionId'], 'qv2');
  });

  test('one refused for good is dropped, and the next goes', () async {
    final subject = reports();
    for (final refusal in const [
      ApiException(statusCode: 422, code: 'content_report.reason_not_allowed'),
      ApiException(
        statusCode: 403,
        code: ApiErrorCodes.contentReportNotAllowed,
      ),
    ]) {
      remote.refuses = refusal;
      await report(subject);
      expect(waiting(), isEmpty, reason: refusal.code);
    }

    remote.refuses = null;
    await report(subject, 'qv2');
    expect(remote.sent.single['questionVersionId'], 'qv2');
  });

  test('a suspended account’s wait', () async {
    remote.refuses = const ApiException(
      statusCode: 403,
      code: ApiErrorCodes.accountDisabled,
    );

    await report(reports());

    expect(waiting(), hasLength(1));
  });

  test('a trial account is offered none', () {
    expect(reports().allowed, isTrue);
    trial = true;
    expect(reports().allowed, isFalse);
  });
}
