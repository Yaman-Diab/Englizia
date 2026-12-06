import 'dart:async';

import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/storage/send_queue.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/datasources/learning_time_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';
import 'package:englizia/features/lessons/domain/repositories/learning_time_repository.dart';

/// The kinds as the server spells them (tried on the dev server).
const _kinds = {
  LearningKind.lesson: 'lesson',
  LearningKind.wordReview: 'word_review',
  LearningKind.mistakeBank: 'mistake_bank',
  LearningKind.shadowing: 'shadowing',
  LearningKind.unitTest: 'unit_test',
  LearningKind.placement: 'placement',
};

final class LearningTimeRepositoryImpl implements LearningTimeRepository {
  LearningTimeRepositoryImpl(
    this._remote,
    SettingsStorageService settings, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    _queue = SendQueue(
      read: () => settings.learningTimeOutbox,
      write: settings.setLearningTimeOutbox,
      sendRun: _sendRun,
    );
  }

  /// The longest stretch the server takes as one, in seconds (it refuses
  /// more, and less than one); a longer one goes as several.
  static const maxSeconds = 3600;

  /// The most stretches one sync carries.
  static const _batch = 200;

  final LearningTimeRemoteDataSource _remote;
  final DateTime Function() _now;
  late final SendQueue _queue;

  /// Stretches still being written to the phone.
  final _keeping = <Future<void>>{};

  @override
  Future<void> add(LearningKind kind, Duration time) {
    final keeping = _add(kind, time.inSeconds);
    _keeping.add(keeping);
    return keeping.whenComplete(() => _keeping.remove(keeping));
  }

  /// Each stretch has an id of its own, so sending it again is harmless.
  Future<void> _add(LearningKind kind, int seconds) async {
    final ended = syncTime(_now());
    for (var left = seconds; left > 0; left -= maxSeconds) {
      await _queue.add({
        'clientActivityId': SettingsStorageService.randomId(),
        'kind': _kinds[kind],
        'seconds': left > maxSeconds ? maxSeconds : left,
        'endedAt': ended,
      });
    }
  }

  @override
  Future<void> sendPending() async {
    await Future.wait(_keeping.toList());
    await _queue.flush();
  }

  @override
  bool get waiting => _keeping.isNotEmpty || _queue.entries.isNotEmpty;

  /// Those waiting go together, half of them when they are too many.
  Future<int> _sendRun(List<Map<String, Object?>> waiting) =>
      _send(waiting.take(_batch).toList());

  Future<int> _send(List<Map<String, Object?>> run) async {
    final int answered;
    try {
      answered = await _remote.sendActivity(run, sentAt: _now());
    } on ApiException catch (error) {
      if (error.code == ApiErrorCodes.syncBatchTooLarge && run.length > 1) {
        return _send(run.sublist(0, run.length ~/ 2));
      }
      rethrow;
    }
    if (answered == 0) {
      throw const FormatException('Sync: no result for the time sent');
    }
    return answered < run.length ? answered : run.length;
  }
}
