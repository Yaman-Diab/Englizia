import 'dart:async';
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
import 'package:englizia/features/talk/data/datasources/talk_remote_data_source.dart';
import 'package:englizia/features/talk/data/models/talk_model.dart';
import 'package:englizia/features/talk/domain/entities/talk.dart';
import 'package:englizia/features/talk/domain/repositories/talk_repository.dart';

final class TalkRepositoryImpl implements TalkRepository {
  TalkRepositoryImpl(this._remote, this._settings, {DateTime Function()? now})
    : _now = now ?? DateTime.now {
    _runs = SendQueue(
      read: () => _settings.talkOutbox,
      write: _settings.setTalkOutbox,
      sendRun: _sendRuns,
    );
  }

  final TalkRemoteDataSource _remote;
  final SettingsStorageService _settings;
  final DateTime Function() _now;

  /// Written conversations' runs the server hasn't answered for.
  late final SendQueue _runs;

  /// The most runs one sync carries.
  static const _batch = 50;

  /// A conversation whose start wasn't answered keeps its id, so trying again
  /// doesn't count another against the day's.
  final _startIds = <String, String>{};

  /// A turn sent again after a failure keeps its id, so the server counts it
  /// once.
  final _turnIds = <String, String>{};

  /// Conversations the server has ended, to read and not to end.
  final _ended = <String>{};

  /// Conversations the assistant was turned off in.
  final _stopped = <String>{};

  /// What a turn is refused with when no other turn can be taken.
  static const _assistantStopped = {
    ApiErrorCodes.aiOff,
    ApiErrorCodes.aiKidsMode,
    ApiErrorCodes.aiAccountNotAllowed,
    ApiErrorCodes.aiDailyLimit,
    ApiErrorCodes.aiMonthlyBudget,
  };

  @override
  TalkHome? get keptHome {
    final kept = _settings.talk;
    if (kept == null) return null;
    try {
      return TalkHomeModel(asJsonMap(jsonDecode(kept))).toEntity();
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'The kept scenarios are unreadable');
      return null;
    }
  }

  /// A run still waiting goes first, so the list counts it.
  @override
  Future<Result<TalkHome>> getHome() async {
    await _runs.flush();
    final result = await guard(() async => (await _remote.getHome()).json);
    switch (result) {
      case Ok(:final value):
        try {
          await _settings.setTalk(jsonEncode(value));
        } catch (error, stackTrace) {
          AppLogger.error(error, stackTrace, 'Keeping the scenarios failed');
        }
        return Ok(TalkHomeModel(value).toEntity());
      case Err(:final failure):
        final kept = keptHome;
        if (failure is NetworkFailure && kept != null) return Ok(kept);
        return Err(failure);
    }
  }

  @override
  Future<Result<Scenario>> getScenario(String id) =>
      guard(() async => (await _remote.getScenario(id)).toEntity());

  @override
  Future<Result<String>> start(Scenario scenario) {
    final id = _startIds[scenario.id] ??= SettingsStorageService.randomId();
    return guard(() async {
      final conversationId = await _remote.start(
        talkStartToJson(scenario, sessionId: id),
      );
      _startIds.remove(scenario.id);
      return conversationId;
    });
  }

  @override
  Future<Result<TalkReply?>> say(
    String conversationId, {
    required int turn,
    required String text,
    required SaidVia via,
  }) {
    final turnId = _turnIds['$conversationId/$turn'] ??=
        SettingsStorageService.randomId();
    return guard(() async {
      final TalkReply reply;
      try {
        reply = (await _remote.say(
          conversationId,
          talkTurnToJson(turnId: turnId, text: text, via: via),
        )).toEntity();
      } on ApiException catch (error) {
        if (error.code == ApiErrorCodes.conversationFinished) {
          _ended.add(conversationId);
          return null;
        }
        if (_assistantStopped.contains(error.code)) {
          _stopped.add(conversationId);
          return null;
        }
        rethrow;
      }
      if (reply.over) _ended.add(conversationId);
      return reply;
    });
  }

  @override
  bool assistantStopped(String conversationId) =>
      _stopped.contains(conversationId);

  @override
  Future<Result<TalkNotes>> finish(
    String conversationId, {
    bool unavailable = false,
  }) => guard(
    () async =>
        (_ended.contains(conversationId)
                ? await _remote.notes(conversationId)
                : await _remote.finish(
                    conversationId,
                    unavailable:
                        unavailable || _stopped.contains(conversationId),
                  ))
            .toEntity(),
  );

  @override
  Future<void> addRun(Scenario scenario, {required Set<String> tasksDone}) =>
      _runs.add(
        talkRunToJson(
          scenario,
          runId: SettingsStorageService.randomId(),
          tasksDone: tasksDone,
          at: _now(),
        ),
      );

  @override
  Future<void> sendPending() => _runs.flush();

  /// Those waiting go together, half of them when they are too many. One the
  /// server refuses isn't sent again.
  Future<int> _sendRuns(List<Map<String, Object?>> waiting) =>
      _send(waiting.take(_batch).toList());

  Future<int> _send(List<Map<String, Object?>> runs) async {
    final int answered;
    try {
      answered = await _remote.sendRuns(runs, sentAt: _now());
    } on ApiException catch (error) {
      if (error.code == ApiErrorCodes.syncBatchTooLarge && runs.length > 1) {
        return _send(runs.sublist(0, runs.length ~/ 2));
      }
      rethrow;
    }
    if (answered == 0) {
      throw const FormatException('Sync: no result for the runs sent');
    }
    return answered < runs.length ? answered : runs.length;
  }
}
