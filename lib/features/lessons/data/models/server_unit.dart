import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/progress/kid_stars.dart';
import 'package:englizia/core/progress/level_features.dart';

/// The level's map as the server sends it (`LevelMapDto`, docs/api/home.md),
/// put in the shapes the app's readers take: a unit's screen here, and home
/// from the same pieces.

/// The server's lesson types, by the names the app's reader knows.
/// One it doesn't know keeps its own.
String? appLessonKind(String? type) => _kinds[type] ?? type;

const _kinds = {
  'grammar_video': 'grammarVideo',
  'interactive_video': 'interactiveVideo',
  'interactive_text': 'interactiveText',
  'vocabulary': 'vocabulary',
  'conversation': 'conversation',
};

/// The map's units, in order.
List<Map<String, Object?>> mapUnits(Map<String, Object?> map) => [
  for (final unit in map.readList('units') ?? const <Object?>[])
    if (unit is Map) unit.cast<String, Object?>(),
];

/// Whether the learner's conversations are with the assistant in this level;
/// off, they run on their written dialogue. The map doesn't tell one lesson
/// from another in this, and doesn't follow the panel's own switch, [on]
/// (`PanelConfig`), which turns it off too; not known, the map's word
/// stands.
bool aiConversations(Map<String, Object?> map, {bool? on}) =>
    (on ?? true) &&
    (map.readMap('features')?.readBool('aiConversation') ?? false);

/// Tells [features] what the assistant does in the lessons of [map].
void tellFeatures(LevelFeatures? features, Map<String, Object?> map) {
  final on = map.readMap('features');
  features?.tell(
    [
      for (final unit in mapUnits(map))
        for (final lesson in unit.readList('lessons') ?? const <Object?>[])
          if (lesson is Map)
            if (lesson['id'] case final String id) id,
    ],
    explain: on?.readBool('explain'),
    speakAnswer: on?.readBool('speakAnswer'),
  );
}

/// One of a unit's `lessons[]`, as a unit's screen and home read it. [ai] is
/// the level's [aiConversations]; [kids], the map's `kidsMode`, shows its
/// picture, which the server sends for every track (N-32).
Map<String, Object?> lessonFromMap(
  Map<String, Object?> lesson, {
  bool ai = false,
  bool kids = false,
}) => {
  'id': lesson.readString('id'),
  'kind': appLessonKind(lesson.readString('type')),
  // A scenario is its lesson.
  if (lesson.readString('type') == 'conversation') ...{
    'scenarioId': lesson.readString('id'),
    'ai': ai,
  },
  // The Arabic title, in both app languages (docs/STATUS.md D-124).
  'title': lesson.readString('titleAr'),
  'minutes': ?lesson.readInt('minutes'),
  'page': ?lesson.readMap('bookPages')?.readInt('from'),
  'done': lesson.readString('state') == 'completed',
  'starHalves': lessonHalves(lesson),
  if (kids) 'image': ?lesson.readString('pictureUrl'),
};

/// A lesson's stars in halves (B-36), from its best run: none until it is
/// finished. Shown in kids' tracks only.
int lessonHalves(Map<String, Object?> lesson) {
  if (lesson.readString('state') != 'completed') return 0;
  // A finished lesson always has its best run (docs/api/home.md, question
  // 6); without one, the least a finished lesson earns.
  final best = lesson.readMap('best');
  if (best == null) return 2;
  return KidStars.lesson(
    firstTry: best.readInt('firstTryCorrect') ?? 0,
    questions: best.readInt('questionCount') ?? 0,
  );
}

/// A unit's stars in halves: its lessons' over the lessons on its map, the
/// test not among them.
int unitHalves(Map<String, Object?> unit) {
  final lessons = [
    for (final lesson in unit.readList('lessons') ?? const <Object?>[])
      if (lesson is Map) lesson.cast<String, Object?>(),
  ];
  return KidStars.unit(lessons.map(lessonHalves), lessons.length);
}

/// A unit's lessons in their order, and its test last when it has one
/// published: the lighthouse, which opens the test (B-33b). With [test]
/// false, its lessons alone.
List<Map<String, Object?>> lessonsFromMap(
  Map<String, Object?> unit, {
  bool test = true,
  bool ai = false,
  bool kids = false,
}) => [
  for (final lesson in unit.readList('lessons') ?? const <Object?>[])
    if (lesson is Map) lessonFromMap(lesson.cast(), ai: ai, kids: kids),
  if (test)
    if (unit.readMap('test') case final test?)
      if (test.readString('id') case final id?)
        {
          'id': id,
          'kind': 'unitReview',
          // Shown by its kind's name: a test has no title of its own.
          'title': '',
          // Passed, or its unit done: the unit's own state says so, as a
          // test passed once may wait again after a later try (`cooldown`),
          // and a pass mark may change. No percent is compared here.
          'done':
              test.readString('state') == 'passed' ||
              unit.readString('state') == 'completed',
        },
];

/// A level as it is named on the screen: its CEFR code when it has one, and
/// its name without that code said twice ("A1 المبتدئ" beside "A1").
({String label, String name}) levelNames(Map<String, Object?>? level) {
  final name = level?.readString('nameAr') ?? '';
  final label = switch (level?.readString('cefrCode')) {
    'pre_a1' => 'Pre-A1',
    final String code => code.toUpperCase(),
    null => name,
  };
  return (
    label: label,
    name: name.startsWith('$label ') ? name.substring(label.length + 1) : name,
  );
}

/// What comes before [index] and keeps it closed, in a track that opens in
/// order; null for an open unit, or the first.
Map<String, Object?>? _link(List<Map<String, Object?>> units, int index) =>
    index < 0 || index >= units.length
    ? null
    : {
        'id': units[index].readString('id'),
        'number': index + 1,
        'title': units[index].readString('titleAr'),
      };

/// A locked unit names the one before it: «تُفتح بعد الوحدة 3».
Map<String, Object?>? lockedByFromMap(
  List<Map<String, Object?>> units,
  int index,
) => units[index].readString('state') == 'locked'
    ? _link(units, index - 1)
    : null;

/// The unit [unitId] of [map] as a unit's screen reads it, or null when the
/// level has no such unit; [aiOn] is the panel's switch, for
/// [aiConversations].
Map<String, Object?>? unitFromMap(
  Map<String, Object?> map,
  String unitId, {
  bool? aiOn,
}) {
  final units = mapUnits(map);
  final index = units.indexWhere((unit) => unit.readString('id') == unitId);
  if (index < 0) return null;
  final unit = units[index];
  final kids = map.readBool('kidsMode') ?? false;
  return {
    'id': unitId,
    'number': index + 1,
    'title': unit.readString('titleAr'),
    'levelLabel': levelNames(map.readMap('level')).label,
    'cover': ?unit.readString('coverUrl'),
    'kidsMode': kids,
    // The unit's name said aloud, in kids' tracks only (N-32).
    if (kids) 'titleAudio': ?unit.readString('nameAudioUrl'),
    'ordered': map.readString('unlockMode') != 'all_open',
    'goals': [
      for (final goal in unit.readList('objectives') ?? const <Object?>[])
        if (goal is Map) ?goal.cast<String, Object?>().readString('ar'),
    ],
    'concepts': [
      for (final concept in unit.readList('concepts') ?? const <Object?>[])
        if (concept is Map)
          {'name': concept.cast<String, Object?>().readString('nameAr')},
    ],
    'bookPages': ?unit.readMap('bookPages'),
    'lockedBy': ?lockedByFromMap(units, index),
    'next': ?_link(units, index + 1),
    'lessons': lessonsFromMap(
      unit,
      ai: aiConversations(map, on: aiOn),
      kids: kids,
    ),
  };
}
