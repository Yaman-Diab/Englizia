import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/widgets/choice_surface.dart';
import 'package:englizia/features/onboarding/presentation/widgets/onboarding_option.dart';
import 'package:flutter/material.dart';

/// «من سيتعلّم معنا؟»'s answer: a big card with the person on it. With
/// [soonLabel] it lies flat, faded and badged, and can't be chosen.
class PersonOption extends StatelessWidget {
  const PersonOption({
    required this.person,
    required this.tint,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
    this.soonLabel,
    super.key,
  });

  final Drawing person;
  final Color tint;
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;
  final String? soonLabel;

  static const _height = 148.0;
  static const _person = 138.0;

  /// The person leans this far out of the card's end.
  static const _out = 6.0;
  static const _soon = .55;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final colors = context.colors;
    final soon = soonLabel != null;
    final card = Stack(
      children: [
        PositionedDirectional(
          end: -_out,
          bottom: 0,
          child: ExcludeSemantics(child: DrawingView(person, height: _person)),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _height),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!soon) ...[
                  ChoiceCheck(selected: selected),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: Padding(
                    // The words end where the person starts.
                    padding: EdgeInsetsDirectional.only(
                      end: _person * person.ratio * .72,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: texts.title.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          description,
                          style: texts.caption.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    return ChoiceKey(
      selected: selected && !soon,
      onTap: soon ? null : onTap,
      dashed: soon,
      raised: !soon,
      tint: tint,
      child: soon
          ? Stack(
              children: [
                Opacity(opacity: _soon, child: card),
                PositionedDirectional(
                  bottom: AppSpacing.lg,
                  start: AppSpacing.lg,
                  child: SoonBadge(label: soonLabel!),
                ),
              ],
            )
          : card,
    );
  }
}
