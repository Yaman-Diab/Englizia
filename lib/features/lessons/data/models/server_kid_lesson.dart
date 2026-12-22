import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/domain/entities/kid_lesson.dart';

/// The templates the kids' screens ask, pressing being answering: choosing a
/// letter, a word or a picture, and matching.
const _asked = {
  'multiple_choice',
  'picture_choice',
  'listen_choose',
  'matching',
};

/// A lesson of the server's as the kids' screens show it (docs/api/lessons.md,
/// question 3), in the `kids` shape `kid_lesson_model.dart` reads: its
/// letter's card, its words or its story, then each question they can ask. A
/// kids' track opens it there (`lessonPath`); no other screen reads it. Null
/// when none of it shows there.
Map<String, Object?>? kidsFromServer(
  Map<String, Object?> json,
  String? Function(String?) url,
) {
  final content = json.readMap('content') ?? const <String, Object?>{};
  final opening = switch (content.readString('type')) {
    'grammar_video' => [?_letter(content.readMap('letterCard'), url)],
    'vocabulary' => _words(content, url),
    'interactive_text' => [?_story(content, url)],
    'interactive_video' => [?_song(content, url)],
    _ => const <Map<String, Object?>>[],
  };
  final steps = [
    ...opening,
    for (final question in json.readList('questions') ?? const <Object?>[])
      if (question is Map && _asked.contains(question['template']))
        {
          'kind': 'question',
          'id': question['versionId'],
          'instructionAudio': ?url(
            question.cast<String, Object?>().readString(
              'instructionAudioMediaId',
            ),
          ),
        },
  ];
  if (steps.isEmpty) return null;
  return {
    'steps': steps,
    // The pictured words at its end: the letter's, or the lesson's own.
    'words': [
      for (final step in opening) ...[
        ...?step['words'] as List<Object?>?,
        ?step['word'],
      ],
    ],
  };
}

/// «بطاقة الحرف» (N-31): its two cases, its voice, and one to four words that
/// start with it, their first letters lit where the server says.
Map<String, Object?>? _letter(
  Map<String, Object?>? card,
  String? Function(String?) url,
) {
  if (card == null) return null;
  return {
    'kind': 'letter',
    'id': 'letter',
    'letter': card.readString('upper'),
    'lower': card.readString('lower'),
    'audio': ?url(card.readString('audioMediaId')),
    'words': [
      for (final word in card.readList('words') ?? const <Object?>[])
        if (word is Map && _pictured(word.cast(), url))
          _letterWord(word.cast(), url),
    ],
  };
}

Map<String, Object?> _letterWord(
  Map<String, Object?> word,
  String? Function(String?) url,
) {
  final lit = word.readMap('highlight');
  return {
    'word': word.readString('text'),
    'image': ?url(word.readString('imageMediaId')),
    'audio': ?url(word.readString('audioMediaId')),
    if (lit != null)
      'lit': {'start': lit.readInt('start'), 'length': lit.readInt('length')},
  };
}

/// «بطاقة الكلمة»: a card for each pictured word, its «هذه تفاحة» said as
/// it shows.
List<Map<String, Object?>> _words(
  Map<String, Object?> content,
  String? Function(String?) url,
) => [
  for (final item in content.readList('items') ?? const <Object?>[])
    if (item is Map && _pictured(item.cast(), url))
      {
        'kind': 'word',
        'id': item['id'],
        'instructionAudio': ?url(
          item.cast<String, Object?>().readString('introAudioMediaId'),
        ),
        'word': {
          'word': item['word'],
          'image': ?url(
            item.cast<String, Object?>().readString('imageMediaId'),
          ),
          'ar': ?item['textAr'],
          'audio': ?url(
            item.cast<String, Object?>().readString('wordAudioMediaId'),
          ),
        },
      },
];

/// «أنشودة»: a kids' interactive video is its song, each sentence a line
/// lit word by word on the video's clock, its still in the video's place.
/// The video itself has no address in the lesson: the kids' screen asks for
/// it as it plays, as the learners' player does. None with no timed word.
Map<String, Object?>? _song(
  Map<String, Object?> content,
  String? Function(String?) url,
) {
  final media = content.readMap('media');
  final lines = [
    for (final sentence in content.readList('sentences') ?? const <Object?>[])
      if (sentence is Map)
        [
          for (final token
              in sentence.cast<String, Object?>().readList('tokens') ??
                  const <Object?>[])
            if (token is Map)
              if (token.cast<String, Object?>() case final token
                  when token.readInt('startMs') != null)
                {
                  'text': token.readString('text'),
                  'startMs': token.readInt('startMs'),
                },
        ],
  ].where((line) => line.isNotEmpty).toList();
  if (lines.isEmpty) return null;
  return {
    'kind': 'song',
    'id': 'song',
    'videoMs': ?media?.readInt('durationMs'),
    'poster': ?url(media?.readString('posterMediaId')),
    'lines': [
      for (final words in lines) {'words': words},
    ],
  };
}

/// «قصة مصوّرة» (question 5): a page for each sentence, its picture, its
/// stretch of the lesson's one sound, and its words lit by their times. A
/// span's words open its card: the page's picture, and the span's sound. A
/// text with a sentence unpictured is a learner's, and isn't a story.
Map<String, Object?>? _story(
  Map<String, Object?> content,
  String? Function(String?) url,
) {
  final audio = url(content.readMap('media')?.readString('mediaId'));
  final sentences = [
    for (final sentence in content.readList('sentences') ?? const <Object?>[])
      if (sentence is Map) sentence.cast<String, Object?>(),
  ];
  if (sentences.isEmpty || !sentences.every((s) => _pictured(s, url))) {
    return null;
  }
  final pages = [for (final sentence in sentences) _page(sentence, audio, url)];
  return {'kind': 'story', 'id': 'story', 'pages': pages};
}

Map<String, Object?> _page(
  Map<String, Object?> sentence,
  String? audio,
  String? Function(String?) url,
) {
  final start = sentence.readInt('startMs') ?? 0;
  final image = url(sentence.readString('imageMediaId'));
  final tokens = {
    for (final token in sentence.readList('tokens') ?? const <Object?>[])
      if (token is Map) token['id']: token.cast<String, Object?>(),
  };
  return {
    'image': ?image,
    'audio': ?audio,
    'fromMs': start,
    'toMs': ?sentence.readInt('endMs'),
    'words': [
      for (final token in tokens.values)
        {
          'text': token.readString('text'),
          'startMs': (token.readInt('startMs') ?? start) - start,
        },
    ],
    'marked': [
      for (final span in sentence.readList('spans') ?? const <Object?>[])
        if (span is Map) ..._marked(span.cast(), tokens, image, audio),
    ],
  };
}

/// Whether [json]'s `imageMediaId` names a picture the lesson has.
bool _pictured(Map<String, Object?> json, String? Function(String?) url) =>
    url(json.readString('imageMediaId')) != null;

/// A span's card, opened from each of its words.
List<Map<String, Object?>> _marked(
  Map<String, Object?> span,
  Map<Object?, Map<String, Object?>> tokens,
  String? image,
  String? audio,
) {
  final words = [
    for (final id in span.readList('tokenIds') ?? const <Object?>[])
      ?tokens[id],
  ];
  if (words.isEmpty) return const [];
  return [
    for (final word in words)
      {
        'word': KidStoryPage.plainWord(word.readString('text') ?? ''),
        'image': ?image,
        'ar': ?span.readString('textAr'),
        'audio': ?audio,
        'fromMs': ?words.first.readInt('startMs'),
        'toMs': ?words.last.readInt('endMs'),
      },
  ];
}
