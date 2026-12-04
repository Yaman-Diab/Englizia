import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';

/// The server's mistake bank (`GET /api/v1/app/mistake-bank`, docs/api/
/// concepts.md) put in the shape `ConceptBankModel` reads, which the mock's
/// bank and the copy kept on the phone have too.

/// Whether [json] is a bank as the server sends it.
bool isServerMistakeBank(Map<String, Object?> json) =>
    json['stations'] is Map && json['due'] is List;

/// The bank's concepts, and the silent ones' questions for a lesson's end.
Map<String, Object?> conceptBankFromServer(Map<String, Object?> json) {
  final media = json.readMap('media') ?? const <String, Object?>{};
  String? url(String? id) =>
      id == null ? null : media.readMap(id)?.readString('url');
  final stations = json.readMap('stations');
  return {
    // The server has no call for a report on a question yet.
    'reports': false,
    'stations': {
      'days': stations?.readList('days'),
      'wrongBackTo': stations?.readList('wrongBackTo'),
    },
    'due': [
      for (final concept in json.readList('due') ?? const <Object?>[])
        if (concept is Map) _due(concept.cast(), url),
    ],
    'later': [
      for (final concept in json.readList('later') ?? const <Object?>[])
        if (concept is Map)
          {..._name(concept.cast()), 'dueAt': concept['dueOn']},
    ],
    'mastered': [
      for (final concept in json.readList('mastered') ?? const <Object?>[])
        if (concept is Map) _name(concept.cast()),
    ],
    'silent': [
      for (final concept in json.readList('silent') ?? const <Object?>[])
        if (concept is Map)
          if (concept.cast<String, Object?>().readMap('question')
              case final question?)
            {
              'id': concept['conceptId'],
              'trackId': concept['trackId'],
              'question': serverQuestion(question, url),
            },
    ],
  };
}

Map<String, Object?> _name(Map<String, Object?> json) => {
  'id': json.readString('conceptId'),
  'ar': json.readString('nameAr'),
  'en': json.readString('nameEn'),
};

Map<String, Object?> _due(
  Map<String, Object?> json,
  String? Function(String?) url,
) {
  final mistake = json.readMap('lastMistake');
  final question = json.readMap('question');
  return {
    ..._name(json),
    'why': ?json.readString('descriptionAr'),
    'example': _example(json.readMap('example')),
    if (mistake != null)
      'wrong': {
        'answer': ?mistake.readString('text'),
        'lessonTitle': ?mistake.readString('from'),
      },
    'stations': json.readInt('stationsDone'),
    'repeats': json.readInt('errorCount'),
    'question': ?(question == null ? null : serverQuestion(question, url)),
  };
}

/// The right example, the words at `highlight`'s places (from 0, a word being
/// what lies between two spaces) strong.
List<Map<String, Object?>> _example(Map<String, Object?>? json) {
  final text = json?.readString('textEn');
  if (text == null || text.isEmpty) return const [];
  final strong = {
    for (final place in json?.readList('highlight') ?? const <Object?>[])
      if (place is int) place,
  };
  final words = text.split(' ');
  return [
    for (final (i, word) in words.indexed)
      {
        'text': i < words.length - 1 ? '$word ' : word,
        if (strong.contains(i)) 'strong': true,
      },
  ];
}
