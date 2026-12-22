import 'package:englizia/features/lessons/domain/entities/reader_content.dart';
import 'package:englizia/features/practice/domain/entities/word_bank.dart';

/// «جملي المحفوظة» (S §9, §10.1): the sentences the bank's words were saved
/// with, to be said on the shadowing screens, the last saved first. One with
/// no sound can't be said after a model, so it is left out; two words of one
/// sentence give it once.
ReaderContent savedSentences(List<BankWord> words) {
  final sentences = <ReaderSentence>[];
  final sources = <SentenceSource>[];
  final seen = <(String, String)>{};
  for (final word in words) {
    final text = word.sentence.trim();
    final audioUrl = word.sentenceAudioUrl;
    final lessonId = word.sourceLessonId;
    final itemId = word.sourceItemId ?? word.id;
    if (text.isEmpty || audioUrl == null || lessonId == null) continue;
    if (!seen.add((lessonId, text))) continue;
    final from = word.sentenceFrom ?? Duration.zero;
    final to = word.sentenceTo;
    final timed = to != null && to > from;
    sentences.add(
      ReaderSentence(
        id: SentenceSource.keyOf(lessonId, word.sentenceId ?? itemId),
        words: wordsWithin(
          text,
          from: from,
          to: timed ? to : from + _guessed(text),
        ),
        arabic: word.sentenceArabic.isEmpty ? null : word.sentenceArabic,
      ),
    );
    sources.add(
      SentenceSource(
        lessonId: lessonId,
        lessonVersionId: word.sourceVersionId,
        itemId: itemId,
        audioUrl: audioUrl,
        title: word.lessonTitle,
        timed: timed,
      ),
    );
  }
  return ReaderContent(
    duration: Duration.zero,
    sentences: sentences,
    sources: sources,
    savesWords: false,
  );
}

/// How long a sentence may last, until its own sound says: a slow reader's
/// pace, so that a microphone open with it doesn't close early.
Duration _guessed(String text) =>
    const Duration(milliseconds: 600) * text.split(' ').length;
