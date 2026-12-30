import 'dart:math';

import 'package:equatable/equatable.dart';

/// A conversation with the AI, or one written ahead of time (S §8.6).
enum TalkKind { ai, written }

/// How the learner said a turn: spoken or typed shows under their bubble; a
/// written conversation's reply chosen from cards shows nothing.
enum SaidVia { mic, keyboard, choice }

/// A line in English with its Arabic, and its voice when there is one.
final class TalkLine extends Equatable {
  const TalkLine({required this.english, this.arabic = '', this.audioUrl});

  final String english;
  final String arabic;
  final String? audioUrl;

  @override
  List<Object?> get props => [english, arabic, audioUrl];
}

/// The person the learner talks to.
final class TalkCharacter extends Equatable {
  const TalkCharacter({
    required this.name,
    this.description = '',
    this.avatarUrl,
  });

  final String name;

  /// Arabic, for the learner only: never sent to the AI (S §16.3).
  final String description;
  final String? avatarUrl;

  @override
  List<Object?> get props => [name, description, avatarUrl];
}

/// A scenario as «تحدّث» lists it.
final class ScenarioCard extends Equatable {
  const ScenarioCard({
    required this.id,
    required this.title,
    required this.character,
    required this.taskCount,
    required this.kind,
    this.bestDone,
    this.unlockUnit,
  });

  final String id;
  final String title;
  final TalkCharacter character;
  final int taskCount;
  final TalkKind kind;

  /// The most tasks done in one go; null when never tried («جديد»).
  final int? bestDone;

  /// The unit that opens it, while the learner hasn't reached it.
  final int? unlockUnit;

  bool get locked => unlockUnit != null;

  @override
  List<Object?> get props => [
    id,
    title,
    character,
    taskCount,
    kind,
    bestDone,
    unlockUnit,
  ];
}

final class TalkUnit extends Equatable {
  const TalkUnit({
    required this.title,
    required this.scenarios,
    required this.number,
  });

  final int number;
  final String title;
  final List<ScenarioCard> scenarios;

  @override
  List<Object?> get props => [number, title, scenarios];
}

/// «تحدّث»: the scenarios by unit, and the AI conversations left today.
final class TalkHome extends Equatable {
  const TalkHome({required this.units, this.quotaLeft, this.quotaTotal});

  final List<TalkUnit> units;

  /// Null while the learner has no AI conversations to count: the assistant
  /// is off, or their account has none.
  final int? quotaLeft;
  final int? quotaTotal;

  @override
  List<Object?> get props => [units, quotaLeft, quotaTotal];
}

final class TalkTask extends Equatable {
  const TalkTask({required this.id, required this.text});

  final String id;

  /// Arabic, for the learner only.
  final String text;

  @override
  List<Object?> get props => [id, text];
}

/// What a conversation starts from: the intro, the tasks, and the character's
/// fixed opening, so every conversation starts the same way at once.
final class Scenario extends Equatable {
  const Scenario({
    required this.id,
    required this.title,
    required this.kind,
    required this.character,
    required this.intro,
    required this.role,
    required this.tasks,
    required this.maxTurns,
    required this.opening,
    required this.suggestions,
    this.script = const [],
    this.versionId = '',
    this.standIn = false,
    this.canStart = true,
    this.aiVoice = false,
  });

  /// The scenario is a lesson, and this is the lesson's id.
  final String id;

  /// The lesson's version the learner has, which their conversation is on.
  final String versionId;
  final String title;
  final TalkKind kind;

  /// An AI scenario whose written dialogue stands in for the assistant.
  final bool standIn;

  /// False when nothing can start now: the assistant can't answer this
  /// learner, and the scenario has no written dialogue.
  final bool canStart;
  final TalkCharacter character;
  final TalkLine intro;

  /// «دورك»: who the learner is in it.
  final String role;
  final List<TalkTask> tasks;
  final int maxTurns;

  /// The character's first lines: one, unless a written dialogue has more.
  final List<TalkLine> opening;

  /// «جرّب أن تقول».
  final List<TalkLine> suggestions;

  /// A written conversation's turns, in order; empty for an AI one.
  final List<ScriptTurn> script;

  /// The server's voice says what the team recorded no sound for (N-39), so
  /// the intro says the voice is made by the assistant.
  final bool aiVoice;

  /// The same, with each «اختر ردك»'s replies in an order of chance (S §8.6).
  Scenario shuffled(Random random) => Scenario(
    id: id,
    versionId: versionId,
    title: title,
    kind: kind,
    standIn: standIn,
    canStart: canStart,
    aiVoice: aiVoice,
    character: character,
    intro: intro,
    role: role,
    tasks: tasks,
    maxTurns: maxTurns,
    opening: opening,
    suggestions: suggestions,
    script: [
      for (final turn in script)
        switch (turn) {
          ChooseTurn(:final options) => ChooseTurn(
            [...options]..shuffle(random),
          ),
          RepeatTurn() => turn,
        },
    ],
  );

  @override
  List<Object?> get props => [
    id,
    versionId,
    title,
    kind,
    standIn,
    canStart,
    character,
    intro,
    role,
    tasks,
    maxTurns,
    opening,
    suggestions,
    script,
    aiVoice,
  ];
}

/// A turn of a written conversation, with the character's recorded answer.
sealed class ScriptTurn extends Equatable {
  const ScriptTurn();
}

/// «ردّد»: a sentence to say after hearing it. Any attempt counts (S §8.6).
final class RepeatTurn extends ScriptTurn {
  const RepeatTurn({
    required this.sentence,
    required this.replies,
    this.taskId,
  });

  final TalkLine sentence;

  /// What the character says next, up to the learner's next turn; none when
  /// the script ends with the learner.
  final List<TalkLine> replies;

  /// The task it does, if any.
  final String? taskId;

  @override
  List<Object?> get props => [sentence, replies, taskId];
}

/// «اختر ردك»: two or three replies, and the character answers each its way.
final class ChooseTurn extends ScriptTurn {
  const ChooseTurn(this.options);

  final List<ScriptOption> options;

  @override
  List<Object?> get props => [options];
}

final class ScriptOption extends Equatable {
  const ScriptOption({
    required this.said,
    required this.replies,
    this.taskId,
    this.suitable = true,
  });

  final TalkLine said;

  /// What the character answers it with, up to the learner's next turn.
  final List<TalkLine> replies;

  /// The task this reply does, if any.
  final String? taskId;

  /// False for one that doesn't fit the scene: the character answers it, then
  /// says its line again, and the learner chooses again. It isn't a mistake
  /// (S §8.6).
  final bool suitable;

  @override
  List<Object?> get props => [said, replies, taskId, suitable];
}

/// A better way to say one of the learner's lines: [before], the corrected
/// [fix] and [after] make the whole sentence.
final class BetterSaying extends Equatable {
  const BetterSaying({
    required this.said,
    required this.before,
    required this.fix,
    required this.after,
    this.turn,
    this.concept,
    this.audioUrl,
  });

  /// Which of the learner's lines, from 0; null when it can't be told.
  final int? turn;
  final String said;
  final String before;
  final String fix;
  final String after;

  /// The concept's Arabic name, when the server knows one; it went to the
  /// concepts to strengthen.
  final String? concept;
  final String? audioUrl;

  String get sentence => '$before$fix$after';

  @override
  List<Object?> get props => [
    turn,
    said,
    before,
    fix,
    after,
    concept,
    audioUrl,
  ];
}

/// Where an AI conversation's notes stand.
enum NotesStatus { ready, pending, failed }

final class TalkNotes extends Equatable {
  const TalkNotes({required this.status, this.notes = const []});

  final NotesStatus status;

  /// Up to three (S §8.6); none means it was all clear.
  final List<BetterSaying> notes;

  @override
  List<Object?> get props => [status, notes];
}

/// «ساعدني»: what to do now, in Arabic, and the first words of a possible
/// answer. A nudge, never the answer.
final class TalkHint extends Equatable {
  const TalkHint({required this.arabic, this.starter = ''});

  final String arabic;

  /// One to four English words; empty when the server gave none.
  final String starter;

  @override
  List<Object?> get props => [arabic, starter];
}

/// The character's answer to a turn, and where the conversation stands.
final class TalkReply extends Equatable {
  const TalkReply({
    required this.line,
    required this.tasksDone,
    required this.turnsLeft,
    this.suggestions,
    this.hint,
    this.over = false,
  });

  final TalkLine line;

  /// Every task done so far, by id.
  final Set<String> tasksDone;

  /// What to try next; null leaves the scenario's own.
  final List<TalkLine>? suggestions;

  /// Null when there is no nudge for the next turn.
  final TalkHint? hint;
  final int turnsLeft;

  /// The server ended the conversation with this answer.
  final bool over;

  @override
  List<Object?> get props => [
    line,
    tasksDone,
    suggestions,
    hint,
    turnsLeft,
    over,
  ];
}
