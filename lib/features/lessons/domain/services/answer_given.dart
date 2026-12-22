import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';

const _blank = '____';

/// What a question asked, in its own words; null when its instruction is all
/// of it. A word to spell isn't named, as it is the answer.
String? questionAsked(Exercise exercise) => switch (exercise) {
  final MultipleChoiceExercise e => switch (e.after) {
    final after? => _joined([e.before, _blank, after]),
    null => e.before,
  },
  final ImageChoiceExercise e => e.word,
  final ReadingExercise e => e.ask,
  final SpeakAnswerExercise e => e.ask,
  final DialogueExercise e =>
    e.lines.where((line) => !line.isLearner).lastOrNull?.text,
  final FillChoicesExercise e => _joined([
    for (final (i, segment) in e.segments.indexed) ...[
      segment,
      if (i < e.blanks.length) _blank,
    ],
  ]),
  final FillTypedExercise e => _joined([e.before, _blank, e.after]),
  final WordOrderExercise e => e.meaning,
  final TranslationExercise e => e.arabic,
  final ErrorCorrectionExercise e => _joined([
    for (final token in e.tokens) token.text,
  ]),
  final RepeatSentenceExercise e => e.sentence,
  ListenChooseExercise() ||
  ListenWriteExercise() ||
  SentenceOrderExercise() ||
  SpellingExercise() ||
  MatchingExercise() ||
  ShadowingExercise() => null,
};

/// The learner's own answer in words, a line for each part of it; empty for
/// one with no words to show (a picture, a question skipped, or said aloud).
List<String> answerGiven(Exercise exercise, ExerciseDraft? draft) => switch ((
  exercise,
  draft,
)) {
  (final ChoiceExercise e, ChoiceDraft(:final optionId)) => [
    for (final option in e.options)
      if (option.id == optionId)
        if (option.text.isNotEmpty) option.text,
  ],
  (FillChoicesExercise(), SlotsDraft(:final chips)) => [
    chips.map((chip) => chip?.text ?? _blank).join(' / '),
  ],
  (SentenceOrderExercise(), SequenceDraft(:final chips)) => [
    for (final chip in chips) chip.text,
  ],
  (SpellingExercise(), SequenceDraft(:final chips)) => [
    chips.map((chip) => chip.text).join(),
  ],
  (_, SequenceDraft(:final chips)) => [
    _joined([for (final chip in chips) chip.text]),
  ],
  (final MatchingExercise e, LinksDraft(:final links)) => [
    for (final word in e.wordsShown)
      if (e.pairs.where((pair) => pair.id == links[word.id]).firstOrNull
          case final other?)
        '${word.id} = ${other.meaning.isNotEmpty ? other.meaning : other.alt}',
  ],
  (_, TextDraft(:final text)) || (_, SpokenDraft(:final text)) => [text.trim()],
  (
    final ErrorCorrectionExercise e,
    CorrectionDraft(:final tokenId, :final replacement?),
  ) =>
    [
      _joined([
        for (final token in e.tokens)
          token.id == tokenId ? replacement : token.text,
      ]),
    ],
  _ => const [],
};

/// The picture chosen, and its place among them from 1; null for an answer in
/// words.
({ExerciseOption option, int place})? pictureGiven(
  Exercise exercise,
  ExerciseDraft? draft,
) {
  if (exercise is! ChoiceExercise || draft is! ChoiceDraft) return null;
  final at = exercise.options.indexWhere((o) => o.id == draft.optionId);
  if (at < 0) return null;
  final option = exercise.options[at];
  return option.text.isEmpty && option.image.isNotEmpty
      ? (option: option, place: at + 1)
      : null;
}

/// The Arabic comma and question mark among them.
final _beforePunctuation = RegExp(' +(?=[.,!?;:\u060C\u061F])');

String _joined(List<String> parts) => parts
    .map((part) => part.trim())
    .where((part) => part.isNotEmpty)
    .join(' ')
    .replaceAll(_beforePunctuation, '');
