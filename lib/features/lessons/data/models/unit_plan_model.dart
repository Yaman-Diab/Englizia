import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/progress/kid_stars.dart';
import 'package:englizia/features/lessons/data/models/lesson_result_model.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';

// The app's own shape of a unit (docs/api/lessons.md). Against the server it
// is read from the level's map (server_unit.dart); mock mode serves it whole.
// ASSUMPTION(api): what the map doesn't carry is proposed.

/// A unit's screen in the app's own shape. The raw [json] is what the phone
/// keeps for offline.
final class UnitPlanModel {
  const UnitPlanModel(this.json);

  final Map<String, Object?> json;

  /// A lesson that can't be read is left out, so the rest still show; a unit
  /// with none can't be shown.
  UnitPlan toEntity() {
    final id = json.readString('id');
    final lessons = [
      for (final item in json.readList('lessons') ?? const <Object?>[])
        ?lessonOf(item),
    ];
    if (id == null || lessons.isEmpty) {
      throw const FormatException('Unit without an id or lessons');
    }
    final pages = json.readMap('bookPages');
    final from = pages?.readInt('from');
    final to = pages?.readInt('to');
    return UnitPlan(
      id: id,
      number: json.readInt('number') ?? 0,
      title: json.readString('title') ?? '',
      lessons: lessons,
      levelLabel: json.readString('levelLabel') ?? '',
      coverUrl: json.readString('cover'),
      kids: json.readBool('kidsMode') ?? false,
      ordered: json.readBool('ordered') ?? true,
      goals: [
        for (final goal in json.readList('goals') ?? const <Object?>[])
          if (goal is String && goal.isNotEmpty) goal,
      ],
      concepts: [
        for (final item in json.readList('concepts') ?? const <Object?>[])
          ?asJsonMap(item).readString('name'),
      ],
      bookPages: from != null && to != null ? (from: from, to: to) : null,
      titleAudioUrl: json.readString('titleAudio'),
      lockedBy: _link(json.readMap('lockedBy')),
      next: _link(json.readMap('next')),
    );
  }

  /// One of `lessons[]`; null when it can't be read. Home reads the
  /// current unit's lessons the same way.
  static UnitLesson? lessonOf(Object? item) {
    if (item is! Map<String, Object?>) return null;
    final id = item.readString('id');
    final kind = lessonKindFrom(item.readString('kind'));
    // A unit's test has no title of its own: it shows by its kind's name.
    final title =
        item.readString('title') ?? (kind == LessonKind.unitReview ? '' : null);
    if (id == null || title == null) return null;
    final resume = item.readMap('resume');
    final question = resume?.readInt('question');
    return UnitLesson(
      id: id,
      kind: kind,
      title: title,
      minutes: item.readInt('minutes'),
      page: item.readInt('page'),
      done: item.readBool('done') ?? false,
      starHalves: (item.readInt('starHalves') ?? 0).clamp(0, KidStars.halves),
      imageUrl: item.readString('image'),
      audioUrl: item.readString('audio'),
      scenarioId: item.readString('scenarioId'),
      ai: item.readBool('ai') ?? false,
      resume: question == null
          ? null
          : LessonResume(
              question: question,
              share: (resume?.readDouble('share') ?? 0).clamp(0, 1),
            ),
    );
  }

  static UnitLink? _link(Map<String, Object?>? json) {
    final id = json?.readString('id');
    final number = json?.readInt('number');
    if (id == null || number == null) return null;
    return UnitLink(
      id: id,
      number: number,
      title: json?.readString('title') ?? '',
    );
  }
}
