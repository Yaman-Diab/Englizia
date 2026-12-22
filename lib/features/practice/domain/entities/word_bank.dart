import 'package:equatable/equatable.dart';

/// What kind of word was saved, from a reader's span or a vocabulary card. An
/// unknown kind shows no badge.
enum WordKind {
  noun,
  verb,
  adjective,
  adverb,
  phrase,
  phrasalVerb,
  idiom,
  word,
}

/// Where a word was saved from, in a video: its sentence's moment, kept for
/// «شاهد المقطع» (S §10.3).
final class WordMoment extends Equatable {
  const WordMoment({required this.videoId, required this.start});

  final String videoId;
  final Duration start;

  @override
  List<Object?> get props => [videoId, start];
}

/// A word in the learner's bank: a copy, which later changes to the lesson don't
/// touch (S §10.2), and where it stands in the boxes.
final class BankWord extends Equatable {
  const BankWord({
    required this.id,
    required this.word,
    required this.arabic,
    required this.box,
    required this.dueAt,
    this.sentence = '',
    this.sentenceId,
    this.sentenceArabic = '',
    this.kind,
    this.note,
    this.highlighted = const {},
    this.imageUrl,
    this.audioUrl,
    this.sentenceAudioUrl,
    this.sentenceFrom,
    this.sentenceTo,
    this.lessonTitle,
    this.sourceLessonId,
    this.sourceItemId,
    this.sourceVersionId,
    this.moment,
  });

  final String id;
  final String word;
  final WordKind? kind;

  /// Its meaning in the sentence it was saved from.
  final String arabic;

  /// The content team's note on a span, in Arabic; most have none.
  final String? note;

  /// The lesson's sentence with it; a kids' word has none.
  final String sentence;

  /// Its sentence's id in the lesson, which its tries at saying it are kept
  /// under: a span's sentence, or a vocabulary word's own id.
  final String? sentenceId;
  final String sentenceArabic;

  /// The places in [sentence], split by spaces, that are the word.
  final Set<int> highlighted;
  final String? imageUrl;
  final String? audioUrl;
  final String? sentenceAudioUrl;

  /// The sentence's stretch of [sentenceAudioUrl], when that is its lesson's
  /// whole sound; neither when the file is the sentence alone.
  final Duration? sentenceFrom;
  final Duration? sentenceTo;

  /// «من: يوم في المزرعة».
  final String? lessonTitle;

  /// The lesson it was saved from and its item there, by which the lesson
  /// knows its star.
  final String? sourceLessonId;
  final String? sourceItemId;

  /// The lesson's version it was copied from, which saying its sentence is
  /// sent under.
  final String? sourceVersionId;
  final WordMoment? moment;

  /// 1 to 5: the longer it was known, the higher (S §10.2).
  final int box;

  /// From when it is due for review.
  final DateTime dueAt;

  BankWord copyWith({int? box, DateTime? dueAt}) => BankWord(
    id: id,
    word: word,
    kind: kind,
    arabic: arabic,
    note: note,
    sentence: sentence,
    sentenceId: sentenceId,
    sentenceArabic: sentenceArabic,
    highlighted: highlighted,
    imageUrl: imageUrl,
    audioUrl: audioUrl,
    sentenceAudioUrl: sentenceAudioUrl,
    sentenceFrom: sentenceFrom,
    sentenceTo: sentenceTo,
    lessonTitle: lessonTitle,
    sourceLessonId: sourceLessonId,
    sourceItemId: sourceItemId,
    sourceVersionId: sourceVersionId,
    moment: moment,
    box: box ?? this.box,
    dueAt: dueAt ?? this.dueAt,
  );

  @override
  List<Object?> get props => [
    id,
    word,
    kind,
    arabic,
    note,
    sentence,
    sentenceId,
    sentenceArabic,
    highlighted,
    imageUrl,
    audioUrl,
    sentenceAudioUrl,
    sentenceFrom,
    sentenceTo,
    lessonTitle,
    sourceLessonId,
    sourceItemId,
    sourceVersionId,
    moment,
    box,
    dueAt,
  ];
}

/// A lesson the words came from, which a child filters them by (N-27): its
/// name, and its first word's picture.
final class BankLesson extends Equatable {
  const BankLesson({required this.id, required this.title, this.imageUrl});

  final String id;
  final String title;
  final String? imageUrl;

  @override
  List<Object?> get props => [id, title, imageUrl];
}

/// What the guide says in kids' «كلماتي» and its game, recorded once.
final class KidWordsVoice extends Equatable {
  const KidWordsVoice({this.words, this.empty, this.review, this.done});

  /// «هذه كلماتك.», «تعلّم كلمات في الدروس لتجمعها هنا.», «هل تعرف هذه
  /// الكلمة؟» and «رائع!».
  final String? words;
  final String? empty;
  final String? review;
  final String? done;

  @override
  List<Object?> get props => [words, empty, review, done];
}

/// Everything «تدرّب» shows: the bank, and the counts of what lies beside it.
final class WordBank extends Equatable {
  const WordBank({
    required this.words,
    this.sessionSize,
    this.conceptsDue,
    this.kidsVoice = const KidWordsVoice(),
    this.kids = false,
  });

  final List<BankWord> words;

  /// A child's bank: the words of the kids' tracks alone.
  final bool kids;

  final KidWordsVoice kidsVoice;

  /// Kids mode: the lessons its words came from, to filter by, in the order
  /// they were done. The bank lists the newest first, so it is read from its
  /// end; each shows its first word's picture, as the bank lists them.
  List<BankLesson> get lessons {
    final firsts = <String, BankWord>{};
    for (final word in words) {
      final id = word.sourceLessonId;
      if (id == null) continue;
      final first = firsts[id];
      if (first == null || (first.imageUrl == null && word.imageUrl != null)) {
        firsts[id] = word;
      }
    }
    final ids = <String>[];
    for (final word in words.reversed) {
      final id = word.sourceLessonId;
      if (id != null && !ids.contains(id)) ids.add(id);
    }
    return [
      for (final id in ids)
        BankLesson(
          id: id,
          title: firsts[id]!.lessonTitle ?? '',
          imageUrl: firsts[id]!.imageUrl,
        ),
    ];
  }

  /// The most cards a review takes; none when it takes every card due, as
  /// the server's bank has it.
  final int? sessionSize;

  /// Concepts due today; null while the mistakes' bank is off (S §11).
  final int? conceptsDue;

  WordBank copyWith({
    List<BankWord>? words,
    int? Function()? conceptsDue,
    bool? kids,
  }) => WordBank(
    words: words ?? this.words,
    sessionSize: sessionSize,
    conceptsDue: conceptsDue != null ? conceptsDue() : this.conceptsDue,
    kidsVoice: kidsVoice,
    kids: kids ?? this.kids,
  );

  @override
  List<Object?> get props => [words, sessionSize, conceptsDue, kidsVoice, kids];
}
