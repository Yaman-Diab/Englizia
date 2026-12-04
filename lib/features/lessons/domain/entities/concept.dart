import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/grammar_lesson.dart';
import 'package:englizia/features/lessons/domain/services/concept_stations.dart';
import 'package:equatable/equatable.dart';

/// A pattern the learner got wrong, kept until it is mastered (S §11): never the
/// question itself, and never a count of mistakes.
final class Concept extends Equatable {
  const Concept({
    required this.id,
    required this.arabic,
    required this.english,
    required this.stations,
    this.why,
    this.example = const [],
    this.wrongAnswer,
    this.wrongFrom,
    this.repeats = 1,
    this.lastRightAt,
    this.question,
    this.explainEnabled = false,
  });

  final String id;
  final String arabic;
  final String english;

  /// A short explanation, in Arabic; the team may have written none.
  final String? why;

  /// A right example, the part that matters strong.
  final List<RulePart> example;

  /// «أين أخطأت»: the learner's answer that brought it here, and where. A
  /// picture or a matching has no answer to show, only where.
  final String? wrongAnswer;
  final String? wrongFrom;

  /// How many of the five stations were passed: 0 to 4 while it is open.
  final int stations;

  /// «تكرر 3 مرات»: getting it wrong again raises it in the list.
  final int repeats;
  final DateTime? lastRightAt;

  /// Today's new question; with none, its card is shown alone.
  final Exercise? question;

  /// «اشرح لي» under a wrong answer, by the track's settings.
  final bool explainEnabled;

  @override
  List<Object?> get props => [
    id,
    arabic,
    english,
    why,
    example,
    wrongAnswer,
    wrongFrom,
    stations,
    repeats,
    lastRightAt,
    question,
    explainEnabled,
  ];
}

/// A concept, by its names only: one due later, or one mastered.
final class ConceptName extends Equatable {
  const ConceptName({
    required this.id,
    required this.arabic,
    this.english,
    this.dueAt,
  });

  final String id;
  final String arabic;
  final String? english;
  final DateTime? dueAt;

  @override
  List<Object?> get props => [id, arabic, english, dueAt];
}

/// A concept never shown, a child's or one of a track with the bank's screens
/// off: its question is added to the end of the next lesson of its track,
/// with no card and no station.
final class SilentQuestion extends Equatable {
  const SilentQuestion({
    required this.conceptId,
    required this.trackId,
    required this.question,
  });

  final String conceptId;
  final String trackId;
  final Exercise question;

  @override
  List<Object?> get props => [conceptId, trackId, question];
}

/// «مفاهيم للتقوية»: those due today by priority, those coming, and those
/// mastered.
final class ConceptBank extends Equatable {
  const ConceptBank({
    this.due = const [],
    this.later = const [],
    this.mastered = const [],
    this.silent = const [],
    this.rule = const StationRule(),
    this.reports = true,
  });

  final List<Concept> due;
  final List<ConceptName> later;
  final List<ConceptName> mastered;

  /// Due, and shown nowhere but at a lesson's end.
  final List<SilentQuestion> silent;

  /// The waits and the steps back the server keeps them by.
  final StationRule rule;

  /// «أبلغ عن مشكلة» has somewhere to go: the server takes no report yet.
  final bool reports;

  ConceptBank copyWith({
    List<Concept>? due,
    List<ConceptName>? later,
    List<ConceptName>? mastered,
    List<SilentQuestion>? silent,
  }) => ConceptBank(
    due: due ?? this.due,
    later: later ?? this.later,
    mastered: mastered ?? this.mastered,
    silent: silent ?? this.silent,
    rule: rule,
    reports: reports,
  );

  @override
  List<Object?> get props => [due, later, mastered, silent, rule, reports];
}
