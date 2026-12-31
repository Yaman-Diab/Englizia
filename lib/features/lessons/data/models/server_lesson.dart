import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/server_kid_lesson.dart';

/// The server's lesson (`LessonContentDto`, docs/api/lessons.md) put in the
/// shape the app's readers take, so one reader serves it and the lesson types
/// the server doesn't have yet, which come from the mock in that shape.

/// Whether [json] is a lesson as the server sends it.
bool isServerLesson(Map<String, Object?> json) =>
    json['versionId'] is String && json['questions'] is List;

/// The server's templates, by the names the app's reader knows.
const _templates = {
  'multiple_choice': 'multipleChoice',
  'picture_choice': 'imageChoice',
  'listen_choose': 'listenChoose',
  'gap_choice': 'fillChoices',
  'word_order': 'wordOrder',
  'matching': 'matching',
  // From the app's 0.4.0 (`system/config`'s `templateMinVersions`).
  'listen_write': 'listenWrite',
  'gap_typing': 'fillTyped',
  'sentence_order': 'sentenceOrder',
  'spelling': 'spelling',
  'repeat_sentence': 'repeatSentence',
  'shadowing': 'shadowing',
  // From the app's 0.5.0.
  'translation': 'translation',
  'error_correction': 'errorCorrection',
  'dialogue_completion': 'dialogueCompletion',
  'reading_comprehension': 'reading',
  'speak_answer': 'speakAnswer',
};

/// The server's templates the app reads. Its version (`pubspec.yaml`) must
/// reach each one's least version, and stay under that of any other: a test
/// holds it to both.
Set<String> get serverTemplates => _templates.keys.toSet();

/// The keys the app adds to a lesson of the server's before it is read and
/// kept: what the lesson itself doesn't carry, asked for beside it.
abstract final class ServerLessonExtras {
  /// `system/config`'s `videoWatchPercent`, for a lesson that doesn't name its
  /// own (`completion.watchPercent`, N-42).
  static const watchPercent = 'appVideoWatchPercent';

  /// `GET …/lessons/{id}/resume`, as it came.
  static const resume = 'appResume';

  /// `system/config`'s `typoMinLetters`: how long a word must be for one
  /// slip in it to be forgiven.
  static const typoMinLetters = 'appTypoMinLetters';

  /// `system/config`'s `speechAcceptPercent`: the share of a sentence's words
  /// to hear.
  static const speechPercent = 'appSpeechAcceptPercent';

  /// `system/config`'s `xpValues`: what a right answer earns at the first
  /// try, and after a hint.
  static const xpFirstTry = 'appXpFirstTry';
  static const xpLater = 'appXpLater';

  /// `system/config`'s `aiEnabled.grading`: whether the assistant judges
  /// spoken answers. Off, a question that needs it isn't shown.
  static const aiGrading = 'appAiGrading';

  /// `system/config`'s `aiEnabled.explain`: whether «اشرح لي» is on.
  static const aiExplain = 'appAiExplain';

  /// How shadowing starts for this learner, by their level.
  static const shadowingMode = 'appShadowingMode';
}

/// `system/config`'s numbers a lesson is marked by and its assistant's
/// switches, under the keys the lesson is read with; what [config] lacks is
/// left out. [video]: the lesson has a video to watch.
Map<String, Object?> lessonMarking(
  Map<String, Object?>? config, {
  required bool video,
}) {
  final xp = config?.readMap('xpValues');
  final ai = config?.readMap('aiEnabled');
  return {
    if (video)
      ServerLessonExtras.watchPercent: ?config?.readInt('videoWatchPercent'),
    ServerLessonExtras.typoMinLetters: ?config?.readInt('typoMinLetters'),
    ServerLessonExtras.speechPercent: ?config?.readInt('speechAcceptPercent'),
    ServerLessonExtras.xpFirstTry: ?xp?.readInt('firstTryCorrect'),
    ServerLessonExtras.xpLater: ?xp?.readInt('laterCorrect'),
    ServerLessonExtras.aiGrading: ?ai?.readBool('grading'),
    ServerLessonExtras.aiExplain: ?ai?.readBool('explain'),
  };
}

/// The video a lesson of the server's has: a grammar lesson's own, or an
/// interactive video's. Null with none, or with one not ready yet.
String? serverVideoId(Map<String, Object?> json) {
  final content = json.readMap('content');
  final id = switch (content?.readString('type')) {
    'interactive_video' => content?.readMap('media')?.readString('mediaId'),
    _ => content?.readMap('video')?.readString('mediaId'),
  };
  final entry = id == null ? null : json.readMap('media')?.readMap(id);
  return entry?.readString('kind') == 'video' ? id : null;
}

/// How long a lesson's video is, from its entry in `media`.
int? serverVideoMs(Map<String, Object?> json) {
  final id = serverVideoId(json);
  return id == null
      ? null
      : json
            .readMap('media')
            ?.readMap(id)
            ?.readMap('video')
            ?.readInt('durationMs');
}

Map<String, Object?> lessonFromServer(Map<String, Object?> json) {
  final media = json.readMap('media') ?? const <String, Object?>{};
  String? url(String? id) =>
      id == null ? null : media.readMap(id)?.readString('url');
  final video = _video(json, url);
  final watching = video == null
      ? const <String, Object?>{}
      : {
          'requiredWatchPercent':
              json.readMap('completion')?.readInt('watchPercent') ??
              json.readInt(ServerLessonExtras.watchPercent) ??
              0,
          'watch': ?_watch(json),
        };
  return {
    'id': json.readString('id'),
    'version': json.readInt('versionNo'),
    'versionId': json.readString('versionId'),
    'title': json.readString('titleAr'),
    // A lesson's preview (N-8) doesn't name it.
    'trackId': ?json.readString('trackId'),
    'typoMinLetters': ?json.readInt(ServerLessonExtras.typoMinLetters),
    'speechPassPercent': ?json.readInt(ServerLessonExtras.speechPercent),
    'xpFirstTry': ?json.readInt(ServerLessonExtras.xpFirstTry),
    'xpLater': ?json.readInt(ServerLessonExtras.xpLater),
    'aiReviewEnabled': json.readBool(ServerLessonExtras.aiGrading) ?? false,
    'explainEnabled': json.readBool(ServerLessonExtras.aiExplain) ?? false,
    'bookRef': ?_bookPage(json.readMap('bookPages')),
    'content': ?_content(
      json.readMap('content'),
      json.readMap('presenter'),
      url,
      video,
      watching,
    ),
    'reader': ?_reader(
      json.readMap('content'),
      url,
      video,
      watching,
      json.readString(ServerLessonExtras.shadowingMode),
    ),
    'vocabulary': ?_vocabulary(json.readMap('content'), url),
    'kids': ?kidsFromServer(json, url),
    'exercises': [
      for (final question in json.readList('questions') ?? const <Object?>[])
        if (question is Map) _question(question.cast(), url),
    ],
  };
}

/// The addresses of a server lesson's pictures and clips, its video left out.
List<String> lessonMediaUrls(Map<String, Object?> json) {
  final video = serverVideoId(json);
  final media = json.readMap('media') ?? const <String, Object?>{};
  return [
    for (final id in media.keys)
      if (id != video) ?media.readMap(id)?.readString('url'),
  ];
}

/// A lesson's or a question's book page: the first of its pages, as the app
/// shows one.
Map<String, Object?>? _bookPage(Map<String, Object?>? pages) =>
    switch (pages?.readInt('from')) {
      final page? => {'page': page},
      null => null,
    };

/// The qualities of a lesson's video, from its entry's heights: the lowest,
/// the highest, and the middle one of three or more. One height is no
/// choice. A size under a megabyte isn't named.
List<Map<String, Object?>> _renditions(Map<String, Object?> json) {
  final id = serverVideoId(json);
  final sizes = <int, int?>{};
  final entry = id == null ? null : json.readMap('media')?.readMap(id);
  for (final one
      in entry?.readMap('video')?.readList('qualities') ?? const <Object?>[]) {
    if (one is! Map) continue;
    final height = one.cast<String, Object?>().readInt('height');
    if (height == null || height <= 0) continue;
    sizes[height] = one.cast<String, Object?>().readInt('sizeBytes');
  }
  final heights = sizes.keys.toList()..sort();
  if (heights.length < 2) return const [];
  Map<String, Object?> named(String quality, int height) {
    final megabytes = (sizes[height] ?? 0) / 1000000;
    return {
      'quality': quality,
      'height': height,
      if (megabytes >= 1) 'sizeMb': megabytes.round(),
    };
  }

  return [
    named('low', heights.first),
    if (heights.length > 2) named('medium', heights[heights.length ~/ 2]),
    named('high', heights.last),
  ];
}

/// A lesson's video in the app's shape. Its address isn't in the lesson: it
/// is asked for when the video plays, and runs out (`byLink`); that one
/// address plays each of its qualities (`renditions`). A grammar lesson's
/// `captions.vtt` is the WebVTT text itself.
Map<String, Object?>? _video(
  Map<String, Object?> json,
  String? Function(String?) url,
) {
  final id = serverVideoId(json);
  final length = serverVideoMs(json);
  if (id == null || length == null) return null;
  final content = json.readMap('content');
  final own = content?.readMap('video') ?? content?.readMap('media');
  return {
    'id': id,
    'durationMs': length,
    'byLink': true,
    'renditions': _renditions(json),
    'cover': ?url(own?.readString('posterMediaId')),
    'captions': vttCaptions(own?.readMap('captions')?.readString('vtt')),
  };
}

/// What the server kept of the learner's watching, on any phone: the share
/// watched, as one stretch from the start, and where it stopped.
Map<String, Object?>? _watch(Map<String, Object?> json) {
  final resume = json.readMap(ServerLessonExtras.resume);
  final percent = resume?.readMap('watch')?.readInt('percent') ?? 0;
  final position = resume?.readMap('position');
  final at = position?.readString('part') == 'content'
      ? position?.readInt('positionMs') ?? 0
      : 0;
  final length = serverVideoMs(json) ?? 0;
  if (percent <= 0 && at <= 0) return null;
  return {
    'videoId': serverVideoId(json),
    'positionSeconds': at ~/ 1000,
    'watched': [
      if (percent > 0) [0, length * percent.clamp(0, 100) ~/ 100000],
    ],
  };
}

final _vttTime = RegExp(
  r'(?:(\d+):)?(\d{2}):(\d{2})[.,](\d{3})\s*-->\s*(?:(\d+):)?(\d{2}):(\d{2})[.,](\d{3})',
);

/// A WebVTT text as the app's caption lines; one that can't be read gives
/// none, and the video plays without them.
List<Map<String, Object?>> vttCaptions(String? vtt) {
  int ms(String? h, String m, String s, String f) =>
      ((int.parse(h ?? '0') * 60 + int.parse(m)) * 60 + int.parse(s)) * 1000 +
      int.parse(f);
  final captions = <Map<String, Object?>>[];
  for (final block in (vtt ?? '').replaceAll('\r', '').split('\n\n')) {
    final lines = block.split('\n');
    final at = lines.indexWhere(_vttTime.hasMatch);
    if (at < 0) continue;
    final time = _vttTime.firstMatch(lines[at])!;
    final text = lines.skip(at + 1).join(' ').trim();
    if (text.isEmpty) continue;
    captions.add({
      'fromMs': ms(time[1], time[2]!, time[3]!, time[4]!),
      'toMs': ms(time[5], time[6]!, time[7]!, time[8]!),
      'ar': text,
    });
  }
  return captions;
}

Map<String, Object?>? _content(
  Map<String, Object?>? content,
  Map<String, Object?>? presenter,
  String? Function(String?) url,
  Map<String, Object?>? video,
  Map<String, Object?> watching,
) {
  final card = content?.readMap('ruleCard');
  if (content == null || card == null) return null;
  // A lesson said to have a video whose video isn't there yet comes with no
  // watch share, and the page says it can't be read.
  final withVideo = content.readBool('withVideo') ?? false;
  final teacher = presenter?.readString('displayName');
  return {
    if (teacher != null && teacher.trim().isNotEmpty)
      'teacher': {
        'name': teacher,
        'initial': ?presenter?.readString('initial'),
      },
    'summary': {
      'ar': card.readString('summaryAr'),
      'table': [
        for (final row in card.readList('forms') ?? const <Object?>[])
          if (row case [final String left, ...final rest])
            {
              'left': _marked(left),
              'right': _marked(rest.whereType<String>().join(' ')),
            },
      ],
      'examples': [
        for (final example in card.readList('examples') ?? const <Object?>[])
          if (example is Map) _example(example.cast(), url),
      ],
    },
    if (!withVideo) ...{'requiredWatchPercent': 0, 'exercisesOpen': true},
    if (withVideo && video != null) ...{'video': video, ...watching},
  };
}

/// A vocabulary lesson's cards (the backend's note N-1c), in their order: a
/// word, its kind, meaning, picture and sound, and an example where it has
/// one. A child's `introAudioMediaId` is the kids' screens' (`kids`).
Map<String, Object?>? _vocabulary(
  Map<String, Object?>? content,
  String? Function(String?) url,
) {
  if (content?.readString('type') != 'vocabulary') return null;
  return {
    'words': [
      for (final item in content?.readList('items') ?? const <Object?>[])
        if (item is Map)
          {
            'id': item['id'],
            'word': item['word'],
            'pos': ?item['pos'],
            'ar': item['textAr'],
            'image': ?url(
              item.cast<String, Object?>().readString('imageMediaId'),
            ),
            'audio': ?url(
              item.cast<String, Object?>().readString('wordAudioMediaId'),
            ),
            'example': ?_vocabularyExample(
              item.cast<String, Object?>().readMap('example'),
              url,
            ),
          },
    ],
  };
}

/// The example's words are what lies between its spaces, counted from 0:
/// `highlight` names those that are the word.
Map<String, Object?>? _vocabularyExample(
  Map<String, Object?>? example,
  String? Function(String?) url,
) {
  final text = example?.readString('textEn');
  if (example == null || text == null) return null;
  return {
    'tokens': [
      for (final (i, word) in text.split(' ').indexed)
        {'id': 't$i', 'text': word},
    ],
    'ar': ?example.readString('translationAr'),
    'audio': ?url(example.readString('audioMediaId')),
    'highlight': [
      for (final index in example.readList('highlight') ?? const <Object?>[])
        if (index is int) 't$index',
    ],
  };
}

/// The server's span kinds, by the names the app's reader knows.
const _spanKinds = {
  'word': 'word',
  'phrasal_verb': 'phrasalVerb',
  'expression': 'idiom',
};

/// An interactive text (the backend's note B-21): one sound for the lesson,
/// each sentence and word with its time in it, and the spans a sentence
/// marks. A sentence may come with no translation. An interactive video is
/// the same over its video's time. Saving a span's word isn't connected yet,
/// so the reader offers none.
Map<String, Object?>? _reader(
  Map<String, Object?>? content,
  String? Function(String?) url,
  Map<String, Object?>? video,
  Map<String, Object?> watching,
  String? shadowingMode,
) {
  final type = content?.readString('type');
  // An interactive video with no video yet can't be shown.
  if (type != 'interactive_text' &&
      !(type == 'interactive_video' && video != null)) {
    return null;
  }
  final media = content?.readMap('media');
  final sentences = [
    for (final sentence in content?.readList('sentences') ?? const <Object?>[])
      if (sentence is Map) sentence.cast<String, Object?>(),
  ];
  return {
    'shadowingMode': ?shadowingMode,
    if (type == 'interactive_video') ...{
      'video': video,
      ...watching,
    } else
      'audio': {
        'url': url(media?.readString('mediaId')),
        'durationMs': media?.readInt('durationMs'),
      },
    'sentences': [
      for (final sentence in sentences)
        {
          'id': sentence.readString('id'),
          'ar': ?sentence.readString('textAr'),
          'speaker': ?sentence.readString('speaker'),
          'image': ?url(sentence.readString('imageMediaId')),
          'shadowing': sentence.readBool('shadowing') ?? false,
          'words': sentence.readList('tokens'),
        },
    ],
    'spans': [
      for (final sentence in sentences)
        for (final span in sentence.readList('spans') ?? const <Object?>[])
          if (span is Map)
            {
              'id': span['id'],
              'sentenceId': sentence.readString('id'),
              'wordIds': span['tokenIds'],
              'kind': _spanKinds[span['kind']] ?? span['kind'],
              'base': span['lemma'],
              'ar': span['textAr'],
              'note': ?span['noteAr'],
            },
    ],
  };
}

final _mark = RegExp(r'\[([^\]]*)\]');

/// "play[s]": the letters between brackets are the ones the rule is about.
List<Map<String, Object?>> _marked(String text) {
  final parts = <Map<String, Object?>>[];
  var from = 0;
  for (final match in _mark.allMatches(text)) {
    if (match.start > from) {
      parts.add({'text': text.substring(from, match.start)});
    }
    parts.add({'text': match.group(1), 'marked': true});
    from = match.end;
  }
  if (from < text.length) parts.add({'text': text.substring(from)});
  return parts;
}

/// `highlight` counts the sentence's words from 0, split at its spaces. Words
/// that follow one another the same way make one part.
Map<String, Object?> _example(
  Map<String, Object?> json,
  String? Function(String?) url,
) {
  final words = (json.readString('textEn') ?? '').split(' ');
  final strong = {
    for (final index in json.readList('highlight') ?? const <Object?>[])
      if (index is int) index,
  };
  final parts = <Map<String, Object?>>[];
  for (final (i, word) in words.indexed) {
    final marked = strong.contains(i);
    final last = parts.lastOrNull;
    if (last == null) {
      parts.add({'text': word, if (marked) 'strong': true});
    } else if ((last['strong'] == true) == marked) {
      last['text'] = '${last['text']} $word';
    } else if (marked) {
      // The space between a plain part and a marked one stays plain.
      last['text'] = '${last['text']} ';
      parts.add({'text': word, 'strong': true});
    } else {
      parts.add({'text': ' $word'});
    }
  }
  return {
    'en': parts,
    'ar': json.readString('translationAr'),
    'audio': ?url(json.readString('audioMediaId')),
  };
}

/// A unit test's questions (B-33b), in the shape a lesson's take: they come
/// with no `answerKey`, hint or explanation, and in the learner's own order,
/// which the answer is given in. The app's reader needs a key, so each gets
/// one that keeps the cards where they came: the first options or cards.
/// Nothing marks them on the phone; the server does.
Map<String, Object?> unitTestQuestion(
  Map<String, Object?> json,
  String? Function(String?) url,
) {
  final body = json.readMap('body') ?? const <String, Object?>{};
  final chips = [
    for (final chip in body.readList('chips') ?? const <Object?>[])
      if (chip is String) chip,
  ];
  final options = body.readList('options') ?? const <Object?>[];
  final firstOption = options.isEmpty
      ? null
      : asJsonMap(options.first).readString('id');
  final key = switch (json.readString('template')) {
    'gap_choice' => {
      'gaps': chips.take(body.readInt('gapCount') ?? 1).toList(),
    },
    'word_order' => {
      'chips': chips.take(1).toList(),
      'alternatives': const <Object?>[],
    },
    'matching' => {
      'pairs': [
        for (var i = 0; i < (body.readList('left')?.length ?? 0); i++) i,
      ],
    },
    // A typed answer has nothing to stand for its key.
    'listen_write' || 'gap_typing' || 'translation' => {
      'answers': const ['?'],
      'typoTolerance': false,
    },
    // The sentences come in the learner's own order.
    'sentence_order' => {'sentences': body.readList('sentences')},
    // As many slots as the word has letters; which, the server knows.
    'spelling' => {
      'answers': ['?' * (body.readInt('letterCount') ?? 1)],
    },
    'error_correction' => {'wordIndex': 0, 'optionId': firstOption},
    'reading_comprehension' => {
      'choices': [
        for (final item in body.readList('items') ?? const <Object?>[])
          if (asJsonMap(item).readList('options') case [final first, ...])
            asJsonMap(first).readString('id'),
      ],
    },
    _ => {'optionId': firstOption},
  };
  return {
    ..._question({...json, 'answerKey': key}, url),
    'keepOrder': true,
  };
}

/// A lesson of the server's from a unit test: the app's reader takes it.
Map<String, Object?> lessonFromUnitTest(Map<String, Object?> json) {
  final media = json.readMap('media') ?? const <String, Object?>{};
  String? url(String? id) =>
      id == null ? null : media.readMap(id)?.readString('url');
  return {
    'id': json.readString('id'),
    'version': json.readInt('versionNo') ?? 1,
    'versionId': json.readString('versionId'),
    'exercises': [
      for (final question in json.readList('questions') ?? const <Object?>[])
        if (question is Map) unitTestQuestion(question.cast(), url),
    ],
  };
}

/// One question of the server's outside a lesson, as a concept's in the
/// mistake bank: the lessons' own shape, its files by [url].
Map<String, Object?> serverQuestion(
  Map<String, Object?> json,
  String? Function(String?) url,
) => _question(json, url);

/// A question's id is its version's: the server knows no other, and an answer
/// names it (`questionVersionId`).
Map<String, Object?> _question(
  Map<String, Object?> json,
  String? Function(String?) url,
) {
  final template = json.readString('template');
  final body = json.readMap('body') ?? const <String, Object?>{};
  final key = json.readMap('answerKey') ?? const <String, Object?>{};
  final hint = json.readString('hintAr');
  final explanation = json.readString('explanationAr');
  return {
    'id': json.readString('versionId'),
    'template': _templates[template] ?? template,
    'instructionAr': json.readString('instructionAr'),
    'bookRef': ?_bookPage(json.readMap('bookPages')),
    if (hint != null) 'hint': {'ar': hint},
    if (explanation != null) 'explanation': {'ar': explanation},
    ...switch (template) {
      'multiple_choice' => {
        'prompt': {'en': body.readString('prompt')},
        'options': _options(body, url),
        'answer': key.readString('optionId'),
      },
      'picture_choice' => {
        'prompt': {
          'en': body.readString('prompt'),
          'audio': ?url(body.readString('promptAudioMediaId')),
        },
        'options': _options(body, url),
        'answer': key.readString('optionId'),
      },
      'listen_choose' => {
        'prompt': {
          'audio': ?url(body.readString('audioMediaId')),
          'transcript': ?body.readString('transcript'),
        },
        'options': _options(body, url),
        'answer': key.readString('optionId'),
      },
      'gap_choice' => _gaps(body, key),
      'word_order' => _order(body, key),
      'matching' => _pairs(body, key, url),
      // The sentence said; its text shows after the answer only.
      'listen_write' => {
        'prompt': {
          'audio': ?url(body.readString('audioMediaId')),
          'transcript': ?body.readString('transcript'),
        },
        'accepted': _strings(key.readList('answers')),
        'typoTolerance': key.readBool('typoTolerance') ?? true,
      },
      // One `___`, and the base word for its brackets, when there is one.
      'gap_typing' => {
        'prompt': {
          'en': body.readString('sentence'),
          'baseWord': ?body.readString('baseWord'),
        },
        'accepted': _strings(key.readList('answers')),
        'typoTolerance': key.readBool('typoTolerance') ?? false,
        // ASSUMPTION(api): with the sentence in the question's content; the
        // contract (6.23) names the field and not its place.
        'answerMaxLength': ?body.readInt('answerMaxLength'),
      },
      // In their right order; the app shows them in the learner's own.
      'sentence_order' => {
        'sentences': _strings(
          key.readList('sentences') ?? body.readList('sentences'),
        ),
      },
      // The letters come in an order that is the word's own, and stay so.
      'spelling' => {
        'word': _strings(key.readList('answers')).firstOrNull,
        'letters': _strings(body.readList('letters')),
        'image': ?url(body.readString('imageMediaId')),
        'prompt': {'audio': ?url(body.readString('audioMediaId'))},
      },
      'repeat_sentence' => _sentenceToSay(body.readMap('sentence'), url),
      // Sentences of the unit's readers, each with its words' times.
      'shadowing' => {
        'mode': ?body.readString('mode'),
        'sourceLessonId': ?_oneSource(body.readList('sentences')),
        'sentences': [
          for (final (i, sentence)
              in (body.readList('sentences') ?? const <Object?>[]).indexed)
            if (sentence is Map) _shadowed(sentence.cast(), i, url),
        ],
      },
      'translation' => {
        'prompt': {'ar': body.readString('sentenceAr')},
        'accepted': _strings(key.readList('answers')),
        'typoTolerance': key.readBool('typoTolerance') ?? true,
      },
      'error_correction' => _correction(body, key),
      'dialogue_completion' => _dialogue(body, key, url),
      'reading_comprehension' => _passage(json, body, key, url),
      // Nothing of the model answer shows: the assistant's own better way does.
      'speak_answer' => {
        'prompt': {
          'en': body.readString('promptEn'),
          'audio': ?url(body.readString('promptAudioMediaId')),
        },
        'allowTyping': body.readBool('allowTyping') ?? true,
      },
      _ => const <String, Object?>{},
    },
  };
}

/// A sentence with one wrong word. The server names the word by its place and
/// the correction by its id, so `options` stays beside the app's own shape for
/// the answer to be put back in those terms.
Map<String, Object?> _correction(
  Map<String, Object?> body,
  Map<String, Object?> key,
) {
  final options = [
    for (final option in body.readList('options') ?? const <Object?>[])
      if (option is Map) option.cast<String, Object?>(),
  ];
  final right = key.readString('optionId');
  final place = key.readInt('wordIndex');
  return {
    'prompt': {
      'tokens': [
        for (final (i, word) in _strings(body.readList('words')).indexed)
          {'id': 't$i', 'text': word},
      ],
    },
    'wrongTokenId': ?(place == null ? null : 't$place'),
    'correction': options
        .where((option) => option['id'] == right)
        .firstOrNull
        ?.readString('text'),
    'distractors': [
      for (final option in options)
        if (option['id'] != right) {'text': option['text']},
    ],
    'options': options,
  };
}

// The learner's line to fill is the one `learner` line with no `text` (the
// backend's note N-15).
Map<String, Object?> _dialogue(
  Map<String, Object?> body,
  Map<String, Object?> key,
  String? Function(String?) url,
) {
  final character = body.readMap('character');
  return {
    'character': {
      'name': character?.readString('name'),
      'avatar': ?url(character?.readString('imageMediaId')),
    },
    'lines': [
      for (final line in body.readList('lines') ?? const <Object?>[])
        if (line is Map)
          {
            'speaker': line['speaker'] == 'learner' ? 'student' : 'character',
            'text': ?line['text'],
          },
    ],
    'options': _options(body, url),
    'answer': key.readString('optionId'),
  };
}

/// A text and its questions: steps of their own in the app, each with an id
/// made of the whole question's and its place, and one question to the
/// server. The whole question's hint and explanation serve each of them, where
/// it has none of its own.
Map<String, Object?> _passage(
  Map<String, Object?> json,
  Map<String, Object?> body,
  Map<String, Object?> key,
  String? Function(String?) url,
) {
  final passage = body.readMap('passage');
  final id = json.readString('versionId');
  final hint = json.readString('hintAr');
  final choices = key.readList('choices') ?? const <Object?>[];
  return {
    'title': ?passage?.readString('titleEn'),
    'passage': passage?.readString('textEn'),
    'audio': ?url(passage?.readString('audioMediaId')),
    'questions': [
      for (final (i, item)
          in (body.readList('items') ?? const <Object?>[]).indexed)
        if (item is Map)
          {
            'id': '$id#$i',
            'prompt': {'en': item['prompt']},
            'options': _options(item.cast(), url),
            'answer': ?choices.elementAtOrNull(i),
            if (hint != null) 'hint': {'ar': hint},
            if (item['explanationAr'] ?? json.readString('explanationAr')
                case final String explanation)
              'explanation': {'ar': explanation},
          },
    ],
  };
}

/// The lesson a shadowing question's sentences are all from; none when they
/// are from more than one.
String? _oneSource(List<Object?>? sentences) {
  final lessons = {
    for (final sentence in sentences ?? const <Object?>[])
      if (sentence is Map)
        sentence
            .cast<String, Object?>()
            .readMap('source')
            ?.readString('lessonId'),
  };
  return lessons.length == 1 ? lessons.single : null;
}

/// One of a shadowing question's sentences: where it is in its lesson's
/// sound, and each word's time there, by which it is lit.
Map<String, Object?> _shadowed(
  Map<String, Object?> sentence,
  int place,
  String? Function(String?) url,
) => {
  'id': sentence.readMap('source')?.readString('itemId') ?? 's$place',
  'ar': ?sentence.readString('textAr'),
  'audio': ?url(sentence.readString('audioMediaId')),
  'words': [
    for (final (i, word)
        in (sentence.readList('words') ?? const <Object?>[]).indexed)
      if (word is Map)
        {
          'id': 'w$i',
          'text': word['text'],
          'startMs': word['startMs'],
          'endMs': word['endMs'],
        },
  ],
};

/// A sentence to say: one written for the question, with its own sound, or a
/// reader's, which is a stretch of its lesson's whole sound.
Map<String, Object?> _sentenceToSay(
  Map<String, Object?>? sentence,
  String? Function(String?) url,
) => {
  'source': {
    'text': sentence?.readString('textEn'),
    'ar': ?sentence?.readString('textAr'),
    'audio': ?url(sentence?.readString('audioMediaId')),
    'startMs': ?sentence?.readInt('startMs'),
    'endMs': ?sentence?.readInt('endMs'),
  },
};

List<Map<String, Object?>> _options(
  Map<String, Object?> body,
  String? Function(String?) url,
) => [
  for (final option in body.readList('options') ?? const <Object?>[])
    if (option is Map)
      {
        'id': option['id'],
        'text': ?option['text'],
        'image': ?url(
          option.cast<String, Object?>().readString('imageMediaId'),
        ),
      },
];

List<String> _strings(List<Object?>? values) => [
  for (final value in values ?? const <Object?>[])
    if (value is String) value,
];

/// What is in [all] and not among [used], each as often as it is left over:
/// the cards that belong to no answer.
List<Map<String, Object?>> _extra(List<String> all, List<String> used) {
  final left = [...used];
  return [
    for (final text in all)
      if (!left.remove(text)) {'text': text},
  ];
}

Map<String, Object?> _gaps(
  Map<String, Object?> body,
  Map<String, Object?> key,
) {
  final gaps = _strings(key.readList('gaps'));
  return {
    'prompt': {'en': body.readString('sentence')},
    'blanks': [
      for (final gap in gaps) {'answer': gap},
    ],
    'distractors': _extra(_strings(body.readList('chips')), gaps),
  };
}

Map<String, Object?> _order(
  Map<String, Object?> body,
  Map<String, Object?> key,
) {
  final chips = _strings(key.readList('chips'));
  return {
    'meaningAr': body.readString('meaningAr'),
    'answer': chips.join(' '),
    'chips': chips,
    // Each comes as its words, ready to compare.
    'alternatives': [
      for (final alternative in key.readList('alternatives') ?? const [])
        if (alternative is List) _strings(alternative).join(' '),
    ],
    'distractors': _extra(_strings(body.readList('chips')), chips),
  };
}

/// `answerKey.pairs[i]` is the place in `right` of what goes with `left[i]`.
/// It stays on each pair (`rightIndex`), as an answer is sent in those places.
Map<String, Object?> _pairs(
  Map<String, Object?> body,
  Map<String, Object?> key,
  String? Function(String?) url,
) {
  final pictures = body.readString('rightKind') == 'image';
  final left = _strings(body.readList('left'));
  final right = body.readList('right') ?? const <Object?>[];
  final places = key.readList('pairs') ?? const <Object?>[];
  return {
    'kind': pictures ? 'image' : 'text',
    'pairs': [
      for (final (i, word) in left.indexed)
        if (i < places.length)
          if (places[i] case final int place
              when place >= 0 && place < right.length)
            if (right[place] case final Map<Object?, Object?> other)
              {
                'left': word,
                'rightIndex': place,
                if (pictures) ...{
                  'rightImage': ?url(
                    other.cast<String, Object?>().readString('imageMediaId'),
                  ),
                  'rightAlt': ?other['text'],
                } else
                  'right': other['text'],
              },
    ],
  };
}
