import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a unit\'s download holds its lessons, not its test or its '
      'conversations', () {
    const lessons = [
      UnitLesson(id: 'l', kind: LessonKind.grammarVideo, title: 'a'),
      UnitLesson(
        id: 'c',
        kind: LessonKind.conversation,
        title: 'b',
        scenarioId: 's',
      ),
      UnitLesson(id: 't', kind: LessonKind.unitReview, title: ''),
    ];

    expect(lessons.where((l) => l.canDownload).map((l) => l.id), ['l']);
  });
}
