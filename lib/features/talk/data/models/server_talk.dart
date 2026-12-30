import 'package:englizia/core/network/json_reader.dart';

/// The server's conversations (docs/api/talk.md) in the shapes the app's
/// readers take (`talk_model.dart`), which the mock's files have too.

List<Map<String, Object?>> _maps(Map<String, Object?>? json, String key) => [
  for (final item in json?.readList(key) ?? const <Object?>[])
    if (item is Map) item.cast<String, Object?>(),
];

/// What a scenario starts as for this learner now (`start.mode`): a
/// conversation with the assistant, or a written one, its own or the one
/// that stands in for the assistant. Null when nothing can start.
String? _kindOf(Map<String, Object?>? start) =>
    switch (start?.readString('mode')) {
      'ai' => 'ai',
      'scripted' || 'fallback' => 'written',
      _ => null,
    };

/// `ConversationListDto`, the tab's. A scenario that can't start is hidden
/// (S §8.6), unless it only waits for tomorrow's conversations.
Map<String, Object?> homeFromServer(Map<String, Object?> list) {
  final quota = list.readMap('aiQuota');
  return {
    if (quota != null)
      'quota': {'left': quota.readInt('left'), 'total': quota.readInt('limit')},
    'units': [
      for (final unit in _maps(list, 'units'))
        if (_cards(unit) case final cards when cards.isNotEmpty)
          {
            'number': unit.readInt('unitNo'),
            'title': unit.readString('titleAr'),
            'scenarios': cards,
          },
    ],
  };
}

List<Map<String, Object?>> _cards(Map<String, Object?> unit) => [
  for (final scenario in _maps(unit, 'scenarios'))
    if (scenario.readMap('start') case final start)
      if (_kindOf(start) ??
              (start?.readString('reason') == 'daily_limit' ? 'ai' : null)
          case final kind?)
        {
          'id': scenario.readString('lessonId'),
          'title': scenario.readString('titleAr'),
          'character': scenario.readMap('character'),
          'tasks': scenario.readInt('missionCount'),
          'kind': kind,
          'bestDone': ?scenario.readMap('best')?.readInt('missionsDone'),
          if (unit.readString('state') == 'locked')
            'unlockUnit': unit.readInt('unitNo'),
        },
];

/// How the scenario of lesson [lessonId] starts now, from the tab's list.
Map<String, Object?>? startFromServer(
  Map<String, Object?> list,
  String lessonId,
) => _maps(list, 'units')
    .expand((unit) => _maps(unit, 'scenarios'))
    .where((scenario) => scenario.readString('lessonId') == lessonId)
    .firstOrNull
    ?.readMap('start');

/// A conversation lesson (`LessonDto` with `ConversationLessonDto`) as what a
/// conversation starts from. [start] is how it starts now; a lesson the list
/// doesn't have starts as it was written. With [voiceLine] (N-39: the server
/// makes voices), a sentence the team recorded no sound for is said by the
/// server's voice of its line (`voice-lines/{lineId}`, contract §6.3).
Map<String, Object?> scenarioFromServer(
  Map<String, Object?> lesson, {
  Map<String, Object?>? start,
  String Function(String lessonId, String versionId, String lineId)? voiceLine,
}) {
  final content = lesson.readMap('content') ?? const {};
  final media = lesson.readMap('media') ?? const <String, Object?>{};
  final lessonId = lesson.readString('id');
  final versionId = lesson.readString('versionId');
  String? url(String? id) =>
      id == null ? null : media.readMap(id)?.readString('url');
  String? voiced(String? lineId) =>
      voiceLine == null ||
          lineId == null ||
          lessonId == null ||
          versionId == null
      ? null
      : voiceLine(lessonId, versionId, lineId);
  Map<String, Object?> line(Map<String, Object?>? json, [String? lineId]) => {
    'en': json?.readString('textEn') ?? '',
    'ar': ?json?.readString('textAr'),
    'audioUrl':
        ?(url(json?.readString('audioMediaId')) ??
        ((json?.readString('textEn') ?? '').trim().isEmpty
            ? null
            : voiced(lineId))),
  };

  final character = content.readMap('character');
  final own = content.readString('mode') == 'ai' ? 'ai' : 'written';
  final kind = start == null ? own : _kindOf(start);
  final written = (kind ?? own) == 'written';
  final script = _maps(content, 'script');
  // A written dialogue has its own first lines, the opening line among them.
  final openingLine = line(content.readMap('openingLine'), 'opening');
  final opening = written
      ? script
            .takeWhile(_characterSpeaks)
            .map((turn) => line(turn, turn.readString('id')))
            .toList()
      : const <Map<String, Object?>>[];
  return {
    'id': lesson.readString('id'),
    'versionId': lesson.readString('versionId'),
    'title': lesson.readString('titleAr'),
    'kind': kind ?? own,
    // The server tells a stand-in's run from a written scenario's.
    'standIn': written && own == 'ai',
    'canStart': kind != null,
    'character': {
      'name': character?.readString('name'),
      'descriptionAr': ?character?.readString('descriptionAr'),
      'avatarUrl': ?url(character?.readString('avatarMediaId')),
    },
    'intro': line(content.readMap('intro'), 'intro'),
    // 11.02 says the character's voice is made by the assistant (§6.4).
    if (voiceLine != null) 'aiVoice': true,
    'roleAr': ?content.readMap('studentRole')?.readString('textAr'),
    'tasks': [
      for (final mission in _maps(content, 'missions'))
        {'id': mission.readString('id'), 'ar': mission.readString('textAr')},
    ],
    'maxTurns': ?content.readInt('maxTurns'),
    'opening': opening.isEmpty ? [?_spoken(openingLine)] : opening,
    if (!written)
      'suggestions': [
        for (final (index, suggestion) in _maps(content, 'suggestions').indexed)
          line(suggestion, 's${index + 1}'),
      ],
    if (written) 'script': _turns(script, line),
  };
}

/// Null for a line with nothing in it, as a written scenario's opening line.
Map<String, Object?>? _spoken(Map<String, Object?> line) =>
    (line.readString('en') ?? '').isEmpty ? null : line;

bool _characterSpeaks(Map<String, Object?> line) =>
    line.readString('speaker') == 'character';

/// The script's lines as the learner's turns, each with what the character
/// says until the next one.
/// A line's voice is named by its `id`; a choice's by its letter in order,
/// `a` to `d` (its own id when it has one), and its answer by the same with `-reply` (contract §6.3).
List<Map<String, Object?>> _turns(
  List<Map<String, Object?>> script,
  _Line line,
) => [
  for (final (index, turn) in script.indexed)
    if (!_characterSpeaks(turn))
      if (script
              .skip(index + 1)
              .takeWhile(_characterSpeaks)
              .map((next) => line(next, next.readString('id')))
              .toList()
          case final next)
        turn.readString('kind') == 'choose'
            ? {
                'kind': 'choose',
                'options': [
                  for (final (number, choice) in _maps(turn, 'choices').indexed)
                    if (_choiceLine(turn, choice, number) case final id)
                      if (choice.readBool('suitable') ?? true)
                        {
                          'said': line(choice, id),
                          'replies': [?_reply(choice, line, id), ...next],
                          'taskId': ?turn.readString('missionId'),
                        }
                      else
                        {
                          'said': line(choice, id),
                          'replies': [?_reply(choice, line, id)],
                          'suitable': false,
                        },
                ],
              }
            : {
                'kind': 'repeat',
                'sentence': line(turn, turn.readString('id')),
                'replies': next,
                'taskId': ?turn.readString('missionId'),
              },
];

typedef _Line =
    Map<String, Object?> Function(Map<String, Object?>? json, [String? lineId]);

String? _choiceLine(
  Map<String, Object?> turn,
  Map<String, Object?> choice,
  int number,
) => switch ((turn.readString('id'), choice.readString('id'))) {
  (final line?, final letter?) => '$line-$letter',
  (final line?, null) when number < 26 =>
    '$line-${String.fromCharCode(97 + number)}',
  _ => null,
};

Map<String, Object?>? _reply(
  Map<String, Object?> choice,
  _Line line,
  String? choiceId,
) => switch (choice.readMap('reply')) {
  final reply? => line(reply, choiceId == null ? null : '$choiceId-reply'),
  null => null,
};

/// `ConversationTurnResultDto`: the character's answer. Since N-39 it can
/// come with its voice and its own suggestions, each with its voice; [host]
/// puts the API's address before a voice's path. A server that sends no
/// `suggestions` leaves the scenario's, and an empty list shows none. Its
/// `hint` is «ساعدني»; one with no Arabic is left out.
Map<String, Object?> replyFromServer(
  Map<String, Object?> result, {
  String Function(String path)? host,
}) {
  final turn = result.readMap('turn');
  String? voice(Map<String, Object?>? json) =>
      switch (json?.readMap('voice')?.readString('url')) {
        final path? when host != null => host(path),
        _ => null,
      };
  return {
    'reply': {
      'en': turn?.readString('reply'),
      'ar': ?turn?.readString('replyAr'),
      'audioUrl': ?voice(turn),
    },
    if (turn?.readList('suggestions') != null)
      'suggestions': [
        for (final suggestion in _maps(turn, 'suggestions'))
          if (suggestion.readString('textEn') case final en?
              when en.trim().isNotEmpty)
            {
              'en': en,
              'ar': ?suggestion.readString('textAr'),
              'audioUrl': ?voice(suggestion),
            },
      ],
    if (turn?.readMap('hint') case final hint?)
      if (hint.readString('textAr') case final ar? when ar.trim().isNotEmpty)
        'hint': {'ar': ar, 'starter': ?hint.readString('starterEn')},
    'tasksDone': [
      for (final mission in _maps(result, 'missions'))
        if (mission.readBool('done') ?? false) mission.readString('id'),
    ],
    'turnsLeft': result.readInt('turnsLeft'),
    'over': !(result.readBool('canContinue') ?? true),
  };
}

/// A conversation that has ended (`ConversationSessionDto`): its summary's
/// corrections as the notes, each on the learner's line it was found in.
Map<String, Object?> notesFromServer(Map<String, Object?> session) {
  final summary = session.readMap('summary');
  final said = [
    for (final turn in _maps(session, 'turns')) turn.readString('text') ?? '',
  ];
  return {
    'status': summary == null ? 'failed' : 'ready',
    'notes': [
      for (final correction in _maps(summary, 'corrections'))
        if ((
              correction.readString('original'),
              correction.readString('corrected'),
            )
            case (final original?, final corrected?))
          {
            'turn': ?_lineOf(original, said),
            'said': original,
            'better': betterParts(original, corrected),
            'concept': ?switch (correction.readMap('concept')) {
              final concept? => {
                'id': concept.readString('id'),
                'ar': concept.readString('nameAr'),
              },
              null => null,
            },
          },
    ],
  };
}

int? _lineOf(String original, List<String> said) {
  final index = said.indexWhere((line) => line.contains(original));
  return index < 0 ? null : index;
}

/// [corrected] around the words that differ from [original], which the app
/// underlines. A mark ending a word isn't a change: the server ends its
/// sentence with a full stop the learner may not have said. A correction
/// that only takes words away underlines the word after them, or the last
/// one.
Map<String, String> betterParts(String original, String corrected) {
  final was = original.trim().split(RegExp(r'\s+')).map(_bare).toList();
  final now = corrected.trim().split(RegExp(r'\s+'));
  final bare = now.map(_bare).toList();
  var start = 0;
  while (start < was.length &&
      start < now.length &&
      was[start] == bare[start]) {
    start++;
  }
  var same = 0;
  while (same < was.length - start &&
      same < now.length - start &&
      was[was.length - 1 - same] == bare[now.length - 1 - same]) {
    same++;
  }
  var end = now.length - same;
  if (start == end) {
    if (end < now.length) {
      end++;
    } else {
      start--;
    }
  }
  final before = now.take(start).join(' ');
  final after = now.skip(end).join(' ');
  return {
    'before': before.isEmpty ? '' : '$before ',
    'fix': now.sublist(start, end).join(' '),
    'after': after.isEmpty ? '' : ' $after',
  };
}

String _bare(String word) => word.replaceFirst(_endMarks, '');

final _endMarks = RegExp(r'[.,!?;:]+$');
