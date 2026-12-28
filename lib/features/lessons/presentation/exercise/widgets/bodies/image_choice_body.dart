import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/question_scene.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/answer_card.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/lesson_picture.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/scene_question.dart';
import 'package:flutter/material.dart';

/// A word with its sound, and four square pictures, two by two.
class ImageChoiceBody extends StatelessWidget {
  const ImageChoiceBody({
    required this.exercise,
    required this.answer,
    required this.clip,
    super.key,
  });

  final ImageChoiceExercise exercise;
  final BodyAnswer answer;
  final BodyClip clip;

  static const _columns = 2;
  static const _badge = 28.0;
  static const _short = 700.0;
  static const _wide = 1.2;

  /// Pictures a little wider than tall on a short screen, so the four of them
  /// and the word are seen together.
  static double _shape(BuildContext context) =>
      MediaQuery.sizeOf(context).height < _short ? _wide : 1;

  @override
  Widget build(BuildContext context) => SceneQuestion(
    face: MascotExpression.curious,
    scene: Column(
      children: [
        Text(
          exercise.word,
          locale: const Locale('en'),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: QuestionScene.sentence(context, exercise.word),
        ),
        const SizedBox(height: AppSpacing.xs),
        SceneClipRow(clip: clip),
      ],
    ),
    answers: GridView.count(
      crossAxisCount: _columns,
      crossAxisSpacing: AppSpacing.md,
      mainAxisSpacing: AppSpacing.md,
      childAspectRatio: _shape(context),
      shrinkWrap: true,
      padding: EdgeInsetsDirectional.zero,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final (i, option) in exercise.options.indexed)
          AnswerCard.raised(
            look: answer.lookOf(option.id),
            radius: AppRadius.lg,
            // A picture with no text is read by its place: a caption could
            // give the answer away (the backend's answers of 2026-11-23).
            semanticLabel: option.alt.isNotEmpty
                ? option.alt
                : 'lesson_picture_of'.tr(
                    namedArgs: {
                      'n': '${i + 1}',
                      'total': '${exercise.options.length}',
                    },
                  ),
            onTap: answer.chooser(option.id),
            badge: AnswerMark(
              look: answer.lookOf(option.id),
              showRing: false,
              size: _badge,
            ),
            child: SizedBox.expand(
              child: Padding(
                padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
                child: LessonPicture(url: option.image),
              ),
            ),
          ),
      ],
    ),
  );
}
