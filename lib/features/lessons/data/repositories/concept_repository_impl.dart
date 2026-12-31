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
import 'package:englizia/features/lessons/data/content_reports.dart';
import 'package:englizia/features/lessons/data/datasources/concept_remote_data_source.dart';
import 'package:englizia/features/lessons/data/explain_subjects.dart';
import 'package:englizia/features/lessons/data/models/concept_model.dart';
import 'package:englizia/features/lessons/data/models/explanation_model.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';
import 'package:englizia/features/lessons/domain/entities/concept.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/explanation.dart';
import 'package:englizia/features/lessons/domain/repositories/concept_repository.dart';
import 'package:englizia/features/lessons/domain/services/concept_stations.dart';

/// A change to the bank in the app's own shape, kept or just read.
typedef _BankChange = Map<String, Object?> Function(Map<String, Object?> bank);

/// A day as the bank writes it (`yyyy-mm-dd`).
String _dayOf(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

final class ConceptRepositoryImpl
    implements ConceptRepository, ExplainSubjects {
  ConceptRepositoryImpl(
    this._remote,
    this._settings, {
    ContentReports? reports,
    bool Function()? explains,
    DateTime Function()? now,
  }) : _reports = reports,
       _explains = explains ?? (() => true),
       _now = now ?? DateTime.now {
    _queue = SendQueue(
      read: () => _settings.conceptsOutbox,
      write: _settings.setConceptsOutbox,
      sendRun: _sendRun,
    );
  }

  static const _answerKind = 'answer';

  /// The most answers one sync carries (docs/api/concepts.md).
  static const _reviewsLimit = 200;

  final ConceptRemoteDataSource _remote;
  final SettingsStorageService _settings;

  /// Where «أبلغ عن مشكلة» goes; with none, it isn't offered.
  final ContentReports? _reports;

  /// Whether this account may ask for «اشرح لي», where the panel has it on.
  final bool Function() _explains;
  final DateTime Function() _now;
  late final SendQueue _queue;

  /// The questions answered, by concept: an answer takes its question out of
  /// the bank, and a report on it comes after.
  final _answered = <String, Map<String, Object?>>{};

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
    final kept? => _answeredAway(_entityOf(kept)),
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

  /// Reads of the bank on their way, and what was answered meanwhile: a
  /// read's answer, taken before those, is changed as the kept bank was.
  var _reads = 0;
  final _meanwhile = <_BankChange>[];

  @override
  Future<Result<ConceptBank>> getBank() async {
    _reads++;
    try {
      await sendPending();
      final result = await guard(() async => (await _remote.getBank()).json);
      switch (result) {
        case Ok(:final value):
          final bank = _meanwhile.fold(value, (bank, change) => change(bank));
          await _keepBank(bank);
          return Ok(_answeredAway(_entityOf(ConceptBankModel(bank))));
        case Err(:final failure):
          final kept = keptBank;
          if (failure is NetworkFailure && kept != null) return Ok(kept);
          return Err(failure);
      }
    } finally {
      if (--_reads == 0) _meanwhile.clear();
    }
  }

  ConceptBank _entityOf(ConceptBankModel bank) =>
      bank.toEntity(reports: _reports?.allowed ?? false, explains: _explains());

  Future<void> _keepBank(Map<String, Object?> bank) async {
    try {
      await _settings.setConcepts(jsonEncode(bank));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping the concepts failed');
    }
  }

  /// Changes the bank kept on the phone as the server will change its own,
  /// so the list is right until its next word, the answer gone or not.
  Future<void> _change(_BankChange change) async {
    if (_reads > 0) _meanwhile.add(change);
    if (_kept case final kept?) await _keepBank(change(kept.json));
  }

  static List<Object?> _without(
    Map<String, Object?> bank,
    String list,
    String conceptId,
  ) => [
    for (final item in bank.readList(list) ?? const <Object?>[])
      if (item is! Map || item['id'] != conceptId) item,
  ];

  /// [concept] out of today's, to wait for [day] among the later ones in
  /// their order, or among the mastered with no day.
  static _BankChange _moved(Concept concept, String? day) => (bank) {
    final name = {
      'id': concept.id,
      'ar': concept.arabic,
      'en': concept.english,
    };
    final later = _without(bank, 'later', concept.id);
    if (day != null) {
      final after = later.indexWhere(
        (item) =>
            item is Map &&
            switch (item['dueAt']) {
              final String due => due.compareTo(day) > 0,
              _ => false,
            },
      );
      later.insert(after < 0 ? later.length : after, {...name, 'dueAt': day});
    }
    return {
      ...bank,
      'due': _without(bank, 'due', concept.id),
      'later': later,
      'mastered': [
        ..._without(bank, 'mastered', concept.id),
        if (day == null) name,
      ],
    };
  };

  /// The station moves on the phone at once, as the server will move it, and
  /// the concept leaves today's list for its next day. An answer to a
  /// question the server doesn't mark has nothing to send, and moves nothing
  /// in the list: the server never hears of it.
  @override
  Future<ConceptOutcome> answer(
    Concept concept,
    ExerciseDraft draft, {
    required bool correct,
  }) async {
    final kept = _kept;
    final sent = await _enqueueAnswer(kept, concept.id, draft);
    final outcome = outcomeOf(
      concept.stations,
      correct: correct,
      rule: kept?.toEntity().rule ?? const StationRule(),
    );
    if (sent) {
      final now = _now();
      await _change(
        _moved(concept, switch (outcome.wait) {
          final wait? => _dayOf(DateTime(now.year, now.month, now.day + wait)),
          null => null,
        }),
      );
    }
    return outcome;
  }

  /// An answer to the question [conceptId] is asked with. One to a question
  /// the server doesn't mark has nothing to send: false then.
  Future<bool> _enqueueAnswer(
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
      return false;
    }
    _answered[conceptId] = question!;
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
    return true;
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
    await _change(
      (bank) => {...bank, 'silent': _without(bank, 'silent', silent.conceptId)},
    );
  }

  @override
  Future<ReportOutcome> report(
    Concept concept,
    ProblemReason reason,
    ExerciseDraft draft,
  ) => _report(concept.id, reason, draft);

  @override
  int? get reportsPerDay => _reports?.perDay;

  @override
  Future<ReportOutcome> reportSilent(
    SilentQuestion silent,
    ProblemReason reason,
    ExerciseDraft draft,
  ) => _report(silent.conceptId, reason, draft);

  Future<ReportOutcome> _report(
    String conceptId,
    ProblemReason reason,
    ExerciseDraft draft,
  ) async {
    final asked = _askedOf(conceptId, draft);
    final reports = _reports;
    if (asked == null || reports == null) {
      AppLogger.warning('A report with no answer the server takes');
      return ReportOutcome.refused;
    }
    return reports.add(
      questionId: asked.questionId,
      reason: reason,
      answer: asked.answer,
      conceptId: conceptId,
    );
  }

  /// The question [conceptId] was asked with, and [draft] to it in the
  /// server's terms.
  ({String questionId, Map<String, Object?> answer})? _askedOf(
    String conceptId,
    ExerciseDraft draft,
  ) {
    final question = _kept?.questionOf(conceptId) ?? _answered[conceptId];
    final questionId = question?.readString('id');
    final answer = question == null ? null : serverAnswerOf(question, draft);
    return questionId == null || answer == null
        ? null
        : (questionId: questionId, answer: answer);
  }

  @override
  Map<String, Object?>? explainRequestOf(ExplainRequest request) {
    final conceptId = request.conceptId;
    final asked = conceptId == null ? null : _askedOf(conceptId, request.draft);
    return asked == null
        ? null
        : explainRequestToJson(
            questionId: asked.questionId,
            answer: asked.answer,
            conceptId: conceptId,
          );
  }

  @override
  Future<void> sendPending() => _queue.flush();

  /// The answers waiting at the front go together. Any other kind is an
  /// earlier version's, and has nowhere to go.
  Future<int> _sendRun(List<Map<String, Object?>> waiting) async {
    if (waiting.first.readString('kind') != _answerKind) return 1;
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
