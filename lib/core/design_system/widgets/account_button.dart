import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/press_down.dart';
import 'package:englizia/core/design_system/widgets/app_spinner.dart';
import 'package:flutter/material.dart';

/// One way into an account (Google, Apple, email): a full-width outlined
/// button with the provider's mark at its start and the label in the
/// middle, as the designs draw them. No option looks primary: they are
/// equal choices. [badge] marks the way used last time («آخر دخول لك»), on
/// the button's edge. While [isLoading], the spinner takes the mark's place:
/// the button keeps its look but can't be pressed, and [label] says what is
/// happening («جاري الدخول…»).
class AccountButton extends StatelessWidget {
  const AccountButton({
    required this.label,
    required this.mark,
    required this.onPressed,
    this.badge,
    this.isLoading = false,
    super.key,
  });

  final String label;
  final Widget mark;

  /// Null disables the button (offline, or another way is in progress).
  final VoidCallback? onPressed;
  final String? badge;
  final bool isLoading;

  static const _height = 56.0;
  static const _markInset = 18.0;
  static const _markSize = 22.0;

  /// The ring in the page's color that parts the badge from the border.
  static const _badgeRing = 2.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final badge = this.badge;
    final size = texts.captionStrong.fontSize!;
    final badgeStyle = texts
        .sized(
          texts.captionStrong,
          size: size,
          // The caption's 13/20: one line, as every chip.
          line: size * 20 / 13,
          running: false,
        )
        .copyWith(color: colors.primary.text);
    // Half the badge stands over the button's top border and half in the
    // button, whatever the text's size. The label keeps that half clear, so
    // the button grows before the two can meet.
    final half = badge == null
        ? 0.0
        // A line of text is laid out in whole pixels.
        : (MediaQuery.textScalerOf(context).scale(size) * badgeStyle.height!)
                      .ceilToDouble() /
                  2 +
              AppSpacing.xxs +
              _badgeRing;
    final button = PressDown(
      edge: colors.edge,
      radius: AppRadius.lg,
      thickness: AppSizes.keyEdge,
      enabled: onPressed != null && !isLoading,
      child: OutlinedButton(
        onPressed: isLoading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(_height),
          padding: EdgeInsets.zero,
          foregroundColor: colors.textPrimary,
          backgroundColor: colors.surface,
          // Waiting is not disabled: the button keeps its colors.
          disabledForegroundColor: isLoading ? colors.textPrimary : null,
          disabledBackgroundColor: isLoading ? colors.surface : null,
          side: BorderSide(color: colors.border, width: AppSizes.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          textStyle: texts.bodyStrong,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            PositionedDirectional(
              start: _markInset,
              child: SizedBox.square(
                dimension: _markSize,
                // ASSUMPTION(design): 20 as "Login v2" draws it; "Save Progress"
                // draws 22 (STATUS D-112).
                child: isLoading
                    ? Center(
                        child: AppSpinner(
                          size: AppSpinner.compactSize,
                          color: colors.primaryStrong,
                        ),
                      )
                    : Opacity(
                        opacity: onPressed == null ? .4 : 1,
                        child: Center(child: mark),
                      ),
              ),
            ),
            Padding(
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: _markInset + _markSize + AppSpacing.sm,
                vertical: half,
              ),
              child: Text(label, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
    if (badge == null) return button;
    return Semantics(
      // Read with the button: "Continue with Google, last used".
      hint: badge,
      child: Padding(
        padding: EdgeInsetsDirectional.only(top: half),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            button,
            PositionedDirectional(
              top: -half,
              start: AppSpacing.lg,
              end: AppSpacing.lg,
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primary.surface,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color: colors.background,
                          width: _badgeRing,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.sm + _badgeRing,
                          vertical: AppSpacing.xxs + _badgeRing,
                        ),
                        child: Text(
                          badge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: badgeStyle,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
