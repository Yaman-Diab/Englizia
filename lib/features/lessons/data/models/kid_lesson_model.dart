import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/domain/entities/kid_lesson.dart';

// ASSUMPTION(api): this whole file is proposed (docs/api/lessons.md).

String _required(String? value) =>
    value ?? (throw const FormatException('Kids lesson: a field is missing'));

KidWord _word(Map<String, Object?> json) {
  final lit = json.readMap('lit');
  return KidWord(
    word: _required(json.readString('word')),
    // Empty for a sentence to say, or a written reply: no picture.
    image: _required(switch (json['image']) {
      final String image => image,
      _ => null,
    }),
    arabic: json.readString('ar') ?? '',
    audioUrl: json.readString('audio'),
    stretch: _stretch(json),
    lit: (
      start: lit?.readInt('start') ?? 0,
      length: lit?.readInt('length') ?? 1,
    ),
  );
}

Duration? _ms(int? value) =>
    value == null ? null : Duration(milliseconds: value);

KidStretch _stretch(Map<String, Object?> json) =>
    (from: _ms(json.readInt('fromMs')), to: _ms(json.readInt('toMs')));

KidLine _line(Map<String, Object?>? json) => KidLine(
  // Empty when a script's child speaks first: the character says nothing.
  text: _required(switch (json?['en']) {
    final String text => text,
    _ => null,
  }),
  audioUrl: json?.readString('audio'),
);

KidLine? _maybeLine(Map<String, Object?>? json) =>
    json == null ? null : _line(json);

List<KidTimedWord> _timed(List<Object?>? json) => [
  for (final word in json ?? const <Object?>[])
    KidTimedWord(
      _required(asJsonMap(word).readString('text')),
      Duration(milliseconds: asJsonMap(word).readInt('startMs') ?? 0),
    ),
];

KidStoryPage _page(Map<String, Object?> json) => KidStoryPage(
  image: _required(json.readString('image')),
  audioUrl: json.readString('audio'),
  stretch: _stretch(json),
  words: _timed(json.readList('words')),
  marked: [
    for (final word in json.readList('marked') ?? const <Object?>[])
      _word(asJsonMap(word)),
  ],
);

/// From a kids' lesson's package. Null when it has none, or can't be read. A
/// screen that can't be read is left out, and the rest show.
KidLesson? kidLessonFromJson(Map<String, Object?> lesson) {
  final json = lesson.readMap('kids');
  if (json == null) return null;
  final steps = <KidStep>[];
  for (final step in json.readList('steps') ?? const <Object?>[]) {
    try {
      final map = asJsonMap(step);
      final id = _required(map.readString('id'));
      final instruction = map.readString('instructionAudio');
      steps.add(switch (map.readString('kind')) {
        'word' => KidWordStep(
          id: id,
          instructionAudioUrl: instruction,
          word: _word(map.readMap('word') ?? const {}),
        ),
        'letter' => KidLetterStep(
          id: id,
          instructionAudioUrl: instruction,
          letter: _required(map.readString('letter')),
          lower: map.readString('lower'),
          videoUrl: map.readString('video'),
          videoLength: _ms(map.readInt('videoMs')),
          audioUrl: map.readString('audio'),
          words: [
            for (final word in map.readList('words') ?? const <Object?>[])
              _word(asJsonMap(word)),
          ],
        ),
        'question' => KidQuestionStep(id: id, instructionAudioUrl: instruction),
        'story' => KidStoryStep(
          id: id,
          instructionAudioUrl: instruction,
          pages: [
            for (final page in map.readList('pages') ?? const <Object?>[])
              _page(asJsonMap(page)),
          ],
        ),
        'song' => KidSongStep(
          id: id,
          instructionAudioUrl: instruction,
          videoUrl: map.readString('video'),
          videoLength: _ms(map.readInt('videoMs')),
          pictures: [
            for (final image in map.readList('pictures') ?? const <Object?>[])
              if (image is String) image,
          ],
          poster: map.readString('poster'),
          lines: [
            for (final line in map.readList('lines') ?? const <Object?>[])
              _timed(asJsonMap(line).readList('words')),
          ],
        ),
        'dialogue' => KidDialogueStep(
          id: id,
          instructionAudioUrl: instruction,
          echoInstructionAudioUrl: map.readString('echoInstructionAudio'),
          character: _word(map.readMap('character') ?? const {}),
          opening: _line(map.readMap('opening')),
          closing: _maybeLine(map.readMap('closing')),
          before: [
            for (final line in map.readList('before') ?? const <Object?>[])
              _line(asJsonMap(line)),
          ],
          echo: _maybeLine(map.readMap('echo')),
          replies: [
            for (final reply in map.readList('replies') ?? const <Object?>[])
              KidReply(
                word: _word(asJsonMap(reply).readMap('word') ?? const {}),
                answer: _maybeLine(asJsonMap(reply).readMap('answer')),
                echo: _line(asJsonMap(reply).readMap('echo')),
                suitable: asJsonMap(reply).readBool('suitable') ?? true,
              ),
          ],
        ),
        'speak' => KidSpeakStep(
          id: id,
          instructionAudioUrl: instruction,
          word: _word(map.readMap('word') ?? const {}),
          questionId: map.readString('questionId'),
          part: map.readInt('part') ?? 0,
          parts: map.readInt('parts') ?? 1,
        ),
        'rule' => KidRuleStep(
          id: id,
          instructionAudioUrl: instruction,
          lines: [
            for (final line in map.readList('lines') ?? const <Object?>[])
              if (asJsonMap(line) case final line)
                KidRuleLine(
                  text: _required(line.readString('en')),
                  arabic: line.readString('ar') ?? '',
                  audioUrl: line.readString('audio'),
                  marked: {
                    for (final index
                        in line.readList('marked') ?? const <Object?>[])
                      if (index is int) index,
                  },
                ),
          ],
        ),
        _ => throw const FormatException('Kids lesson: a step of no kind'),
      });
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Kids lesson: a step skipped');
    }
  }
  if (steps.isEmpty) return null;
  final voice = json.readMap('voice') ?? const {};
  return KidLesson(
    steps: steps,
    // A word that can't be pictured isn't shown at the end.
    words: [
      for (final word in json.readList('words') ?? const <Object?>[])
        if (word is Map && word['image'] is String) _word(word.cast()),
    ],
    voice: KidVoice(
      praise: voice.readString('praise'),
      tryAgain: voice.readString('tryAgain'),
      leave: voice.readString('leave'),
      done: voice.readString('done'),
    ),
  );
}
