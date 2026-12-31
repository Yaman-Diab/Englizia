import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';

/// `POST /api/v1/app/sync` (docs/api/lessons.md): the answers kept on the
/// phone, and what the server says of each.

/// The most hints an answer may say it used; more is refused.
const _maxHints = 10;

/// An answer as the sync takes it, built once and kept as it is: its id, run
/// and time never change however often it is sent. Null for a template the
/// server doesn't mark yet, which is neither kept nor sent.
///
/// [lesson] is the lesson in the app's own shape, as the learner saw it.
Map<String, Object?>? syncAttemptToJson(
  ExerciseAttempt attempt, {
  required Map<String, Object?> lesson,
  required String attemptId,
  required String runId,
  required DateTime at,
}) {
  final question = [
    for (final question in lesson.readList('exercises') ?? const <Object?>[])
      if (question is Map && question['id'] == attempt.questionId)
        question.cast<String, Object?>(),
  ].firstOrNull;
  if (question == null) return null;
  final answer = serverAnswerOf(question, attempt.draft);
  if (answer == null) return null;
  return {
    'clientAttemptId': attemptId,
    'lessonVersionId':
        lesson.readString('versionId') ?? '${attempt.lessonVersion}',
    'questionVersionId': attempt.questionId,
    'runId': runId,
    'answer': answer,
    // The app has one hint a question, opened or not.
    'hintsUsed': (attempt.hinted ? 1 : 0).clamp(0, _maxHints),
    'clientCreatedAt': syncTime(at),
  };
}

/// [draft] as the server takes an answer to [question] (in the app's own
/// shape), in the sync and in a unit test alike; null for a template it
/// doesn't mark. A skip is a lesson's alone.
Map<String, Object?>? serverAnswerOf(
  Map<String, Object?> question,
  ExerciseDraft draft,
) => switch ((question.readString('template'), draft)) {
  // Any template of a lesson's: it completes, and is in no count (N-42).
  (_, SkippedDraft()) => {'skipped': true},
  ('multipleChoice' || 'imageChoice' || 'listenChoose', final ChoiceDraft d) =>
    {'optionId': d.optionId},
  // Each card's text as it came: the server compares it letter for letter.
  ('fillChoices', final SlotsDraft d) => {
    'gaps': [for (final chip in d.chips) chip?.text ?? ''],
  },
  ('wordOrder', final SequenceDraft d) => {
    'chips': [for (final chip in d.chips) chip.text],
  },
  ('matching', final PairsDraft d) => {'pairs': _places(question, d)},
  ('matching', final LinksDraft d) => {'pairs': _linked(question, d)},
  // As the learner wrote it: the server does the comparing.
  ('listenWrite' || 'fillTyped', final TextDraft d) => {'text': _cut(d.text)},
  // Each slot's sentence, as it came.
  ('sentenceOrder', final SlotsDraft d) => {
    'sentences': [for (final chip in d.chips) chip?.text ?? ''],
  },
  ('spelling', final SlotsDraft d) => {
    'text': [for (final chip in d.chips) chip?.text ?? ''].join(),
  },
  // The places, from 0, of the sentence's words that were heard: nothing the
  // learner said leaves the phone.
  ('repeatSentence', final SpeechDraft d) => {
    'heard': [
      [
        for (final (i, heard) in d.heard.indexed)
          if (heard) i,
      ],
    ],
  },
  // A list for each sentence, in their order.
  ('shadowing', final ShadowingDraft d) => {
    'heard': [
      for (final sentence in d.heard)
        [
          for (final (i, heard) in sentence.indexed)
            if (heard) i,
        ],
    ],
  },
  ('translation', final TextDraft d) => {'text': _cut(d.text)},
  ('errorCorrection', final CorrectionDraft d) => _corrected(question, d),
  ('dialogueCompletion', final ChoiceDraft d) => {'optionId': d.optionId},
  // A text's questions go together: one's choice alone is no answer.
  ('reading', final ReadingDraft d) => {'choices': d.optionIds},
  ('speakAnswer', final SpokenDraft d) => {
    'text': _cut(d.text, most: _maxSpoken),
    'typed': d.typed,
  },
  _ => null,
};

/// The longest text of a spoken answer the server takes (the backend,
/// 2026-12-17).
const _maxSpoken = 300;

String _cut(String text, {int most = TypedExercise.serverMaxLetters}) =>
    text.length > most ? text.substring(0, most) : text;

/// The word by its place in the sentence, and its correction by its id; null
/// when either isn't the question's.
Map<String, Object?>? _corrected(
  Map<String, Object?> question,
  CorrectionDraft draft,
) {
  final tokens =
      question.readMap('prompt')?.readList('tokens') ?? const <Object?>[];
  final place = tokens.indexWhere(
    (token) => token is Map && token['id'] == draft.tokenId,
  );
  final option = [
    for (final option in question.readList('options') ?? const <Object?>[])
      if (option is Map && option['text'] == draft.replacement) option['id'],
  ].firstOrNull;
  if (place < 0 || option == null) return null;
  return {'wordIndex': place, 'optionId': option};
}

/// For each word, in the order it came, the place of what the learner put it
/// with, among what came on the other side.
List<int> _linked(Map<String, Object?> question, LinksDraft draft) {
  final pairs = [
    for (final pair in question.readList('pairs') ?? const <Object?>[])
      if (pair is Map) pair.cast<String, Object?>(),
  ];
  final place = {
    for (final (i, pair) in pairs.indexed)
      pair.readString('left'): pair.readInt('rightIndex') ?? i,
  };
  return [
    for (final pair in pairs) place[draft.links[pair.readString('left')]] ?? -1,
  ];
}

/// The phone's clock in UTC, ending in `Z`: the server refuses any other.
String syncTime(DateTime at) => at.toUtc().toIso8601String();

/// A video's watching as one of the sync's `positions`: where it stopped in
/// the lesson's content, and the share of the video really watched, which
/// the server keeps the highest of. The seconds watched are counted once
/// however their stretches overlap.
Map<String, Object?> positionToJson(
  WatchState watch, {
  required String? lessonVersionId,
  required int videoMs,
  required DateTime at,
}) {
  final seconds = <int>{
    for (final (from, to) in watch.ranges)
      for (var second = from; second < to; second++) second,
  }.length;
  return {
    'lessonVersionId': lessonVersionId,
    'part': 'content',
    'itemId': null,
    'positionMs': watch.positionSeconds * 1000,
    'watchedPercent': videoMs <= 0
        ? 0
        : (seconds * 100000 ~/ videoMs).clamp(0, 100),
    'savedAt': syncTime(at),
  };
}

/// The end of a text, or of a vocabulary lesson's cards, as one of the sync's
/// `positions` (N-42): from the app's 0.6.0 the server asks for it before it
/// completes the lesson. Its place is the start, so a phone that opens the
/// lesson again begins there.
Map<String, Object?> contentDoneToJson({
  required String lessonVersionId,
  required DateTime at,
}) => {
  'lessonVersionId': lessonVersionId,
  'part': 'content',
  'itemId': null,
  'positionMs': 0,
  'watchedPercent': 0,
  'contentDone': true,
  'savedAt': syncTime(at),
};

/// For each word, in the lesson's order, the place of what it was put with.
///
/// The app corrects each pair as it is made, so the pairs always end right,
/// while the server marks one whole answer and takes only one where each place
/// is used once. So a first wrong try is sent as its two pairs changed over:
/// the word has what the learner gave it, and the answer is still one to one.
List<int> _places(Map<String, Object?> question, PairsDraft draft) {
  final pairs = [
    for (final pair in question.readList('pairs') ?? const <Object?>[])
      if (pair is Map) pair.cast<String, Object?>(),
  ];
  final right = [
    for (final (i, pair) in pairs.indexed) pair.readInt('rightIndex') ?? i,
  ];
  final places = [...right];
  final at = {
    for (final (i, pair) in pairs.indexed) pair.readString('left'): i,
  };
  for (final MapEntry(key: word, value: other) in draft.wrong.entries) {
    final i = at[word];
    final j = at[other];
    // Each pair changes over once at most, or two mistakes could undo
    // one another and the answer would read as right.
    if (i == null || j == null || i == j) continue;
    if (places[i] != right[i] || places[j] != right[j]) continue;
    places[i] = right[j];
    places[j] = right[i];
  }
  return places;
}

/// What the server did with one answer.
enum SyncStatus {
  /// Kept now, and marked.
  accepted,

  /// Kept before: the reply carries its first marking.
  duplicate,

  /// Kept now, for the assistant to judge later: its marking comes in a later
  /// reply's `graded`.
  pendingAi,

  /// Refused for good, and not kept.
  rejected,

  /// A status this version doesn't know. The server has decided all the same.
  unknown,
}

final class SyncResultModel {
  const SyncResultModel({
    required this.attemptId,
    required this.status,
    this.statusName,
    this.correct,
    this.errorCode,
    this.xp,
    this.review,
  });

  factory SyncResultModel.fromJson(Map<String, Object?> json) {
    final name = json.readString('status');
    return SyncResultModel(
      attemptId: json.readString('clientAttemptId') ?? '',
      status: switch (name) {
        'accepted' => SyncStatus.accepted,
        'duplicate' => SyncStatus.duplicate,
        'pending_ai' => SyncStatus.pendingAi,
        'rejected' => SyncStatus.rejected,
        _ => SyncStatus.unknown,
      },
      statusName: name,
      correct: json.readBool('isCorrect'),
      errorCode: json.readMap('error')?.readString('code'),
      xp: json.readInt('xp'),
      review: SpokenReviewModel.fromJson(json.readMap('evaluation')),
    );
  }

  /// An entry of a reply's `graded`: an answer taken before, judged since.
  factory SyncResultModel.graded(Map<String, Object?> json) => SyncResultModel(
    attemptId: json.readString('clientAttemptId') ?? '',
    status: SyncStatus.accepted,
    correct: json.readBool('isCorrect'),
    review: SpokenReviewModel.fromJson(json.readMap('evaluation')),
  );

  /// The id the phone gave the answer (`clientAttemptId`).
  final String attemptId;
  final SyncStatus status;
  final String? statusName;

  /// The server's marking; null when it kept none.
  final bool? correct;
  final String? errorCode;

  /// The points the answer earned: 2 right at the first try, 1 after a
  /// mistake or a hint, by `system/config`'s `xpValues`.
  final int? xp;

  /// The assistant's word on a spoken answer; null for any other.
  final SpokenReviewModel? review;

  /// Whether the assistant has still to judge it.
  bool get awaits =>
      status == SyncStatus.pendingAi || review?.state == SpokenReview.pending;

  /// What it means to the learner who gave it, a spoken answer's result.
  Evaluation get spoken {
    final review = this.review;
    return switch ((status, correct)) {
      _ when awaits => const ReviewLater(),
      (SyncStatus.accepted || SyncStatus.duplicate, final correct?) =>
        correct
            ? SpokenAnswered(note: review?.note, better: review?.better)
            : SpokenOffTopic(note: review?.note),
      _ when review?.reason == 'daily_limit' => const ReviewQuotaOut(),
      _ => const ReviewUnavailable(),
    };
  }
}

/// Where the assistant's judging of a spoken answer stands.
enum SpokenReview {
  pending,
  graded,

  /// It won't be judged: the day's limit, an account with no assistant, or too
  /// long with no judging.
  ungradable,
}

/// `SpeakEvaluationDto`.
final class SpokenReviewModel {
  const SpokenReviewModel({
    required this.state,
    this.reason,
    this.note,
    this.better,
  });

  static SpokenReviewModel? fromJson(Map<String, Object?>? json) => json == null
      ? null
      : SpokenReviewModel(
          state: switch (json.readString('state')) {
            'pending' => SpokenReview.pending,
            'graded' => SpokenReview.graded,
            _ => SpokenReview.ungradable,
          },
          reason: json.readString('reason'),
          note: json.readString('noteAr'),
          better: json.readString('betterEn'),
        );

  final SpokenReview state;

  /// `daily_limit`, `not_allowed` or `expired`, for one that won't be judged.
  final String? reason;
  final String? note;
  final String? better;
}

/// A sync's reply: what it says of each answer, and the points of each
/// lesson the batch completed for the first time (`lessons[].xp`, the
/// completion's alone; null on any later batch).
final class SyncReplyModel {
  const SyncReplyModel(
    this.results, {
    this.lessonXp = const {},
    this.lessonBest = const {},
    this.completed = const {},
    this.missed = const {},
    this.graded = const [],
    this.serverTime,
  });

  factory SyncReplyModel.fromJson(Map<String, Object?> json) {
    final lessons = [
      for (final lesson in json.readList('lessons') ?? const <Object?>[])
        if (lesson is Map)
          if (lesson['lessonId'] case final String id)
            (id, lesson.cast<String, Object?>()),
    ];
    return SyncReplyModel(
      syncResultsFromJson(json),
      lessonXp: {for (final (id, lesson) in lessons) id: ?lesson.readInt('xp')},
      lessonBest: {
        for (final (id, lesson) in lessons)
          if (lesson.readMap('best') case final best?)
            if ((best.readInt('firstTryCorrect'), best.readInt('questionCount'))
                case (final right?, final counted?))
              id: (right: right, counted: counted),
      },
      completed: {
        for (final (id, lesson) in lessons)
          if (lesson.readString('state') == 'completed') id,
      },
      missed: {
        for (final run in json.readList('completedRuns') ?? const <Object?>[])
          if (run is Map)
            if (run['lessonId'] case final String id)
              id: [
                for (final concept
                    in run.cast<String, Object?>().readList('concepts') ??
                        const <Object?>[])
                  if (concept is Map)
                    ?concept.cast<String, Object?>().readString('nameAr'),
              ],
      },
      graded: [
        for (final answer in json.readList('graded') ?? const <Object?>[])
          if (answer is Map) SyncResultModel.graded(answer.cast()),
      ],
      serverTime: json.readString('serverTime'),
    );
  }

  final List<SyncResultModel> results;
  final Map<String, int> lessonXp;

  /// Each lesson's best run as the server keeps it, in a reply where its
  /// state changed: right at the first try, of the questions counted.
  final Map<String, ({int right, int counted})> lessonBest;

  /// The batch's lessons the server has as completed, now or before.
  final Set<String> completed;

  /// For each lesson with a run the batch completed, played again or not: the
  /// concepts missed most in it, two at most, by their Arabic names (N-42).
  final Map<String, List<String>> missed;

  /// Spoken answers judged since the time the request named (`lastSyncAt`).
  final List<SyncResultModel> graded;

  /// The server's clock, as it wrote it.
  final String? serverTime;
}

/// The reply's results, one for each answer sent.
List<SyncResultModel> syncResultsFromJson(Map<String, Object?> json) => [
  for (final result in json.readList('attempts') ?? const <Object?>[])
    if (result is Map) SyncResultModel.fromJson(result.cast()),
];
