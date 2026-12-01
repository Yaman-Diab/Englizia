import 'package:englizia/core/text/plain_words.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/services/text_answers.dart';

/// Marks an answer on the phone, for instant feedback even offline (S §7.1).
Evaluation evaluate(Exercise exercise, ExerciseDraft draft) => switch ((
  exercise,
  draft,
)) {
  (final ChoiceExercise exercise, final ChoiceDraft draft) => ChoiceEvaluation(
    chosenId: draft.optionId,
    rightId: exercise.answerId,
  ),
  (final FillChoicesExercise exercise, final SlotsDraft draft) =>
    SlotsEvaluation([
      for (final (i, blank) in exercise.blanks.indexed)
        draft.chips[i] != null && blank.accepts(draft.chips[i]!.text),
    ]),
  (final WordOrderExercise exercise, final SequenceDraft draft) => _order(
    exercise,
    draft,
  ),
  (MatchingExercise(), final PairsDraft draft) => PairsEvaluation(
    mistakes: draft.mistakes,
  ),
  (final SentenceOrderExercise exercise, final SlotsDraft draft) =>
    SlotsEvaluation([
      for (final (i, sentence) in exercise.sentences.indexed)
        draft.chips[i]?.text == sentence,
    ]),
  // Letter by letter, whatever the case (the server's rule).
  (final SpellingExercise exercise, final SlotsDraft draft) => SlotsEvaluation([
    for (var i = 0; i < exercise.word.length; i++)
      draft.chips[i]?.text.toLowerCase() == exercise.word[i].toLowerCase(),
  ]),
  (final TypedExercise exercise, final TextDraft draft) => _typed(
    exercise,
    draft.text,
  ),
  (final RepeatSentenceExercise exercise, final SpeechDraft draft) =>
    SpeechEvaluation(
      heard: draft.heard,
      correct:
          draft.heard.where((word) => word).length * 100 >=
          exercise.passPercent * draft.heard.length,
    ),
  // All the sentences together, by the same share (the server's rule).
  (final ShadowingExercise exercise, final ShadowingDraft draft) =>
    SpeechEvaluation(
      heard: [for (final sentence in draft.heard) ...sentence],
      correct:
          exercise.sentences.isNotEmpty &&
          draft.heard
                      .expand((sentence) => sentence)
                      .where((word) => word)
                      .length *
                  100 >=
              exercise.passPercent *
                  exercise.sentences.fold<int>(
                    0,
                    (words, sentence) => words + sentence.words.length,
                  ),
    ),
  (final ErrorCorrectionExercise exercise, final CorrectionDraft draft) =>
    CorrectionEvaluation(
      wordRight: draft.tokenId == exercise.wrongTokenId,
      correctionRight: draft.replacement == exercise.correction,
    ),
  // Only the server's AI can judge the learner's own words.
  (SpeakAnswerExercise(), SpokenDraft()) => const ReviewPending(),
  _ => throw ArgumentError.value(draft, 'draft', 'Not for this exercise'),
};

/// An order's words as they are compared: the server's own rule, so the two
/// markings agree (docs/api/lessons.md).
String _ordered(Iterable<String> texts) => orderWords(texts).join(' ');

SequenceEvaluation _order(WordOrderExercise exercise, SequenceDraft draft) {
  final built = _ordered(draft.chips.map((chip) => chip.text));
  final right =
      built == _ordered(exercise.answerWords) ||
      exercise.alternatives.any((sentence) => _ordered([sentence]) == built);
  final expected = [
    for (final word in exercise.answerWords) _ordered([word]),
  ];
  return SequenceEvaluation(
    correct: right,
    needsReview:
        !right &&
        exercise.reviewable.any((sentence) => _ordered([sentence]) == built),
    words: [
      for (final (i, chip) in draft.chips.indexed)
        right || (i < expected.length && _ordered([chip.text]) == expected[i]),
    ],
  );
}

/// A typed answer, by the server's own rule (text_answers.dart).
TextEvaluation _typed(TypedExercise exercise, String text) {
  final found = gradeText(text, exercise.accepted, exercise.typoMinLetters);
  return TextEvaluation(
    correct: found.correct,
    acceptedIndex: found.matchedIndex,
    typo: found.typo,
  );
}
