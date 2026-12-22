import 'package:englizia/features/lessons/domain/entities/grammar_lesson.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';
import 'package:equatable/equatable.dart';

/// A word of a sentence, its punctuation stuck to it: nothing else is tappable or
/// lit (S §8.2). [gloss] is its meaning when it belongs to no span.
final class ReaderWord extends Equatable {
  const ReaderWord({
    required this.id,
    required this.text,
    required this.start,
    required this.end,
    this.gloss,
  });

  final String id;
  final String text;
  final Duration start;
  final Duration end;
  final String? gloss;

  @override
  List<Object?> get props => [id, text, start, end, gloss];
}

final class ReaderSentence extends Equatable {
  const ReaderSentence({
    required this.id,
    required this.words,
    this.arabic,
    this.imageUrl,
    this.imageAlt,
    this.speaker,
    this.shadowing = false,
    this.waveform = const [],
  });

  final String id;
  final List<ReaderWord> words;

  /// Its translation; a sentence may have none, and then offers none.
  final String? arabic;
  final String? imageUrl;
  final String? imageAlt;

  /// For a conversation in a video.
  final String? speaker;

  /// One of the sentences practised after the text.
  final bool shadowing;

  /// Its sound's loudness, 0 to 1, for comparing with the learner's. With none,
  /// the words' timings draw it.
  final List<double> waveform;

  String get english => words.map((word) => word.text).join(' ');

  Duration get start => words.first.start;

  Duration get end => words.last.end;

  @override
  List<Object?> get props => [
    id,
    words,
    arabic,
    imageUrl,
    imageAlt,
    speaker,
    shadowing,
    waveform,
  ];
}

/// [text]'s words, sharing the time between [from] and [to] by their letters:
/// for a sentence that comes with no times of its words.
List<ReaderWord> wordsWithin(
  String text, {
  required Duration from,
  required Duration to,
}) {
  final words = [
    for (final word in text.split(' '))
      if (word.isNotEmpty) word,
  ];
  final letters = words.fold<int>(0, (sum, word) => sum + word.length);
  var passed = 0;
  Duration at() => from + (to - from) * (passed / letters);
  return [
    for (final (i, word) in words.indexed)
      () {
        final start = at();
        passed += word.length;
        return ReaderWord(id: 'w$i', text: word, start: start, end: at());
      }(),
  ];
}

/// Where a sentence is from, when a [ReaderContent] gathers them from several
/// lessons: the saved sentences (S §10.1).
final class SentenceSource extends Equatable {
  const SentenceSource({
    required this.lessonId,
    required this.itemId,
    required this.audioUrl,
    this.lessonVersionId,
    this.title,
    this.timed = true,
  });

  /// What tells the sentences of several lessons apart.
  static String keyOf(String lessonId, String sentenceId) =>
      '$lessonId/$sentenceId';

  final String lessonId;

  /// The lesson as it was when the sentence was saved: a try is sent under it,
  /// and with none it isn't sent.
  final String? lessonVersionId;

  /// What was saved there: a span's id, or a vocabulary word's.
  final String itemId;

  /// Its own sound, or its lesson's whole one.
  final String audioUrl;
  final String? title;

  /// Its stretch of the sound is known; with none, the whole sound is the
  /// sentence, which lasts as long as it does.
  final bool timed;

  @override
  List<Object?> get props => [
    lessonId,
    lessonVersionId,
    itemId,
    audioUrl,
    title,
    timed,
  ];
}

enum SpanKind { word, phrasalVerb, idiom }

/// Words that go together, side by side or not, in one sentence, and what they
/// mean there. No word is in two spans.
final class ReaderSpan extends Equatable {
  const ReaderSpan({
    required this.id,
    required this.sentenceId,
    required this.wordIds,
    required this.kind,
    required this.base,
    required this.arabic,
    this.note,
    this.noteExample = const [],
  });

  final String id;
  final String sentenceId;
  final List<String> wordIds;
  final SpanKind kind;

  /// The form to learn, whatever the sentence made of it.
  final String base;

  /// In this sentence's sense.
  final String arabic;
  final String? note;
  final List<RulePart> noteExample;

  @override
  List<Object?> get props => [
    id,
    sentenceId,
    wordIds,
    kind,
    base,
    arabic,
    note,
    noteExample,
  ];
}

/// Where a moment of the sound falls.
typedef ReaderPlace = ({int sentence, int? word});

/// What an interactive video adds to its text (S §8.4).
final class ReaderVideo extends Equatable {
  const ReaderVideo({
    required this.video,
    required this.requiredPercent,
    this.defaultSpeed = 1,
    this.savedWatch,
  });

  final LessonVideo video;

  /// Of the video really watched, from the panel.
  final int requiredPercent;

  /// From the panel: slower for kids.
  final double defaultSpeed;

  /// As the server last heard, from any phone.
  final WatchState? savedWatch;

  @override
  List<Object?> get props => [video, requiredPercent, defaultSpeed, savedWatch];
}

/// The text and media of a reader: an interactive text with its sound, and an
/// interactive video with its video as the time (S §8.2).
final class ReaderContent extends Equatable {
  const ReaderContent({
    required this.duration,
    required this.sentences,
    this.audioUrl = '',
    this.video,
    this.spans = const [],
    this.shadowingMode = ShadowingMode.repeat,
    this.savesWords = true,
    this.sourceLessonId,
    this.sources = const [],
  });

  /// A text's sound.
  final String audioUrl;

  /// A video's: then there is no [audioUrl].
  final ReaderVideo? video;
  final Duration duration;
  final List<ReaderSentence> sentences;
  final List<ReaderSpan> spans;

  /// How shadowing starts, by the learner's level (S §9).
  final ShadowingMode shadowingMode;

  /// Whether a span's word can be saved to the word bank: the star shows.
  final bool savesWords;

  /// The lesson these sentences are from, when they are shown outside it: a
  /// shadowing question's, whose earlier tries are kept under that lesson.
  final String? sourceLessonId;

  /// Where each of [sentences] is from, in their order, when they are of
  /// several lessons; else none.
  final List<SentenceSource> sources;

  bool get hasShadowing => sentences.any((s) => s.shadowing);

  /// The same, with the sentence at [index] said within [length], as its
  /// sound turned out to last.
  ReaderContent withLength(int index, Duration length) => ReaderContent(
    audioUrl: audioUrl,
    video: video,
    duration: duration,
    sentences: [
      for (final (i, sentence) in sentences.indexed)
        i == index
            ? ReaderSentence(
                id: sentence.id,
                words: wordsWithin(
                  sentence.english,
                  from: Duration.zero,
                  to: length,
                ),
                arabic: sentence.arabic,
              )
            : sentence,
    ],
    spans: spans,
    shadowingMode: shadowingMode,
    savesWords: savesWords,
    sourceLessonId: sourceLessonId,
    sources: sources,
  );

  /// The span the word belongs to.
  ReaderSpan? spanOf(ReaderSentence sentence, ReaderWord word) {
    for (final span in spans) {
      if (span.sentenceId == sentence.id && span.wordIds.contains(word.id)) {
        return span;
      }
    }
    return null;
  }

  /// The sentence going on at [position], or the next one between two; and its
  /// word being said, if any.
  ReaderPlace placeAt(Duration position) {
    for (final (s, sentence) in sentences.indexed) {
      if (position < sentence.end) {
        int? said;
        for (final (w, word) in sentence.words.indexed) {
          if (position >= word.start) said = w;
        }
        return (sentence: s, word: said);
      }
    }
    return (sentence: sentences.length - 1, word: null);
  }

  @override
  List<Object?> get props => [
    audioUrl,
    video,
    duration,
    sentences,
    spans,
    shadowingMode,
    savesWords,
    sourceLessonId,
    sources,
  ];
}

/// How the text shows (S §8.3, §8.4).
enum ReaderMode {
  onTap,
  below,
  currentTranslated,
  englishOnly,
  arabicFirst,
  arabicOnly,
  listening;

  static const forText = [onTap, below, arabicFirst, arabicOnly, listening];
  static const forVideo = [
    currentTranslated,
    arabicFirst,
    arabicOnly,
    englishOnly,
    listening,
  ];
}

enum ReaderTextSize { small, medium, large }

/// Shadowing's ways (design "Shadowing"): saying it after the model, saying it
/// with the model, and with the model while the text is hidden.
enum ShadowingMode { repeat, together, hidden }

final class ReaderPrefs extends Equatable {
  const ReaderPrefs({
    this.size = ReaderTextSize.medium,
    this.mode = ReaderMode.onTap,
    this.videoMode = ReaderMode.currentTranslated,
    this.stopEachSentence = false,
    this.shadowingMode,
  });

  final ReaderTextSize size;
  final ReaderMode mode;
  final ReaderMode videoMode;
  final bool stopEachSentence;

  /// The learner's own choice; with none, the lesson's.
  final ShadowingMode? shadowingMode;

  ReaderPrefs copyWith({
    ReaderTextSize? size,
    ReaderMode? mode,
    ReaderMode? videoMode,
    bool? stopEachSentence,
    ShadowingMode? shadowingMode,
  }) => ReaderPrefs(
    size: size ?? this.size,
    mode: mode ?? this.mode,
    videoMode: videoMode ?? this.videoMode,
    stopEachSentence: stopEachSentence ?? this.stopEachSentence,
    shadowingMode: shadowingMode ?? this.shadowingMode,
  );

  @override
  List<Object?> get props => [
    size,
    mode,
    videoMode,
    stopEachSentence,
    shadowingMode,
  ];
}

/// How much of a sentence the learner was heard saying, at best (S §9). It
/// is no mistake, and never reaches the mistakes' bank.
final class ShadowingScore extends Equatable {
  const ShadowingScore({
    required this.lessonId,
    required this.sentenceId,
    required this.heard,
    required this.total,
    this.words = const [],
    this.lessonVersionId,
  });

  final String lessonId;

  /// The lesson's version, for a saved sentence, whose lesson may not be on
  /// the phone; a lesson's own is the one opened.
  final String? lessonVersionId;
  final String sentenceId;
  final int heard;
  final int total;

  /// Which of the sentence's words that try caught, in their order: what the
  /// server takes of it. Never what was said.
  final List<bool> words;

  @override
  List<Object?> get props => [
    lessonId,
    sentenceId,
    heard,
    total,
    words,
    lessonVersionId,
  ];
}

/// What the server keeps of a sentence's shadowing, from any phone: the most
/// words heard of it, and how many the last time.
final class ShadowingBest extends Equatable {
  const ShadowingBest({
    required this.lessonId,
    required this.sentenceId,
    required this.wordCount,
    required this.best,
    required this.last,
  });

  final String lessonId;
  final String sentenceId;

  /// The words the sentence had then: a sentence changed since starts anew.
  final int wordCount;
  final int best;
  final int last;

  @override
  List<Object?> get props => [lessonId, sentenceId, wordCount, best, last];
}

/// A span kept in the learner's word bank, whole: changing it in the panel later
/// doesn't change what was saved (S §8.2).
final class SavedWord extends Equatable {
  const SavedWord({
    required this.lessonId,
    required this.span,
    required this.sentence,
    this.videoId,
  });

  final String lessonId;
  final ReaderSpan span;
  final ReaderSentence sentence;

  /// With a video, the sentence's timing finds its moment again (S §8.4).
  final String? videoId;

  @override
  List<Object?> get props => [lessonId, span, sentence, videoId];
}
