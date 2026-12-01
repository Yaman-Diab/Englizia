import 'dart:convert';

import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/result/guard.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/send_queue.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/datasources/concept_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/concept_model.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';
import 'package:englizia/features/lessons/domain/entities/concept.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/repositories/concept_repository.dart';
import 'package:englizia/features/lessons/domain/services/concept_stations.dart';

final class ConceptRepositoryImpl implements ConceptRepository {
  ConceptRepositoryImpl(
    this._remote,
    this._settings, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    _queue = SendQueue(
      read: () => _settings.conceptsOutbox,
      write: _settings.setConceptsOutbox,
      sendRun: _sendRun,
    );
  }

  static const _answerKind = 'answer';
  static const _reportKind = 'report';

  /// The most answers one sync carries (docs/api/concepts.md).
  static const _reviewsLimit = 200;

  final ConceptRemoteDataSource _remote;
  final SettingsStorageService _settings;
  final DateTime Function() _now;
  late final SendQueue _queue;

  /// The bank as last received, in the app's own shape, so a session runs
  /// offline.
  ConceptBankModel? get _kept {
    final kept = _settings.concepts;
    if (kept == null) return null;
    try {
      return ConceptBankModel(asJsonMap(jsonDecode(kept)));
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'The kept concepts are unreadable');
      return null;
    }
  }

  @override
  ConceptBank? get keptBank => switch (_kept) {
    final kept? => _answeredAway(kept.toEntity()),
    null => null,
  };

  /// Concepts answered and not yet heard of by the server are done for today,
  /// silent ones too.
  ConceptBank _answeredAway(ConceptBank bank) {
    final answered = {
      for (final entry in _queue.entries)
        if (entry.readString('kind') == _answerKind)
          entry.readString('conceptId'),
    };
    if (answered.isEmpty) return bank;
    return bank.copyWith(
      due: [...bank.due.where((concept) => !answered.contains(concept.id))],
      silent: [
        ...bank.silent.where((silent) => !answered.contains(silent.conceptId)),
      ],
    );
  }

  @override
  Future<Result<ConceptBank>> getBank() async {
    await sendPending();
    final result = await guard(() async => (await _remote.getBank()).json);
    switch (result) {
      case Ok(:final value):
        try {
          await _settings.setConcepts(jsonEncode(value));
        } catch (error, stackTrace) {
          AppLogger.error(error, stackTrace, 'Keeping the concepts failed');
        }
        return Ok(_answeredAway(ConceptBankModel(value).toEntity()));
      case Err(:final failure):
        final kept = keptBank;
        if (failure is NetworkFailure && kept != null) return Ok(kept);
        return Err(failure);
    }
  }

  /// The station moves on the phone at once, as the server will move it. An
  /// answer to a question the server doesn't mark has nothing to send.
  @override
  Future<ConceptOutcome> answer(
    Concept concept,
    ExerciseDraft draft, {
    required bool correct,
  }) async {
    final kept = _kept;
    await _enqueueAnswer(kept, concept.id, draft);
    return outcomeOf(
      concept.stations,
      correct: correct,
      rule: kept?.toEntity().rule ?? const StationRule(),
    );
  }

  /// An answer to the question [conceptId] is asked with. One to a question
  /// the server doesn't mark has nothing to send.
  Future<void> _enqueueAnswer(
    ConceptBankModel? kept,
    String conceptId,
    ExerciseDraft draft, {
    bool hinted = false,
  }) async {
    final question = kept?.questionOf(conceptId);
    final questionId = question?.readString('id');
    final answer = question == null ? null : serverAnswerOf(question, draft);
    if (questionId == null || answer == null) {
      AppLogger.warning('A concept\'s answer with nothing to send');
      return;
    }
    await _queue.add({
      'kind': _answerKind,
      'conceptId': conceptId,
      'request': conceptReviewToJson(
        attemptId: SettingsStorageService.randomId(),
        conceptId: conceptId,
        questionId: questionId,
        answer: answer,
        at: _now(),
        hinted: hinted,
      ),
    });
  }

  @override
  List<SilentQuestion> silentFor(String trackId) => [
    for (final silent in keptBank?.silent ?? const <SilentQuestion>[])
      if (silent.trackId == trackId) silent,
  ];

  /// Its question leaves the bank kept on the phone, so no lesson asks it
  /// again before the server's next word.
  @override
  Future<void> answerSilent(
    SilentQuestion silent,
    ExerciseDraft draft, {
    bool hinted = false,
  }) async {
    final kept = _kept;
    await _enqueueAnswer(kept, silent.conceptId, draft, hinted: hinted);
    if (kept == null) return;
    try {
      await _settings.setConcepts(
        jsonEncode({
          ...kept.json,
          'silent': [
            for (final item
                in kept.json.readList('silent') ?? const <Object?>[])
              if (item is! Map || item['id'] != silent.conceptId) item,
          ],
        }),
      );
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping the concepts failed');
    }
  }

  @override
  Future<void> report(Concept concept, ProblemReason reason) =>
      _report(concept.id, concept.question?.id, reason);

  @override
  Future<void> reportSilent(SilentQuestion silent, ProblemReason reason) =>
      _report(silent.conceptId, silent.question.id, reason);

  Future<void> _report(
    String conceptId,
    String? questionId,
    ProblemReason reason,
  ) => _queue.add({
    'kind': _reportKind,
    'request': {
      'reportId': SettingsStorageService.randomId(),
      'conceptId': conceptId,
      'questionId': ?questionId,
      'reason': reason.name,
    },
  });

  @override
  Future<void> sendPending() => _queue.flush();

  /// A report goes alone; the answers waiting at the front go together.
  Future<int> _sendRun(List<Map<String, Object?>> waiting) async {
    final first = waiting.first;
    if (first.readString('kind') == _reportKind) {
      await _remote.sendReport(asJsonMap(first['request']));
      return 1;
    }
    final run = [
      ...waiting
          .takeWhile((entry) => entry.readString('kind') == _answerKind)
          .take(_reviewsLimit),
    ];
    // An answer kept by an earlier version, in a shape the server never
    // took, has nowhere to go.
    if (asJsonMap(run.first['request'])['clientAttemptId'] == null) return 1;
    return _sendReviews([
      ...run.takeWhile(
        (entry) => asJsonMap(entry['request'])['clientAttemptId'] != null,
      ),
    ]);
  }

  /// Sends [run], and says how many of them the server answered for. Each
  /// result is final: one refused (a second answer in a day, a concept no
  /// longer in the bank) isn't sent again. The bank is asked for again when
  /// the list next opens, so no result is taken here.
  Future<int> _sendReviews(List<Map<String, Object?>> run) async {
    final List<ConceptReviewResult> results;
    try {
      results = await _remote.sendReviews([
        for (final entry in run) asJsonMap(entry['request']),
      ], sentAt: _now());
    } on ApiException catch (error) {
      // More than the server takes at once: half of them, then the rest.
      if (error.code == ApiErrorCodes.syncBatchTooLarge && run.length > 1) {
        return _sendReviews(run.sublist(0, run.length ~/ 2));
      }
      rethrow;
    }
    if (results.isEmpty) {
      throw const FormatException('Concepts: no result for the answers sent');
    }
    for (final result in results) {
      if (result.errorCode case final code?) {
        AppLogger.warning('A concept\'s answer refused: $code');
      }
    }
    return results.length < run.length ? results.length : run.length;
  }
}
