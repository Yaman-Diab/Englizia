import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/lesson_picture.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/unit_test.dart';
import 'package:englizia/features/lessons/domain/services/answer_given.dart';
import 'package:flutter/material.dart';

/// «راجع قبل أن تعيد»: a failed test's wrong questions, each with what the
/// learner answered. The right answer isn't sent, so none is shown.
class MistakesCard extends StatelessWidget {
  const MistakesCard({
    required this.mistakes,
    required this.questions,
    required this.answers,
    super.key,
  });

  final List<UnitTestMistake> mistakes;
  final List<Exercise> questions;
  final Map<String, ExerciseDraft> answers;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final byId = {for (final question in questions) question.id: question};
    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: context.colors.border,
          width: AppSizes.outline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              'unit_test_review_title'.tr(),
              style: context.texts.bodyStrong.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
          for (final (i, mistake) in mistakes.indexed) ...[
            if (i == 0)
              const SizedBox(height: AppSpacing.md)
            else
              Divider(height: AppSpacing.xl, color: colors.border),
            _Mistake(
              number: mistake.number,
              steps: [for (final id in mistake.exerciseIds) ?byId[id]],
              answers: answers,
            ),
          ],
        ],
      ),
    );
  }
}

class _Mistake extends StatelessWidget {
  const _Mistake({
    required this.number,
    required this.steps,
    required this.answers,
  });

  final int number;
  final List<Exercise> steps;
  final Map<String, ExerciseDraft> answers;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final quiet = texts.caption.copyWith(color: colors.textSecondary);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: [
          Text(
            'unit_test_question'.tr(namedArgs: {'n': '$number'}),
            style: texts.captionStrong.copyWith(color: colors.textSecondary),
          ),
          for (final step in steps) ...[
            _Line(
              questionAsked(step) ?? step.instruction,
              style: texts.body.copyWith(color: colors.textPrimary),
            ),
            if ((
                  answerGiven(step, answers[step.id]),
                  pictureGiven(step, answers[step.id]),
                )
                case (final given, final picture)
                when given.isNotEmpty || picture != null) ...[
              Text('explain_yours'.tr(), style: quiet),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.sm,
                children: [
                  AppIconView(
                    AppIcon.errorCircle,
                    size: AppSizes.iconSm + AppSpacing.xxs,
                    color: colors.error.text,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (picture != null)
                          _Picture(
                            option: picture.option,
                            place: picture.place,
                            total: (step as ChoiceExercise).options.length,
                          ),
                        for (final line in given)
                          _Line(
                            line,
                            style: texts.bodyStrong.copyWith(
                              color: colors.error.text,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture({
    required this.option,
    required this.place,
    required this.total,
  });

  final ExerciseOption option;
  final int place;
  final int total;

  static const _size = 72.0;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: option.alt.isNotEmpty
        ? option.alt
        : 'lesson_picture_of'.tr(namedArgs: {'n': '$place', 'total': '$total'}),
    child: SizedBox.square(
      dimension: _size,
      child: LessonPicture(url: option.image),
    ),
  );
}

/// Content in its own direction, at the side the page starts from.
class _Line extends StatelessWidget {
  const _Line(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) =>
      Text(text, textDirection: contentDirection(text), style: style);
}
