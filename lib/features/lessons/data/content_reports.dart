import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/api_status_codes.dart';
import 'package:englizia/core/storage/send_queue.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/datasources/content_report_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/content_report_model.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';

/// «أبلغ عن مشكلة» (S §18) on a lesson's question or the mistake bank's: kept
/// on the phone and sent one by one. They wait apart from the answers, as the
/// day's limit on them must hold back no answer (docs/api/content-reports.md).
final class ContentReports {
  ContentReports(
    this._remote,
    SettingsStorageService settings, {
    bool Function()? isTrial,
    DateTime Function()? now,
    int? Function()? perDay,
  }) : _isTrial = isTrial ?? (() => false),
       _perDay = perDay ?? (() => null),
       _now = now ?? DateTime.now {
    _queue = SendQueue(
      read: () => settings.reportsOutbox,
      write: settings.setReportsOutbox,
      send: _send,
    );
  }

  final ContentReportRemoteDataSource _remote;
  final bool Function() _isTrial;
  final int? Function() _perDay;

  /// How many a day the server takes (`contentReportsPerDay`), for the words
  /// that say they are used up; null when it isn't known.
  int? get perDay => switch (_perDay()) {
    final most? when most > 0 => most,
    _ => null,
  };

  final DateTime Function() _now;
  late final SendQueue _queue;

  /// The day's limit reached: none is tried before it ends.
  ({DateTime until, ApiException error})? _limit;

  /// The reports the learner waits on, by id, with what became of each.
  final _awaited = <String, ReportOutcome?>{};

  bool get _limited => switch (_limit) {
    (:final until, error: _)? => _now().isBefore(until),
    null => false,
  };

  /// The server takes no report from a trial account, so it is offered none.
  bool get allowed => !_isTrial();

  /// Keeps the report and sends it at once, after any waiting before it.
  /// One made at the day's limit isn't kept: the learner is told to send it
  /// tomorrow. [questionId] is its version's id, and [answer] the learner's
  /// in the server's terms (`serverAnswerOf`).
  Future<ReportOutcome> add({
    required String questionId,
    required ProblemReason reason,
    required Map<String, Object?> answer,
    String? lessonVersionId,
    String? conceptId,
  }) async {
    if (_limited) return ReportOutcome.limited;
    final id = SettingsStorageService.randomId();
    _awaited[id] = null;
    try {
      await _queue.add(
        contentReportToJson(
          reportId: id,
          questionId: questionId,
          reason: reason,
          answer: answer,
          lessonVersionId: lessonVersionId,
          conceptId: conceptId,
        ),
      );
      await _queue.flush();
      if (_awaited[id] case final outcome?) return outcome;
      if (_limited) {
        await _queue.remove((entry) => entry[_idKey] == id);
        return ReportOutcome.limited;
      }
      return ReportOutcome.waiting;
    } finally {
      _awaited.remove(id);
    }
  }

  static const _idKey = 'clientReportId';

  /// Sends what is waiting. Never fails.
  Future<void> sendPending() => _queue.flush();

  /// The limit is one account's.
  void forget() => _limit = null;

  Future<void> _send(Map<String, Object?> request) async {
    if (_limit case (:final until, :final error)?) {
      if (_now().isBefore(until)) throw error;
      _limit = null;
    }
    final id = request[_idKey];
    void settle(ReportOutcome outcome) {
      if (_awaited.containsKey(id)) _awaited[id as String] = outcome;
    }

    try {
      await _remote.send(request);
      settle(ReportOutcome.sent);
    } on ApiException catch (error, stackTrace) {
      if (error.code == ApiErrorCodes.contentReportNotAllowed) {
        AppLogger.error(error, stackTrace, 'A report not taken, and dropped');
        settle(ReportOutcome.refused);
        return;
      }
      if (SendQueue.refused.contains(error.statusCode)) {
        settle(ReportOutcome.refused);
      }
      final wait = error.retryAfter;
      if (error.statusCode == ApiStatusCodes.tooManyRequests && wait != null) {
        _limit = (until: _now().add(wait), error: error);
      }
      rethrow;
    }
  }
}
