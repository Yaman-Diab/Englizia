import 'dart:convert';
import 'dart:io';

import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/talk/data/datasources/talk_remote_data_source.dart';
import 'package:englizia/features/talk/data/models/talk_model.dart';
import 'package:englizia/features/talk/domain/entities/talk.dart';
import 'package:englizia/features/talk/domain/repositories/talk_repository.dart';

Map<String, Object?> _scenarioJson([String id = 'sc_fragile_box']) => asJsonMap(
  asJsonMap(
    jsonDecode(File(TalkFakeDataSource.scenariosAsset).readAsStringSync()),
  )[id],
);

/// The mock «تحدّث».
TalkHome mockTalkHome() => TalkHomeModel(
  asJsonMap(
    ApiClient.unwrap(
      jsonDecode(File(TalkFakeDataSource.homeAsset).readAsStringSync()),
    ),
  ),
).toEntity();

/// The design's scenario: Jake and the fragile box.
/// Its voices made by the server (N-39), so the intro says so.
Scenario mockScenario({bool canStart = true}) => ScenarioModel({
  ..._scenarioJson(),
  'canStart': canStart,
  'aiVoice': true,
}).toEntity();

/// The written one: Sami at the market, a sentence to repeat then two choices.
Scenario mockWrittenScenario() =>
    ScenarioModel(_scenarioJson('sc_how_much')).toEntity();

/// Jake's replies, turn by turn.
List<TalkReply> mockReplies() => [
  for (final reply in _scenarioJson().readList('replies')!)
    TalkReplyModel(asJsonMap(reply)).toEntity(),
];

/// The notes of the design's summary.
TalkNotes mockNotes() => TalkNotesModel({
  'status': 'ready',
  'notes': [
    for (final (index, note) in _scenarioJson().readList('notes')!.indexed)
      {
        ...asJsonMap(note),
        'said': const [
          'Jake, this box is very fragile, you put it slow.',
          'Can you put it in kitchen?',
        ][index],
      },
  ],
}).toEntity();

class FakeTalkRepository implements TalkRepository {
  FakeTalkRepository({TalkHome? home, Scenario? scenario})
    : home = home ?? mockTalkHome(),
      scenario = scenario ?? mockScenario();

  TalkHome? home;
  Scenario scenario;

  /// What the server answers instead, for each call that can fail.
  Failure? homeFailure;
  Failure? scenarioFailure;
  Failure? startFailure;

  /// How many turns fail before one gets through.
  var failingTurns = 0;

  /// The notes' answers in turn; the last one stays.
  List<Result<TalkNotes>> notesAnswers = [Ok(mockNotes())];
  var notesAsked = 0;
  final said = <(int, String, SaidVia)>[];
  final ended = <String>[];

  /// The tasks done in each written conversation's run.
  final runs = <Set<String>>[];

  /// The answers to the turns, in order; the last one stays.
  List<TalkReply> replies = mockReplies();

  /// The server takes no more turns.
  var stopped = false;
  var starts = 0;

  @override
  TalkHome? get keptHome => home;

  @override
  Future<Result<TalkHome>> getHome() async {
    if (homeFailure case final failure?) return Err(failure);
    return Ok(home!);
  }

  @override
  Future<Result<Scenario>> getScenario(String id) async {
    if (scenarioFailure case final failure?) return Err(failure);
    return Ok(scenario);
  }

  @override
  Future<Result<String>> start(Scenario scenario) async {
    if (startFailure case final failure?) return Err(failure);
    starts++;
    return Ok('conv_$starts');
  }

  @override
  Future<Result<TalkReply?>> say(
    String conversationId, {
    required int turn,
    required String text,
    required SaidVia via,
  }) async {
    said.add((turn, text, via));
    if (failingTurns > 0) {
      failingTurns--;
      return Err(turnFailure);
    }
    if (stopped) return const Ok(null);
    return Ok(replies[turn.clamp(0, replies.length - 1)]);
  }

  /// How a failing turn fails.
  Failure turnFailure = const NetworkFailure();

  /// The ends asked for as `ai_unavailable`.
  final unavailable = <String>[];

  @override
  bool assistantStopped(String conversationId) => stopped;

  @override
  Future<Result<TalkNotes>> finish(
    String conversationId, {
    bool unavailable = false,
  }) async {
    ended.add(conversationId);
    if (unavailable) this.unavailable.add(conversationId);
    return notesAnswers[(notesAsked++).clamp(0, notesAnswers.length - 1)];
  }

  @override
  Future<void> addRun(
    Scenario scenario, {
    required Set<String> tasksDone,
  }) async => runs.add(tasksDone);

  @override
  Future<void> sendPending() async {}
}
