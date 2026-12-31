import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';
import 'package:englizia/features/lessons/domain/entities/reader_content.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:englizia/features/lessons/domain/entities/vocabulary.dart';

/// How sending what the phone kept ended.
final class SendOutcome {
  /// Nothing is left that another try would send.
  const SendOutcome.sent() : waiting = false, retryAfter = null;

  /// Something stays on the phone for another try.
  const SendOutcome.waiting({this.retryAfter}) : waiting = true;

  final bool waiting;

  /// How long the server asked to wait, when it did.
  final Duration? retryAfter;
}

abstract interface class LessonRepository {
  /// The lesson with its exercises and keys.
  Future<Result<Lesson>> getLesson(String lessonId);

  /// Gets a lesson ready before it is opened: its text, then its pictures
  /// and clips, not its video. Never fails.
  Future<void> loadAhead(String lessonId);

  /// Fetches pictures and clips that come next in an open lesson. Never fails.
  void mediaAhead(Iterable<String> urls);

  /// Keeps the answer on the phone and sends it when it can, under a stable
  /// attempt id, so the server ignores a repeat. Never fails. Returns that id.
  /// An answer to a template the server doesn't mark yet isn't kept.
  Future<String> saveAttempt(ExerciseAttempt attempt);

  /// The server's marking of each answer it took, as it comes.
  Stream<AttemptVerdict> get verdicts;

  /// Asks the server to judge what the phone can't: true when it is right.
  Future<Result<bool>> reviewAttempt(ExerciseAttempt attempt, String attemptId);

  /// Asks the server's AI to judge the learner's own words: [SpokenAnswered],
  /// [SpokenOffTopic], [ReviewQuotaOut] or [ReviewUnavailable], or
  /// [ReviewLater] when the server has it and will judge it later. When the
  /// server can't be reached the answer stays on the phone to go with the
  /// others, and the failure says so. Judged later, it comes in [verdicts].
  Future<Result<Evaluation>> reviewSpoken(ExerciseAttempt attempt);

  /// Tells the server the lesson is done, once it has the answers, and returns
  /// its official numbers. When it can't be reached the completion stays on the
  /// phone with the answers, and the failure says so.
  Future<Result<LessonResult>> completeLesson(LessonSummary summary);

  /// How far this phone watched the lesson's video.
  WatchState? savedWatch(String lessonId);

  Future<void> saveWatch(String lessonId, WatchState watch);

  /// Tells the server when it can. Only the latest counts, so it replaces any
  /// earlier one still waiting.
  Future<void> sendWatch(String lessonId, int lessonVersion, WatchState watch);

  VideoQuality get videoQuality;

  /// The address to play [video] from: a source downloaded to this phone
  /// before any other, else the one for [quality]. A video that names no
  /// source has its address asked of the server, for a while, and plays
  /// [quality] from it where the video has it; null when it can't be had.
  /// [fresh] asks for that address anew: the one kept stopped playing.
  Future<String?> videoUrl(
    String lessonId,
    LessonVideo video,
    VideoQuality quality, {
    bool fresh = false,
  });

  Future<void> setVideoQuality(VideoQuality quality);

  ReaderPrefs get readerPrefs;

  Future<void> setReaderPrefs(ReaderPrefs prefs);

  VocabPrefs get vocabPrefs;

  Future<void> setVocabPrefs(VocabPrefs prefs);

  bool get readerTipSeen;

  Future<void> setReaderTipSeen();

  /// Ids of the spans and cards saved from this lesson.
  Set<String> savedWords(String lessonId);

  /// Keeps it on the phone and tells the server when it can.
  Future<void> setWordSaved(SavedWord word, {required bool saved});

  /// A vocabulary card's star, kept and sent like a span's.
  Future<void> setVocabSaved(
    String lessonId,
    VocabWord word, {
    required bool saved,
  });

  /// A sentence's best shadowing, kept and sent like an answer.
  Future<void> saveShadowingScore(ShadowingScore score);

  /// What a spoken try of a lesson of the server's is of, for the cloud's
  /// speech to text: its question ([questionId]) or a shadowing sentence
  /// ([itemId], of [lessonVersionId] when the sentence was saved from
  /// another). Null for the mock's lessons and a preview's.
  SpeechTarget? speechTarget(
    String lessonId, {
    String? questionId,
    String? itemId,
    String? lessonVersionId,
  });

  /// What the server keeps of the lesson's sentences, from any phone, or with
  /// no lesson, of every one's. Never fails: with none to be had, it is none.
  Future<List<ShadowingBest>> shadowingBests([String? lessonId]);

  /// The lesson's content was finished. Kept and sent like an answer.
  Future<void> sendContentDone(String lessonId, int lessonVersion);

  /// Keeps the report on the phone and sends it when it can, and says what
  /// became of it as it was sent. Never fails.
  Future<ReportOutcome> saveReport(ExerciseReport report);

  /// How many reports a day the server takes; null when it isn't known.
  int? get reportsPerDay;

  /// Forgets the answers kept for [userId]'s account, which the server no
  /// longer has: a guest who signed out, or an account deleted.
  Future<void> forgetAnswers(String? userId);

  /// Sends what the phone kept, as when the connection is back. Never fails:
  /// what couldn't go waits, and the outcome says so.
  Future<SendOutcome> sendSaved();

  ExerciseProgress progress(String lessonId);

  Future<void> saveProgress(String lessonId, ExerciseProgress progress);

  /// The lesson's exercises are done: it starts over if opened again.
  Future<void> clearProgress(String lessonId);

  /// Whether it opens offline, was completed here, and where it left off.
  LessonOnPhone onPhone(String lessonId);

  /// A map just read from the server covers [lessonIds]: for each whose
  /// answers have all gone, the phone's own "done" gives way to the map's
  /// word, done or not.
  void mapRead(Iterable<String> lessonIds);

  /// Forgets the lessons ended on this phone: another account follows, or a
  /// dev scenario starts home afresh.
  void forgetCompletions();
}
