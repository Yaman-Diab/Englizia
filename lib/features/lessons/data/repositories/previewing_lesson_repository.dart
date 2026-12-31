import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/explain_subjects.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/explanation.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';
import 'package:englizia/features/lessons/domain/entities/reader_content.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:englizia/features/lessons/domain/entities/vocabulary.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_preview_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_repository.dart';

/// The learner's lessons, but the lesson of the preview open now (N-8) opens
/// from it, on the same screens, and nothing of it is kept or sent: no
/// answers, no progress, no points, no saved word. Its end shows the run's
/// counts with no points. What the server alone judges isn't judged: a word
/// order waits as judged later, a spoken answer as the assistant away.
///
/// A screen may write as it closes, after the preview under it has closed
/// (a video sends its watching): a lesson stays the preview's until the
/// learner opens it again, or the account leaves.
final class PreviewingLessonRepository
    implements LessonRepository, ExplainSubjects {
  PreviewingLessonRepository(this._lessons, this._previews);

  final LessonRepository _lessons;
  final LessonPreviewRepository _previews;

  /// The lessons opened from a preview with this account.
  final _previewedIds = <String>{};

  bool _previewed(String? lessonId) {
    if (_previews.current case final open?) _previewedIds.add(open.lesson.id);
    return _previewedIds.contains(lessonId);
  }

  @override
  Future<Result<Lesson>> getLesson(String lessonId) async {
    if (_previews.current case final open? when open.lesson.id == lessonId) {
      _previewedIds.add(lessonId);
      return Ok(open.lesson);
    }
    _previewedIds.remove(lessonId);
    return _lessons.getLesson(lessonId);
  }

  @override
  Future<void> loadAhead(String lessonId) => _lessons.loadAhead(lessonId);

  @override
  void mediaAhead(Iterable<String> urls) => _lessons.mediaAhead(urls);

  @override
  Future<String> saveAttempt(ExerciseAttempt attempt) async =>
      _previewed(attempt.lessonId)
      ? SettingsStorageService.randomId()
      : _lessons.saveAttempt(attempt);

  @override
  Stream<AttemptVerdict> get verdicts => _lessons.verdicts;

  @override
  Future<Result<bool>> reviewAttempt(
    ExerciseAttempt attempt,
    String attemptId,
  ) async => _previewed(attempt.lessonId)
      ? const Err(UnknownFailure())
      : _lessons.reviewAttempt(attempt, attemptId);

  @override
  Future<Result<Evaluation>> reviewSpoken(ExerciseAttempt attempt) async =>
      _previewed(attempt.lessonId)
      ? const Ok(ReviewUnavailable())
      : _lessons.reviewSpoken(attempt);

  @override
  Future<Result<LessonResult>> completeLesson(LessonSummary summary) async =>
      _previewed(summary.lessonId)
      ? Ok(
          LessonResult(
            rightFirstTime: summary.rightFirstTime,
            counted: summary.counted,
            seconds: summary.seconds,
            pending: summary.pending,
          ),
        )
      : _lessons.completeLesson(summary);

  @override
  WatchState? savedWatch(String lessonId) =>
      _previewed(lessonId) ? null : _lessons.savedWatch(lessonId);

  @override
  Future<void> saveWatch(String lessonId, WatchState watch) async {
    if (!_previewed(lessonId)) await _lessons.saveWatch(lessonId, watch);
  }

  @override
  Future<void> sendWatch(
    String lessonId,
    int lessonVersion,
    WatchState watch,
  ) async {
    if (!_previewed(lessonId)) {
      await _lessons.sendWatch(lessonId, lessonVersion, watch);
    }
  }

  @override
  VideoQuality get videoQuality => _lessons.videoQuality;

  @override
  Future<String?> videoUrl(
    String lessonId,
    LessonVideo video,
    VideoQuality quality, {
    bool fresh = false,
  }) => _lessons.videoUrl(lessonId, video, quality, fresh: fresh);

  @override
  Future<void> setVideoQuality(VideoQuality quality) =>
      _lessons.setVideoQuality(quality);

  @override
  ReaderPrefs get readerPrefs => _lessons.readerPrefs;

  @override
  Future<void> setReaderPrefs(ReaderPrefs prefs) =>
      _lessons.setReaderPrefs(prefs);

  @override
  VocabPrefs get vocabPrefs => _lessons.vocabPrefs;

  @override
  Future<void> setVocabPrefs(VocabPrefs prefs) => _lessons.setVocabPrefs(prefs);

  @override
  bool get readerTipSeen => _lessons.readerTipSeen;

  @override
  Future<void> setReaderTipSeen() => _lessons.setReaderTipSeen();

  @override
  Set<String> savedWords(String lessonId) =>
      _previewed(lessonId) ? const {} : _lessons.savedWords(lessonId);

  @override
  Future<void> setWordSaved(SavedWord word, {required bool saved}) async {
    if (!_previewed(word.lessonId)) {
      await _lessons.setWordSaved(word, saved: saved);
    }
  }

  @override
  Future<void> setVocabSaved(
    String lessonId,
    VocabWord word, {
    required bool saved,
  }) async {
    if (!_previewed(lessonId)) {
      await _lessons.setVocabSaved(lessonId, word, saved: saved);
    }
  }

  @override
  Future<void> saveShadowingScore(ShadowingScore score) async {
    if (!_previewed(score.lessonId)) await _lessons.saveShadowingScore(score);
  }

  @override
  SpeechTarget? speechTarget(
    String lessonId, {
    String? questionId,
    String? itemId,
    String? lessonVersionId,
  }) => _previewed(lessonId)
      ? null
      : _lessons.speechTarget(
          lessonId,
          questionId: questionId,
          itemId: itemId,
          lessonVersionId: lessonVersionId,
        );

  @override
  Future<List<ShadowingBest>> shadowingBests([String? lessonId]) async =>
      lessonId != null && _previewed(lessonId)
      ? const []
      : _lessons.shadowingBests(lessonId);

  @override
  Future<void> sendContentDone(String lessonId, int lessonVersion) async {
    if (!_previewed(lessonId)) {
      await _lessons.sendContentDone(lessonId, lessonVersion);
    }
  }

  /// A preview offers no report; one that came anyway isn't taken.
  @override
  Future<ReportOutcome> saveReport(ExerciseReport report) async =>
      _previewed(report.lessonId)
      ? ReportOutcome.refused
      : _lessons.saveReport(report);

  @override
  int? get reportsPerDay => _lessons.reportsPerDay;

  @override
  Future<void> forgetAnswers(String? userId) => _lessons.forgetAnswers(userId);

  @override
  Future<SendOutcome> sendSaved() => _lessons.sendSaved();

  @override
  ExerciseProgress progress(String lessonId) => _previewed(lessonId)
      ? const ExerciseProgress()
      : _lessons.progress(lessonId);

  @override
  Future<void> saveProgress(String lessonId, ExerciseProgress progress) async {
    if (!_previewed(lessonId)) await _lessons.saveProgress(lessonId, progress);
  }

  @override
  Future<void> clearProgress(String lessonId) async {
    if (!_previewed(lessonId)) await _lessons.clearProgress(lessonId);
  }

  @override
  LessonOnPhone onPhone(String lessonId) =>
      _previewed(lessonId) ? const LessonOnPhone() : _lessons.onPhone(lessonId);

  @override
  void mapRead(Iterable<String> lessonIds) => _lessons.mapRead(lessonIds);

  @override
  void forgetCompletions() {
    _previewedIds.clear();
    _lessons.forgetCompletions();
  }

  /// A preview offers no «اشرح لي».
  @override
  Map<String, Object?>? explainRequestOf(ExplainRequest request) =>
      switch (_lessons) {
        final ExplainSubjects subjects when !_previewed(request.lessonId) =>
          subjects.explainRequestOf(request),
        _ => null,
      };
}
