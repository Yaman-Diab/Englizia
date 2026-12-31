import 'dart:async';
import 'dart:convert';

import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/media/kept_lesson.dart';
import 'package:englizia/core/media/media_ahead.dart';
import 'package:englizia/core/media/media_vault.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/api_status_codes.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/progress/completed_lessons.dart';
import 'package:englizia/core/progress/learner_day.dart';
import 'package:englizia/core/progress/level_features.dart';
import 'package:englizia/core/result/guard.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/content_reports.dart';
import 'package:englizia/features/lessons/data/datasources/lesson_remote_data_source.dart';
import 'package:englizia/features/lessons/data/explain_subjects.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/data/models/explanation_model.dart';
import 'package:englizia/features/lessons/data/models/grammar_model.dart';
import 'package:englizia/features/lessons/data/models/lesson_result_model.dart';
import 'package:englizia/features/lessons/data/models/reader_model.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';
import 'package:englizia/features/lessons/data/models/vocabulary_model.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/explanation.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';
import 'package:englizia/features/lessons/domain/entities/reader_content.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:englizia/features/lessons/domain/entities/vocabulary.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_repository.dart';

final class LessonRepositoryImpl implements LessonRepository, ExplainSubjects {
  LessonRepositoryImpl(
    this._remote, {
    required SettingsStorageService settings,
    MediaVault vault = const NoMediaVault(),
    MediaAhead? ahead,
    DateTime Function()? now,
    Duration patience = const Duration(milliseconds: 1500),
    Future<void> Function()? onAccountGone,
    String? Function()? userId,
    LearnerDay? day,
    CompletedLessons? completed,
    LevelFeatures? features,
    ContentReports? reports,
    bool Function()? explains,
    ShadowingMode? Function()? shadowingMode,
    Future<bool> Function()? sendTime,
    Duration dayWait = const Duration(seconds: 3),
  }) : _settings = settings,
       _vault = vault,
       _ahead = ahead,
       _now = now ?? DateTime.now,
       _patience = patience,
       _onAccountGone = onAccountGone,
       _userId = userId ?? (() => null),
       _day = day,
       _completed = completed,
       _features = features,
       _reports = reports,
       _explains = explains ?? (() => true),
       _shadowingMode = shadowingMode ?? (() => null),
       _sendTime = sendTime,
       _dayWait = dayWait;

  final LessonRemoteDataSource _remote;
  final SettingsStorageService _settings;

  /// The lessons downloaded to open with no connection (ADR 22).
  final MediaVault _vault;

  /// Where files fetched before they are needed go; null fetches none.
  final MediaAhead? _ahead;
  final DateTime Function() _now;

  /// The server no longer has the account: the session ends here.
  final Future<void> Function()? _onAccountGone;

  /// The account in use, whose answers are the ones to send.
  final String? Function() _userId;

  /// The server's last word of the learner's day and streak.
  final LearnerDay? _day;

  /// Told of the lessons each sync completed.
  final CompletedLessons? _completed;

  /// What the assistant does in each lesson's level, as its map said.
  final LevelFeatures? _features;

  /// Where «أبلغ عن مشكلة» goes; with none, it isn't offered.
  final ContentReports? _reports;

  /// Whether this account may ask for «اشرح لي», where the panel has it on.
  final bool Function() _explains;

  /// How shadowing starts at the learner's level; null when it isn't known.
  final ShadowingMode? Function() _shadowingMode;

  /// Texts answered whole in this opening, by question: what a report on one
  /// of their questions names.
  final _readAnswers = <String, ReadingDraft>{};

  /// Sends the learning time still on the phone, and says whether all of
  /// it went.
  final Future<bool> Function()? _sendTime;

  /// How long a lesson's end waits for its time to reach the server: past
  /// it the end shows its points without the day, as it does offline.
  final Duration _dayWait;

  /// The day and the streak each lesson opened on, for its end to show how
  /// far it moved them.
  final _openedOn = <String, ({ServerDay today, int? streak})>{};

  /// Lessons kept to open offline: small enough for preferences (ADR 12).
  static const _cachedLessons = 5;

  /// What the server refuses for good: resending can't help, and keeping it
  /// first in the queue would hold back the rest. For what still goes one by
  /// one, to endpoints that are proposed.
  /// ASSUMPTION(api): docs/api/lessons.md.
  static const _rejected = {400, 404, 409, 410, 422};

  /// The most answers one sync carries (docs/api/lessons.md).
  static const _syncLimit = 200;

  /// `attempts[3].clientCreatedAt`: the place of an answer the server couldn't
  /// read, in the request that carried it.
  static final _attemptPlace = RegExp(r'^attempts\[(\d+)\]');

  static const _answerKind = 'answer';
  static const _completionKind = 'completion';
  static const _watchKind = 'watch';
  static const _positionKind = 'position';
  static const _wordKind = 'word';
  static const _contentDoneKind = 'contentDone';
  static const _shadowingKind = 'shadowing';

  /// What is on its way, so it goes one at a time and in order.
  Future<void>? _sending;

  /// The lessons opened while the app runs, as each came: an answer is sent in
  /// the terms of the lesson the learner saw.
  final _opened = <String, LessonModel>{};

  final _verdicts = StreamController<AttemptVerdict>.broadcast();

  /// How many answers go at once: fewer after the server found them too many.
  var _batch = _syncLimit;

  /// The server found the request itself malformed, which sending again can't
  /// mend: the answers stay on the phone, and wait for a version that can.
  var _syncBroken = false;

  /// How long the server asked to wait, the last time a sync failed.
  Duration? _askedToWait;

  /// Each lesson's completion keeps its id through every try.
  final _completionIds = <String, String>{};

  /// Lessons ended on this phone, kept with the account's data: a unit kept
  /// from before still shows them done, their answers gone or not. Read once,
  /// then kept in step with the store.
  Set<String>? _endedHere;

  Set<String> get _ended => _endedHere ??= {..._store().ended};

  Future<void> _keepEnded() async {
    final store = _store();
    store.ended
      ..clear()
      ..addAll(_ended);
    await _keep(store);
  }

  Future<void> _markEnded(String lessonId) async {
    if (_ended.add(lessonId)) await _keepEnded();
  }

  /// Something of [lessonId] still waits to go: an answer, or its completion.
  bool _waits(String lessonId) =>
      _answers().any(
        (entry) => _mine(entry) && entry['lessonId'] == lessonId,
      ) ||
      _store().unsent.any(
        (entry) =>
            entry['kind'] == _completionKind && entry['lessonId'] == lessonId,
      );

  /// Only a lesson of the server's has a map that says where it stands; the
  /// mock's lessons are done by the phone's word alone.
  @override
  void mapRead(Iterable<String> lessonIds) {
    final settled = [
      for (final id in lessonIds)
        if (_ended.contains(id) && _fromServer(id) && !_waits(id)) id,
    ];
    if (settled.isEmpty) return;
    _ended.removeAll(settled);
    unawaited(_keepEnded());
  }

  @override
  Future<Result<Lesson>> getLesson(String lessonId) async {
    if (_day?.today case final today?) {
      _openedOn.putIfAbsent(
        lessonId,
        () => (today: today, streak: _day?.streak?.readInt('current')),
      );
    }
    final seed = await _seed();
    if (_late.remove(lessonId) case final late?
        when progress(lessonId).isEmpty) {
      await _cacheLesson(lessonId, late.json);
    }
    final cached = _cachedLesson(lessonId, seed);
    // A lesson in progress carries on with the version it started on.
    if (cached != null && !progress(lessonId).isEmpty) return Ok(cached);
    final ready = _readyAt.remove(lessonId);
    if (cached != null &&
        ready != null &&
        _now().difference(ready) < _readyFor) {
      return Ok(cached);
    }
    // On the phone, whether it was opened before or downloaded.
    final kept = cached ?? await _downloadedLesson(lessonId, seed);
    final asked = _ask(lessonId);
    final answer = kept == null
        ? await asked
        : await asked
              .then<Result<LessonModel>?>((answer) => answer)
              .timeout(_patience, onTimeout: () => null);
    switch (answer) {
      case Ok(:final value):
        final opened = await guard(() => _take(lessonId, value, seed));
        final json = _opened[lessonId]?.json;
        if (opened is Ok && json != null) _mediaOf(lessonId, json);
        return opened;
      case Err(:final failure):
        return failure is NetworkFailure && kept != null
            ? Ok(kept)
            : Err(failure);
      case null:
        unawaited(
          asked.then((answer) {
            if (answer case Ok(:final value)) _late[lessonId] = value;
          }),
        );
        return Ok(kept!);
    }
  }

  /// How long the phone's own copy of a lesson waits for the server's
  /// (NFR-15): on a slow line it opens, and what comes later is the next
  /// opening's.
  final Duration _patience;
  final _late = <String, LessonModel>{};

  /// A lesson got ready ahead opens at once for this long.
  static const _readyFor = Duration(minutes: 30);
  final _readyAt = <String, DateTime>{};

  /// The learner's own order of options, on any of their phones (FR-A5-04).
  Future<String> _seed() async => _userId() ?? await _settings.installationId();

  Future<Result<LessonModel>> _ask(String lessonId) => guard(
    () async => _withExtras(lessonId, await _remote.getLesson(lessonId)),
  );

  /// The server's lesson, open and kept on the phone.
  Future<Lesson> _take(String lessonId, LessonModel model, String seed) async {
    final lesson = _open(lessonId, model, seed);
    await _cacheLesson(lessonId, model.json);
    await _carryOn(lessonId, model);
    return lesson;
  }

  @override
  Future<void> loadAhead(String lessonId) async {
    if (!progress(lessonId).isEmpty && _cache().containsKey(lessonId)) return;
    final asked = await _ask(lessonId);
    if (asked is! Ok<LessonModel>) return;
    final seed = await _seed();
    if (await guard(() => _take(lessonId, asked.value, seed)) is! Ok) return;
    _readyAt[lessonId] = _now();
    _mediaOf(lessonId, asked.value.json);
  }

  /// The rest of a lesson's pictures and clips, unless it was downloaded.
  void _mediaOf(String lessonId, Map<String, Object?> json) {
    if (_ahead == null || _vault.hasJson(KeptLesson.nameOf(lessonId))) return;
    mediaAhead(lessonMediaUrls(json));
  }

  @override
  void mediaAhead(Iterable<String> urls) {
    final ahead = _ahead;
    if (ahead == null) return;
    unawaited(ahead.load(urls.where((url) => !_vault.has(url))));
  }

  /// A lesson of the server's doesn't carry the numbers it is marked by (how
  /// much of a video to watch, how long a word must be for a slip in it to be
  /// forgiven, the share of a sentence's words to hear), what a right answer
  /// earns, nor what the learner watched or answered on another phone: they
  /// are asked for beside it, and kept with it. Either may fail and be left
  /// out: the lesson still opens, with nothing to watch, no slip forgiven,
  /// no points on an answer, and from its start.
  Future<LessonModel> _withExtras(String lessonId, LessonModel model) async {
    if (!isServerLesson(model.json)) return model;
    final json = {
      ...model.json,
      ServerLessonExtras.shadowingMode: ?_shadowingMode()?.name,
    };
    final video = serverVideoId(json) != null;
    final asked = json.readList('questions')?.isNotEmpty ?? false;
    if (!video && !asked) return LessonModel(json);
    Future<T?> ask<T>(Future<T?> Function() call, String what) async {
      try {
        return await call();
      } on Exception catch (error) {
        AppLogger.warning('A lesson opened without $what: $error');
        return null;
      }
    }

    final (config, resume) = await (
      ask(_remote.config, 'its numbers'),
      ask(() => _remote.resume(lessonId), 'its resume'),
    ).wait;
    return LessonModel({
      ...json,
      ...lessonMarking(config, video: video),
      if (_features?.of(lessonId) case final level?) ...{
        if (!level.explain) ServerLessonExtras.aiExplain: false,
        if (!level.speakAnswer) ServerLessonExtras.aiGrading: false,
      },
      ServerLessonExtras.resume: ?resume,
    });
  }

  /// A lesson begun on another phone and left there carries on here, with
  /// no copy of its own on this phone, from its first question not answered
  /// and under that phone's run: the server gathers a run's answers by its
  /// id, so the rest complete the lesson (docs/api/lessons.md). A run of
  /// another version, or one whose every question is answered, starts over.
  Future<void> _carryOn(String lessonId, LessonModel model) async {
    final run = model.json.readMap(ServerLessonExtras.resume)?.readMap('run');
    final runId = run?.readString('runId');
    final store = _store();
    if (runId == null ||
        run?.readString('lessonVersionId') !=
            model.json.readString('versionId') ||
        store.runs.containsKey(lessonId) ||
        !store.progress(lessonId).isEmpty) {
      return;
    }
    final asked = lessonSteps(model.own);
    final answered = {
      for (final id
          in run?.readList('answeredQuestionVersionIds') ?? const <Object?>[])
        if (id is String && asked.containsKey(id)) id,
    };
    if (answered.isEmpty || answered.length == asked.length) return;
    final steps = {for (final id in answered) ...?asked[id]};
    store
      ..runs[lessonId] = runId
      ..carried.add(lessonId)
      ..bests.remove(lessonId)
      ..setProgress(lessonId, ExerciseProgress(done: steps, uncounted: steps));
    await _keep(store);
  }

  /// Reads [model], and remembers it as the lesson the learner now sees.
  Lesson _open(String lessonId, LessonModel model, String seed) {
    final lesson = model.toEntity(
      seed,
      reports: _reports?.allowed ?? false,
      explains: _explains(),
    );
    _opened[lessonId] = model;
    return lesson;
  }

  /// A downloaded lesson, until its download runs out.
  Future<Lesson?> _downloadedLesson(String lessonId, String seed) async {
    final json = KeptLesson.lessonOf(
      await _vault.readJson(KeptLesson.nameOf(lessonId)),
      _now(),
    );
    if (json == null) return null;
    try {
      return _open(lessonId, LessonModel(json), seed);
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Downloaded lesson unreadable');
      return null;
    }
  }

  /// A link is asked for again this long before it runs out, so a video
  /// started on it has time to play.
  static const _linkMargin = Duration(minutes: 15);

  /// Each video's address of the server's, until it runs out.
  final _links = <String, VideoLink>{};

  @override
  Future<String?> videoUrl(
    String lessonId,
    LessonVideo video,
    VideoQuality quality, {
    bool fresh = false,
  }) async {
    final own = KeptLesson.videoOf(video.id);
    if (_vault.has(own)) return own;
    final kept = video.sources
        .where((source) => _vault.has(source.url))
        .firstOrNull
        ?.url;
    if (kept != null) return kept;
    if (video.sources.isNotEmpty) return video.urlFor(quality);
    if (fresh) _links.remove(lessonId);
    final link = _links[lessonId];
    final until = link?.expiresAt;
    if (link != null &&
        (until == null || until.isAfter(_now().add(_linkMargin)))) {
      return _rendition(link.url, video.heightFor(quality));
    }
    try {
      final asked = _links[lessonId] = await _remote.videoLink(lessonId);
      return _rendition(asked.url, video.heightFor(quality));
    } on Exception catch (error) {
      AppLogger.warning('A video\'s address wasn\'t given: $error');
      return null;
    }
  }

  /// The address's last part, the playlist that offers every quality.
  static const _masterPlaylist = 'master.m3u8';

  /// One quality of the address asked for: its own playlist, beside the one
  /// that offers them all (docs/api/lessons.md). An address shaped another
  /// way plays as it came.
  String _rendition(String address, int? height) {
    final uri = Uri.tryParse(address);
    if (height == null || uri == null || !uri.path.endsWith(_masterPlaylist)) {
      return address;
    }
    final folder = uri.path.substring(
      0,
      uri.path.length - _masterPlaylist.length,
    );
    return uri.replace(path: '$folder$height/index.m3u8').toString();
  }

  Lesson? _cachedLesson(String lessonId, String seed) {
    final json = _cache()[lessonId];
    if (json == null) return null;
    try {
      return _open(lessonId, LessonModel(asJsonMap(json)), seed);
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Cached lesson unreadable');
      return null;
    }
  }

  Map<String, Object?> _cache() {
    final saved = _settings.lessonCache;
    if (saved == null) return {};
    try {
      return asJsonMap(jsonDecode(saved));
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Lesson cache unreadable');
      return {};
    }
  }

  /// Newest last. The oldest go first, but never one in progress, which has to
  /// carry on with its own version.
  Future<void> _cacheLesson(String lessonId, Map<String, Object?> json) async {
    final cache = _cache()
      ..remove(lessonId)
      ..[lessonId] = json;
    final inProgress = _store().lessons;
    final spare = [
      for (final id in cache.keys)
        if (id != lessonId && !inProgress.containsKey(id)) id,
    ];
    final over = cache.length - _cachedLessons;
    spare.take(over < 0 ? 0 : over).forEach(cache.remove);
    try {
      await _settings.setLessonCache(jsonEncode(cache));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Caching the lesson failed');
    }
  }

  @override
  Future<String> saveAttempt(ExerciseAttempt attempt) async {
    final id = SettingsStorageService.randomId();
    final whole = await _wholeAnswer(attempt);
    if (whole == null) return id;
    final fresh = !_store().runs.containsKey(whole.lessonId);
    final at = _now();
    final entry = await _entryOf(whole, id, at: at);
    if (entry == null) return id;
    final key = await _keyAfter(whole, entry, at);
    final unshown = fresh
        ? await _unshown(
            whole.lessonId,
            version: whole.lessonVersion,
            kids: whole.onKidsScreens,
          )
        : const <Map<String, Object?>>[];
    // Read the queue only after the last await: a send settling meanwhile
    // would otherwise be written back and go twice.
    await _keepAnswers(_answers()..addAll([entry, ?key, ...unshown]));
    unawaited(sendSaved());
    return id;
  }

  /// A matching's pairs end right, as each is corrected when made, while the
  /// server marks the first try: one with a mistake goes as that, then as the
  /// key, a moment later in the same run, which earns what a right answer
  /// after a mistake does (the backend, 2026-12-15). Null with no mistake.
  Future<Map<String, Object?>?> _keyAfter(
    ExerciseAttempt attempt,
    Map<String, Object?> first,
    DateTime at,
  ) async {
    final draft = attempt.draft;
    if (draft is! PairsDraft || draft.wrong.isEmpty) return null;
    final key = ExerciseAttempt(
      lessonId: attempt.lessonId,
      lessonVersion: attempt.lessonVersion,
      questionId: attempt.questionId,
      draft: PairsDraft(total: draft.total, matched: draft.matched),
      hinted: attempt.hinted,
    );
    final entry = await _entryOf(
      key,
      SettingsStorageService.randomId(),
      at: at.add(const Duration(milliseconds: 1)),
    );
    final sent = jsonEncode(asJsonMap(first['request'])['answer']);
    if (entry == null ||
        jsonEncode(asJsonMap(entry['request'])['answer']) == sent) {
      return null;
    }
    return {...entry, _silent: true};
  }

  /// The questions a run of a lesson of the server's has and the learner isn't
  /// shown, each sent as skipped once a run where the server takes a skip of
  /// it: it completes a lesson when every question of it is answered, and
  /// counts a skipped one neither way.
  Future<List<Map<String, Object?>>> _unshown(
    String lessonId, {
    required int version,
    required bool kids,
  }) async {
    final lesson = _opened[lessonId] ?? _keptModel(lessonId);
    if (lesson == null || !isServerLesson(lesson.json)) return const [];
    return [
      for (final id in unshownQuestions(lesson, kids: kids))
        if (await _entryOf(
              ExerciseAttempt(
                lessonId: lessonId,
                lessonVersion: version,
                questionId: id,
                draft: const SkippedDraft(),
                hinted: false,
              ),
              SettingsStorageService.randomId(),
            )
            case final entry?)
          {...entry, _silent: true},
    ];
  }

  /// Marks an answer the learner didn't give as one: the server's marking of
  /// it is neither shown nor taken, its points are.
  static const _silent = 'silent';

  /// A choice in a text waits on the phone for the text's other questions:
  /// to the server they are one question, with one answer. Null until it is
  /// whole; any other answer is whole as it is.
  Future<ExerciseAttempt?> _wholeAnswer(ExerciseAttempt attempt) async {
    final draft = attempt.draft;
    final lessonId = attempt.lessonId;
    final own = (_opened[lessonId] ?? _keptModel(lessonId))?.own;
    if (own == null || draft is! ChoiceDraft) return attempt;
    final text = _textOf(own, attempt.questionId);
    if (text == null) return attempt;
    final store = _store();
    final answer = store.addChoice(
      lessonId,
      text.key,
      stepId: attempt.questionId,
      optionId: draft.optionId,
      hinted: attempt.hinted,
      steps: text.value,
    );
    await _keep(store);
    if (answer == null) {
      _readAnswers.remove(text.key);
      return null;
    }
    _readAnswers[text.key] = answer.draft;
    for (final reason in answer.reports) {
      await _report(lessonId, own, text.key, reason, answer.draft);
    }
    return ExerciseAttempt(
      lessonId: lessonId,
      lessonVersion: attempt.lessonVersion,
      questionId: text.key,
      draft: answer.draft,
      hinted: answer.hinted,
    );
  }

  /// The text [stepId] is a question of, with its questions in their order;
  /// null for a question of its own.
  static MapEntry<String, List<String>>? _textOf(
    Map<String, Object?> own,
    String stepId,
  ) => lessonSteps(own).entries
      .where(
        (question) => question.key != stepId && question.value.contains(stepId),
      )
      .firstOrNull;

  /// [attempt] as it is kept and sent, under [id] and the lesson's run; null
  /// when the server has no such answer.
  Future<Map<String, Object?>?> _entryOf(
    ExerciseAttempt attempt,
    String id, {
    DateTime? at,
  }) async {
    final lessonId = attempt.lessonId;
    final lesson = _opened[lessonId] ?? _keptModel(lessonId);
    if (lesson == null) return null;
    final store = _store();
    if (!store.runs.containsKey(lessonId)) {
      // A run of this phone's own: nothing of another's counts in it.
      store
        ..runs[lessonId] = SettingsStorageService.randomId()
        ..carried.remove(lessonId)
        ..bests.remove(lessonId);
    }
    final request = syncAttemptToJson(
      attempt,
      lesson: lesson.own,
      attemptId: id,
      runId: store.runs[lessonId]!,
      at: at ?? _now(),
    );
    // A template the server doesn't mark is neither kept nor sent.
    if (request == null) return null;
    await _keep(store);
    return {
      'id': id,
      'lessonId': lessonId,
      'userId': ?_userId(),
      'request': request,
    };
  }

  /// Keeps an answer on the phone, to go with the others.
  Future<void> _queue(Map<String, Object?> entry) =>
      _keepAnswers(_answers()..add(entry));

  /// The answers not on the server yet, every account's, oldest first.
  List<Map<String, Object?>> _answers() {
    final saved = _settings.answerQueue;
    if (saved == null) return [];
    try {
      return [
        for (final entry in jsonDecode(saved) as List<Object?>)
          asJsonMap(entry),
      ];
    } on Object catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Kept answers unreadable');
      return [];
    }
  }

  Future<void> _keepAnswers(List<Map<String, Object?>> answers) async {
    try {
      await _settings.setAnswerQueue(jsonEncode(answers));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping the answers failed');
    }
  }

  /// One of the answers of the account in use. The server keeps an answer for
  /// the token's owner, so another's waits for its own learner (B-28). One kept
  /// before answers had an owner goes with whoever is signed in.
  bool _mine(Map<String, Object?> entry) {
    final owner = entry['userId'];
    return owner == null || owner == _userId();
  }

  @override
  Future<void> forgetAnswers(String? userId) async {
    final answers = _answers();
    final before = answers.length;
    answers.removeWhere(
      (entry) => entry['userId'] == null || entry['userId'] == userId,
    );
    if (answers.length != before) await _keepAnswers(answers);
  }

  LessonModel? _keptModel(String lessonId) => switch (_cache()[lessonId]) {
    final Map<Object?, Object?> json => LessonModel(json.cast()),
    _ => null,
  };

  @override
  Stream<AttemptVerdict> get verdicts => _verdicts.stream;

  /// The app's own lives as long as the app; one made for less ends here.
  Future<void> dispose() => _verdicts.close();

  @override
  Future<Result<bool>> reviewAttempt(
    ExerciseAttempt attempt,
    String attemptId,
  ) => guard(
    () => _remote.reviewAnswer(
      attempt.lessonId,
      attemptToJson(attempt, attemptId),
    ),
  );

  /// Its own call judges it while the learner waits. Not reached, the answer
  /// goes with the others, under the same id, and the sync has it judged.
  @override
  Future<Result<Evaluation>> reviewSpoken(ExerciseAttempt attempt) async {
    final id = SettingsStorageService.randomId();
    final entry = await _entryOf(attempt, id);
    if (entry == null) return const Ok(ReviewUnavailable());
    final judged = await guard(() async {
      final reply = await _remote.speakAnswer(
        asJsonMap(entry['request']),
        sentAt: _now(),
      );
      final result = reply.results
          .where((result) => result.attemptId == id)
          .firstOrNull;
      if (result == null) {
        throw const FormatException('Spoken answer: no result');
      }
      await _settle([entry], reply);
      return result.spoken;
    });
    if (judged is Err) await _queue(entry);
    return judged;
  }

  @override
  Future<Result<LessonResult>> completeLesson(LessonSummary summary) async {
    final lessonId = summary.lessonId;
    await _skipAllUnshown(summary);
    // Opened again, it is a new run.
    final store = _store();
    final texts = store.readings.remove(lessonId) != null;
    if (store.runs.remove(lessonId) != null || texts) await _keep(store);
    if (_fromServer(lessonId)) return _endOnServer(summary);
    final id = _completionIds[lessonId] ??= SettingsStorageService.randomId();
    final request = completionToJson(summary, id);
    Future<void> keep() async {
      if (_store().unsent.any((entry) => entry['id'] == id)) return;
      await _enqueue(_completionKind, lessonId, id, request);
    }

    await sendSaved();
    // The server must have the answers first, or its numbers would be wrong.
    if (_store().unsent.isNotEmpty || _answers().any(_mine)) {
      await keep();
      return const Err(NetworkFailure());
    }
    await _markEnded(lessonId);
    final result = await guard(() => _remote.completeLesson(lessonId, request));
    if (result is Err) {
      await keep();
    } else {
      _completionIds.remove(lessonId);
    }
    return result;
  }

  /// A lesson none of whose questions is shown ends with nothing answered: its
  /// skips go here, once.
  Future<void> _skipAllUnshown(LessonSummary summary) async {
    final lessonId = summary.lessonId;
    if (_store().runs.containsKey(lessonId) || _waits(lessonId)) return;
    final questions = (_opened[lessonId] ?? _keptModel(lessonId))?.own.readList(
      'exercises',
    );
    final unshown = await _unshown(
      lessonId,
      version: summary.lessonVersion,
      kids: summary.onKidsScreens,
    );
    if (unshown.isEmpty || unshown.length != questions?.length) return;
    await _keepAnswers(_answers()..addAll(unshown));
  }

  bool _fromServer(String lessonId) =>
      switch (_opened[lessonId] ?? _keptModel(lessonId)) {
        final model? => isServerLesson(model.json),
        null => false,
      };

  /// The server completes a lesson by its answers, with no call of its own:
  /// the end only waits for them to be there. Its counts are the phone's,
  /// which the server's markings have set right as they came; its points are
  /// the server's: each answer's of this run, and the completion's the first
  /// time (docs/api/progress.md). Today against the goal and the streak are
  /// the server's too, as its replies said them ([_moved]). A run carried
  /// on from another phone ([_carryOn]) is counted by the server's best
  /// once a reply gave it, as the phone knows only its own answers; its
  /// mark outlives the session clearing its progress, and an end asked
  /// with its answers still waiting, until an end is given.
  ///
  /// The lesson is done on the phone from here, its answers gone or not, so
  /// one finished with no connection opens the next (S §21); the map sets it
  /// right once they have gone ([mapRead]). One with no question to answer
  /// isn't the phone's to call done: the server completes by answers. Nor is
  /// what else it asks (a video watched, a text read to its end, N-42): the
  /// map says so.
  Future<Result<LessonResult>> _endOnServer(LessonSummary summary) async {
    final lessonId = summary.lessonId;
    await sendSaved();
    final asked =
        (_opened[lessonId] ?? _keptModel(lessonId))?.own.readList(
          'exercises',
        ) ??
        const <Object?>[];
    if (asked.isNotEmpty) await _markEnded(lessonId);
    if (_waits(lessonId)) return const Err(NetworkFailure());
    final store = _store();
    final xp = store.points.remove(lessonId)?.readInt('xp');
    final carried = store.carried.remove(lessonId);
    final best = store.bests.remove(lessonId);
    final missed = store.missed.remove(lessonId);
    if (xp != null || carried || best != null || missed != null) {
      await _keep(store);
    }
    final moved = await _moved(lessonId);
    return Ok(
      LessonResult(
        xp: xp,
        rightFirstTime: carried
            ? best?.readInt('right') ?? summary.rightFirstTime
            : summary.rightFirstTime,
        counted: carried
            ? best?.readInt('counted') ?? summary.counted
            : summary.counted,
        seconds: summary.seconds,
        pending: summary.pending,
        wordsSaved: savedWords(lessonId).length,
        concepts: missed ?? const [],
        goal: moved?.goal,
        streak: moved?.streak,
      ),
    );
  }

  /// Today against the goal and the streak, as [lessonId] opened on them
  /// and as they are now, from the server's replies alone: the lesson's time
  /// goes first, so the day read counts it. Null while that time still
  /// waits, or with no word of the server's: the end shows without them.
  Future<({DailyGoal goal, StreakDays streak})?> _moved(String lessonId) async {
    final sendTime = _sendTime;
    if (sendTime == null ||
        !await sendTime().timeout(_dayWait, onTimeout: () => false)) {
      return null;
    }
    final today = _day?.today;
    final now = _day?.streak?.readInt('current');
    if (today == null || now == null) return null;
    final before = _openedOn.remove(lessonId);
    return (
      goal: DailyGoal(
        // Opened on another day, it started this one from nothing.
        before: switch (before?.today) {
          null => today.minutes,
          final was when was.localDate == today.localDate => was.minutes,
          _ => 0,
        },
        now: today.minutes,
        target: today.goalMinutes,
      ),
      streak: StreakDays(before: before?.streak ?? now, now: now),
    );
  }

  Map<String, Object?> _watches() {
    final saved = _settings.videoWatch;
    if (saved == null) return {};
    try {
      return asJsonMap(jsonDecode(saved));
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Saved video watching unreadable');
      return {};
    }
  }

  @override
  WatchState? savedWatch(String lessonId) {
    final saved = _watches()[lessonId];
    return saved == null ? null : watchFromJson(asJsonMap(saved));
  }

  @override
  Future<void> saveWatch(String lessonId, WatchState watch) async {
    final watches = _watches()..[lessonId] = watchToJson(watch);
    try {
      await _settings.setVideoWatch(jsonEncode(watches));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Saving video watching failed');
    }
  }

  @override
  Future<void> sendWatch(
    String lessonId,
    int lessonVersion,
    WatchState watch,
  ) async {
    final opened = (_opened[lessonId] ?? _keptModel(lessonId))?.json;
    // The server keeps where a lesson stopped and the share of its video
    // watched, through the sync.
    if (_fromServer(lessonId) && opened != null) {
      return _enqueuePosition(
        lessonId,
        positionToJson(
          watch,
          lessonVersionId: opened.readString('versionId'),
          videoMs: serverVideoMs(opened) ?? 0,
          at: _now(),
        ),
      );
    }
    await _enqueueLatest(
      _watchKind,
      lessonId,
      watchToJson(watch, lessonVersion: lessonVersion),
    );
  }

  Future<void> _enqueuePosition(
    String lessonId,
    Map<String, Object?> position,
  ) => _enqueueLatest(_positionKind, lessonId, position);

  /// In the place of the lesson's one that still waits.
  Future<void> _enqueueLatest(
    String kind,
    String lessonId,
    Map<String, Object?> request,
  ) {
    final store = _store();
    store.unsent.removeWhere(
      (entry) => entry['kind'] == kind && entry['lessonId'] == lessonId,
    );
    return _enqueue(
      kind,
      lessonId,
      SettingsStorageService.randomId(),
      request,
      store: store,
    );
  }

  @override
  VideoQuality get videoQuality => videoQualityFromName(_settings.videoQuality);

  @override
  Future<void> setVideoQuality(VideoQuality quality) =>
      _settings.setVideoQuality(quality.name);

  @override
  ReaderPrefs get readerPrefs {
    final saved = _settings.readerPrefs;
    if (saved == null) return const ReaderPrefs();
    try {
      return readerPrefsFromJson(asJsonMap(jsonDecode(saved)));
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Reader settings unreadable');
      return const ReaderPrefs();
    }
  }

  @override
  Future<void> setReaderPrefs(ReaderPrefs prefs) =>
      _settings.setReaderPrefs(jsonEncode(readerPrefsToJson(prefs)));

  @override
  VocabPrefs get vocabPrefs => VocabPrefs(
    guessFirst: _settings.cardsGuessFirst,
    slow: _settings.cardsSlow,
  );

  @override
  Future<void> setVocabPrefs(VocabPrefs prefs) =>
      _settings.setCardPrefs(guessFirst: prefs.guessFirst, slow: prefs.slow);

  @override
  bool get readerTipSeen => _settings.readerTipSeen;

  @override
  Future<void> setReaderTipSeen() => _settings.setReaderTipSeen();

  Map<String, Object?> _savedWords() {
    final saved = _settings.savedWords;
    if (saved == null) return {};
    try {
      return asJsonMap(jsonDecode(saved));
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Saved words unreadable');
      return {};
    }
  }

  /// A lesson of the server's has its stars from the word bank, which holds
  /// them for every phone: what the bank last held of the lesson, then what
  /// the learner did since that hasn't reached the server.
  @override
  Set<String> savedWords(String lessonId) {
    final server = _fromServer(lessonId);
    final ids = {
      for (final id in switch ((server
          ? _bankSources()
          : _savedWords())[lessonId]) {
        final List<Object?> ids => ids,
        _ => const <Object?>[],
      })
        if (id is String) id,
    };
    if (!server) return ids;
    for (final entry in _store().unsent) {
      if (entry['kind'] != _wordKind || entry['lessonId'] != lessonId) continue;
      final request = asJsonMap(entry['request']);
      final item = request.readString('itemId');
      if (item == null) continue;
      (request.readBool('saved') ?? false) ? ids.add(item) : ids.remove(item);
    }
    return ids;
  }

  /// Each lesson's items in the bank, as the word bank last kept them.
  Map<String, Object?> _bankSources() {
    final kept = _settings.wordBankSources;
    if (kept == null) return {};
    try {
      return asJsonMap(jsonDecode(kept));
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'The words\' sources unreadable');
      return {};
    }
  }

  @override
  Future<void> setWordSaved(SavedWord word, {required bool saved}) =>
      _fromServer(word.lessonId)
      ? _star(word.lessonId, word.span.id, saved: saved)
      : _keepWord(
          word.lessonId,
          word.span.id,
          savedWordToJson(word, saved: saved),
          saved: saved,
        );

  /// A star on a lesson of the server's (`{itemId, saved}`, docs/api/
  /// practice.md): the server copies the word from the lesson itself. Either
  /// is harmless to repeat, so only the last one wanted for an item waits.
  Future<void> _star(
    String lessonId,
    String itemId, {
    required bool saved,
  }) async {
    final store = _store();
    store.unsent.removeWhere(
      (entry) =>
          entry['kind'] == _wordKind &&
          entry['lessonId'] == lessonId &&
          asJsonMap(entry['request']).readString('itemId') == itemId,
    );
    await _enqueue(_wordKind, lessonId, SettingsStorageService.randomId(), {
      'itemId': itemId,
      'saved': saved,
    }, store: store);
  }

  /// The server took a star: the lesson's items in the bank say so, until
  /// the bank is read again.
  Future<void> _keepStar(String lessonId, Map<String, Object?> request) async {
    final item = request.readString('itemId');
    if (item == null) return;
    final sources = _bankSources();
    final items = {
      for (final id in switch (sources[lessonId]) {
        final List<Object?> ids => ids,
        _ => const <Object?>[],
      })
        if (id is String) id,
    };
    (request.readBool('saved') ?? false) ? items.add(item) : items.remove(item);
    sources[lessonId] = items.toList();
    try {
      await _settings.setWordBankSources(jsonEncode(sources));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping a star failed');
    }
  }

  @override
  Future<void> setVocabSaved(
    String lessonId,
    VocabWord word, {
    required bool saved,
  }) => _fromServer(lessonId)
      ? _star(lessonId, word.id, saved: saved)
      : _keepWord(
          lessonId,
          word.id,
          vocabWordToJson(word, saved: saved),
          saved: saved,
        );

  Future<void> _keepWord(
    String lessonId,
    String id,
    Map<String, Object?> request, {
    required bool saved,
  }) async {
    final ids = savedWords(lessonId);
    saved ? ids.add(id) : ids.remove(id);
    final all = _savedWords()..[lessonId] = ids.toList();
    try {
      await _settings.setSavedWords(jsonEncode(all));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Saving a word failed');
    }
    await _enqueue(
      _wordKind,
      lessonId,
      SettingsStorageService.randomId(),
      request,
    );
  }

  @override
  SpeechTarget? speechTarget(
    String lessonId, {
    String? questionId,
    String? itemId,
    String? lessonVersionId,
  }) {
    final model = _opened[lessonId] ?? _keptModel(lessonId);
    if (lessonVersionId == null && !_fromServer(lessonId)) return null;
    final version = lessonVersionId ?? model?.json.readString('versionId');
    if (version == null) return null;
    final kids =
        model?.json['kids'] != null ||
        (model?.json.readBool('kidsMode') ?? false);
    return switch ((questionId, itemId)) {
      (final question?, _) => SpeechTarget.question(
        lessonVersionId: version,
        questionVersionId: question,
        kids: kids,
      ),
      (null, final item?) => SpeechTarget.sentence(
        lessonVersionId: version,
        itemId: item,
        kids: kids,
      ),
      _ => null,
    };
  }

  /// A lesson of the server's sends the try as a practice (docs/api/
  /// lessons.md): the places of the sentence's words it caught, under an id
  /// that makes sending it again harmless. One that names no words has
  /// nothing the server takes.
  @override
  Future<void> saveShadowingScore(ShadowingScore score) async {
    final id = SettingsStorageService.randomId();
    if (score.lessonVersionId == null && !_fromServer(score.lessonId)) {
      return _enqueue(
        _shadowingKind,
        score.lessonId,
        id,
        shadowingScoreToJson(score),
      );
    }
    final lesson = _opened[score.lessonId] ?? _keptModel(score.lessonId);
    final version =
        score.lessonVersionId ?? lesson?.json.readString('versionId');
    if (version == null || score.words.isEmpty) return;
    await _enqueue(_shadowingKind, score.lessonId, id, {
      'practiceId': id,
      'lessonVersionId': version,
      'itemId': score.sentenceId,
      'heard': [
        for (final (i, heard) in score.words.indexed)
          if (heard) i,
      ],
      'practicedAt': syncTime(_now()),
    });
  }

  @override
  Future<List<ShadowingBest>> shadowingBests([String? lessonId]) async {
    try {
      return [
        for (final row in await _remote.shadowingBests(lessonId))
          if (row.readString('sentenceId') case final sentence?)
            ShadowingBest(
              lessonId: row.readString('lessonId') ?? lessonId ?? '',
              sentenceId: sentence,
              wordCount: row.readInt('wordCount') ?? 0,
              best: row.readInt('bestHeard') ?? 0,
              last: row.readInt('lastHeard') ?? 0,
            ),
      ];
    } on Exception catch (error) {
      AppLogger.warning('A lesson\'s shadowing wasn\'t given: $error');
      return const [];
    }
  }

  /// A lesson of the server's sends it as a position; telling it again is
  /// harmless, the earliest counts (N-42).
  @override
  Future<void> sendContentDone(String lessonId, int lessonVersion) async {
    if (_fromServer(lessonId)) {
      final version = (_opened[lessonId] ?? _keptModel(lessonId))?.json
          .readString('versionId');
      if (version == null) return;
      return _enqueuePosition(
        lessonId,
        contentDoneToJson(lessonVersionId: version, at: _now()),
      );
    }
    await _enqueue(
      _contentDoneKind,
      lessonId,
      SettingsStorageService.randomId(),
      {'lessonVersion': lessonVersion},
    );
  }

  @override
  int? get reportsPerDay => _reports?.perDay;

  @override
  Future<ReportOutcome> saveReport(ExerciseReport report) async {
    final lessonId = report.lessonId;
    final own = (_opened[lessonId] ?? _keptModel(lessonId))?.own;
    if (own == null) return ReportOutcome.refused;
    final text = _textOf(own, report.questionId);
    if (text == null) {
      return _report(
        lessonId,
        own,
        report.questionId,
        report.reason,
        report.draft,
      );
    }
    // Its answer is the whole text's, which may still lack a question.
    if (_readAnswers[text.key] case final whole?) {
      return _report(lessonId, own, text.key, report.reason, whole);
    }
    final store = _store()..addReport(lessonId, text.key, report.reason);
    await _keep(store);
    return ReportOutcome.waiting;
  }

  /// [draft] to a question of the lesson [own], in the server's terms.
  static Map<String, Object?>? _answerIn(
    Map<String, Object?> own,
    String questionId,
    ExerciseDraft draft,
  ) {
    final question = [
      for (final question in own.readList('exercises') ?? const <Object?>[])
        if (question is Map && question['id'] == questionId) question,
    ].firstOrNull;
    return question == null ? null : serverAnswerOf(question.cast(), draft);
  }

  @override
  Map<String, Object?>? explainRequestOf(ExplainRequest request) {
    final lessonId = request.lessonId;
    if (lessonId == null) return null;
    final own = (_opened[lessonId] ?? _keptModel(lessonId))?.own;
    if (own == null) return null;
    // A text is explained whole, by the choices of all its questions.
    final (questionId, draft) = switch (_textOf(own, request.questionId)) {
      final text? => (text.key, _readAnswers[text.key]),
      null => (request.questionId, request.draft),
    };
    if (draft == null) return null;
    final answer = _answerIn(own, questionId, draft);
    if (answer == null) return null;
    return explainRequestToJson(
      questionId: questionId,
      answer: answer,
      lessonVersionId: own.readString('versionId'),
    );
  }

  Future<ReportOutcome> _report(
    String lessonId,
    Map<String, Object?> own,
    String questionId,
    ProblemReason reason,
    ExerciseDraft draft,
  ) async {
    final answer = _answerIn(own, questionId, draft);
    final reports = _reports;
    if (answer == null || reports == null) {
      AppLogger.warning('A report with no answer the server takes');
      return ReportOutcome.refused;
    }
    return reports.add(
      questionId: questionId,
      reason: reason,
      answer: answer,
      lessonVersionId: own.readString('versionId'),
    );
  }

  Future<void> _enqueue(
    String kind,
    String lessonId,
    String id,
    Map<String, Object?> request, {
    LessonStoreModel? store,
  }) async {
    store ??= _store();
    store.unsent.add({
      'id': id,
      'kind': kind,
      'lessonId': lessonId,
      'request': request,
    });
    await _keep(store);
    unawaited(sendSaved());
  }

  @override
  Future<SendOutcome> sendSaved() async {
    _askedToWait = null;
    // A failure only leaves them for the next time.
    final result = await guard(
      () => _sending ??= _sendAll().whenComplete(() => _sending = null),
    );
    return switch (result) {
      Ok() => const SendOutcome.sent(),
      Err(failure: RateLimitFailure(:final retryAfter)) => SendOutcome.waiting(
        retryAfter: retryAfter ?? _askedToWait,
      ),
      Err() => SendOutcome.waiting(retryAfter: _askedToWait),
    };
  }

  /// The answers first, together, as the rest may count on them; then what
  /// still goes one by one.
  Future<void> _sendAll() async {
    await _sendAnswers();
    while (true) {
      final first = _store().unsent.firstOrNull;
      if (first == null) return;
      final lessonId = first['lessonId']! as String;
      final request = asJsonMap(first['request']);
      var refused = false;
      try {
        await switch (first['kind']) {
          _completionKind => _remote.completeLesson(lessonId, request),
          _watchKind => _remote.sendWatch(lessonId, request),
          _positionKind => _sendPosition(request),
          _wordKind => _remote.sendWord(lessonId, request),
          _contentDoneKind => _remote.sendContentDone(lessonId, request),
          // A lesson of the server's sends it as a practice.
          _shadowingKind when request.containsKey('practiceId') =>
            _remote.sendPractice(request, sentAt: _now()),
          _shadowingKind => _remote.sendShadowing(lessonId, request),
          // A kind this version doesn't know has nowhere to go.
          _ => Future<void>.value(),
        };
      } on ApiException catch (error, stackTrace) {
        if (!_rejected.contains(error.statusCode)) rethrow;
        refused = true;
        AppLogger.error(
          error,
          stackTrace,
          'Something sent refused, and dropped',
        );
      }
      if (!refused && first['kind'] == _wordKind) {
        await _keepStar(lessonId, request);
      }
      final store = _store();
      store.unsent.removeWhere((entry) => entry['id'] == first['id']);
      await _keep(store);
    }
  }

  /// A place can be what completes its lesson, its answers there before it:
  /// what the reply says of that is taken as an answer's reply is.
  Future<void> _sendPosition(Map<String, Object?> request) async =>
      _settle(const [], await _remote.sendPosition(request, sentAt: _now()));

  /// `POST /app/sync`: the oldest answers first, a batch at a time, until none
  /// is left. Each answer leaves the phone once the server has said what it
  /// did with it; a request that fails whole leaves them all for the next try.
  /// Each request asks too for the spoken answers the assistant judged since,
  /// and with none to send, one goes to ask only that.
  Future<void> _sendAnswers() async {
    var asked = false;
    while (!_syncBroken) {
      final batch = await _nextBatch();
      final waiting = _store();
      if (batch.isEmpty && (asked || waiting.awaiting.isEmpty)) return;
      final SyncReplyModel reply;
      try {
        reply = await _remote.sync(
          [for (final entry in batch) asJsonMap(entry['request'])],
          sentAt: _now(),
          judgedSince: waiting.awaiting.isEmpty ? null : waiting.syncedAt,
        );
        asked = true;
      } on ApiException catch (error, stackTrace) {
        _askedToWait = error.retryAfter;
        // The account was deleted while its token still works: the session
        // ends, and what the phone kept for the account goes with it.
        if (error.statusCode == ApiStatusCodes.notFound &&
            error.code == ApiErrorCodes.userNotFound) {
          AppLogger.warning('Sync: the account is gone');
          await forgetAnswers(_userId());
          await _onAccountGone?.call();
          return;
        }
        if (await _refused(error, stackTrace, batch)) continue;
        if (_syncBroken) return;
        rethrow;
      }
      final settled = await _settle(batch, reply, asked: true);
      if (settled == 0 && batch.isNotEmpty) {
        throw const FormatException('Sync: no result for the answers sent');
      }
    }
  }

  /// What to send now: the account's own answers. An answer kept where the
  /// account's data was, before answers had a place of their own, moves to
  /// it; one kept by a version before the sync existed has no place, and goes.
  Future<List<Map<String, Object?>>> _nextBatch() async {
    final store = _store();
    final legacy = [
      for (final entry in store.unsent)
        if (entry['kind'] == _answerKind) entry,
    ];
    if (legacy.isNotEmpty) {
      store.unsent.removeWhere((entry) => entry['kind'] == _answerKind);
      await _keepAnswers([
        ..._answers(),
        for (final entry in legacy)
          if (asJsonMap(entry['request'])['clientAttemptId'] is String)
            {
              'id': entry['id'],
              'lessonId': entry['lessonId'],
              'userId': ?_userId(),
              'request': entry['request'],
            },
      ]);
      await _keep(store);
    }
    return _answers().where(_mine).take(_batch).toList();
  }

  /// A sync refused whole: true when it is worth sending again now.
  Future<bool> _refused(
    ApiException error,
    StackTrace stackTrace,
    List<Map<String, Object?>> batch,
  ) async {
    if (error.code == ApiErrorCodes.syncBatchTooLarge && batch.length > 1) {
      _batch = (batch.length / 2).ceil();
      return true;
    }
    if (error.statusCode != ApiStatusCodes.badRequest) return false;
    // The server names what it can't read by its place in this request: those
    // go, and the rest is sent again. Anything else it names is the request
    // itself, a bug that sending again only repeats.
    final places = <int>{};
    for (final field in error.fields) {
      final place = _attemptPlace.firstMatch(field)?.group(1);
      if (place == null) {
        places.clear();
        break;
      }
      places.add(int.parse(place));
    }
    AppLogger.error(
      error,
      stackTrace,
      'Sync refused (trace ${error.traceId}): ${error.fields.join(', ')}',
    );
    final gone = {
      for (final place in places)
        if (place < batch.length) batch[place]['id'],
    };
    if (gone.isEmpty) {
      _syncBroken = true;
      return false;
    }
    await _keepAnswers(
      _answers()..removeWhere((entry) => gone.contains(entry['id'])),
    );
    return true;
  }

  /// Takes out of the queue every answer the server has decided on, whatever
  /// it decided, and returns how many. Its marking replaces the phone's where
  /// the two differ. [asked] when the request asked also for what the
  /// assistant judged since the last: only then, or with none waiting, does
  /// this reply's time become the one to ask from.
  Future<int> _settle(
    List<Map<String, Object?>> batch,
    SyncReplyModel reply, {
    bool asked = false,
  }) async {
    final byId = {for (final result in reply.results) result.attemptId: result};
    final store = _store();
    if (asked || store.awaiting.isEmpty) {
      store.syncedAt = reply.serverTime ?? store.syncedAt;
    }
    final settled = <Object?>{};
    final verdicts = <AttemptVerdict>[];
    for (final entry in batch) {
      final request = asJsonMap(entry['request']);
      final result = byId[request['clientAttemptId']];
      if (result == null) continue;
      settled.add(entry['id']);
      final lessonId = entry['lessonId']! as String;
      final questionId = request.readString('questionVersionId') ?? '';
      if (result.awaits) {
        store.awaiting[result.attemptId] = {
          'lessonId': lessonId,
          'questionId': questionId,
        };
        continue;
      }
      switch (result.status) {
        case SyncStatus.accepted || SyncStatus.duplicate:
          // The answer's points, for its run's end.
          if (result.xp case final xp? when xp > 0) {
            store.addPoints(lessonId, request.readString('runId'), xp);
          }
          if (entry[_silent] == true) continue;
          if (_verdictOf(result, lessonId, questionId) case final verdict?) {
            verdicts.add(verdict);
            _mark(store, verdict);
          }
        case SyncStatus.rejected:
          AppLogger.warning('Sync: an answer refused, ${result.errorCode}');
        case SyncStatus.pendingAi || SyncStatus.unknown:
          AppLogger.warning('Sync: unknown status ${result.statusName}');
      }
    }
    for (final result in reply.graded) {
      if (result.awaits) continue;
      final place = store.awaiting.remove(result.attemptId);
      if ((place?.readString('lessonId'), place?.readString('questionId'))
          case (final lessonId?, final questionId?)) {
        if (_verdictOf(result, lessonId, questionId) case final verdict?) {
          verdicts.add(verdict);
          _mark(store, verdict);
        }
      }
    }
    // A lesson's completion, the first time: its points join its run's.
    for (final MapEntry(key: lessonId, value: xp) in reply.lessonXp.entries) {
      store.addPoints(lessonId, null, xp);
    }
    for (final MapEntry(key: lessonId, value: best)
        in reply.lessonBest.entries) {
      if (store.carried.contains(lessonId)) {
        store.bests[lessonId] = {'right': best.right, 'counted': best.counted};
      }
    }
    store.missed.addAll(reply.missed);
    await _keep(store);
    await _keepAnswers(
      _answers()..removeWhere((entry) => settled.contains(entry['id'])),
    );
    if (!_verdicts.isClosed) verdicts.forEach(_verdicts.add);
    _completed?.add(reply.completed);
    return settled.length;
  }

  /// What the server says of an answer; null when it marked none. An answer
  /// the assistant won't judge has its word too: it counts neither way.
  AttemptVerdict? _verdictOf(
    SyncResultModel result,
    String lessonId,
    String questionId,
  ) {
    final byAssistant = result.review != null;
    if (result.correct == null && !byAssistant) return null;
    return AttemptVerdict(
      lessonId: lessonId,
      questionId: questionId,
      correct: result.correct ?? false,
      counted: result.correct != null,
      byAssistant: byAssistant,
    );
  }

  /// The lesson's progress on the phone takes the server's marking.
  void _mark(LessonStoreModel store, AttemptVerdict verdict) {
    final before = store.progress(verdict.lessonId);
    final after = before.marked(verdict);
    if (after == before) return;
    if (!verdict.byAssistant) {
      AppLogger.warning('Sync: the server marked an answer the other way');
    }
    store.setProgress(verdict.lessonId, after);
  }

  @override
  ExerciseProgress progress(String lessonId) => _store().progress(lessonId);

  @override
  Future<void> saveProgress(String lessonId, ExerciseProgress progress) async {
    final store = _store()..setProgress(lessonId, progress);
    await _keep(store);
  }

  @override
  LessonOnPhone onPhone(String lessonId) {
    final store = _store();
    final waiting = store.unsent.any(
      (entry) =>
          entry['kind'] == _completionKind && entry['lessonId'] == lessonId,
    );
    final cached = _cache()[lessonId];
    final done = progress(lessonId).done.length;
    LessonResume? resume;
    if (cached != null && done > 0) {
      final total = lessonSteps(
        LessonModel(asJsonMap(cached)).own,
      ).values.expand((steps) => steps).length;
      if (total > done) {
        resume = LessonResume(question: done + 1, share: done / total);
      }
    }
    return LessonOnPhone(
      kept: cached != null || _vault.hasJson(KeptLesson.nameOf(lessonId)),
      done: waiting || _ended.contains(lessonId),
      resume: resume,
    );
  }

  @override
  void forgetCompletions() {
    _endedHere = {};
    unawaited(_keepEnded());
  }

  @override
  Future<void> clearProgress(String lessonId) async {
    final store = _store();
    store.lessons.remove(lessonId);
    store.runs.remove(lessonId);
    store.readings.remove(lessonId);
    await _keep(store);
  }

  LessonStoreModel _store() {
    final saved = _settings.lessonProgress;
    if (saved == null) return LessonStoreModel();
    try {
      return LessonStoreModel.fromJson(asJsonMap(jsonDecode(saved)));
    } on Object catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Saved lesson progress unreadable');
      return LessonStoreModel();
    }
  }

  /// Not kept costs only that: the session goes on.
  Future<void> _keep(LessonStoreModel store) async {
    try {
      await _settings.setLessonProgress(jsonEncode(store.toJson()));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Saving lesson progress failed');
    }
  }
}
