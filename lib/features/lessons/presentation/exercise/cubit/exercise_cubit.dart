import 'dart:async';

import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/clip_playback.dart';
import 'package:englizia/core/audio/clip_player.dart';
import 'package:englizia/core/audio/sound_player.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/connectivity_service.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/domain/entities/concept.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/repositories/concept_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_repository.dart';
import 'package:englizia/features/lessons/domain/services/exercise_evaluator.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Where a sitting is: at the lesson's questions, offered the ones answered
/// wrong once they are over, or going over those.
enum SittingPart { questions, offer, review }

final class ExerciseState extends Equatable {
  const ExerciseState({
    this.load = LoadStatus.loading,
    this.failure,
    this.lessonVersion = 0,
    this.xp,
    this.explainEnabled = false,
    this.reports = true,
    this.questions = const [],
    this.index = 0,
    this.draft,
    this.evaluation,
    this.hintOpen = false,
    this.hinted = const {},
    this.done = const {},
    this.right = const {},
    this.uncounted = const {},
    this.pending = const {},
    this.silent = const {},
    this.silentDone = const {},
    this.outline = const LessonOutline(),
    this.audio = ClipStatus.idle,
    this.slow = false,
    this.clipLength = Duration.zero,
    this.playCount = 0,
    this.online = true,
    this.finished = false,
    this.speechOff = false,
    this.rightInARow = 0,
    this.last = false,
    this.part = SittingPart.questions,
    this.mistakes = const [],
    this.mistake = 0,
  });

  final LoadStatus load;
  final Failure? failure;
  final int lessonVersion;

  /// What a right answer of this lesson earns.
  final AnswerXp? xp;
  final bool explainEnabled;

  /// «أبلغ عن مشكلة» shows: the lesson's reports have somewhere to go.
  final bool reports;
  final List<Exercise> questions;
  final int index;

  /// The answer so far. What only draws a question stays in its widget; what
  /// the button, the marks or the attempt need comes here.
  final ExerciseDraft? draft;

  /// What checking found: the answers are locked and marked.
  final Evaluation? evaluation;
  final bool hintOpen;

  /// Questions whose hint was opened: the button stays "used".
  final Set<String> hinted;

  /// Questions checked.
  final Set<String> done;

  /// Right at the first attempt.
  final Set<String> right;

  /// Skipped, so counted neither way (S §7.6).
  final Set<String> uncounted;

  /// Waiting for the server to judge them.
  final Set<String> pending;

  /// The mistake bank's silent questions added after the lesson's own: no
  /// part of its bar, its counts or what completes it.
  final Set<String> silent;

  /// Silent questions answered or skipped.
  final Set<String> silentDone;
  final LessonOutline outline;
  final ClipStatus audio;

  /// Playing at the slower speed.
  final bool slow;
  final Duration clipLength;

  /// Counts each start of a clip, so its progress ring starts over.
  final int playCount;

  /// With none, answers are kept on the phone and "check" still works.
  final bool online;

  /// The last question is done: the lesson's end follows.
  final bool finished;

  /// «لا أستطيع التحدث الآن»: no more speech questions in this lesson.
  final bool speechOff;

  /// Questions right one after the other, up to now, in this sitting.
  final int rightInARow;

  /// No other question comes after this one.
  final bool last;
  final SittingPart part;

  /// The lesson's questions answered wrong at first, to go over again before
  /// its end: practice alone, as nothing of it is sent or counted.
  final List<Exercise> mistakes;

  /// Which of [mistakes] is on the screen.
  final int mistake;

  bool get reviewing => part == SittingPart.review;

  /// How many of them light the bar up.
  // ASSUMPTION(design): a lesson has 4 to 8 questions (S §7), so three can be
  // reached and still mean something; the panel has no setting for it.
  static const cheerFrom = 3;

  bool get cheering => rightInARow >= cheerFrom;

  /// The run to say, once it lights the bar up.
  int? get cheerRun => cheering ? rightInARow : null;

  Exercise? get question => switch (part) {
    SittingPart.questions when index < questions.length => questions[index],
    SittingPart.review when mistake < mistakes.length => mistakes[mistake],
    _ => null,
  };

  bool get hintUsed => hinted.contains(question?.id);

  /// The points the answer on the screen earns, by the server's own rule
  /// (docs/api/progress.md): right at the first try, less after a hint or
  /// for a matching with a mistake on the way (it ends right, sent after
  /// the mistake), and none for anything else, a silent question's answer
  /// included. Null with none to show.
  int? get earned {
    final xp = this.xp;
    final id = question?.id;
    if (xp == null || id == null || reviewing) return null;
    final points = switch (evaluation) {
      _ when right.contains(id) => hinted.contains(id) ? xp.later : xp.firstTry,
      PairsEvaluation(:final mistakes) when mistakes.isNotEmpty && !atSilent =>
        xp.later,
      _ => 0,
    };
    return points > 0 ? points : null;
  }

  /// The lesson's own questions.
  int get lessonCount => questions.length - silent.length;

  /// The bar's length: the lesson's questions, or the mistakes gone over.
  int get total => reviewing ? mistakes.length : lessonCount;

  /// Showing a silent question.
  bool get atSilent => silent.contains(question?.id);

  /// «اشرح لي» under a wrong answer: a silent question isn't the lesson's.
  bool get explains =>
      explainEnabled && !atSilent && (question?.explainable ?? false);

  bool get checked => evaluation != null;

  bool get canCheck => (draft?.isComplete ?? false) && !checked;

  /// «تحقق» is under the question. Typing an answer that speaking would check
  /// by itself brings it back.
  bool get showsCheck =>
      !(question?.checksItself ?? false) ||
      switch (draft) {
        SpokenDraft(typed: true) => true,
        _ => false,
      };

  /// How far along the bar: this question counts once moved past, not when it
  /// is merely answered. The silent questions keep it full.
  int get position => switch (part) {
    SittingPart.review => finished ? mistakes.length : mistake,
    SittingPart.offer => lessonCount,
    SittingPart.questions =>
      finished || index > lessonCount ? lessonCount : index,
  };

  ExerciseState copyWith({
    LoadStatus? load,
    Failure? Function()? failure,
    int? lessonVersion,
    AnswerXp? xp,
    bool? explainEnabled,
    bool? reports,
    List<Exercise>? questions,
    int? index,
    ExerciseDraft? Function()? draft,
    Evaluation? Function()? evaluation,
    bool? hintOpen,
    Set<String>? hinted,
    Set<String>? done,
    Set<String>? right,
    Set<String>? uncounted,
    Set<String>? pending,
    Set<String>? silent,
    Set<String>? silentDone,
    LessonOutline? outline,
    ClipStatus? audio,
    bool? slow,
    Duration? clipLength,
    int? playCount,
    bool? online,
    bool? finished,
    bool? speechOff,
    int? rightInARow,
    bool? last,
    SittingPart? part,
    List<Exercise>? mistakes,
    int? mistake,
  }) => ExerciseState(
    load: load ?? this.load,
    failure: failure != null ? failure() : this.failure,
    lessonVersion: lessonVersion ?? this.lessonVersion,
    xp: xp ?? this.xp,
    explainEnabled: explainEnabled ?? this.explainEnabled,
    reports: reports ?? this.reports,
    questions: questions ?? this.questions,
    index: index ?? this.index,
    draft: draft != null ? draft() : this.draft,
    evaluation: evaluation != null ? evaluation() : this.evaluation,
    hintOpen: hintOpen ?? this.hintOpen,
    hinted: hinted ?? this.hinted,
    done: done ?? this.done,
    right: right ?? this.right,
    uncounted: uncounted ?? this.uncounted,
    pending: pending ?? this.pending,
    silent: silent ?? this.silent,
    silentDone: silentDone ?? this.silentDone,
    outline: outline ?? this.outline,
    audio: audio ?? this.audio,
    slow: slow ?? this.slow,
    clipLength: clipLength ?? this.clipLength,
    playCount: playCount ?? this.playCount,
    online: online ?? this.online,
    finished: finished ?? this.finished,
    speechOff: speechOff ?? this.speechOff,
    rightInARow: rightInARow ?? this.rightInARow,
    last: last ?? this.last,
    part: part ?? this.part,
    mistakes: mistakes ?? this.mistakes,
    mistake: mistake ?? this.mistake,
  );

  @override
  List<Object?> get props => [
    load,
    failure,
    lessonVersion,
    xp,
    explainEnabled,
    reports,
    questions,
    index,
    draft,
    evaluation,
    hintOpen,
    hinted,
    done,
    right,
    uncounted,
    pending,
    silent,
    silentDone,
    outline,
    audio,
    slow,
    clipLength,
    playCount,
    online,
    finished,
    speechOff,
    rightInARow,
    last,
    part,
    mistakes,
    mistake,
  ];
}

/// A lesson's exercises (requirements v3.0 §7.1, design "Exercise"): one
/// question at a time, with no hearts, timer or points. It runs the session and
/// knows no template's details: a draft comes in, `evaluate` marks it, and the
/// attempt stays on the phone under a stable id, so the connection never stops
/// the learner.
class ExerciseCubit extends Cubit<ExerciseState> {
  ExerciseCubit(
    this._lessons,
    ClipPlayer player,
    this._connectivity,
    this._sounds, {
    required this.lessonId,
    ConceptRepository? concepts,
    String? Function()? trackId,
  }) : _clip = ClipPlayback(player),
       _concepts = concepts,
       _trackId = trackId,
       super(const ExerciseState());

  /// "Slower" plays the same file at this speed (S §7.3).
  static const slowSpeed = .75;

  final LessonRepository _lessons;
  final ClipPlayback _clip;
  final ConnectivityService _connectivity;
  final SoundPlayer _sounds;
  final String lessonId;

  /// The mistake bank, whose silent questions of this lesson's track come at
  /// its end (docs/api/concepts.md).
  final ConceptRepository? _concepts;

  /// The lesson's track where the lesson doesn't name its own: the one whose
  /// map it opens from, the active one.
  final String? Function()? _trackId;

  /// The lesson's own word for its track.
  String? _lessonTrack;
  final _silentById = <String, SilentQuestion>{};
  var _silentAdded = false;
  StreamSubscription<bool>? _connection;
  StreamSubscription<AttemptVerdict>? _verdicts;
  final _clock = Stopwatch();
  var _secondsBefore = 0;

  int get _seconds => _secondsBefore + _clock.elapsed.inSeconds;

  /// What the lesson's end starts from: its own questions alone.
  LessonSummary get summary => LessonSummary(
    lessonId: lessonId,
    lessonVersion: state.lessonVersion,
    rightFirstTime: state.right.length,
    counted: state.done.length - state.uncounted.length - state.pending.length,
    pending: state.pending.length,
    seconds: _seconds,
    outline: state.outline,
  );

  Future<void> start() async {
    _connection ??= _connectivity.onlineChanges.listen(_setOnline);
    _verdicts ??= _lessons.verdicts.listen(_takeVerdict);
    // Today's silent questions, before the lesson's end needs them; the bank
    // kept serves when there is no connection.
    if (_concepts case final concepts?) unawaited(concepts.getBank());
    final online = await _connectivity.isOnline();
    if (isClosed) return;
    emit(
      state.copyWith(
        online: online,
        load: LoadStatus.loading,
        failure: () => null,
      ),
    );
    final result = await _lessons.getLesson(lessonId);
    if (isClosed) return;
    switch (result) {
      case Ok(value: final lesson):
        final progress = _lessons.progress(lessonId);
        _secondsBefore = progress.seconds;
        _lessonTrack = lesson.trackId;
        _clock.start();
        emit(
          state.copyWith(
            load: LoadStatus.ready,
            lessonVersion: lesson.version,
            xp: lesson.xp,
            explainEnabled: lesson.explainEnabled,
            reports: lesson.reports,
            questions: lesson.exercises,
            hinted: progress.hinted,
            done: progress.done,
            right: progress.right,
            uncounted: progress.uncounted,
            pending: progress.pending,
            outline: lesson.outline,
            rightInARow: 0,
          ),
        );
        await _showFrom(0);
      case Err(:final failure):
        emit(state.copyWith(load: LoadStatus.failure, failure: () => failure));
    }
  }

  /// The server's marking is the one that counts: where it differs from the
  /// phone's, the lesson's count takes it, and nothing on the screen changes.
  void _takeVerdict(AttemptVerdict verdict) {
    if (verdict.lessonId != lessonId) return;
    final before = _progress;
    final after = before.marked(verdict);
    if (after == before) return;
    emit(
      state.copyWith(
        right: after.right,
        uncounted: after.uncounted,
        pending: after.pending,
      ),
    );
  }

  /// The first question from [from] not done yet, then the silent ones, or
  /// the lesson's end.
  Future<void> _showFrom(int from) async {
    final at = _nextFrom(from);
    if (at != null) {
      return _show(
        index: at,
        last:
            state.questions.length > 1 &&
            _nextFrom(at + 1) == null &&
            (_silentAdded || _silentWaiting.isEmpty),
      );
    }
    if (_addSilent()) return _showFrom(state.lessonCount);
    _clock.stop();
    final mistakes = _mistakes;
    if (mistakes.isEmpty) return finish();
    emit(
      state.copyWith(
        part: SittingPart.offer,
        mistakes: mistakes,
        draft: () => null,
        evaluation: () => null,
        hintOpen: false,
        last: false,
        rightInARow: 0,
      ),
    );
  }

  /// The first question from [from] still to answer.
  int? _nextFrom(int from) {
    for (var i = from; i < state.questions.length; i++) {
      final candidate = state.questions[i];
      if (!state.done.contains(candidate.id) &&
          !state.silentDone.contains(candidate.id) &&
          !(state.speechOff && candidate.isSpeech)) {
        return i;
      }
    }
    return null;
  }

  Future<void> _show({int? index, int? mistake, bool last = false}) async {
    emit(
      state.copyWith(
        index: index,
        mistake: mistake,
        last: last,
        draft: () => null,
        evaluation: () => null,
        hintOpen: false,
        audio: ClipStatus.idle,
        slow: false,
      ),
    );
    if (state.question?.autoplays ?? false) unawaited(_play(slow: false));
  }

  /// The lesson's questions counted wrong. Speaking isn't among them: what
  /// wasn't heard isn't a mistake (S §7.5).
  List<Exercise> get _mistakes => [
    for (final question in state.questions)
      if (state.done.contains(question.id) &&
          !question.isSpeech &&
          !state.right.contains(question.id) &&
          !state.uncounted.contains(question.id) &&
          !state.pending.contains(question.id))
        question,
  ];

  /// «راجعها الآن»: the mistakes again, one after the other.
  Future<void> reviewMistakes() async {
    if (state.part != SittingPart.offer) return;
    emit(state.copyWith(part: SittingPart.review, hinted: const {}));
    await _showMistake(0);
  }

  Future<void> _showMistake(int at) async {
    if (at >= state.mistakes.length) return finish();
    final count = state.mistakes.length;
    await _show(mistake: at, last: count > 1 && at == count - 1);
  }

  /// To the lesson's end, whatever is left of the mistakes: the server's
  /// mistake bank has them from the answers sent. Until here what was done
  /// stays kept, so a lesson closed at its mistakes opens at them again.
  Future<void> finish() async {
    if (state.finished) return;
    await stopAudio();
    await _lessons.clearProgress(lessonId);
    if (!isClosed) emit(state.copyWith(finished: true));
  }

  List<SilentQuestion> get _silentWaiting {
    final track = _lessonTrack ?? _trackId?.call();
    final concepts = _concepts;
    if (track == null || concepts == null) return const [];
    final known = {for (final question in state.questions) question.id};
    return [
      for (final silent in concepts.silentFor(track))
        if (!known.contains(silent.question.id)) silent,
    ];
  }

  /// Once, after the lesson's own questions: the silent ones of its track,
  /// as the bank kept has them. True when there were any.
  bool _addSilent() {
    if (_silentAdded) return false;
    _silentAdded = true;
    final added = _silentWaiting;
    if (added.isEmpty) return false;
    for (final silent in added) {
      _silentById[silent.question.id] = silent;
    }
    emit(
      state.copyWith(
        questions: [
          ...state.questions,
          for (final silent in added) silent.question,
        ],
        silent: {
          ...state.silent,
          for (final silent in added) silent.question.id,
        },
      ),
    );
    return true;
  }

  /// The answer changed. Locked once checked.
  void updateDraft(ExerciseDraft draft) {
    if (state.checked) return;
    emit(state.copyWith(draft: () => draft));
  }

  /// Opens or closes the hint; opening it once marks the question as helped.
  Future<void> toggleHint() async {
    final id = state.question?.id;
    if (id == null || state.question?.hint == null) return;
    final opening = !state.hintOpen;
    emit(
      state.copyWith(
        hintOpen: opening,
        hinted: opening ? {...state.hinted, id} : null,
      ),
    );
    if (opening && !state.reviewing) await _saveProgress();
  }

  /// «تحقق»: marks the answer, and keeps it. Leaving now returns to the next
  /// question, as this one has been answered. An order only the server can
  /// judge waits for it; without it, it stays to judge later, and isn't wrong.
  Future<void> check() async {
    final question = state.question;
    final draft = state.draft;
    if (question == null || draft == null || !state.canCheck) return;
    await stopAudio();
    // A second press meanwhile has checked it: one answer, counted once.
    if (!state.canCheck) return;
    if (state.reviewing) return _checkAgain(question, draft);
    if (_silentById[question.id] case final silent?) {
      return _checkSilent(silent, draft);
    }
    if (question is SpeakAnswerExercise) return _reviewSpoken(question, draft);
    final found = evaluate(question, draft);
    // Not heard enough isn't wrong, and isn't done: there is another try.
    if (found is SpeechEvaluation && !found.correct) {
      emit(state.copyWith(evaluation: () => found));
      return;
    }
    final review = found is SequenceEvaluation && found.needsReview;
    emit(
      state.copyWith(
        evaluation: () => review ? const ReviewPending() : found,
        done: {...state.done, question.id},
        right: _rightAtFirst(found) ? {...state.right, question.id} : null,
        pending: review ? {...state.pending, question.id} : null,
        rightInARow: review ? null : _inARow(found),
      ),
    );
    if (!review) _sayVerdict(found);
    await _saveProgress();
    final attempt = ExerciseAttempt(
      lessonId: lessonId,
      lessonVersion: state.lessonVersion,
      questionId: question.id,
      draft: draft,
      hinted: state.hintUsed,
    );
    final attemptId = await _lessons.saveAttempt(attempt);
    if (!review) return;
    final result = await _lessons.reviewAttempt(attempt, attemptId);
    if (isClosed) return;
    final Evaluation judged = switch (result) {
      Ok(value: true) => SequenceEvaluation(
        words: [for (final _ in found.words) true],
        correct: true,
      ),
      Ok() => SequenceEvaluation(words: found.words, correct: false),
      Err() => const ReviewLater(),
    };
    emit(
      state.copyWith(
        evaluation: () => judged,
        right: judged.correct ? {...state.right, question.id} : null,
        pending: judged is ReviewLater
            ? null
            : ({...state.pending}..remove(question.id)),
        rightInARow: _inARow(judged),
      ),
    );
    if (judged is! ReviewLater) _sayVerdict(judged);
    await _saveProgress();
  }

  /// A mistake gone over is marked on the phone alone. An order only the
  /// server can judge shows the right one, as nothing is sent here.
  void _checkAgain(Exercise question, ExerciseDraft draft) {
    final found = switch (evaluate(question, draft)) {
      SequenceEvaluation(needsReview: true, :final words) => SequenceEvaluation(
        words: words,
        correct: false,
      ),
      final found => found,
    };
    emit(state.copyWith(evaluation: () => found, rightInARow: _inARow(found)));
    _sayVerdict(found);
  }

  /// A silent question is marked as any, and its answer goes to the mistake
  /// bank: nothing of it counts in the lesson.
  Future<void> _checkSilent(SilentQuestion silent, ExerciseDraft draft) async {
    final found = evaluate(silent.question, draft);
    emit(
      state.copyWith(
        evaluation: () => found,
        silentDone: {...state.silentDone, silent.question.id},
        rightInARow: _inARow(found),
      ),
    );
    _sayVerdict(found);
    await _concepts?.answerSilent(silent, draft, hinted: state.hintUsed);
  }

  /// The server's AI judges the learner's own words. Answering something else
  /// isn't an answer, so the question stays; all else moves on, and an answer it
  /// couldn't judge now is judged later, and never counts as wrong.
  Future<void> _reviewSpoken(
    SpeakAnswerExercise question,
    ExerciseDraft draft,
  ) async {
    emit(state.copyWith(evaluation: () => evaluate(question, draft)));
    final result = await _lessons.reviewSpoken(
      ExerciseAttempt(
        lessonId: lessonId,
        lessonVersion: state.lessonVersion,
        questionId: question.id,
        draft: draft,
        hinted: state.hintUsed,
      ),
    );
    if (isClosed) return;
    final judged = switch (result) {
      Ok(:final value) => value,
      Err() => const ReviewLater(),
    };
    if (judged is SpokenOffTopic) {
      emit(state.copyWith(evaluation: () => judged));
      return;
    }
    emit(
      state.copyWith(
        evaluation: () => judged,
        done: {...state.done, question.id},
        right: judged is SpokenAnswered ? {...state.right, question.id} : null,
        uncounted: judged is ReviewQuotaOut || judged is ReviewUnavailable
            ? {...state.uncounted, question.id}
            : null,
        pending: judged is ReviewLater ? {...state.pending, question.id} : null,
        rightInARow: _inARow(judged),
      ),
    );
    if (judged is SpokenAnswered) _sayVerdict(judged);
    await _saveProgress();
  }

  /// A matching is right in the end whatever happened on the way.
  bool _rightAtFirst(Evaluation found) => switch (found) {
    PairsEvaluation(:final mistakes) => mistakes.isEmpty,
    _ => found.correct,
  };

  /// The run after [found]: one longer when right at the first try, over when
  /// wrong, and as it was when nothing was judged. A sentence not heard well
  /// enough isn't wrong (S §7.5), so it waits for the next try.
  int _inARow(Evaluation found) => switch (found) {
    ReviewPending() ||
    ReviewLater() ||
    SpokenOffTopic() ||
    ReviewQuotaOut() ||
    ReviewUnavailable() ||
    SpeechEvaluation(correct: false) => state.rightInARow,
    _ => _rightAtFirst(found) ? state.rightInARow + 1 : 0,
  };

  void _sayVerdict(Evaluation evaluation) {
    // A matching has said each pair as it was made.
    if (evaluation is PairsEvaluation) return;
    unawaited(
      _sounds.play(evaluation.correct ? AppSound.correct : AppSound.incorrect),
    );
  }

  /// Back from a shadowing question's sentences with each one's best try.
  /// It is done whatever was heard: each sentence had its tries there, and
  /// the server counts it right or not by the share of the words heard.
  Future<void> answerShadowing(ShadowingDraft draft) async {
    final question = state.question;
    if (question is! ShadowingExercise || state.done.contains(question.id)) {
      return;
    }
    final found = evaluate(question, draft);
    emit(
      state.copyWith(
        done: {...state.done, question.id},
        right: found.correct ? {...state.right, question.id} : null,
        rightInARow: _inARow(found),
      ),
    );
    await _saveProgress();
    await _lessons.saveAttempt(
      ExerciseAttempt(
        lessonId: lessonId,
        lessonVersion: state.lessonVersion,
        questionId: question.id,
        draft: draft,
        hinted: state.hintUsed,
      ),
    );
    await _showFrom(state.index + 1);
  }

  /// «أعد المحاولة» on a sentence not heard well enough, or an answer off topic.
  void retrySpeech() =>
      emit(state.copyWith(draft: () => null, evaluation: () => null));

  /// «تخطَّ»: moves on with nothing counted (S §7.5). The server is told it
  /// was skipped, as it completes a lesson by an answer to each question.
  Future<void> skipQuestion() async {
    final question = state.question;
    if (question == null) return;
    await stopAudio();
    // A silent one skipped is simply left: the bank keeps it for another day.
    if (state.atSilent) {
      emit(state.copyWith(silentDone: {...state.silentDone, question.id}));
      return _showFrom(state.index + 1);
    }
    emit(
      state.copyWith(
        done: {...state.done, question.id},
        uncounted: {...state.uncounted, question.id},
      ),
    );
    await _saveProgress();
    await _saveSkip(question);
    await _showFrom(state.index + 1);
  }

  /// «لا أستطيع التحدث الآن»: skips the speech questions of this lesson only,
  /// each told to the server as skipped.
  Future<void> skipSpeech() async {
    await stopAudio();
    final skipped = [
      for (final question in state.questions)
        if (question.isSpeech && !state.done.contains(question.id)) question,
    ];
    emit(
      state.copyWith(
        speechOff: true,
        done: {...state.done, for (final question in skipped) question.id},
        uncounted: {
          ...state.uncounted,
          for (final question in skipped) question.id,
        },
      ),
    );
    await _saveProgress();
    for (final question in skipped) {
      await _saveSkip(question);
    }
    await _showFrom(state.index + 1);
  }

  /// Only a question to say aloud is skipped to the server; any other kind
  /// has no such answer there.
  Future<void> _saveSkip(Exercise question) async {
    if (!question.isSpeech) return;
    await _lessons.saveAttempt(
      ExerciseAttempt(
        lessonId: lessonId,
        lessonVersion: state.lessonVersion,
        questionId: question.id,
        draft: const SkippedDraft(),
        hinted: state.hinted.contains(question.id),
      ),
    );
  }

  /// Sends a problem with this question, with the answer given (S §18), and
  /// says what became of it.
  Future<ReportOutcome> report(ProblemReason reason) async {
    final question = state.question;
    final draft = state.draft;
    if (question == null || draft == null) return ReportOutcome.refused;
    if (_silentById[question.id] case final silent?) {
      return await _concepts?.reportSilent(silent, reason, draft) ??
          ReportOutcome.refused;
    }
    return _lessons.saveReport(
      ExerciseReport(
        lessonId: lessonId,
        lessonVersion: state.lessonVersion,
        questionId: question.id,
        reason: reason,
        draft: draft,
      ),
    );
  }

  /// «التالي», after checking.
  Future<void> next() async {
    if (!state.checked) return;
    await stopAudio();
    if (state.reviewing) return _showMistake(state.mistake + 1);
    await _showFrom(state.index + 1);
  }

  ExerciseProgress get _progress => ExerciseProgress(
    done: state.done,
    hinted: state.hinted,
    right: state.right,
    uncounted: state.uncounted,
    pending: state.pending,
    seconds: _seconds,
  );

  /// What a spoken try of [question] is of, for the cloud's speech to text.
  SpeechTarget? speechTarget(Exercise question) =>
      _lessons.speechTarget(lessonId, questionId: question.id);

  Future<void> _saveProgress() => _lessons.saveProgress(lessonId, _progress);

  /// The big button: plays the clip, or stops it.
  Future<void> togglePlay() async {
    if (state.audio == ClipStatus.playing) {
      await stopAudio();
    } else if (state.audio != ClipStatus.loading) {
      await _play(slow: false);
    }
  }

  /// «أبطأ»: the same file, slower, from its start.
  Future<void> playSlow() async {
    if (state.audio == ClipStatus.loading) return;
    await stopAudio();
    await _play(slow: true);
  }

  /// The feedback's button: says the right sentence, or stops.
  Future<void> toggleAnswerClip() async {
    if (state.audio == ClipStatus.playing) {
      await stopAudio();
    } else if (state.audio != ClipStatus.loading) {
      await _play(slow: false, url: state.question?.answerClipUrl);
    }
  }

  Future<void> _play({required bool slow, String? url}) async {
    final question = state.question;
    final clip = url ?? question?.clipUrl;
    if (question == null || clip == null) return;
    emit(state.copyWith(audio: ClipStatus.loading, slow: slow));
    final outcome = await _clip.start(
      clip,
      speed: slow ? slowSpeed : 1,
      // A question's own clip may be a stretch of a lesson's sound.
      from: url == null ? question.clipFrom : null,
      to: url == null ? question.clipTo : null,
      onEnd: () {
        if (!isClosed) {
          emit(state.copyWith(audio: ClipStatus.idle, slow: false));
        }
      },
    );
    if (isClosed) return;
    switch (outcome) {
      case ClipCancelled():
        return;
      case ClipUnavailable():
        // Never stops the answer: the options stay open (S §7.1).
        emit(
          state.copyWith(
            audio: question.reportsClipFailure
                ? ClipStatus.failed
                : ClipStatus.idle,
            slow: false,
          ),
        );
      case ClipPlaying(:final length):
        emit(
          state.copyWith(
            audio: ClipStatus.playing,
            clipLength: length,
            playCount: state.playCount + 1,
          ),
        );
    }
  }

  /// Stops any clip, as the exit sheet does on opening.
  Future<void> stopAudio() async {
    _clip.stop();
    if (state.audio == ClipStatus.playing ||
        state.audio == ClipStatus.loading) {
      emit(state.copyWith(audio: ClipStatus.idle, slow: false));
    }
  }

  void _setOnline(bool online) {
    if (!isClosed) emit(state.copyWith(online: online));
  }

  @override
  Future<void> close() async {
    _clip.stop();
    await _connection?.cancel();
    await _verdicts?.cancel();
    return super.close();
  }
}
