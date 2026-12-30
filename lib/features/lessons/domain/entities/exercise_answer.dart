import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/services/text_answers.dart';
import 'package:equatable/equatable.dart';

/// The answer as it stands, before checking. One per way of answering, not per
/// template: every choice template answers the same way.
sealed class ExerciseDraft extends Equatable {
  const ExerciseDraft();

  /// Enough of it to check.
  bool get isComplete;
}

final class ChoiceDraft extends ExerciseDraft {
  const ChoiceDraft(this.optionId);

  final String optionId;

  @override
  bool get isComplete => true;

  @override
  List<Object?> get props => [optionId];
}

/// Words in blanks, each blank holding one or none.
final class SlotsDraft extends ExerciseDraft {
  const SlotsDraft(this.chips);

  final List<WordChip?> chips;

  @override
  bool get isComplete => chips.every((chip) => chip != null);

  @override
  List<Object?> get props => [chips];
}

/// Words in the order they were placed.
final class SequenceDraft extends ExerciseDraft {
  const SequenceDraft(this.chips, {required this.needed});

  final List<WordChip> chips;

  /// How many words the answer has.
  final int needed;

  @override
  bool get isComplete => chips.length >= needed;

  @override
  List<Object?> get props => [chips, needed];
}

/// The pairs found so far, and those with a mistake on the way.
final class PairsDraft extends ExerciseDraft {
  const PairsDraft({
    required this.total,
    this.matched = const {},
    this.mistakes = const {},
    this.wrong = const {},
  });

  final int total;

  /// Pair ids.
  final Set<String> matched;
  final Set<String> mistakes;

  /// A word's first wrong try: its pair's id, to the id of the pair whose
  /// other side it was put with. The server marks the first try, so it is sent.
  final Map<String, String> wrong;

  @override
  bool get isComplete => matched.length >= total;

  @override
  List<Object?> get props => [total, matched, mistakes, wrong];
}

/// Words linked freely to meanings, with no word of whether each is right:
/// a unit's test (B-33b). Pair id of the word, to the pair id of what it was
/// put with.
final class LinksDraft extends ExerciseDraft {
  const LinksDraft({required this.total, this.links = const {}});

  final int total;
  final Map<String, String> links;

  @override
  bool get isComplete => links.length >= total;

  @override
  List<Object?> get props => [total, links];
}

/// What was typed.
final class TextDraft extends ExerciseDraft {
  const TextDraft(this.text);

  final String text;

  @override
  bool get isComplete => text.trim().isNotEmpty;

  @override
  List<Object?> get props => [text];
}

/// A shadowing question's sentences, in order: which words of each were heard
/// on its best try.
final class ShadowingDraft extends ExerciseDraft {
  const ShadowingDraft(this.heard);

  final List<List<bool>> heard;

  @override
  bool get isComplete => true;

  @override
  List<Object?> get props => [heard];
}

/// The choice of each of a text's questions, in their order. They are steps of
/// their own here, and one question to the server, which takes them together.
final class ReadingDraft extends ExerciseDraft {
  const ReadingDraft(this.optionIds);

  final List<String> optionIds;

  @override
  bool get isComplete => true;

  @override
  List<Object?> get props => [optionIds];
}

/// «تخطَّ» or «لا أستطيع التحدث الآن» on a question to say aloud: the server
/// takes it as an answer, counts it for nothing, and the lesson completes.
final class SkippedDraft extends ExerciseDraft {
  const SkippedDraft();

  @override
  bool get isComplete => true;

  @override
  List<Object?> get props => const [];
}

/// Which words of the sentence were heard, in order. Only that, as nothing the
/// learner said is kept (S §7.5).
final class SpeechDraft extends ExerciseDraft {
  const SpeechDraft(this.heard);

  final List<bool> heard;

  @override
  bool get isComplete => true;

  @override
  List<Object?> get props => [heard];
}

/// The word chosen as the wrong one, and its correction once there is one.
final class CorrectionDraft extends ExerciseDraft {
  const CorrectionDraft({required this.tokenId, this.replacement});

  final String tokenId;
  final String? replacement;

  @override
  bool get isComplete => replacement != null;

  @override
  List<Object?> get props => [tokenId, replacement];
}

/// The learner's own answer: what the engine heard, or what they [typed]. Only
/// the words leave the phone, never a recording (S §7.5).
final class SpokenDraft extends ExerciseDraft {
  const SpokenDraft(this.text, {this.typed = false});

  final String text;
  final bool typed;

  @override
  bool get isComplete => text.trim().isNotEmpty;

  @override
  List<Object?> get props => [text, typed];
}

/// What checking found on the phone: instant, and final only for what the
/// learner sees. The server marks it again, and its result is the official one.
sealed class Evaluation extends Equatable {
  const Evaluation();

  bool get correct;
}

final class ChoiceEvaluation extends Evaluation {
  const ChoiceEvaluation({required this.chosenId, required this.rightId});

  final String chosenId;
  final String rightId;

  @override
  bool get correct => chosenId == rightId;

  @override
  List<Object?> get props => [chosenId, rightId];
}

/// Each blank's verdict, in order.
final class SlotsEvaluation extends Evaluation {
  const SlotsEvaluation(this.slots);

  final List<bool> slots;

  @override
  bool get correct => slots.every((right) => right);

  @override
  List<Object?> get props => [slots];
}

/// Each placed word's verdict, in order. Right as a whole may also mean another
/// accepted order, whose words all count as right.
final class SequenceEvaluation extends Evaluation {
  const SequenceEvaluation({
    required this.words,
    required this.correct,
    this.needsReview = false,
  });

  final List<bool> words;

  @override
  final bool correct;

  /// Not right as far as the phone knows, but for the server to judge.
  final bool needsReview;

  @override
  List<Object?> get props => [words, correct, needsReview];
}

/// An order the phone can't judge: the server is looking at it, so no verdict
/// yet, and no «التالي» either.
final class ReviewPending extends Evaluation {
  const ReviewPending();

  @override
  bool get correct => false;

  @override
  List<Object?> get props => const [];
}

/// The server couldn't judge it now. It will later, and it won't count as wrong
/// (S §16.3).
final class ReviewLater extends Evaluation {
  const ReviewLater();

  @override
  bool get correct => false;

  @override
  List<Object?> get props => const [];
}

/// All the pairs found: each was checked in its own time.
final class PairsEvaluation extends Evaluation {
  const PairsEvaluation({required this.mistakes});

  final Set<String> mistakes;

  @override
  bool get correct => true;

  @override
  List<Object?> get props => [mistakes];
}

/// A typed answer. Right may mean [acceptedIndex], another accepted form, or
/// [typo], the one slip in a word of it, shown corrected.
final class TextEvaluation extends Evaluation {
  const TextEvaluation({required this.correct, this.acceptedIndex, this.typo});

  @override
  final bool correct;
  final int? acceptedIndex;

  /// The one word misspelled and forgiven, as written and as it should be.
  final TypoNote? typo;

  @override
  List<Object?> get props => [correct, acceptedIndex, typo];
}

/// Which words were heard. Short of the panel's share it isn't wrong, only "let's
/// try again": never counted, and not sent (S §7.5).
final class SpeechEvaluation extends Evaluation {
  const SpeechEvaluation({required this.heard, required this.correct});

  final List<bool> heard;

  @override
  final bool correct;

  @override
  List<Object?> get props => [heard, correct];
}

/// The word and its correction: right only together.
final class CorrectionEvaluation extends Evaluation {
  const CorrectionEvaluation({
    required this.wordRight,
    required this.correctionRight,
  });

  final bool wordRight;
  final bool correctionRight;

  @override
  bool get correct => wordRight && correctionRight;

  @override
  List<Object?> get props => [wordRight, correctionRight];
}

/// The server's AI found the question answered, and has a word on how: [note],
/// and a [better] way to say it, when there is one.
final class SpokenAnswered extends Evaluation {
  const SpokenAnswered({this.note, this.better});

  final String? note;
  final String? better;

  @override
  bool get correct => true;

  @override
  List<Object?> get props => [note, better];
}

/// It heard an answer to something else. Not wrong, and not counted: another
/// try, or moving on (S §16.2).
final class SpokenOffTopic extends Evaluation {
  const SpokenOffTopic({this.note});

  final String? note;

  @override
  bool get correct => false;

  @override
  List<Object?> get props => [note];
}

/// The day's AI allowance has run out: the question is skipped, uncounted.
final class ReviewQuotaOut extends Evaluation {
  const ReviewQuotaOut();

  @override
  bool get correct => false;

  @override
  List<Object?> get props => const [];
}

/// The answer won't be judged, now or later, as for a guest, who has no
/// assistant: the question is skipped, uncounted.
final class ReviewUnavailable extends Evaluation {
  const ReviewUnavailable();

  @override
  bool get correct => false;

  @override
  List<Object?> get props => const [];
}

/// An answer checked, on its way to the server. [hinted] makes a right answer
/// an assisted success, not an independent one (S §7.1).
final class ExerciseAttempt extends Equatable {
  const ExerciseAttempt({
    required this.lessonId,
    required this.lessonVersion,
    required this.questionId,
    required this.draft,
    required this.hinted,
    this.onKidsScreens = false,
  });

  final String lessonId;
  final int lessonVersion;
  final String questionId;
  final ExerciseDraft draft;
  final bool hinted;

  /// Answered on the kids' screens, which ask fewer kinds of questions.
  final bool onKidsScreens;

  @override
  List<Object?> get props => [
    lessonId,
    lessonVersion,
    questionId,
    draft,
    hinted,
    onKidsScreens,
  ];
}

/// The server's marking of an answer it took. It is the one that counts, so
/// it replaces the phone's where they differ, with no word to the learner.
final class AttemptVerdict extends Equatable {
  const AttemptVerdict({
    required this.lessonId,
    required this.questionId,
    required this.correct,
    this.counted = true,
    this.byAssistant = false,
  });

  final String lessonId;
  final String questionId;
  final bool correct;

  /// False when the assistant won't judge it after all: it counts neither way.
  final bool counted;

  /// The assistant's word on the learner's own words, which settles an answer
  /// left waiting for it.
  final bool byAssistant;

  @override
  List<Object?> get props => [
    lessonId,
    questionId,
    correct,
    counted,
    byAssistant,
  ];
}

/// What a learner can report about a question (S §18).
enum ProblemReason { alsoRight, audio, question, translation, other }

/// What became of a report as it was sent: the server has it ([sent]); it
/// stays on the phone to go when it can ([waiting]); the day's reports are
/// used, so it isn't kept ([limited]); or the server takes none such
/// ([refused]).
enum ReportOutcome { sent, waiting, limited, refused }

/// A learner's report, sent with its context: the question, its version and the
/// answer. The app's version and platform go in every request's headers.
final class ExerciseReport extends Equatable {
  const ExerciseReport({
    required this.lessonId,
    required this.lessonVersion,
    required this.questionId,
    required this.reason,
    required this.draft,
  });

  final String lessonId;
  final int lessonVersion;
  final String questionId;
  final ProblemReason reason;
  final ExerciseDraft draft;

  @override
  List<Object?> get props => [
    lessonId,
    lessonVersion,
    questionId,
    reason,
    draft,
  ];
}

/// Where a lesson's exercises stand on this phone. By question, not position,
/// so a newer version of the lesson or a hidden question can't misplace it.
final class ExerciseProgress extends Equatable {
  const ExerciseProgress({
    this.done = const {},
    this.hinted = const {},
    this.right = const {},
    this.uncounted = const {},
    this.pending = const {},
    this.seconds = 0,
  });

  /// Questions checked: the learner carries on from the first one left.
  final Set<String> done;

  /// Questions whose hint was opened.
  final Set<String> hinted;

  /// Right at the first attempt.
  final Set<String> right;

  /// Skipped, so counted neither way (S §7.6).
  final Set<String> uncounted;

  /// Waiting for the server to judge them.
  final Set<String> pending;

  /// Time spent on the lesson so far.
  final int seconds;

  bool get isEmpty => done.isEmpty && hinted.isEmpty;

  /// With the server's marking of one of its questions, and the same where
  /// that changes nothing: one not answered, one counted neither way, or one
  /// waiting for the assistant, which only the assistant's word settles.
  ExerciseProgress marked(AttemptVerdict verdict) {
    final id = verdict.questionId;
    if (!done.contains(id) ||
        uncounted.contains(id) ||
        pending.contains(id) != verdict.byAssistant) {
      return this;
    }
    return ExerciseProgress(
      done: done,
      hinted: hinted,
      right: verdict.correct ? {...right, id} : ({...right}..remove(id)),
      uncounted: verdict.counted ? uncounted : {...uncounted, id},
      pending: {...pending}..remove(id),
      seconds: seconds,
    );
  }

  @override
  List<Object?> get props => [done, hinted, right, uncounted, pending, seconds];
}
