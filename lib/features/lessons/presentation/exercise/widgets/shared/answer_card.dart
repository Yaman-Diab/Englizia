import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/burst.dart';
import 'package:englizia/core/design_system/motion/press_down.dart';
import 'package:englizia/core/design_system/motion/press_scale.dart';
import 'package:englizia/core/design_system/motion/pulse.dart';
import 'package:englizia/core/design_system/motion/shake.dart';
import 'package:englizia/core/design_system/widgets/choice_surface.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/body_props.dart';
import 'package:flutter/material.dart';

/// Where an answer stands: chosen or not, then marked after checking.
enum AnswerLook {
  idle,
  selected,

  /// The right answer, chosen or not.
  correct,

  /// The learner's wrong answer.
  wrong,

  /// Neither, once the answer is in.
  dimmed;

  ChoiceMark? get mark => switch (this) {
    AnswerLook.correct => ChoiceMark.correct,
    AnswerLook.wrong => ChoiceMark.wrong,
    _ => null,
  };
}

/// An answer's card: the shared choice surface, with press feedback and the
/// marks of checking. Colors are never alone: the [AnswerMark] says the same.
class AnswerCard extends StatelessWidget {
  const AnswerCard({
    required this.look,
    required this.onTap,
    required this.child,
    required this.radius,
    this.semanticLabel,
    this.shake,
    super.key,
  }) : raised = false,
       badge = null;

  /// Stands on a thick edge and goes down when pressed; a right one throws a
  /// few sparks, and once [AnswerLook.dimmed] it stays down, out of the way.
  /// [badge] sits over its corner and moves with it.
  const AnswerCard.raised({
    required this.look,
    required this.onTap,
    required this.child,
    required this.radius,
    this.semanticLabel,
    this.shake,
    this.badge,
    super.key,
  }) : raised = true;

  final bool raised;
  final Widget? badge;
  final AnswerLook look;

  /// Shakes when this changes, for a card that may be wrong more than once; by
  /// default, when it turns wrong.
  final Object? shake;

  /// Null once the answer is in.
  final VoidCallback? onTap;
  final Widget child;
  final double radius;

  /// Replaces what screen readers would read from [child].
  final String? semanticLabel;

  static const _dimmed = .5;
  static const _pop = .03;
  static const _badgeOut = -8.0;

  bool get _selected => look == AnswerLook.selected || look == AnswerLook.wrong;

  @override
  Widget build(BuildContext context) {
    final surface = ChoiceSurface(
      selected: _selected,
      mark: look.mark,
      radius: radius,
      semanticLabel: semanticLabel,
      fade: raised ? AppMotion.quick : null,
      onTap: onTap,
      child: child,
    );
    final card = AnimatedOpacity(
      opacity: look == AnswerLook.dimmed ? _dimmed : 1,
      duration: AppMotion.resolve(context, AppMotion.quick),
      child: raised ? _raised(context, surface) : surface,
    );
    return Shake(
      trigger: shake ?? look == AnswerLook.wrong,
      child: Pulse(
        // One beat as it turns right, none as it goes out of the way.
        trigger:
            look == AnswerLook.correct || (raised && look == AnswerLook.dimmed),
        growth: _pop,
        child: raised ? card : PressScale(enabled: onTap != null, child: card),
      ),
    );
  }

  Widget _raised(BuildContext context, Widget surface) => Burst(
    on: look == AnswerLook.correct,
    color: context.colors.success.fill,
    child: PressDown(
      edge: ChoiceSurface.borderOf(
        context,
        selected: _selected,
        mark: look.mark,
      ),
      radius: radius,
      enabled: onTap != null,
      down: look == AnswerLook.dimmed,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          surface,
          if (badge case final badge?)
            PositionedDirectional(
              start: _badgeOut,
              top: _badgeOut,
              child: IgnorePointer(child: ExcludeSemantics(child: badge)),
            ),
        ],
      ),
    ),
  );
}

/// The mark of an answer: an empty ring, a check when chosen, then a check or a
/// cross after checking.
class AnswerMark extends StatelessWidget {
  const AnswerMark({
    required this.look,
    this.showRing = true,
    this.size = _size,
    super.key,
  });

  final AnswerLook look;

  /// False for a picture, which shows a mark only when it has one.
  final bool showRing;
  final double size;

  static const _size = 22.0;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ChoiceCheck(
      selected: look == AnswerLook.selected,
      mark: look.mark,
      showRing: showRing,
      size: size,
    ),
  );
}

/// A text answer: its English text, left to right in any app language, and its
/// mark at the end. Grows for long options.
class TextAnswer extends StatelessWidget {
  const TextAnswer({
    required this.text,
    required this.look,
    required this.onTap,
    super.key,
  });

  final String text;
  final AnswerLook look;
  final VoidCallback? onTap;

  static const _minHeight = 56.0;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: AnswerCard(
      look: look,
      onTap: onTap,
      radius: AppRadius.md,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _minHeight),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  locale: const Locale('en'),
                  style: context.texts.body.copyWith(
                    color: context.colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              AnswerMark(look: look),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The options of a choice, one under the other.
class TextAnswers extends StatelessWidget {
  const TextAnswers({required this.options, required this.answer, super.key});

  final List<ExerciseOption> options;
  final BodyAnswer answer;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, option) in options.indexed) ...[
        if (i > 0) const SizedBox(height: AppSpacing.md),
        TextAnswer(
          text: option.text,
          look: answer.lookOf(option.id),
          onTap: answer.chooser(option.id),
        ),
      ],
    ],
  );
}
