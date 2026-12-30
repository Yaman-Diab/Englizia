import 'dart:async';
import 'dart:convert';

import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/result/guard.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/data/datasources/explain_remote_data_source.dart';
import 'package:englizia/features/lessons/domain/entities/explanation.dart';
import 'package:englizia/features/lessons/domain/repositories/explain_repository.dart';

final class ExplainRepositoryImpl implements ExplainRepository {
  ExplainRepositoryImpl(
    this._remote, {
    required Map<String, Object?>? Function(ExplainRequest request) requestOf,
    DateTime Function()? now,
  }) : _requestOf = requestOf,
       _now = now ?? DateTime.now;

  final ExplainRemoteDataSource _remote;

  /// What is asked, in the server's terms (`ExplainSubjects`).
  final Map<String, Object?>? Function(ExplainRequest request) _requestOf;
  final DateTime Function() _now;

  /// Explanations already given, by what was asked: opened again, they show
  /// at once and count nothing.
  final _given = <String, Explanation>{};

  /// The explanations left, once the server has said, and the day it said
  /// it: the count renews the next day.
  int? _count;
  DateTime? _countDay;

  int? get _left {
    final day = _countDay;
    final now = _now();
    final today =
        day != null &&
        day.year == now.year &&
        day.month == now.month &&
        day.day == now.day;
    return today ? _count : null;
  }

  set _left(int value) {
    _count = value;
    _countDay = _now();
  }

  @override
  void forget() {
    _given.clear();
    _count = null;
    _countDay = null;
  }

  @override
  Future<Result<ExplainOutcome>> explain(ExplainRequest request) async {
    final asked = _requestOf(request);
    if (asked == null) {
      AppLogger.warning('An explanation of no answer the server takes');
      return const Err(ValidationFailure());
    }
    final key = jsonEncode(asked);
    if (_given[key] case final given?) {
      return Ok(ExplainReady(given, left: _left, fresh: false));
    }
    // Asked with none left too: the server gives one it has kept for nothing.
    final result = await guard(
      () async => (await _remote.explain(asked)).toEntity(),
    );
    switch (result) {
      case Ok(value: ExplainReady(:final explanation, :final left)):
        _given[key] = explanation;
        if (left != null) _left = left;
      case Ok(value: ExplainQuotaOut()):
        _left = 0;
      case Err():
        break;
    }
    return result;
  }

  @override
  Future<void> rate(String explanationId, {required bool helpful}) async {
    final result = await guard(
      () => _remote.rate(explanationId, {'helpful': helpful}),
    );
    switch (result) {
      // Rated before with the other thumb, which stays.
      case Err(failure: ConflictFailure()):
        _rated(explanationId, helpful: !helpful);
      case Err(:final failure):
        AppLogger.info('Rating an explanation failed: $failure');
      case Ok():
        _rated(explanationId, helpful: helpful);
    }
  }

  /// Opened again, it says it was rated, and isn't asked about twice.
  void _rated(String explanationId, {required bool helpful}) =>
      _given.updateAll(
        (_, given) =>
            given.id == explanationId ? given.rated(helpful: helpful) : given,
      );
}
