import 'package:englizia/app/router/app_routes.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Where a lesson opens, by its kind: from home, a unit's timeline and a
/// lesson's «الدرس التالي» alike, so none of them opens a kind differently.
/// A unit's review opens its test, a child's too: its id is a test's, not a
/// lesson's. Any other kids' lesson opens the kids' screens; a conversation
/// opens its scenario, then goes on to its exercises, or opens them when it
/// names none.
String lessonPath({
  required String id,
  required LessonKind kind,
  String? scenarioId,
  bool kids = false,
}) => switch (kind) {
  // A unit's review is its test, marked by the server (B-33b).
  LessonKind.unitReview => AppRoutes.unitTestOf(id),
  _ when kids => AppRoutes.kidsOf(id),
  LessonKind.vocabulary => AppRoutes.vocabularyOf(id),
  LessonKind.interactiveVideo => AppRoutes.videoOf(id),
  LessonKind.grammarVideo => AppRoutes.grammarOf(id),
  LessonKind.interactiveText => AppRoutes.textOf(id),
  LessonKind.conversation when scenarioId != null => AppRoutes.talkScenarioOf(
    scenarioId,
    lessonId: id,
  ),
  _ => AppRoutes.exercisesOf(id),
};

/// On from a reader (the text or the video) to its exercises, through «كرّر
/// بعدي» when the lesson has sentences to repeat. Shadowing opens over the
/// reader, so leaving it goes back to the text; once it is done or skipped
/// the exercises take the reader's own place, and nothing of the lesson is
/// left under its end.
Future<void> continueFromReader(
  BuildContext context,
  String lessonId, {
  required bool shadowing,
}) async {
  if (shadowing) {
    final on = await context.push<bool>(
      AppRoutes.shadowingOf(lessonId),
      extra: true,
    );
    if (on != true || !context.mounted) return;
  }
  context.pushReplacement(AppRoutes.exercisesOf(lessonId));
}
