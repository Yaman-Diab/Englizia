import 'dart:async';

import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/clip_playback.dart';
import 'package:englizia/core/audio/clip_player.dart';
import 'package:englizia/core/audio/sound_player.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/practice/domain/entities/word_bank.dart';
import 'package:englizia/features/practice/domain/repositories/practice_repository.dart';
import 'package:englizia/features/practice/domain/services/review_schedule.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The line an answer leaves for a moment: «تراها بعد 7 أيام» or «تراها غدًا».
final class ReviewFlash extends Equatable {
  const ReviewFlash({required this.known, required this.days});

  final bool known;
  final int days;

  @override
  List<Object?> get props => [known, days];
}

final class ReviewState extends Equatable {
  const ReviewState({
    this.load = LoadStatus.ready,
    this.failure,
    this.words = const [],
    this.index = 0,
    this.flipped = false,
    this.flash,
    this.answers = const [],
    this.free = false,
  });

  /// Loading while the bank is asked for; a failure when there is none to
  /// review from.
  final LoadStatus load;
  final Failure? failure;
  final List<BankWord> words;

  /// «راجع على أي حال»: none of the cards is due, so it is practice alone and
  /// each keeps its box and its day.
  final bool free;
  final int index;
  final bool flipped;
  final ReviewFlash? flash;

  /// «عرفتها» or not, for each card answered.
  final List<bool> answers;

  BankWord? get word => index < words.length ? words[index] : null;

  bool get done => words.isNotEmpty && index >= words.length;

  int get known => answers.where((answer) => answer).length;

  ReviewState copyWith({
    LoadStatus? load,
    Failure? Function()? failure,
    List<BankWord>? words,
    int? index,
    bool? flipped,
    ReviewFlash? Function()? flash,
    List<bool>? answers,
  }) => ReviewState(
    load: load ?? this.load,
    failure: failure != null ? failure() : this.failure,
    words: words ?? this.words,
    index: index ?? this.index,
    flipped: flipped ?? this.flipped,
    flash: flash != null ? flash() : this.flash,
    answers: answers ?? this.answers,
    free: free,
  );

  @override
  List<Object?> get props => [
    load,
    failure,
    words,
    index,
    flipped,
    flash,
    answers,
    free,
  ];
}

/// A review (requirements v3.0 §10.3, design "Practice"): each card turned, then
/// known or not, with no right or wrong colours. It runs without a connection;
/// each answer is kept at once.
class ReviewCubit extends Cubit<ReviewState> {
  ReviewCubit(
    this._practice,
    ClipPlayer player, {
    DateTime Function()? now,
    SoundPlayer sounds = const SilentSoundPlayer(),
  }) : _clip = ClipPlayback(player),
       _now = now ?? DateTime.now,
       _sounds = sounds,
       super(const ReviewState());

  final PracticeRepository _practice;
  final ClipPlayback _clip;
  final DateTime Function() _now;
  final SoundPlayer _sounds;

  /// How long a review opened from outside «تدرّب» waits for the server's
  /// bank before it starts from the one kept on the phone.
  static const bankWait = Duration(seconds: 2);

  /// Builds the session. From «تدرّب» the bank kept on the phone was just
  /// read, so it starts at once. [refresh] is for a way in that didn't read
  /// it (home's «راجع»): the bank is asked for first, and the kept one
  /// serves when the server is slow or out of reach. With no bank kept, it
  /// is always asked for. [kids] reviews a child's words alone.
  Future<void> start({bool refresh = false, bool kids = false}) async {
    final kept = _practice.keptBank(kids: kids);
    if (kept != null && !refresh) return _begin(kept);
    emit(const ReviewState(load: LoadStatus.loading));
    final asked = _practice.getBank(kids: kids);
    final answer = kept == null
        ? await asked
        : await asked.timeout(bankWait, onTimeout: () => Ok(kept));
    if (isClosed) return;
    switch (answer) {
      case Ok(:final value):
        _begin(value);
      case Err(:final failure):
        if (kept != null) return _begin(kept);
        emit(ReviewState(load: LoadStatus.failure, failure: failure));
    }
  }

  void _begin(WordBank bank) {
    final now = _now();
    emit(
      ReviewState(
        words: sessionWords(bank, now),
        free: !bank.words.any((word) => isDue(word, now)),
      ),
    );
  }

  /// The card turns once; pressing it again does nothing.
  void flip() {
    if (state.flipped || state.flash != null || state.word == null) return;
    unawaited(_sounds.play(AppSound.cardFlip));
    emit(state.copyWith(flipped: true));
  }

  Future<void> answer({required bool known}) async {
    final word = state.word;
    if (word == null || !state.flipped || state.flash != null) return;
    _clip.stop();
    emit(
      state.copyWith(
        flash: () => ReviewFlash(
          known: known,
          days: state.free
              ? daysUntilDue(word, _now())
              : boxDays[(known ? word.box + 1 : 1).clamp(1, boxCount) - 1],
        ),
        answers: [...state.answers, known],
      ),
    );
    await _practice.answer(word, known: known);
  }

  /// After the line: the next card, or the end.
  void next() {
    if (state.flash == null) return;
    emit(
      state.copyWith(index: state.index + 1, flipped: false, flash: () => null),
    );
    // The last card answered: the session is done.
    if (state.done) unawaited(_sounds.play(AppSound.lessonComplete));
  }

  Future<void> sayWord() => _say(state.word?.audioUrl);

  /// The sentence alone, where its file is its lesson's whole sound.
  Future<void> saySentence() => _say(
    state.word?.sentenceAudioUrl,
    from: state.word?.sentenceFrom,
    to: state.word?.sentenceTo,
  );

  /// A line of the guide, as kids' «العب بكلماتي» says them.
  Future<void> sayLine(String? url) => _say(url);

  Future<void> _say(String? url, {Duration? from, Duration? to}) async {
    if (url == null) return;
    await _clip.start(url, onEnd: () {}, from: from, to: to);
  }

  @override
  Future<void> close() {
    _clip.stop();
    unawaited(_practice.sendPending());
    return super.close();
  }
}
