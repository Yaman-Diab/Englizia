import 'dart:convert';

import 'package:englizia/core/config/system_config.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/api_status_codes.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/data/models/lesson_result_model.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:flutter/services.dart';

abstract interface class LessonRemoteDataSource {
  Future<LessonModel> getLesson(String lessonId);

  /// The lesson [externalId] names, as an author last saved it: the lesson's
  /// shape, with `preview {savedAt, skippedQuestions}`. A panel account's
  /// alone: anyone else is refused (403).
  Future<LessonModel> getPreview(String externalId);

  /// The answers kept on the phone, 200 at most, the oldest first: each
  /// comes from `syncAttemptToJson`. One result for each, in their order.
  /// [judgedSince], a reply's `serverTime`, asks also for the spoken answers
  /// judged after it.
  Future<SyncReplyModel> sync(
    List<Map<String, Object?>> attempts, {
    required DateTime sentAt,
    String? judgedSince,
  });

  /// [request] comes from `attemptToJson`; true when the answer is right.
  Future<bool> reviewAnswer(String lessonId, Map<String, Object?> request);

  /// One spoken answer ([attempt] comes from `syncAttemptToJson`), for the
  /// assistant to judge now. Harmless to repeat, here or through [sync].
  Future<SyncReplyModel> speakAnswer(
    Map<String, Object?> attempt, {
    required DateTime sentAt,
  });

  /// [request] comes from `completionToJson`.
  Future<LessonResult> completeLesson(
    String lessonId,
    Map<String, Object?> request,
  );

  /// [request] comes from `watchToJson`.
  Future<void> sendWatch(String lessonId, Map<String, Object?> request);

  /// [request] comes from `savedWordToJson`.
  Future<void> sendWord(String lessonId, Map<String, Object?> request);

  /// A sentence's best shadowing. Proposed: the mock's lessons alone.
  Future<void> sendShadowing(String lessonId, Map<String, Object?> request);

  /// A try at a sentence outside the questions, through the sync with no
  /// answers (`shadowing`). Harmless to repeat; one the server refuses is
  /// logged, and isn't sent again.
  Future<void> sendPractice(
    Map<String, Object?> practice, {
    required DateTime sentAt,
  });

  /// The rows the server keeps of a lesson's sentences, or of every lesson's
  /// (`GET /api/v1/app/shadowing?lessonId=`).
  Future<List<Map<String, Object?>>> shadowingBests([String? lessonId]);

  Future<void> sendContentDone(String lessonId, Map<String, Object?> request);

  /// The address a lesson's video plays from, and when it runs out
  /// (`GET …/lessons/{id}/video`).
  Future<VideoLink> videoLink(String lessonId);

  /// Where the learner stopped in a lesson, as the server sends it
  /// (`GET …/lessons/{id}/resume`).
  Future<Map<String, Object?>> resume(String lessonId);

  /// `system/config`, for the numbers a lesson is marked by:
  /// `videoWatchPercent`, `typoMinLetters` and `speechAcceptPercent`, and
  /// whether the assistant judges spoken answers and explains wrong ones
  /// (`aiEnabled`).
  Future<Map<String, Object?>> config();

  /// Where a lesson stopped and how much of its video was watched, through
  /// the sync with no answers. [position] comes from `positionToJson`.
  Future<SyncReplyModel> sendPosition(
    Map<String, Object?> position, {
    required DateTime sentAt,
  });
}

/// A video's address, good until [expiresAt].
typedef VideoLink = ({String url, DateTime? expiresAt});

final class LessonRemoteDataSourceImpl implements LessonRemoteDataSource {
  LessonRemoteDataSourceImpl(this._client, {SystemConfig? config})
    : _config = config ?? SystemConfig(_client);

  final ApiClient _client;
  final SystemConfig _config;

  @override
  Future<LessonModel> getLesson(String lessonId) async => LessonModel(
    asJsonMap(
      await _client.get(ApiEndpoints.lesson(lessonId), conditional: true),
    ),
  );

  @override
  Future<LessonModel> getPreview(String externalId) async => LessonModel(
    asJsonMap(await _client.get(ApiEndpoints.lessonPreview(externalId))),
  );

  @override
  Future<SyncReplyModel> sync(
    List<Map<String, Object?>> attempts, {
    required DateTime sentAt,
    String? judgedSince,
  }) async => SyncReplyModel.fromJson(
    asJsonMap(
      await _client.post(
        ApiEndpoints.sync,
        data: {
          'sentAt': syncTime(sentAt),
          'attempts': attempts,
          'lastSyncAt': ?judgedSince,
        },
      ),
    ),
  );

  @override
  Future<bool> reviewAnswer(
    String lessonId,
    Map<String, Object?> request,
  ) async => reviewFromJson(
    asJsonMap(
      await _client.post(
        ApiEndpoints.lessonAnswerReview(lessonId),
        data: request,
      ),
    ),
  );

  @override
  Future<LessonResult> completeLesson(
    String lessonId,
    Map<String, Object?> request,
  ) async => lessonResultFromJson(
    asJsonMap(
      await _client.post(
        ApiEndpoints.lessonCompletion(lessonId),
        data: request,
      ),
    ),
  );

  @override
  Future<SyncReplyModel> speakAnswer(
    Map<String, Object?> attempt, {
    required DateTime sentAt,
  }) async => SyncReplyModel.fromJson(
    asJsonMap(
      await _client.post(
        ApiEndpoints.speakAnswers,
        data: {'sentAt': syncTime(sentAt), 'attempt': attempt},
      ),
    ),
  );

  @override
  Future<void> sendWord(String lessonId, Map<String, Object?> request) =>
      _client.post(ApiEndpoints.lessonWords(lessonId), data: request);

  @override
  Future<void> sendShadowing(String lessonId, Map<String, Object?> request) =>
      _client.post(ApiEndpoints.lessonShadowing(lessonId), data: request);

  /// The server wants `attempts` there, even with none.
  @override
  Future<void> sendPractice(
    Map<String, Object?> practice, {
    required DateTime sentAt,
  }) async {
    final answer = asJsonMap(
      await _client.post(
        ApiEndpoints.sync,
        data: {
          'sentAt': syncTime(sentAt),
          'attempts': const <Object?>[],
          'shadowing': [practice],
        },
      ),
    );
    for (final result in answer.readList('shadowing') ?? const <Object?>[]) {
      if (result is Map && result['status'] == 'rejected') {
        AppLogger.warning(
          'A shadowing try refused: '
          '${result.cast<String, Object?>().readMap('error')?.readString('code')}',
        );
      }
    }
  }

  @override
  Future<List<Map<String, Object?>>> shadowingBests([String? lessonId]) async =>
      [
        for (final row
            in asJsonMap(
                  await _client.get(
                    ApiEndpoints.shadowingBests,
                    query: {'lessonId': ?lessonId},
                  ),
                ).readList('items') ??
                const <Object?>[])
          if (row is Map) row.cast<String, Object?>(),
      ];

  @override
  Future<void> sendContentDone(String lessonId, Map<String, Object?> request) =>
      _client.post(ApiEndpoints.lessonContentDone(lessonId), data: request);

  @override
  Future<void> sendWatch(String lessonId, Map<String, Object?> request) =>
      _client.post(ApiEndpoints.lessonWatch(lessonId), data: request);

  @override
  Future<VideoLink> videoLink(String lessonId) async {
    final json = asJsonMap(
      await _client.get(ApiEndpoints.lessonVideo(lessonId)),
    );
    final url = json.readString('url');
    if (url == null) throw const FormatException('Video link: no address');
    return (url: url, expiresAt: json.readDateTime('expiresAt'));
  }

  @override
  Future<Map<String, Object?>> resume(String lessonId) async =>
      asJsonMap(await _client.get(ApiEndpoints.lessonResume(lessonId)));

  @override
  Future<Map<String, Object?>> config() => _config.read();

  /// The server wants `attempts` there, even with none.
  @override
  Future<SyncReplyModel> sendPosition(
    Map<String, Object?> position, {
    required DateTime sentAt,
  }) async {
    final answer = asJsonMap(
      await _client.post(
        ApiEndpoints.sync,
        data: {
          'sentAt': syncTime(sentAt),
          'attempts': const <Object?>[],
          'positions': [position],
        },
      ),
    );
    for (final result in answer.readList('positions') ?? const <Object?>[]) {
      if (result is Map && result['status'] == 'rejected') {
        AppLogger.warning('Sync: a position refused: ${result['error']}');
      }
    }
    return SyncReplyModel.fromJson(answer);
  }
}

/// Mock mode (`env/mock.json`): lessons in the app's own shape from the
/// bundled assets the tests also use. Deleted once every lesson type comes
/// from the server.
final class LessonFakeDataSource implements LessonRemoteDataSource {
  LessonFakeDataSource(
    this._bundle, {
    this.latency = const Duration(milliseconds: 500),
  });

  static const asset = 'assets/mock/lessons/lesson.json';
  static const grammarAsset = 'assets/mock/lessons/grammar.json';
  static const bookAsset = 'assets/mock/lessons/grammar_book.json';
  static const textAsset = 'assets/mock/lessons/interactive_text.json';
  static const videoAsset = 'assets/mock/lessons/interactive_video.json';
  static const vocabularyAsset = 'assets/mock/lessons/vocabulary.json';
  static const kidAsset = 'assets/mock/lessons/kid_lesson.json';
  static const kidMediaAsset = 'assets/mock/lessons/kid_media.json';
  static const brokenTextAsset =
      'assets/mock/lessons/interactive_text_broken.json';
  static const reviewsAsset = 'assets/mock/lessons/spoken_reviews.json';
  static const resultsAsset = 'assets/mock/lessons/results.json';

  /// How long the mock server takes to judge, as the design's sample does.
  static const reviewLatency = Duration(milliseconds: 1800);

  final AssetBundle _bundle;
  final Duration latency;

  /// Every other review fails, so both ends of it can be seen in mock mode.
  var _reviews = 0;

  /// Each finished lesson shows the next scenario of the design, in turn.
  var _results = 0;
  final _completions = <String>{};

  @override
  Future<LessonModel> getLesson(String lessonId) async {
    await Future<void>.delayed(latency);
    final body = jsonDecode(
      await _bundle.loadString(switch (lessonId) {
        'les_gv' => grammarAsset,
        'les_book' => bookAsset,
        'les_it' => textAsset,
        'les_it_broken' => brokenTextAsset,
        'les_iv' => videoAsset,
        'les_voc' => vocabularyAsset,
        'les_kid' => kidAsset,
        'les_kid_media' => kidMediaAsset,
        // The kids' unit's other lessons.
        _ when lessonId.startsWith('les_kid') => kidAsset,
        _ => asset,
      }),
    );
    return LessonModel(asJsonMap(ApiClient.unwrap(body)));
  }

  /// The mock's lessons by their own ids, saved a few minutes ago, their
  /// third question left out as unfinished; any other id is no lesson.
  @override
  Future<LessonModel> getPreview(String externalId) async {
    final type = switch (externalId) {
      'les_gv' || 'les_book' => 'grammar_video',
      'les_it' => 'interactive_text',
      'les_iv' => 'interactive_video',
      'les_voc' => 'vocabulary',
      'les_ex' => 'exercises',
      _ => null,
    };
    if (type == null) {
      await Future<void>.delayed(latency);
      throw const ApiException(statusCode: ApiStatusCodes.notFound);
    }
    final lesson = await getLesson(externalId);
    return LessonModel({
      ...lesson.json,
      'type': type,
      'preview': {
        'savedAt': DateTime.now()
            .subtract(const Duration(minutes: 4))
            .toUtc()
            .toIso8601String(),
        'skippedQuestions': [
          {'position': 3, 'code': 'no_correct_answer'},
        ],
      },
    });
  }

  /// Takes every answer, and marks none: the phone's marking stands.
  @override
  Future<SyncReplyModel> sync(
    List<Map<String, Object?>> attempts, {
    required DateTime sentAt,
    String? judgedSince,
  }) async {
    await Future<void>.delayed(latency);
    return SyncReplyModel([
      for (final attempt in attempts)
        SyncResultModel(
          attemptId: '${attempt['clientAttemptId']}',
          status: SyncStatus.accepted,
        ),
    ]);
  }

  @override
  Future<bool> reviewAnswer(
    String lessonId,
    Map<String, Object?> request,
  ) async {
    await Future<void>.delayed(reviewLatency);
    final fails = _reviews.isOdd;
    _reviews++;
    if (fails) throw const NetworkException('connectionError');
    return true;
  }

  /// A scenario marked offline fails once, like a phone with no connection, and
  /// what was kept for later goes through.
  @override
  Future<LessonResult> completeLesson(
    String lessonId,
    Map<String, Object?> request,
  ) async {
    await Future<void>.delayed(latency);
    final results =
        jsonDecode(await _bundle.loadString(resultsAsset))! as List<Object?>;
    final result = asJsonMap(results[_results % results.length]);
    final repeat = !_completions.add('${request['completionId']}');
    if (!repeat) _results++;
    if (repeat || result.readBool('offline') == null) {
      return lessonResultFromJson(result);
    }
    throw const NetworkException('connectionError');
  }

  /// Every outcome can be seen in mock mode by what is said or typed: "football"
  /// answers something else, "quota" ends the allowance and "later" fails.
  @override
  Future<SyncReplyModel> speakAnswer(
    Map<String, Object?> attempt, {
    required DateTime sentAt,
  }) async {
    await Future<void>.delayed(reviewLatency);
    final said = '${asJsonMap(attempt['answer'])['text']}'.toLowerCase();
    if (said.contains('later')) {
      throw const NetworkException('connectionError');
    }
    final reviews = asJsonMap(
      jsonDecode(await _bundle.loadString(reviewsAsset)),
    );
    final review = asJsonMap(
      reviews[said.contains('quota')
          ? 'quotaOut'
          : said.contains('football')
          ? 'offTopic'
          : 'answered'],
    );
    return SyncReplyModel([
      SyncResultModel.fromJson({
        ...review,
        'clientAttemptId': attempt['clientAttemptId'],
      }),
    ]);
  }

  @override
  Future<void> sendWord(String lessonId, Map<String, Object?> request) =>
      Future<void>.delayed(latency);

  @override
  Future<void> sendShadowing(String lessonId, Map<String, Object?> request) =>
      Future<void>.delayed(latency);

  @override
  Future<void> sendPractice(
    Map<String, Object?> practice, {
    required DateTime sentAt,
  }) => Future<void>.delayed(latency);

  @override
  Future<List<Map<String, Object?>>> shadowingBests([String? lessonId]) async =>
      const [];

  @override
  Future<void> sendContentDone(String lessonId, Map<String, Object?> request) =>
      Future<void>.delayed(latency);

  @override
  Future<void> sendWatch(String lessonId, Map<String, Object?> request) =>
      Future<void>.delayed(latency);

  // The mock's lessons name their videos' addresses themselves, and keep
  // their watching through `sendWatch`: none of these is asked of it.
  @override
  Future<VideoLink> videoLink(String lessonId) =>
      throw const FormatException('The mock has no video links');

  @override
  Future<Map<String, Object?>> resume(String lessonId) async => const {};

  @override
  Future<Map<String, Object?>> config() async => const {};

  @override
  Future<SyncReplyModel> sendPosition(
    Map<String, Object?> position, {
    required DateTime sentAt,
  }) => Future.delayed(latency, () => const SyncReplyModel([]));
}
