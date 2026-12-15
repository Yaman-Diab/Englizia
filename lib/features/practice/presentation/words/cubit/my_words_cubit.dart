import 'package:englizia/core/audio/clip_playback.dart';
import 'package:englizia/core/audio/clip_player.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/practice/domain/entities/word_bank.dart';
import 'package:englizia/features/practice/domain/repositories/practice_repository.dart';
import 'package:englizia/features/practice/domain/services/review_schedule.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// «الكل»، «للمراجعة اليوم»، «تتعلّمها» and «ثابتة» (S §10.4).
enum WordFilter { all, due, learning, firm }

final class MyWordsState extends Equatable {
  const MyWordsState({
    this.words = const [],
    this.loading = false,
    this.filter = WordFilter.all,
    this.query = '',
    this.searching = false,
  });

  final List<BankWord> words;

  /// The bank is asked for and none is kept on the phone to show meanwhile.
  final bool loading;
  final WordFilter filter;
  final String query;
  final bool searching;

  MyWordsState copyWith({
    List<BankWord>? words,
    bool? loading,
    WordFilter? filter,
    String? query,
    bool? searching,
  }) => MyWordsState(
    words: words ?? this.words,
    loading: loading ?? this.loading,
    filter: filter ?? this.filter,
    query: query ?? this.query,
    searching: searching ?? this.searching,
  );

  @override
  List<Object?> get props => [words, loading, filter, query, searching];
}

/// «كلماتي» (requirements v3.0 §10.4, design "Practice"): every word, found by
/// its English or Arabic, and taken out of the bank when no longer wanted.
class MyWordsCubit extends Cubit<MyWordsState> {
  MyWordsCubit(
    this._practice,
    ClipPlayer player, {
    DateTime Function()? now,
    Future<void> Function()? sendFirst,
  }) : _clip = ClipPlayback(player),
       _now = now ?? DateTime.now,
       _sendFirst = sendFirst,
       super(const MyWordsState());

  final PracticeRepository _practice;
  final ClipPlayback _clip;
  final DateTime Function() _now;

  /// Sends what the phone still holds that the bank depends on: a word saved
  /// in a lesson a moment ago travels with the lesson's answers.
  final Future<void> Function()? _sendFirst;

  /// Taken out here while the bank was on its way: its answer, read before,
  /// doesn't bring them back.
  final _removed = <String>{};

  /// The bank kept on the phone at once, then the server's: the list opens
  /// from a lesson too («اعرض» after a save), where the kept one may be days
  /// old, or not there. With no connection the kept one stays.
  Future<void> start() async {
    final kept = _practice.keptBank();
    emit(state.copyWith(words: kept?.words ?? const [], loading: kept == null));
    await _sendFirst?.call();
    final result = await _practice.getBank();
    if (isClosed) return;
    emit(
      state.copyWith(
        loading: false,
        words: switch (result) {
          Ok(:final value) => [
            ...value.words.where((word) => !_removed.contains(word.id)),
          ],
          Err() => null,
        },
      ),
    );
  }

  /// What the filter and the search leave, in the bank's order.
  List<BankWord> get shown {
    final query = state.query.trim().toLowerCase();
    final now = _now();
    return [
      for (final word in state.words)
        if (switch (state.filter) {
              WordFilter.all => true,
              WordFilter.due => isDue(word, now),
              WordFilter.learning => isLearning(word),
              WordFilter.firm => !isLearning(word),
            } &&
            (query.isEmpty ||
                word.word.toLowerCase().contains(query) ||
                word.arabic.contains(query)))
          word,
    ];
  }

  void setFilter(WordFilter filter) => emit(state.copyWith(filter: filter));

  void search(String query) => emit(state.copyWith(query: query));

  void openSearch() => emit(state.copyWith(searching: true));

  void closeSearch() => emit(state.copyWith(searching: false, query: ''));

  Future<void> say(String? url) async {
    if (url == null) return;
    await _clip.start(url, onEnd: () {});
  }

  /// A word's sentence alone, where its file is its lesson's whole sound.
  Future<void> saySentence(BankWord word) async {
    final url = word.sentenceAudioUrl;
    if (url == null) return;
    await _clip.start(
      url,
      onEnd: () {},
      from: word.sentenceFrom,
      to: word.sentenceTo,
    );
  }

  Future<void> remove(BankWord word) async {
    _removed.add(word.id);
    emit(state.copyWith(words: [...state.words.where((w) => w.id != word.id)]));
    await _practice.remove(word);
  }

  @override
  Future<void> close() {
    _clip.stop();
    return super.close();
  }
}
