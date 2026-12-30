import 'dart:async';

import 'package:englizia/core/audio/clip_playback.dart';
import 'package:englizia/core/audio/clip_player.dart';
import 'package:englizia/core/audio/device_volume.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/media/screen_awake.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/domain/entities/vocabulary.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_repository.dart';
import 'package:englizia/features/lessons/presentation/widgets/karaoke_text.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class VocabLessonState extends Equatable {
  const VocabLessonState({
    this.load = LoadStatus.loading,
    this.failure,
    this.title,
    this.words = const [],
    this.index = 0,
    this.review = false,
    this.revealed = const {},
    this.saved = const {},
    this.savedNotice = false,
    this.wordRun,
    this.exampleRun,
    this.audioFailed = false,
    this.muted = false,
    this.prefs = const VocabPrefs(),
    this.uncovered = const {},
    this.handsFree = false,
  });

  final LoadStatus load;
  final Failure? failure;
  final String? title;
  final List<VocabWord> words;

  /// The card on top.
  final int index;

  /// «كلمات هذا الدرس», after the last card.
  final bool review;

  /// Cards whose example's translation was shown.
  final Set<int> revealed;

  /// Ids of the cards in the word bank.
  final Set<String> saved;
  final bool savedNotice;

  /// The word being said, for the ring around its button.
  final SoundRun? wordRun;

  /// The example being said, for the mark that follows it.
  final SoundRun? exampleRun;
  final bool audioFailed;

  /// The phone's volume is down: the first card asks to turn it up.
  final bool muted;

  /// How the learner has the cards show.
  final VocabPrefs prefs;

  /// Cards whose meaning has been shown, when it is guessed first.
  final Set<int> uncovered;

  /// The cards go by themselves, said one after another.
  final bool handsFree;

  /// The card at [index] shows its word alone, its meaning still to guess.
  bool covered(int index) => prefs.guessFirst && !uncovered.contains(index);

  VocabWord? get word => words.isEmpty ? null : words[index];

  bool get isLast => index == words.length - 1;

  VocabLessonState copyWith({
    LoadStatus? load,
    Failure? Function()? failure,
    String? title,
    List<VocabWord>? words,
    int? index,
    bool? review,
    Set<int>? revealed,
    Set<String>? saved,
    bool? savedNotice,
    SoundRun? Function()? wordRun,
    SoundRun? Function()? exampleRun,
    bool? audioFailed,
    bool? muted,
    VocabPrefs? prefs,
    Set<int>? uncovered,
    bool? handsFree,
  }) => VocabLessonState(
    load: load ?? this.load,
    failure: failure != null ? failure() : this.failure,
    title: title ?? this.title,
    words: words ?? this.words,
    index: index ?? this.index,
    review: review ?? this.review,
    revealed: revealed ?? this.revealed,
    saved: saved ?? this.saved,
    savedNotice: savedNotice ?? this.savedNotice,
    wordRun: wordRun != null ? wordRun() : this.wordRun,
    exampleRun: exampleRun != null ? exampleRun() : this.exampleRun,
    audioFailed: audioFailed ?? this.audioFailed,
    muted: muted ?? this.muted,
    prefs: prefs ?? this.prefs,
    uncovered: uncovered ?? this.uncovered,
    handsFree: handsFree ?? this.handsFree,
  );

  @override
  List<Object?> get props => [
    load,
    failure,
    title,
    words,
    index,
    review,
    revealed,
    saved,
    savedNotice,
    wordRun,
    exampleRun,
    audioFailed,
    muted,
    prefs,
    uncovered,
    handsFree,
  ];
}

/// A vocabulary lesson's cards (requirements v3.0 §8.5, design "Vocab Lesson"):
/// one word a card, said once as it shows, with its meaning in sight from the
/// start, as this is showing and not testing. Browsing every card completes it.
class VocabLessonCubit extends Cubit<VocabLessonState> {
  VocabLessonCubit(
    this._lessons,
    ClipPlayer player,
    this._volume, {
    required ScreenAwake screen,
    required this.lessonId,
  }) : _clip = ClipPlayback(player),
       _screen = screen,
       super(const VocabLessonState());

  static const slowSpeed = .75;
  static const _noticeHold = Duration(seconds: 3);

  // ASSUMPTION(design): how long a word stays alone to be guessed, and the
  // rest between two sounds when the cards go by themselves.
  static const guessHold = Duration(seconds: 3);
  static const handsFreeRest = Duration(milliseconds: 1200);

  final LessonRepository _lessons;
  final ClipPlayback _clip;
  final DeviceVolume _volume;
  final ScreenAwake _screen;
  final String lessonId;
  int _lessonVersion = 0;
  var _runs = 0;
  bool _endSent = false;
  Timer? _notice;
  Timer? _guess;

  /// Cards that have been on top: all of them are before the review.
  final _seen = <int>{};

  /// What the cards going by themselves wait for: a sound's end, or a rest.
  Completer<void>? _wait;
  Timer? _rest;

  /// Lets the screen go off again.
  void Function()? _lit;
  StreamSubscription<bool>? _volumeChanges;

  Future<void> start() async {
    emit(state.copyWith(load: LoadStatus.loading, failure: () => null));
    final result = await _lessons.getLesson(lessonId);
    if (isClosed) return;
    switch (result) {
      case Ok(value: final lesson):
        final content = lesson.vocabulary;
        if (content == null) {
          emit(
            state.copyWith(
              load: LoadStatus.failure,
              failure: () => const UnknownFailure(),
            ),
          );
          return;
        }
        _lessonVersion = lesson.version;
        final muted = await _volume.isMuted();
        if (isClosed) return;
        _volumeChanges ??= _volume.mutedChanges.listen(_followVolume);
        emit(
          state.copyWith(
            load: LoadStatus.ready,
            title: lesson.outline.title,
            words: content.words,
            saved: _lessons.savedWords(lessonId),
            muted: muted,
            prefs: _lessons.vocabPrefs,
          ),
        );
        _appear();
      case Err(:final failure):
        emit(state.copyWith(load: LoadStatus.failure, failure: () => failure));
    }
  }

  void _followVolume(bool muted) {
    if (isClosed || muted == state.muted) return;
    emit(state.copyWith(muted: muted));
  }

  /// A card shows: its word is said once, unless the sound can't be heard, and
  /// a meaning to guess shows after a moment.
  void _appear() {
    _show();
    if (state.muted || state.audioFailed) return;
    unawaited(_sayWordOf(state.index, ring: true));
  }

  void _show() {
    _seen.add(state.index);
    _guess?.cancel();
    if (state.covered(state.index)) _guess = Timer(guessHold, uncover);
  }

  /// The next [count] cards' sounds, so a slow line doesn't hold them up
  /// (S §8.5); their pictures are the page's to get ready.
  void soundsAhead(int count) => _lessons.mediaAhead([
    for (final word in state.words.skip(state.index + 1).take(count))
      for (final url in [word.audioUrl, word.example?.audioUrl]) ?url,
  ]);

  /// «أظهر المعنى», or the moment to guess is over.
  void uncover() {
    _guess?.cancel();
    if (isClosed) return;
    emit(state.copyWith(uncovered: {...state.uncovered, state.index}));
  }

  /// The card in sight keeps its meaning: it has been read already.
  Future<void> setPrefs(VocabPrefs prefs) async {
    if (prefs.guessFirst && !state.prefs.guessFirst) uncover();
    emit(state.copyWith(prefs: prefs));
    await _lessons.setVocabPrefs(prefs);
  }

  void _stopSounds() {
    _clip.stop();
    emit(state.copyWith(wordRun: () => null, exampleRun: () => null));
  }

  /// The word itself, or its button.
  Future<void> sayWord() => _sayWordOf(state.index, ring: true);

  /// The word said slower, once.
  Future<void> sayWordSlowly() =>
      _sayWordOf(state.index, ring: true, speed: slowSpeed);

  /// A word of the review's grid.
  Future<void> sayWordAt(int index) => _sayWordOf(index, ring: false);

  double get _speed => state.prefs.slow ? slowSpeed : 1;

  Future<void> _sayWordOf(
    int index, {
    required bool ring,
    double? speed,
    void Function()? onEnd,
  }) => _say(
    state.words[index].audioUrl,
    speed: speed ?? _speed,
    onEnd: onEnd,
    show: (run) => ring ? state.copyWith(wordRun: () => run) : state,
  );

  /// The example said, its words marked as they go.
  Future<void> sayExample({void Function()? onEnd}) => _say(
    state.word?.example?.audioUrl,
    speed: _speed,
    onEnd: onEnd,
    show: (run) => state.copyWith(exampleRun: () => run),
  );

  /// Says [url], [show]ing its run while it lasts. With no sound, or one that
  /// fails, [onEnd] is called at once.
  Future<void> _say(
    String? url, {
    required double speed,
    required VocabLessonState Function(SoundRun? run) show,
    void Function()? onEnd,
  }) async {
    if (url == null) {
      onEnd?.call();
      return;
    }
    _stopSounds();
    final outcome = await _clip.start(
      url,
      speed: speed,
      onEnd: () {
        if (isClosed) return;
        emit(show(null));
        onEnd?.call();
      },
    );
    if (isClosed) return;
    switch (outcome) {
      case ClipPlaying(:final length):
        emit(show(SoundRun(++_runs, length, speed: speed)));
      case ClipUnavailable():
        emit(state.copyWith(audioFailed: true));
        onEnd?.call();
      case ClipCancelled():
        break;
    }
  }

  /// «التالي», or the card sent on by hand.
  void next() {
    stopHandsFree();
    _stopSounds();
    if (_advance()) _appear();
  }

  /// To the card after this one, or after the last to the first not seen yet;
  /// with none left, the review. Whether there was a card.
  bool _advance() {
    final unseen = Iterable<int>.generate(
      state.words.length,
    ).where((i) => !_seen.contains(i)).firstOrNull;
    final to = state.isLast ? unseen : state.index + 1;
    if (to != null) {
      emit(state.copyWith(index: to));
      return true;
    }
    _guess?.cancel();
    emit(state.copyWith(review: true));
    if (!_endSent) {
      _endSent = true;
      unawaited(_lessons.sendContentDone(lessonId, _lessonVersion));
    }
    return false;
  }

  void previous() {
    if (state.index > 0) goTo(state.index - 1);
  }

  /// A card chosen among them all.
  void goTo(int index) {
    stopHandsFree();
    _stopSounds();
    emit(state.copyWith(review: false, index: index));
    _appear();
  }

  /// «راجع البطاقات مرة أخرى».
  void again() => goTo(0);

  /// «استمع بلا يدين»: each word, a moment to think, its example, then the
  /// next card, to the last one, the screen kept on. Any touch stops it.
  Future<void> startHandsFree() async {
    if (state.handsFree || state.words.isEmpty) return;
    _stopSounds();
    emit(state.copyWith(handsFree: true, audioFailed: false));
    _lit ??= _screen.hold();
    bool going() => !isClosed && state.handsFree;
    var more = true;
    while (more) {
      _guess?.cancel();
      _seen.add(state.index);
      await _waitFor(
        (done) => unawaited(_sayWordOf(state.index, ring: true, onEnd: done)),
      );
      if (!going() || state.audioFailed) break;
      if (state.covered(state.index)) {
        await _pause(guessHold);
        if (!going()) return;
        uncover();
      }
      await _pause(handsFreeRest);
      if (!going()) return;
      if (state.word?.example?.audioUrl != null) {
        await _waitFor((done) => unawaited(sayExample(onEnd: done)));
        if (!going() || state.audioFailed) break;
        await _pause(handsFreeRest);
        if (!going()) return;
      }
      more = _advance();
    }
    if (going()) {
      _dim();
      emit(state.copyWith(handsFree: false));
    }
  }

  void _dim() {
    _lit?.call();
    _lit = null;
  }

  void stopHandsFree() {
    if (!state.handsFree) return;
    _dim();
    emit(state.copyWith(handsFree: false));
    _stopSounds();
    _letGo();
    // A meaning still to guess has its moment as before.
    if (!state.review) _show();
  }

  Future<void> _waitFor(void Function(void Function() done) start) {
    final wait = _wait = Completer<void>();
    start(() {
      if (!wait.isCompleted) wait.complete();
    });
    return wait.future;
  }

  Future<void> _pause(Duration length) =>
      _waitFor((done) => _rest = Timer(length, done));

  void _letGo() {
    _rest?.cancel();
    if (_wait case final wait? when !wait.isCompleted) wait.complete();
    _wait = null;
  }

  void reveal() =>
      emit(state.copyWith(revealed: {...state.revealed, state.index}));

  /// Back from «كلماتي»: a word taken out of the bank there has no star here.
  void wordsShown() {
    if (state.load != LoadStatus.ready) return;
    emit(state.copyWith(saved: _lessons.savedWords(lessonId)));
  }

  Future<void> toggleSaved() async {
    final word = state.word;
    if (word == null) return;
    final saving = !state.saved.contains(word.id);
    final saved = {...state.saved};
    saving ? saved.add(word.id) : saved.remove(word.id);
    _notice?.cancel();
    emit(state.copyWith(saved: saved, savedNotice: saving));
    if (saving) {
      _notice = Timer(_noticeHold, () {
        if (!isClosed) emit(state.copyWith(savedNotice: false));
      });
    }
    await _lessons.setVocabSaved(lessonId, word, saved: saving);
  }

  /// «إعادة», after the sound failed.
  Future<void> retryAudio() async {
    emit(state.copyWith(audioFailed: false));
    await sayWord();
  }

  @override
  Future<void> close() async {
    stopHandsFree();
    _notice?.cancel();
    _guess?.cancel();
    _clip.stop();
    await _volumeChanges?.cancel();
    return super.close();
  }
}
