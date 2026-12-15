import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';
import 'package:englizia/features/lessons/domain/entities/concept.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/grammar_lesson.dart';
import 'package:englizia/features/lessons/domain/services/concept_stations.dart';

String _required(String? value) =>
    value ?? (throw const FormatException('Concept: a field is missing'));

DateTime? _date(String? value) =>
    value == null ? null : DateTime.tryParse(value);

/// The bank in the app's own shape: the mock's, the copy kept on the phone,
/// and the server's once `conceptBankFromServer` has put it so
/// (docs/api/concepts.md).
final class ConceptBankModel {
  const ConceptBankModel(this.json);

  final Map<String, Object?> json;

  /// A concept that can't be read is left out, so one doesn't empty the list.
  /// [reports] says whether this account may report a question, and
  /// [explains] whether it may ask for «اشرح لي», where that is on.
  ConceptBank toEntity({bool reports = true, bool explains = true}) =>
      ConceptBank(
        due: [
          for (final concept in json.readList('due') ?? const <Object?>[])
            ?_concept(
              asJsonMap(concept),
              explains: explains && (json.readBool('explainEnabled') ?? false),
            ),
        ],
        later: [
          for (final name in json.readList('later') ?? const <Object?>[])
            ?_name(asJsonMap(name)),
        ],
        mastered: [
          for (final name in json.readList('mastered') ?? const <Object?>[])
            ?_name(asJsonMap(name)),
        ],
        silent: [
          for (final item in json.readList('silent') ?? const <Object?>[])
            ?_silent(asJsonMap(item)),
        ],
        rule: _rule(json.readMap('stations')),
        reports: reports,
      );

  static SilentQuestion? _silent(Map<String, Object?> json) {
    final id = json.readString('id');
    final track = json.readString('trackId');
    final question = id == null
        ? null
        : _question(json.readMap('question'), id);
    if (id == null || track == null || question == null) return null;
    return SilentQuestion(conceptId: id, trackId: track, question: question);
  }

  /// The server's schedule; a bank that names none keeps the usual one.
  static StationRule _rule(Map<String, Object?>? json) {
    List<int>? five(String key) {
      final values = [
        for (final value in json?.readList(key) ?? const <Object?>[])
          if (value is int) value,
      ];
      return values.length == stationCount ? values : null;
    }

    const usual = StationRule();
    return StationRule(
      days: five('days') ?? usual.days,
      wrongBackTo: five('wrongBackTo') ?? usual.wrongBackTo,
    );
  }

  /// The question [conceptId] is asked with, due or silent, in the app's own
  /// shape, by which its answer is put in the server's terms.
  Map<String, Object?>? questionOf(String conceptId) => [
    for (final key in const ['due', 'silent'])
      for (final concept in json.readList(key) ?? const <Object?>[])
        if (concept is Map && concept['id'] == conceptId)
          concept.cast<String, Object?>().readMap('question'),
  ].nonNulls.firstOrNull;

  static Concept? _concept(
    Map<String, Object?> json, {
    required bool explains,
  }) {
    try {
      final id = _required(json.readString('id'));
      final wrong = json.readMap('wrong');
      return Concept(
        id: id,
        arabic: _required(json.readString('ar')),
        english: _required(json.readString('en')),
        why: json.readString('why'),
        example: [
          for (final part in json.readList('example') ?? const <Object?>[])
            RulePart(
              _required(asJsonMap(part).readString('text')),
              strong: asJsonMap(part).readBool('strong') ?? false,
            ),
        ],
        wrongAnswer: wrong?.readString('answer'),
        wrongFrom: wrong?.readString('lessonTitle'),
        stations: (json.readInt('stations') ?? 0).clamp(0, 4),
        repeats: json.readInt('repeats') ?? 1,
        question: _question(json.readMap('question'), id),
        explainEnabled: explains,
      );
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'A concept skipped');
      return null;
    }
  }

  /// A question that can't be shown leaves its concept's card alone.
  static Exercise? _question(Map<String, Object?>? json, String seed) {
    if (json == null) return null;
    try {
      return exerciseFromJson(json, seed: seed);
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'A concept\'s question skipped');
      return null;
    }
  }

  static ConceptName? _name(Map<String, Object?> json) {
    final id = json.readString('id');
    final arabic = json.readString('ar');
    if (id == null || arabic == null) return null;
    return ConceptName(
      id: id,
      arabic: arabic,
      english: json.readString('en'),
      dueAt: _date(json.readString('dueAt')),
    );
  }
}

/// One answer as the sync's `reviews` take it, built once and kept as it is:
/// its id and time never change however often it is sent. [answer] is the
/// learner's, in the server's terms (`serverAnswerOf`).
Map<String, Object?> conceptReviewToJson({
  required String attemptId,
  required String conceptId,
  required String questionId,
  required Map<String, Object?> answer,
  required DateTime at,
  bool hinted = false,
}) => {
  'clientAttemptId': attemptId,
  'conceptId': conceptId,
  'questionVersionId': questionId,
  'answer': answer,
  // A concept's session opens no hint; a silent question in a lesson may.
  'hintsUsed': hinted ? 1 : 0,
  'clientCreatedAt': syncTime(at),
};

/// What the server did with one answer of the bank's.
final class ConceptReviewResult {
  const ConceptReviewResult({required this.status, this.errorCode});

  factory ConceptReviewResult.fromJson(Map<String, Object?> json) =>
      ConceptReviewResult(
        status: json.readString('status') ?? '',
        errorCode: json.readMap('error')?.readString('code'),
      );

  /// `accepted`, `duplicate` or `rejected`.
  final String status;
  final String? errorCode;
}
