import 'dart:convert';
import 'dart:io';

import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/data/datasources/concept_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/concept_model.dart';
import 'package:englizia/features/lessons/domain/entities/concept.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/repositories/concept_repository.dart';
import 'package:englizia/features/lessons/domain/services/concept_stations.dart';

/// The mock concepts.
ConceptBank mockConcepts() => ConceptBankModel(
  asJsonMap(
    ApiClient.unwrap(
      jsonDecode(File(ConceptFakeDataSource.asset).readAsStringSync()),
    ),
  ),
).toEntity();

class FakeConceptRepository implements ConceptRepository {
  FakeConceptRepository({this.bank, this.failure});

  ConceptBank? bank;

  /// What the server answers instead of the concepts.
  Failure? failure;
  final answers = <(String, bool)>[];
  final drafts = <ExerciseDraft>[];
  final reports = <(String, ProblemReason, ExerciseDraft)>[];
  var sends = 0;
  var fetches = 0;

  @override
  ConceptBank? get keptBank => bank;

  @override
  Future<Result<ConceptBank>> getBank() async {
    fetches++;
    final failure = this.failure;
    if (failure != null) return Err(failure);
    return Ok(bank!);
  }

  @override
  Future<ConceptOutcome> answer(
    Concept concept,
    ExerciseDraft draft, {
    required bool correct,
  }) async {
    answers.add((concept.id, correct));
    drafts.add(draft);
    final outcome = outcomeOf(
      concept.stations,
      correct: correct,
      rule: bank!.rule,
    );
    bank = bank!.copyWith(
      due: [...bank!.due.where((c) => c.id != concept.id)],
      mastered: outcome.kind == OutcomeKind.mastered
          ? [
              ...bank!.mastered,
              ConceptName(id: concept.id, arabic: concept.arabic),
            ]
          : null,
    );
    return outcome;
  }

  /// What became of a report.
  var reportOutcome = ReportOutcome.sent;

  @override
  Future<ReportOutcome> report(
    Concept concept,
    ProblemReason reason,
    ExerciseDraft draft,
  ) async {
    reports.add((concept.id, reason, draft));
    return reportOutcome;
  }

  /// The silent questions kept, by track.
  var silent = <SilentQuestion>[];
  final silentAnswers = <(String, ExerciseDraft, bool)>[];

  @override
  List<SilentQuestion> silentFor(String trackId) => [
    for (final question in silent)
      if (question.trackId == trackId &&
          !silentAnswers.any((answer) => answer.$1 == question.conceptId))
        question,
  ];

  @override
  Future<void> answerSilent(
    SilentQuestion silent,
    ExerciseDraft draft, {
    bool hinted = false,
  }) async => silentAnswers.add((silent.conceptId, draft, hinted));

  @override
  int? reportsPerDay;

  @override
  Future<ReportOutcome> reportSilent(
    SilentQuestion silent,
    ProblemReason reason,
    ExerciseDraft draft,
  ) async {
    reports.add((silent.conceptId, reason, draft));
    return reportOutcome;
  }

  @override
  Future<void> sendPending() async => sends++;
}
