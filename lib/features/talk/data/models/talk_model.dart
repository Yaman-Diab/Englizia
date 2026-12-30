import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/talk/domain/entities/talk.dart';

// The app's own shape: `server_talk.dart` puts the server's in it, and the
// mock's files have it (docs/api/talk.md).

String _required(String? value) =>
    value ?? (throw const FormatException('Talk: a field is missing'));

TalkKind _kind(String? value) =>
    value == 'written' ? TalkKind.written : TalkKind.ai;

TalkLine _line(Map<String, Object?> json) => TalkLine(
  english: _required(json.readString('en')),
  arabic: json.readString('ar') ?? '',
  audioUrl: json.readString('audioUrl'),
);

List<TalkLine> _lines(List<Object?>? json) => [
  for (final line in json ?? const <Object?>[]) _line(asJsonMap(line)),
];

TalkCharacter _character(Map<String, Object?> json) => TalkCharacter(
  name: _required(json.readString('name')),
  description: json.readString('descriptionAr') ?? '',
  avatarUrl: json.readString('avatarUrl'),
);

/// «تحدّث»'s scenarios, and the copy kept on the phone, which is the same JSON.
final class TalkHomeModel {
  const TalkHomeModel(this.json);

  final Map<String, Object?> json;

  /// A scenario that can't be read is left out, and the rest show.
  TalkHome toEntity() {
    final quota = json.readMap('quota');
    return TalkHome(
      units: [
        for (final unit in json.readList('units') ?? const <Object?>[])
          _unit(asJsonMap(unit)),
      ],
      quotaLeft: quota?.readInt('left'),
      quotaTotal: quota?.readInt('total'),
    );
  }

  static TalkUnit _unit(Map<String, Object?> json) => TalkUnit(
    number: json.readInt('number') ?? 0,
    title: json.readString('title') ?? '',
    scenarios: [
      for (final card in json.readList('scenarios') ?? const <Object?>[])
        ?_card(asJsonMap(card)),
    ],
  );

  static ScenarioCard? _card(Map<String, Object?> json) {
    try {
      return ScenarioCard(
        id: _required(json.readString('id')),
        title: _required(json.readString('title')),
        character: _character(json.readMap('character') ?? const {}),
        taskCount: json.readInt('tasks') ?? 0,
        kind: _kind(json.readString('kind')),
        bestDone: json.readInt('bestDone'),
        unlockUnit: json.readInt('unlockUnit'),
      );
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'A scenario is unreadable');
      return null;
    }
  }
}

/// What a conversation starts from.
final class ScenarioModel {
  const ScenarioModel(this.json);

  final Map<String, Object?> json;

  /// The panel allows 4 to 20 turns, 10 by default (S §8.6).
  static const _defaultTurns = 10;

  Scenario toEntity() => Scenario(
    id: _required(json.readString('id')),
    versionId: json.readString('versionId') ?? '',
    title: _required(json.readString('title')),
    kind: _kind(json.readString('kind')),
    standIn: json.readBool('standIn') ?? false,
    canStart: json.readBool('canStart') ?? true,
    aiVoice: json.readBool('aiVoice') ?? false,
    character: _character(json.readMap('character') ?? const {}),
    intro: _line(json.readMap('intro') ?? const {}),
    role: json.readString('roleAr') ?? '',
    tasks: [
      for (final task in json.readList('tasks') ?? const <Object?>[])
        TalkTask(
          id: _required(asJsonMap(task).readString('id')),
          text: _required(asJsonMap(task).readString('ar')),
        ),
    ],
    maxTurns: json.readInt('maxTurns') ?? _defaultTurns,
    opening: _lines(json.readList('opening')),
    suggestions: _lines(json.readList('suggestions')),
    script: [
      for (final turn in json.readList('script') ?? const <Object?>[])
        _turn(asJsonMap(turn)),
    ],
  );

  static ScriptTurn _turn(Map<String, Object?> json) =>
      switch (json.readString('kind')) {
        'choose' => ChooseTurn([
          for (final option in json.readList('options') ?? const <Object?>[])
            ScriptOption(
              said: _line(asJsonMap(option).readMap('said') ?? const {}),
              replies: _lines(asJsonMap(option).readList('replies')),
              taskId: asJsonMap(option).readString('taskId'),
              suitable: asJsonMap(option).readBool('suitable') ?? true,
            ),
        ]),
        _ => RepeatTurn(
          sentence: _line(json.readMap('sentence') ?? const {}),
          replies: _lines(json.readList('replies')),
          taskId: json.readString('taskId'),
        ),
      };
}

/// An AI conversation's notes, which come with its end.
final class TalkNotesModel {
  const TalkNotesModel(this.json);

  final Map<String, Object?> json;

  /// The panel's limit for «لتقول أفضل» (S §8.6).
  static const _most = 3;

  /// A note that can't be read is left out.
  TalkNotes toEntity() => TalkNotes(
    status: switch (json.readString('status')) {
      'ready' => NotesStatus.ready,
      _ => NotesStatus.failed,
    },
    notes: [
      for (final note in json.readList('notes') ?? const <Object?>[])
        ?_note(asJsonMap(note)),
    ].take(_most).toList(),
  );

  static BetterSaying? _note(Map<String, Object?> json) {
    try {
      final better = json.readMap('better') ?? const {};
      return BetterSaying(
        turn: json.readInt('turn'),
        said: _required(json.readString('said')),
        before: better.readString('before') ?? '',
        fix: _required(better.readString('fix')),
        after: better.readString('after') ?? '',
        concept: json.readMap('concept')?.readString('ar'),
        audioUrl: json.readString('audioUrl'),
      );
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'A note is unreadable');
      return null;
    }
  }
}

/// The character's answer to a turn.
final class TalkReplyModel {
  const TalkReplyModel(this.json);

  final Map<String, Object?> json;

  TalkReply toEntity() => TalkReply(
    line: _line(json.readMap('reply') ?? const {}),
    tasksDone: {
      for (final id in json.readList('tasksDone') ?? const <Object?>[])
        if (id is String) id,
    },
    suggestions: switch (json.readList('suggestions')) {
      final lines? => _lines(lines),
      null => null,
    },
    hint: switch (json.readMap('hint')) {
      final hint? => TalkHint(
        arabic: hint.readString('ar') ?? '',
        starter: hint.readString('starter') ?? '',
      ),
      null => null,
    },
    turnsLeft: json.readInt('turnsLeft') ?? 0,
    over: json.readBool('over') ?? false,
  );
}

/// `StartConversationRequest`.
Map<String, Object?> talkStartToJson(
  Scenario scenario, {
  required String sessionId,
}) => {
  'clientSessionId': sessionId,
  'lessonId': scenario.id,
  'lessonVersionId': scenario.versionId,
};

/// `ConversationTurnRequest`.
Map<String, Object?> talkTurnToJson({
  required String turnId,
  required String text,
  required SaidVia via,
}) => {'clientTurnId': turnId, 'text': text, 'spoken': via == SaidVia.mic};

/// `SyncConversationRequest`: a written conversation's run.
Map<String, Object?> talkRunToJson(
  Scenario scenario, {
  required String runId,
  required Set<String> tasksDone,
  required DateTime at,
}) => {
  'clientRunId': runId,
  'lessonVersionId': scenario.versionId,
  'mode': scenario.standIn ? 'fallback' : 'scripted',
  'missionsDone': [...tasksDone],
  'finishedAt': at.toUtc().toIso8601String(),
};
