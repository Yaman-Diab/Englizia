import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/random/stable_order.dart';
import 'package:englizia/features/lessons/data/models/grammar_model.dart';
import 'package:englizia/features/lessons/data/models/kid_lesson_model.dart';
import 'package:englizia/features/lessons/data/models/lesson_result_model.dart';
import 'package:englizia/features/lessons/data/models/reader_model.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';
import 'package:englizia/features/lessons/data/models/vocabulary_model.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/kid_lesson.dart';
import 'package:englizia/features/lessons/domain/entities/reader_content.dart';

// The app's own shape of a lesson. The server's lesson is put in it first
// (server_lesson.dart); the templates and lesson types the server doesn't
// have yet are read from it as the mock gives them.
// ASSUMPTION(api): those are proposed (docs/api/lessons.md).

/// The lesson as it came, so it can be kept on the phone as it is.
final class LessonModel {
  const LessonModel(this.json);

  /// The server's shape, or the app's own.
  final Map<String, Object?> json;

  /// In the app's own shape.
  Map<String, Object?> get own =>
      isServerLesson(json) ? lessonFromServer(json) : json;

  /// [seed] is this learner's, for the order of the options.
  /// [reports] says whether this account may report a question, and
  /// [explains] whether it may ask for «اشرح لي», where that is on.
  Lesson toEntity(String seed, {bool reports = true, bool explains = true}) {
    final json = own;
    final id = json.readString('id');
    final version = json.readInt('version');
    if (id == null || version == null) {
      throw const FormatException('Lesson: no id or version');
    }
    final exercises = <Exercise>[];
    var broken = 0;
    for (final question in json.readList('exercises') ?? const <Object?>[]) {
      try {
        final map = asJsonMap(question);
        if (map.readString('template') == 'reading') {
          exercises.addAll(_reading(map, seed));
        } else if (_exercise(
              map,
              seed,
              speechPassPercent: json.readInt('speechPassPercent'),
              typoMinLetters: json.readInt('typoMinLetters'),
              aiReviewEnabled: json.readBool('aiReviewEnabled') ?? false,
            )
            case final exercise?) {
          exercises.add(exercise);
        }
      } on FormatException catch (error, stackTrace) {
        // One bad question must not leave the learner stuck on the lesson.
        broken++;
        AppLogger.error(error, stackTrace, 'Lesson $id: a question skipped');
      }
    }
    if (exercises.isEmpty && broken > 0) {
      throw const FormatException('Lesson: no question could be read');
    }
    return Lesson(
      id: id,
      version: version,
      exercises: exercises,
      xp: answerXpFromJson(json),
      explainEnabled: explains && (json.readBool('explainEnabled') ?? false),
      reports: reports,
      trackId: json.readString('trackId'),
      outline: lessonOutlineFromJson(json),
      grammar: grammarFromJson(json),
      reader: readerFromJson(json),
      vocabulary: vocabularyFromJson(json),
      kids: kidLessonFromJson(json),
    );
  }
}

/// One question outside a lesson, as a concept's (S §11.1): only templates that
/// mark themselves, so none needs the speech or the AI settings.
Exercise? exerciseFromJson(
  Map<String, Object?> json, {
  required String seed,
  int? typoMinLetters,
}) => _exercise(
  json,
  seed,
  speechPassPercent: null,
  typoMinLetters: typoMinLetters,
  aiReviewEnabled: false,
);

/// Null for what isn't shown here: a template this version doesn't know, which
/// the server should have hidden (S §7.3), review-only questions, and a question
/// for the AI where the track has it off (S §16.2).
Exercise? _exercise(
  Map<String, Object?> json,
  String seed, {
  required int? speechPassPercent,
  required int? typoMinLetters,
  required bool aiReviewEnabled,
}) {
  if (json.readBool('reviewOnly') ?? false) return null;
  final template = json.readString('template');
  if (template == null) throw const FormatException('Exercise: no template');
  if (!_templates.contains(template)) return null;
  final id = json.readString('id');
  final instruction = json.readString('instructionAr');
  if (id == null || instruction == null) {
    throw const FormatException('Exercise: no id or instruction');
  }
  final prompt = json.readMap('prompt') ?? const <String, Object?>{};
  final hint = json.readMap('hint')?.readString('ar');
  final bookReference = _bookReference(json.readMap('bookRef'));
  final explanation = json.readMap('explanation')?.readString('ar');
  final audio = prompt.readString('audio');
  // A unit test's options come in the learner's own order, which the answer
  // is given in: none is shuffled (B-33b).
  final key = (json.readBool('keepOrder') ?? false) ? '' : '$seed:$id';
  return switch (template) {
    'fillChoices' => _fillChoices(
      json,
      prompt,
      id: id,
      instruction: instruction,
      key: key,
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
      audio: audio,
    ),
    'wordOrder' => _wordOrder(
      json,
      id: id,
      instruction: instruction,
      key: key,
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
      audio: audio,
    ),
    'matching' => _matching(
      json,
      id: id,
      instruction: instruction,
      key: key,
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
    ),
    'repeatSentence' => RepeatSentenceExercise(
      id: id,
      instruction: instruction,
      sentence: _required(json.readMap('source')?.readString('text')),
      audioUrl: _required(json.readMap('source')?.readString('audio')),
      audioFrom: _ms(json.readMap('source')?.readInt('startMs')),
      audioTo: _ms(json.readMap('source')?.readInt('endMs')),
      // The panel's value, or the question can't be judged (S §2 principle 6).
      passPercent: speechPassPercent ?? _missing<int>(),
      hint: hint,
      bookReference: bookReference,
    ),
    'shadowing' => _shadowing(
      json,
      id: id,
      instruction: instruction,
      // The panel's value, or the question can't be judged.
      passPercent: speechPassPercent ?? _missing<int>(),
      hint: hint,
      bookReference: bookReference,
    ),
    'listenWrite' => ListenWriteExercise(
      id: id,
      instruction: instruction,
      accepted: _accepted(json),
      typoMinLetters: _typoMin(json, typoMinLetters),
      audioUrl: _required(prompt.readString('audio')),
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
    ),
    'fillTyped' => _fillTyped(
      json,
      prompt,
      id: id,
      instruction: instruction,
      typoMinLetters: _typoMin(json, typoMinLetters),
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
    ),
    'sentenceOrder' => _sentenceOrder(
      json,
      id: id,
      instruction: instruction,
      key: key,
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
      audio: audio,
    ),
    'spelling' => _spelling(
      json,
      prompt,
      id: id,
      instruction: instruction,
      key: key,
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
    ),
    'translation' => TranslationExercise(
      id: id,
      instruction: instruction,
      accepted: _accepted(json),
      typoMinLetters: _typoMin(json, typoMinLetters),
      arabic: _required(prompt.readString('ar')),
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
      answerAudioUrl: audio,
    ),
    'errorCorrection' => _errorCorrection(
      json,
      prompt,
      id: id,
      instruction: instruction,
      key: key,
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
      audio: audio,
    ),
    'speakAnswer' when !aiReviewEnabled => null,
    'speakAnswer' => SpeakAnswerExercise(
      id: id,
      instruction: instruction,
      ask: _required(prompt.readString('en')),
      audioUrl: audio,
      canType: json.readBool('allowTyping') ?? true,
      hint: hint,
      bookReference: bookReference,
    ),
    _ => _choice(
      template,
      json,
      prompt,
      id: id,
      instruction: instruction,
      key: key,
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
    ),
  };
}

const _templates = {
  'multipleChoice',
  'imageChoice',
  'listenChoose',
  'fillChoices',
  'wordOrder',
  'matching',
  'repeatSentence',
  'shadowing',
  'listenWrite',
  'fillTyped',
  'sentenceOrder',
  'spelling',
  'translation',
  'errorCorrection',
  'dialogueCompletion',
  'speakAnswer',
};

T _missing<T>() => throw const FormatException('Exercise: a field is missing');

Duration? _ms(int? value) =>
    value == null ? null : Duration(milliseconds: value);

/// The server's ways of saying a sentence, by the app's names.
const _shadowingModes = {
  'repeat_after_me': ShadowingMode.repeat,
  'synced': ShadowingMode.together,
  'no_text': ShadowingMode.hidden,
};

/// A shadowing question's sentences as a reader's content, which the
/// shadowing screens take. They are stretches of one sound, each word with
/// its time there: a question that isn't so can't be run.
ShadowingExercise _shadowing(
  Map<String, Object?> json, {
  required String id,
  required String instruction,
  required int passPercent,
  required String? hint,
  required BookReference? bookReference,
}) {
  final sentences = <ReaderSentence>[];
  final sounds = <String>{};
  for (final entry in json.readList('sentences') ?? const <Object?>[]) {
    final sentence = asJsonMap(entry);
    final sentenceId = _required(sentence.readString('id'));
    sounds.add(_required(sentence.readString('audio')));
    sentences.add(
      ReaderSentence(
        id: sentenceId,
        arabic: sentence.readString('ar'),
        shadowing: true,
        words: [
          for (final word in sentence.readList('words') ?? const <Object?>[])
            ReaderWord(
              id: '$sentenceId${_required(asJsonMap(word).readString('id'))}',
              text: _required(asJsonMap(word).readString('text')),
              start: _ms(asJsonMap(word).readInt('startMs')) ?? _missing(),
              end: _ms(asJsonMap(word).readInt('endMs')) ?? _missing(),
            ),
        ],
      ),
    );
  }
  if (sentences.isEmpty ||
      sounds.length != 1 ||
      sentences.any((sentence) => sentence.words.isEmpty)) {
    throw const FormatException('Shadowing: not sentences of one sound');
  }
  return ShadowingExercise(
    id: id,
    instruction: instruction,
    passPercent: passPercent,
    hint: hint,
    bookReference: bookReference,
    content: ReaderContent(
      audioUrl: sounds.single,
      duration: sentences
          .map((sentence) => sentence.end)
          .reduce((a, b) => a > b ? a : b),
      sentences: sentences,
      shadowingMode:
          _shadowingModes[json.readString('mode')] ?? ShadowingMode.repeat,
      savesWords: false,
      sourceLessonId: json.readString('sourceLessonId'),
    ),
  );
}

List<String> _accepted(Map<String, Object?> json) {
  final accepted = _strings(json.readList('accepted'));
  if (accepted.isEmpty) {
    throw const FormatException('Exercise: nothing accepted');
  }
  return accepted;
}

/// Each question says whether a letter's slip is allowed, and the panel how long
/// a word must be for it (S §7.4).
int? _typoMin(Map<String, Object?> json, int? minLetters) =>
    (json.readBool('typoTolerance') ?? false) ? minLetters : null;

FillTypedExercise _fillTyped(
  Map<String, Object?> json,
  Map<String, Object?> prompt, {
  required String id,
  required String instruction,
  required int? typoMinLetters,
  required String? hint,
  required BookReference? bookReference,
  required String? explanation,
}) {
  final parts = _required(prompt.readString('en')).split(_blank);
  if (parts.length != 2) {
    throw const FormatException('Exercise: not one blank in the sentence');
  }
  return FillTypedExercise(
    id: id,
    instruction: instruction,
    accepted: _accepted(json),
    typoMinLetters: typoMinLetters,
    before: parts.first.trim(),
    after: parts.last.trim(),
    baseWord: switch (prompt.readString('baseWord')) {
      final word? => '($word)',
      null => '',
    },
    hint: hint,
    bookReference: bookReference,
    explanation: explanation,
    answerAudioUrl: prompt.readString('audio'),
    mostLetters: json.readInt('answerMaxLength'),
  );
}

SentenceOrderExercise _sentenceOrder(
  Map<String, Object?> json, {
  required String id,
  required String instruction,
  required String key,
  required String? hint,
  required BookReference? bookReference,
  required String? explanation,
  required String? audio,
}) {
  final sentences = _strings(json.readList('sentences'));
  if (sentences.length < 2) {
    throw const FormatException('Exercise: too few sentences');
  }
  return SentenceOrderExercise(
    id: id,
    instruction: instruction,
    sentences: sentences,
    bank: _bank(sentences, key),
    hint: hint,
    bookReference: bookReference,
    explanation: explanation,
    answerAudioUrl: audio,
  );
}

SpellingExercise _spelling(
  Map<String, Object?> json,
  Map<String, Object?> prompt, {
  required String id,
  required String instruction,
  required String key,
  required String? hint,
  required BookReference? bookReference,
  required String? explanation,
}) {
  final word = _required(json.readString('word'));
  // The server sends the letters in an order of the word's own, which is
  // kept; the mock's are put in this learner's.
  final letters = json.readList('letters');
  return SpellingExercise(
    id: id,
    instruction: instruction,
    word: word,
    image: json.readString('image') ?? '',
    alt: json.readString('alt') ?? '',
    audioUrl: prompt.readString('audio'),
    bank: letters != null
        ? _bank(_strings(letters), '')
        : _bank([
            ...word.split(''),
            ..._strings(json.readList('distractorLetters')),
          ], key),
    hint: hint,
    bookReference: bookReference,
    explanation: explanation,
  );
}

ChoiceExercise _choice(
  String template,
  Map<String, Object?> json,
  Map<String, Object?> prompt, {
  required String id,
  required String instruction,
  required String key,
  required String? hint,
  required BookReference? bookReference,
  required String? explanation,
}) {
  final answer = json.readString('answer');
  final options = [
    for (final option in json.readList('options') ?? const <Object?>[])
      _option(asJsonMap(option)),
  ];
  if (options.isEmpty || !options.any((o) => o.id == answer)) {
    throw const FormatException('Exercise: no options, or no right one');
  }
  final shown = _shuffled(options, key);
  return switch (template) {
    'multipleChoice' => _multipleChoice(
      id: id,
      instruction: instruction,
      options: shown,
      answer: answer!,
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
      audio: prompt.readString('audio'),
      sentence: prompt.readString('en'),
    ),
    'imageChoice' => ImageChoiceExercise(
      id: id,
      instruction: instruction,
      options: shown,
      answerId: answer!,
      word: _required(prompt.readString('en')),
      audioUrl: prompt.readString('audio'),
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
    ),
    'dialogueCompletion' => _dialogue(
      json,
      id: id,
      instruction: instruction,
      options: shown,
      answer: answer!,
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
      audio: prompt.readString('audio'),
    ),
    _ => ListenChooseExercise(
      id: id,
      instruction: instruction,
      options: shown,
      answerId: answer!,
      audioUrl: _required(prompt.readString('audio')),
      transcript: prompt.readString('transcript'),
      hint: hint,
      bookReference: bookReference,
      explanation: explanation,
    ),
  };
}

ErrorCorrectionExercise _errorCorrection(
  Map<String, Object?> json,
  Map<String, Object?> prompt, {
  required String id,
  required String instruction,
  required String key,
  required String? hint,
  required BookReference? bookReference,
  required String? explanation,
  required String? audio,
}) {
  final tokens = [
    for (final token in prompt.readList('tokens') ?? const <Object?>[])
      WordChip(
        id: _required(asJsonMap(token).readString('id')),
        text: _required(asJsonMap(token).readString('text')),
      ),
  ];
  final wrong = _required(json.readString('wrongTokenId'));
  if (!tokens.any((token) => token.id == wrong)) {
    throw const FormatException('Exercise: the wrong word is not in it');
  }
  final correction = _required(json.readString('correction'));
  return ErrorCorrectionExercise(
    id: id,
    instruction: instruction,
    tokens: tokens,
    wrongTokenId: wrong,
    correction: correction,
    corrections: _bank([correction, ..._distractors(json)], key),
    hint: hint,
    bookReference: bookReference,
    explanation: explanation,
    answerAudioUrl: audio,
  );
}

DialogueExercise _dialogue(
  Map<String, Object?> json, {
  required String id,
  required String instruction,
  required List<ExerciseOption> options,
  required String answer,
  required String? hint,
  required BookReference? bookReference,
  required String? explanation,
  required String? audio,
}) {
  final character = json.readMap('character');
  final lines = [
    for (final line in json.readList('lines') ?? const <Object?>[])
      switch ((
        asJsonMap(line).readString('speaker') == 'student',
        asJsonMap(line).readString('text'),
      )) {
        (true, null || '') => const DialogueLine.learner(),
        (true, final said?) => DialogueLine.said(said),
        (false, final text) => DialogueLine.character(_required(text)),
      },
  ];
  if (lines.where((line) => line.isBlank).length != 1) {
    throw const FormatException('Exercise: not one line for the learner');
  }
  return DialogueExercise(
    id: id,
    instruction: instruction,
    options: options,
    answerId: answer,
    characterName: _required(character?.readString('name')),
    characterAvatar: character?.readString('avatar'),
    lines: lines,
    hint: hint,
    bookReference: bookReference,
    explanation: explanation,
    answerAudioUrl: audio,
  );
}

/// A text with its questions, each one a step of its own in the lesson.
List<ReadingExercise> _reading(Map<String, Object?> json, String seed) {
  if (json.readBool('reviewOnly') ?? false) return const [];
  final passage = ReadingPassage(
    id: _required(json.readString('id')),
    title: json.readString('title'),
    text: _required(json.readString('passage')),
    audioUrl: json.readString('audio'),
  );
  final questions = json.readList('questions') ?? const <Object?>[];
  if (questions.isEmpty) throw const FormatException('Reading: no questions');
  return [
    for (final (i, question) in questions.indexed)
      _readingQuestion(
        asJsonMap(question),
        seed,
        passage: passage,
        instruction: _required(json.readString('instructionAr')),
        step: i + 1,
        steps: questions.length,
        keepOrder: json.readBool('keepOrder') ?? false,
      ),
  ];
}

ReadingExercise _readingQuestion(
  Map<String, Object?> json,
  String seed, {
  required ReadingPassage passage,
  required String instruction,
  required int step,
  required int steps,
  required bool keepOrder,
}) {
  final id = _required(json.readString('id'));
  final answer = _required(json.readString('answer'));
  final options = [
    for (final option in json.readList('options') ?? const <Object?>[])
      _option(asJsonMap(option)),
  ];
  if (!options.any((option) => option.id == answer)) {
    throw const FormatException('Exercise: no options, or no right one');
  }
  return ReadingExercise(
    id: id,
    instruction: instruction,
    options: _shuffled(options, keepOrder ? '' : '$seed:$id'),
    answerId: answer,
    passage: passage,
    ask: _required(json.readMap('prompt')?.readString('en')),
    step: step,
    steps: steps,
    hint: json.readMap('hint')?.readString('ar'),
    explanation: json.readMap('explanation')?.readString('ar'),
  );
}

FillChoicesExercise _fillChoices(
  Map<String, Object?> json,
  Map<String, Object?> prompt, {
  required String id,
  required String instruction,
  required String key,
  required String? hint,
  required BookReference? bookReference,
  required String? explanation,
  required String? audio,
}) {
  final segments = [
    for (final part in _required(prompt.readString('en')).split(_blank))
      part.trim(),
  ];
  final blanks = [
    for (final blank in json.readList('blanks') ?? const <Object?>[])
      _fillBlank(asJsonMap(blank)),
  ];
  if (blanks.isEmpty || segments.length != blanks.length + 1) {
    throw const FormatException('Exercise: blanks do not fit the sentence');
  }
  return FillChoicesExercise(
    id: id,
    instruction: instruction,
    segments: segments,
    blanks: blanks,
    bank: _bank([
      for (final blank in blanks) blank.answer,
      ..._distractors(json),
    ], key),
    hint: hint,
    bookReference: bookReference,
    explanation: explanation,
    answerAudioUrl: audio,
  );
}

FillBlank _fillBlank(Map<String, Object?> json) => FillBlank(
  answer: _required(json.readString('answer')),
  alternatives: _strings(json.readList('alternatives')),
);

WordOrderExercise _wordOrder(
  Map<String, Object?> json, {
  required String id,
  required String instruction,
  required String key,
  required String? hint,
  required BookReference? bookReference,
  required String? explanation,
  required String? audio,
}) {
  final answer = _required(json.readString('answer'));
  final chips = _strings(json.readList('chips'));
  final words = chips.isEmpty ? answer.split(' ') : chips;
  return WordOrderExercise(
    id: id,
    instruction: instruction,
    meaning: _required(json.readString('meaningAr')),
    answer: answer,
    answerWords: words,
    alternatives: _strings(json.readList('alternatives')),
    reviewable: _strings(json.readList('reviewOrders')),
    bank: _bank([...words, ..._distractors(json)], key),
    hint: hint,
    bookReference: bookReference,
    explanation: explanation,
    answerAudioUrl: audio,
  );
}

MatchingExercise _matching(
  Map<String, Object?> json, {
  required String id,
  required String instruction,
  required String key,
  required String? hint,
  required BookReference? bookReference,
  required String? explanation,
}) {
  final pictures = json.readString('kind') == 'image';
  final pairs = [
    for (final pair in json.readList('pairs') ?? const <Object?>[])
      _pair(asJsonMap(pair), pictures: pictures),
  ];
  if (pairs.isEmpty || pairs.map((p) => p.id).toSet().length != pairs.length) {
    throw const FormatException('Exercise: no pairs, or two the same');
  }
  return MatchingExercise(
    id: id,
    instruction: instruction,
    pairs: pairs,
    meaningsShown: _shuffled(pairs, key.isEmpty ? '' : '$key:meanings'),
    wordsShown: _shuffled(pairs, key.isEmpty ? '' : '$key:words'),
    pictures: pictures,
    hint: hint,
    bookReference: bookReference,
    explanation: explanation,
  );
}

MatchPair _pair(Map<String, Object?> json, {required bool pictures}) => pictures
    ? MatchPair(
        id: _required(json.readString('left')),
        image: _required(json.readString('rightImage')),
        alt: json.readString('rightAlt') ?? '',
      )
    : MatchPair(
        id: _required(json.readString('left')),
        meaning: _required(json.readString('right')),
      );

List<String> _distractors(Map<String, Object?> json) => [
  for (final distractor in json.readList('distractors') ?? const <Object?>[])
    _required(asJsonMap(distractor).readString('text')),
];

/// The cards in this learner's order. Ids go by position, as a word may repeat.
List<WordChip> _bank(List<String> words, String key) => _shuffled([
  for (final (i, word) in words.indexed) WordChip(id: 'c$i', text: word),
], key);

/// [items] in this learner's order; as they are with no [key].
List<T> _shuffled<T>(List<T> items, String key) =>
    key.isEmpty ? [...items] : stableOrder(items, key);

List<String> _strings(List<Object?>? values) => [
  for (final value in values ?? const <Object?>[])
    if (value is String) value,
];

MultipleChoiceExercise _multipleChoice({
  required String id,
  required String instruction,
  required List<ExerciseOption> options,
  required String answer,
  required String? hint,
  required BookReference? bookReference,
  required String? explanation,
  required String? audio,
  required String? sentence,
}) {
  // A blank isn't required: a question with none, or with more than the one a
  // word can fill, shows as written. Left out, the lesson would never be done:
  // the server waits for an answer to each of its questions.
  final text = _required(sentence);
  final parts = text.split(_blank);
  final gap = parts.length == 2;
  return MultipleChoiceExercise(
    id: id,
    instruction: instruction,
    options: options,
    answerId: answer,
    before: gap ? parts.first.trim() : text.trim(),
    after: gap ? parts.last.trim() : null,
    hint: hint,
    bookReference: bookReference,
    explanation: explanation,
    answerAudioUrl: audio,
  );
}

const _blank = '___';

String _required(String? value) =>
    value ?? (throw const FormatException('Exercise: a field is missing'));

BookReference? _bookReference(Map<String, Object?>? json) {
  final page = json?.readInt('page');
  return page == null
      ? null
      : BookReference(page: page, exercise: json?.readInt('exercise'));
}

ExerciseOption _option(Map<String, Object?> json) {
  final id = json.readString('id');
  if (id == null) throw const FormatException('Exercise: an option with no id');
  return ExerciseOption(
    id: id,
    text: json.readString('text') ?? '',
    image: json.readString('image') ?? '',
    alt: json.readString('alt') ?? '',
  );
}

/// An attempt as it is kept and sent, with its stable [attemptId].
Map<String, Object?> attemptToJson(ExerciseAttempt attempt, String attemptId) =>
    {
      'attemptId': attemptId,
      'lessonVersion': attempt.lessonVersion,
      'questionId': attempt.questionId,
      'answer': answerToJson(attempt.draft),
      'hinted': attempt.hinted,
    };

/// A learner's answer as the server reads it.
Map<String, Object?> answerToJson(ExerciseDraft draft) => switch (draft) {
  ChoiceDraft(:final optionId) => {'optionId': optionId},
  SlotsDraft(:final chips) => {
    'words': [for (final chip in chips) chip?.text],
  },
  SequenceDraft(:final chips) => {
    'words': [for (final chip in chips) chip.text],
  },
  PairsDraft(:final mistakes) => {'mistakes': mistakes.toList()},
  LinksDraft(:final links) => {'links': links},
  TextDraft(:final text) => {'text': text},
  SpeechDraft(:final heard) => {
    'heardWords': heard.where((word) => word).length,
    'totalWords': heard.length,
  },
  CorrectionDraft(:final tokenId, :final replacement) => {
    'tokenId': tokenId,
    'replacement': replacement,
  },
  SpokenDraft(:final text, :final typed) => {'text': text, 'typed': typed},
  ReadingDraft(:final optionIds) => {'choices': optionIds},
  SkippedDraft() => {'skipped': true},
  ShadowingDraft(:final heard) => {
    'heardWords': heard.expand((sentence) => sentence).where((w) => w).length,
    'totalWords': heard.expand((sentence) => sentence).length,
  },
};

/// Whether the server found a reviewed answer right.
bool reviewFromJson(Map<String, Object?> json) =>
    json.readBool('correct') ?? false;

/// Each question of a lesson in the app's own shape that is shown, with the ids
/// of its steps: a text's questions are steps of their own, and any other is
/// one step, itself.
Map<String, List<String>> lessonSteps(Map<String, Object?> own) => {
  for (final question in own.readList('exercises') ?? const <Object?>[])
    if (question is Map)
      if (question['id'] case final String id
          when question['template'] != 'speakAnswer' ||
              (own.readBool('aiReviewEnabled') ?? false))
        id: question['template'] == 'reading'
            ? [
                for (final step
                    in question.cast<String, Object?>().readList('questions') ??
                        const <Object?>[])
                  ?asJsonMap(step).readString('id'),
              ]
            : [id],
};

/// The questions of [model] the learner isn't shown, by their ids: a template
/// this version doesn't know, one that can't be read, one for the assistant
/// where it doesn't judge, and with [kids], one the kids' screens can't ask.
List<String> unshownQuestions(LessonModel model, {required bool kids}) {
  final lesson = model.toEntity('');
  final read = {for (final exercise in lesson.exercises) exercise.id};
  final shown = kids
      ? {
          for (final step in lesson.kids?.steps ?? const <KidStep>[])
            if (step case KidQuestionStep(:final id) when read.contains(id))
              id
            else if (step case KidSpeakStep(:final questionId))
              questionId,
        }
      : read;
  return [
    for (final question in model.own.readList('exercises') ?? const <Object?>[])
      if (question is Map && question['reviewOnly'] != true)
        if (question['id'] case final String id)
          if (!(lessonSteps({
                    'aiReviewEnabled': true,
                    'exercises': [question],
                  })[id] ??
                  [id])
              .any(shown.contains))
            id,
  ];
}

/// What is kept on the phone: each lesson's progress and run, and the answers
/// not on the server yet.
final class LessonStoreModel {
  LessonStoreModel({
    Map<String, Map<String, Object?>>? lessons,
    Map<String, String>? runs,
    Map<String, Map<String, Object?>>? points,
    Set<String>? carried,
    Map<String, Map<String, Object?>>? bests,
    Map<String, List<String>>? missed,
    Set<String>? ended,
    Map<String, Map<String, Object?>>? readings,
    Map<String, Map<String, Object?>>? awaiting,
    this.syncedAt,
    List<Map<String, Object?>>? unsent,
  }) : lessons = lessons ?? {},
       runs = runs ?? {},
       points = points ?? {},
       carried = carried ?? {},
       bests = bests ?? {},
       missed = missed ?? {},
       ended = ended ?? {},
       readings = readings ?? {},
       awaiting = awaiting ?? {},
       unsent = unsent ?? [];

  factory LessonStoreModel.fromJson(
    Map<String, Object?> json,
  ) => LessonStoreModel(
    lessons: {
      for (final entry
          in (json.readMap('lessons') ?? const <String, Object?>{}).entries)
        entry.key: asJsonMap(entry.value),
    },
    runs: {
      for (final entry
          in (json.readMap('runs') ?? const <String, Object?>{}).entries)
        if (entry.value case final String run) entry.key: run,
    },
    points: {
      for (final entry
          in (json.readMap('points') ?? const <String, Object?>{}).entries)
        if (entry.value is Map) entry.key: asJsonMap(entry.value),
    },
    carried: {
      for (final id in json.readList('carried') ?? const <Object?>[])
        if (id is String) id,
    },
    bests: {
      for (final entry
          in (json.readMap('bests') ?? const <String, Object?>{}).entries)
        if (entry.value is Map) entry.key: asJsonMap(entry.value),
    },
    missed: {
      for (final entry
          in (json.readMap('missed') ?? const <String, Object?>{}).entries)
        if (entry.value case final List<Object?> names)
          entry.key: names.whereType<String>().toList(),
    },
    ended: {
      for (final id in json.readList('ended') ?? const <Object?>[])
        if (id is String) id,
    },
    readings: {
      for (final entry
          in (json.readMap('readings') ?? const <String, Object?>{}).entries)
        if (entry.value is Map) entry.key: asJsonMap(entry.value),
    },
    awaiting: {
      for (final entry
          in (json.readMap('awaiting') ?? const <String, Object?>{}).entries)
        if (entry.value is Map) entry.key: asJsonMap(entry.value),
    },
    syncedAt: json.readString('syncedAt'),
    unsent: [
      for (final answer in json.readList('unsent') ?? const <Object?>[])
        asJsonMap(answer),
    ],
  );

  final Map<String, Map<String, Object?>> lessons;

  /// Each lesson's run in progress, by lesson id: one id from its first answer
  /// to its last, kept through a stop, and a new one when it starts over. The
  /// server tells a first try by it.
  final Map<String, String> runs;

  /// The points the server gave each lesson's run so far, by lesson id:
  /// `{run, xp}`, for the lesson's end. A new run starts them over.
  final Map<String, Map<String, Object?>> points;

  /// Adds [xp] to [lessonId]'s run [run]; with no [run], to the run it has.
  void addPoints(String lessonId, String? run, int xp) {
    final kept = points[lessonId];
    final same = kept != null && (run == null || kept['run'] == run);
    points[lessonId] = {
      'run': run ?? kept?['run'],
      'xp': (same ? kept.readInt('xp') ?? 0 : 0) + xp,
    };
  }

  /// Lessons whose run began on another phone and carries on here: the
  /// questions answered there are done, and counted by neither way here.
  final Set<String> carried;

  /// The server's best run of each carried lesson, `{right, counted}`, as
  /// a reply gave it: its end shows that, the phone knowing only its own.
  final Map<String, Map<String, Object?>> bests;

  /// What each lesson's last completed run missed most, until its end shows
  /// it: the concepts' names.
  final Map<String, List<String>> missed;

  /// Lessons whose run ended on this phone: done here, their answers gone
  /// or not, until the server's map says where they stand.
  final Set<String> ended;

  /// A lesson's texts being answered, by lesson id: each text question's
  /// choices so far, `{questionId: {choices: {step: option}, hinted}}`.
  final Map<String, Map<String, Object?>> readings;

  /// Adds the choice of the text question [questionId]'s step [stepId]. Once
  /// each of [steps] has one, gives them all as one answer, and forgets them.
  ({ReadingDraft draft, bool hinted, List<ProblemReason> reports})? addChoice(
    String lessonId,
    String questionId, {
    required String stepId,
    required String optionId,
    required bool hinted,
    required List<String> steps,
  }) {
    final lesson = readings[lessonId] ??= {};
    final kept = lesson.readMap(questionId);
    final choices = {...?kept?.readMap('choices'), stepId: optionId};
    final anyHint = hinted || (kept?.readBool('hinted') ?? false);
    final given = [for (final step in steps) ?choices.readString(step)];
    if (given.length < steps.length) {
      lesson[questionId] = {...?kept, 'choices': choices, 'hinted': anyHint};
      return null;
    }
    lesson.remove(questionId);
    if (lesson.isEmpty) readings.remove(lessonId);
    final reasons = ProblemReason.values.asNameMap();
    return (
      draft: ReadingDraft(given),
      hinted: anyHint,
      reports: [
        for (final name in kept?.readList('reports') ?? const <Object?>[])
          ?reasons[name],
      ],
    );
  }

  /// A report on a text with questions still to answer: it names the text's
  /// whole answer, so it waits for it ([addChoice]).
  void addReport(String lessonId, String questionId, ProblemReason reason) {
    final lesson = readings[lessonId] ??= {};
    final kept = lesson.readMap(questionId);
    lesson[questionId] = {
      ...?kept,
      'reports': [...?kept?.readList('reports'), reason.name],
    };
  }

  /// Spoken answers the server has and the assistant hasn't judged yet, by the
  /// id the phone gave each: `{lessonId, questionId}`.
  final Map<String, Map<String, Object?>> awaiting;

  /// The server's own time at its last word on them, sent back to ask for what
  /// was judged since.
  String? syncedAt;

  /// `{id, kind, lessonId, request}`, in the order to send them.
  final List<Map<String, Object?>> unsent;

  ExerciseProgress progress(String lessonId) {
    final lesson = lessons[lessonId];
    if (lesson == null) return const ExerciseProgress();
    return ExerciseProgress(
      done: _ids(lesson.readList('done')),
      hinted: _ids(lesson.readList('hinted')),
      right: _ids(lesson.readList('right')),
      uncounted: _ids(lesson.readList('uncounted')),
      pending: _ids(lesson.readList('pending')),
      seconds: lesson.readInt('seconds') ?? 0,
    );
  }

  static Set<String> _ids(List<Object?>? ids) => {
    for (final id in ids ?? const <Object?>[]) ?id as String?,
  };

  void setProgress(String lessonId, ExerciseProgress progress) =>
      lessons[lessonId] = {
        'done': progress.done.toList(),
        'hinted': progress.hinted.toList(),
        'right': progress.right.toList(),
        'uncounted': progress.uncounted.toList(),
        'pending': progress.pending.toList(),
        'seconds': progress.seconds,
      };

  Map<String, Object?> toJson() => {
    'lessons': lessons,
    'runs': runs,
    'points': points,
    'carried': carried.toList(),
    'bests': bests,
    'missed': missed,
    'ended': ended.toList(),
    'readings': readings,
    'awaiting': awaiting,
    'syncedAt': syncedAt,
    'unsent': unsent,
  };
}
