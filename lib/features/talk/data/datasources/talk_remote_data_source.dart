import 'dart:convert';

import 'package:englizia/core/config/system_config.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/features/lessons/data/datasources/panel_config.dart';
import 'package:englizia/features/talk/data/models/server_talk.dart';
import 'package:englizia/features/talk/data/models/talk_model.dart';
import 'package:englizia/features/tracks/data/datasources/enrollments_reader.dart';
import 'package:flutter/services.dart';

abstract interface class TalkRemoteDataSource {
  Future<TalkHomeModel> getHome();

  Future<ScenarioModel> getScenario(String lessonId);

  /// The conversation's id.
  Future<String> start(Map<String, Object?> request);

  Future<TalkReplyModel> say(
    String conversationId,
    Map<String, Object?> request,
  );

  /// Ends a conversation: the learner did, or the assistant was turned off
  /// ([unavailable]).
  Future<TalkNotesModel> finish(
    String conversationId, {
    required bool unavailable,
  });

  /// The notes of one that has ended.
  Future<TalkNotesModel> notes(String conversationId);

  /// Written conversations' runs, through the sync. How many of them the
  /// server answered for: each answer is final.
  Future<int> sendRuns(
    List<Map<String, Object?>> runs, {
    required DateTime sentAt,
  });
}

/// The server's conversations (docs/api/talk.md). A scenario is a lesson, and
/// the active track's list says how each starts for this learner now.
///
/// [host] is the API's address: the voices of N-39 come as paths, and play
/// with the learner's sign-in (`ServerVoices`).
final class TalkRemoteDataSourceImpl implements TalkRemoteDataSource {
  TalkRemoteDataSourceImpl(
    this._client, {
    required String host,
    SystemConfig? config,
  }) : _host = host,
       _panel = PanelConfig(config ?? SystemConfig(_client));

  final ApiClient _client;
  final String _host;
  final PanelConfig _panel;

  String _withHost(String path) => path.startsWith('/') ? '$_host$path' : path;

  Future<Map<String, Object?>> _list(String trackId) async =>
      asJsonMap(await _client.get(ApiEndpoints.conversationList(trackId)));

  /// With no track joined, no scenarios.
  @override
  Future<TalkHomeModel> getHome() async {
    final trackId = await EnrollmentsReader(_client).activeTrackId();
    return TalkHomeModel(
      homeFromServer(trackId == null ? const {} : await _list(trackId)),
    );
  }

  @override
  Future<ScenarioModel> getScenario(String lessonId) async {
    final lesson = asJsonMap(
      await _client.get(ApiEndpoints.lesson(lessonId), conditional: true),
    );
    final trackId = lesson.readString('trackId');
    final voices = await _panel.conversationVoices();
    return ScenarioModel(
      scenarioFromServer(
        lesson,
        start: trackId == null
            ? null
            : startFromServer(await _list(trackId), lessonId),
        voiceLine: voices
            ? (lesson, version, line) =>
                  _withHost(ApiEndpoints.voiceLine(lesson, version, line))
            : null,
      ),
    );
  }

  @override
  Future<String> start(Map<String, Object?> request) async =>
      asJsonMap(
        await _client.post(ApiEndpoints.conversations, data: request),
      ).readString('id') ??
      (throw const FormatException('Talk: a conversation with no id'));

  @override
  Future<TalkReplyModel> say(
    String conversationId,
    Map<String, Object?> request,
  ) async => TalkReplyModel(
    replyFromServer(
      asJsonMap(
        await _client.post(
          ApiEndpoints.conversationTurns(conversationId),
          data: request,
        ),
      ),
      host: _withHost,
    ),
  );

  @override
  Future<TalkNotesModel> finish(
    String conversationId, {
    required bool unavailable,
  }) async => TalkNotesModel(
    notesFromServer(
      asJsonMap(
        await _client.post(
          ApiEndpoints.conversationFinish(conversationId),
          data: {'reason': unavailable ? 'ai_unavailable' : 'learner'},
        ),
      ),
    ),
  );

  @override
  Future<TalkNotesModel> notes(String conversationId) async => TalkNotesModel(
    notesFromServer(
      asJsonMap(await _client.get(ApiEndpoints.conversation(conversationId))),
    ),
  );

  /// The server wants `attempts` there, even with none.
  @override
  Future<int> sendRuns(
    List<Map<String, Object?>> runs, {
    required DateTime sentAt,
  }) async {
    final answers = asJsonMap(
      await _client.post(
        ApiEndpoints.sync,
        data: {
          'sentAt': sentAt.toUtc().toIso8601String(),
          'attempts': const <Object?>[],
          'conversations': runs,
        },
      ),
    ).readList('conversations');
    for (final answer in answers ?? const <Object?>[]) {
      final refused = asJsonMap(answer).readMap('error')?.readString('code');
      if (refused != null) AppLogger.warning('A run was refused: $refused');
    }
    return answers?.length ?? 0;
  }
}

/// Mock mode (`env/mock.json`): the design's scenarios from the bundled assets
/// the tests also use, with each one's replies in order. The second turn fails
/// once, so «لم يصل الرد» can be seen.
final class TalkFakeDataSource implements TalkRemoteDataSource {
  TalkFakeDataSource(
    this._bundle, {
    this.latency = const Duration(milliseconds: 400),
    this.replyLatency = const Duration(milliseconds: 1400),
  });

  static const homeAsset = 'assets/mock/talk/home.json';
  static const scenariosAsset = 'assets/mock/talk/scenarios.json';
  static const _failingTurn = 1;

  final AssetBundle _bundle;
  final Duration latency;

  /// The design's wait while the character thinks.
  final Duration replyLatency;

  final _turns = <String, int>{};
  final _said = <String, List<String>>{};
  final _scenarioOf = <String, String>{};
  var _failed = false;

  Future<Map<String, Object?>> _scenarios() async =>
      asJsonMap(jsonDecode(await _bundle.loadString(scenariosAsset)));

  Future<Map<String, Object?>> _scenario(String id) async {
    final scenarios = await _scenarios();
    return asJsonMap(scenarios[id] ?? scenarios.values.first);
  }

  @override
  Future<TalkHomeModel> getHome() async {
    await Future<void>.delayed(latency);
    return TalkHomeModel(
      asJsonMap(
        ApiClient.unwrap(jsonDecode(await _bundle.loadString(homeAsset))),
      ),
    );
  }

  @override
  Future<ScenarioModel> getScenario(String lessonId) async {
    await Future<void>.delayed(latency);
    return ScenarioModel(await _scenario(lessonId));
  }

  @override
  Future<String> start(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    final id = request.readString('clientSessionId')!;
    _scenarioOf[id] = request.readString('lessonId')!;
    _turns[id] = 0;
    _said[id] = [];
    return id;
  }

  @override
  Future<TalkReplyModel> say(
    String conversationId,
    Map<String, Object?> request,
  ) async {
    await Future<void>.delayed(replyLatency);
    final turn = _turns[conversationId] ?? 0;
    if (turn == _failingTurn && !_failed) {
      _failed = true;
      throw const NetworkException('connectionError');
    }
    final replies = (await _scenario(
      _scenarioOf[conversationId] ?? '',
    )).readList('replies')!;
    _turns[conversationId] = turn + 1;
    _said[conversationId]?.add(request.readString('text') ?? '');
    return TalkReplyModel(
      asJsonMap(replies[turn.clamp(0, replies.length - 1)]),
    );
  }

  @override
  Future<TalkNotesModel> finish(
    String conversationId, {
    required bool unavailable,
  }) async {
    await Future<void>.delayed(replyLatency);
    return notes(conversationId);
  }

  /// The scenario's sample notes, on the lines the learner said.
  @override
  Future<TalkNotesModel> notes(String conversationId) async {
    final said = _said[conversationId] ?? const [];
    final samples = (await _scenario(
      _scenarioOf[conversationId] ?? '',
    )).readList('notes');
    return TalkNotesModel({
      'status': 'ready',
      'notes': [
        for (final sample in samples ?? const <Object?>[])
          if (asJsonMap(sample).readInt('turn')! < said.length)
            {
              ...asJsonMap(sample),
              'said': said[asJsonMap(sample).readInt('turn')!],
            },
      ],
    });
  }

  @override
  Future<int> sendRuns(
    List<Map<String, Object?>> runs, {
    required DateTime sentAt,
  }) async => runs.length;
}
