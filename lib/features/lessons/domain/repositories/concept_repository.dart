import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/domain/entities/concept.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/services/concept_stations.dart';

/// Concepts to strengthen (S §11). Today's questions come with them and are kept
/// on the phone, so a session runs offline; answers and reports wait there.
abstract interface class ConceptRepository {
  /// The server's concepts, or the phone's when there is no connection.
  Future<Result<ConceptBank>> getBank();

  ConceptBank? get keptBank;

  /// The answer to a concept's question, [draft] as the learner gave it: it
  /// moves at once by the bank's rule, and goes when it can.
  Future<ConceptOutcome> answer(
    Concept concept,
    ExerciseDraft draft, {
    required bool correct,
  });

  /// «أبلغ عن مشكلة» on a question, with the answer given. Kept on the phone
  /// and sent when it can; says what became of it as it was sent.
  Future<ReportOutcome> report(
    Concept concept,
    ProblemReason reason,
    ExerciseDraft draft,
  );

  /// The silent questions of [trackId] kept on the phone, those answered
  /// already left out.
  List<SilentQuestion> silentFor(String trackId);

  /// A silent question's answer: sent as a concept's, and moving it the same
  /// way, with nothing on the screen.
  Future<void> answerSilent(
    SilentQuestion silent,
    ExerciseDraft draft, {
    bool hinted = false,
  });

  /// How many reports a day the server takes; null when it isn't known.
  int? get reportsPerDay;

  /// «أبلغ عن مشكلة» on a silent question, with the answer given.
  Future<ReportOutcome> reportSilent(
    SilentQuestion silent,
    ProblemReason reason,
    ExerciseDraft draft,
  );

  /// Sends what is waiting. Never fails.
  Future<void> sendPending();
}
