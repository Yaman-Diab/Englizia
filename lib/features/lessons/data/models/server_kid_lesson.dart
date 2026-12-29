import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/domain/entities/kid_lesson.dart';

/// The templates the kids' screens ask, pressing being answering: choosing a
/// letter, a word or a picture, and matching. A sentence to say
/// (`repeat_sentence`, `shadowing`) is «كرّر بعدي» (FR-A15-03).
const _asked = {
  'multiple_choice',
  'picture_choice',
  'listen_choose',
  'matching',
};

/// A lesson of the server's as the kids' screens show it (docs/api/lessons.md,
/// question 3), in the `kids` shape `kid_lesson_model.dart` reads: its
/// letter's or rule's card, its words, its story or its written dialogue, then
/// each question they can ask. A
/// kids' track opens it there (`lessonPath`); no other screen reads it. Null
/// when none of it shows there.
Map<String, Object?>? kidsFromServer(
  Map<String, Object?> json,
  String? Function(String?) url,
) {
  final content = json.readMap('content') ?? const <String, Object?>{};
  final opening = switch (content.readString('type')) {
    'grammar_video' => [
      ?(_letter(content.readMap('letterCard'), url) ??
          _rule(content.readMap('ruleCard'), url)),
    ],
    'vocabulary' => _words(content, url),
    'interactive_text' => [?_story(content, url)],
    'interactive_video' => [?_song(content, url)],
    'conversation' => _dialogue(content, url),
    _ => const <Map<String, Object?>>[],
  };
  final steps = [
    ...opening,
    for (final question in json.readList('questions') ?? const <Object?>[])
      if (question is Map)
        if (question.cast<String, Object?>() case final question)
          if (_asked.contains(question['template']))
            {
              'kind': 'question',
              'id': question['versionId'],
              'instructionAudio': ?url(
                question.readString('instructionAudioMediaId'),
              ),
            }
          else
            ..._speak(question, url),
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

/// «كرّر بعدي» for a question to say: a screen for each of its sentences.
List<Map<String, Object?>> _speak(
  Map<String, Object?> question,
  String? Function(String?) url,
) {
  final body = question.readMap('body') ?? const <String, Object?>{};
  final sentences = switch (question.readString('template')) {
    'repeat_sentence' => [?body.readMap('sentence')],
    'shadowing' => [
      for (final sentence in body.readList('sentences') ?? const <Object?>[])
        if (sentence is Map) sentence.cast<String, Object?>(),
    ],
    _ => const <Map<String, Object?>>[],
  };
  final id = question.readString('versionId');
  if (id == null) return const [];
  return [
    for (final (part, sentence) in sentences.indexed)
      {
        'kind': 'speak',
        'id': '$id/$part',
        'questionId': id,
        'part': part,
        'parts': sentences.length,
        if (part == 0)
          'instructionAudio': ?url(
            question.readString('instructionAudioMediaId'),
          ),
        'word': {
          'word': sentence.readString('textEn'),
          'image': '',
          'ar': ?sentence.readString('textAr'),
          'audio': ?url(sentence.readString('audioMediaId')),
          'fromMs': ?sentence.readInt('startMs'),
          'toMs': ?sentence.readInt('endMs'),
        },
      },
  ];
}

/// «بطاقة القاعدة»: the rule's examples, each heard, the word that changes
/// marked; its summary is grammar, and a child is shown none.
Map<String, Object?>? _rule(
  Map<String, Object?>? card,
  String? Function(String?) url,
) {
  final lines = [
    for (final example in card?.readList('examples') ?? const <Object?>[])
      if (example is Map)
        if (example.cast<String, Object?>() case final example
            when example.readString('textEn') != null)
          {
            'en': example.readString('textEn'),
            'ar': ?example.readString('translationAr'),
            'audio': ?url(example.readString('audioMediaId')),
            'marked': [
              for (final index
                  in example.readList('highlight') ?? const <Object?>[])
                if (index is int) index,
            ],
          },
  ];
  if (lines.isEmpty) return null;
  return {'kind': 'rule', 'id': 'rule', 'lines': lines};
}

/// «حوار مكتوب»: a written (`scripted`) conversation's script, a screen for
/// each line the child says. The character's lines before it are said
/// first; a `repeat` line is said after its model, and a `choose` line is
/// a pick among pictures, one that doesn't suit answered by the character
/// before the child picks again. The script's last lines close the talk.
List<Map<String, Object?>> _dialogue(
  Map<String, Object?> content,
  String? Function(String?) url,
) {
  if (content.readString('mode') != 'scripted') return const [];
  final character = content.readMap('character');
  final name = character?.readString('name');
  if (name == null) return const [];
  Map<String, Object?> line(Map<String, Object?> json) => {
    'en': json.readString('textEn') ?? '',
    'audio': ?url(json.readString('audioMediaId')),
  };
  final steps = <Map<String, Object?>>[];
  var said = <Map<String, Object?>>[];
  for (final item in content.readList('script') ?? const <Object?>[]) {
    if (item is! Map) continue;
    final turn = item.cast<String, Object?>();
    if (turn.readString('speaker') == 'character') {
      said.add(line(turn));
      continue;
    }
    final instruction = url(
      turn.readMap('instruction')?.readString('audioMediaId'),
    );
    final choices = [
      for (final choice in turn.readList('choices') ?? const <Object?>[])
        if (choice is Map) choice.cast<String, Object?>(),
    ];
    final step = switch (turn.readString('kind')) {
      'repeat' when turn.readString('textEn') != null => {
        'echo': line(turn),
        'echoInstructionAudio': ?instruction,
      },
      'choose' when choices.isNotEmpty => {
        'instructionAudio': ?instruction,
        'replies': [
          for (final choice in choices)
            {
              'word': {
                'word': choice.readString('textEn'),
                'image': url(choice.readString('imageMediaId')) ?? '',
                'audio': ?url(choice.readString('audioMediaId')),
              },
              'echo': line(choice),
              'answer': ?switch (choice.readMap('reply')) {
                final reply? => line(reply),
                null => null,
              },
              'suitable': choice.readBool('suitable') ?? true,
            },
        ],
      },
      _ => null,
    };
    if (step == null) continue;
    steps.add({
      'kind': 'dialogue',
      'id': 'dialogue/${turn['id'] ?? steps.length}',
      'character': {
        'word': name,
        'image': url(character?.readString('avatarMediaId')) ?? '',
      },
      'before': said.length > 1 ? said.sublist(0, said.length - 1) : const [],
      'opening': said.lastOrNull ?? const {'en': ''},
      ...step,
    });
    said = [];
  }
  if (steps.isEmpty) return const [];
  // The scene, said before the first line; the script's last words close it.
  final intro = url(content.readMap('intro')?.readString('audioMediaId'));
  if (intro != null && steps.first['instructionAudio'] == null) {
    steps.first['instructionAudio'] = intro;
  }
  if (said.isNotEmpty) {
    steps.last['closing'] = {
      'en': said.map((line) => line['en']).join(' '),
      'audio': said.last['audio'],
    };
  }
  return steps;
}
