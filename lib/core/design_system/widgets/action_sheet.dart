import 'dart:async';

import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:flutter/material.dart';

/// Which of an [ActionSheet]'s two actions was chosen.
enum SheetAction { primary, secondary }

/// What the sheet is about: [info] for a choice to understand ("your
/// progress stays on this phone"), [warning] for one that loses something.
enum SheetTone { info, warning }

/// How every bottom sheet comes up and goes down.
AnimationStyle sheetAnimation(BuildContext context) =>
    AppMotion.reduceMotion(context)
    ? AnimationStyle.noAnimation
    : const AnimationStyle(
        duration: AppMotion.sheetIn,
        reverseDuration: AppMotion.sheetOut,
        curve: AppMotion.smoothOut,
      );

/// Asks before a step with consequences: an icon, a title, what it means,
/// the recommended [primaryLabel] action and the [secondaryLabel] one. Null
/// when dismissed. A [destructiveSecondary] action is drawn in the error
/// color. With a [guide] whose [primaryStays], the guide is glad for a moment
/// before the sheet goes; the other action never waits.
Future<SheetAction?> showActionSheet(
  BuildContext context, {
  required String title,
  required String body,
  required String primaryLabel,
  required String secondaryLabel,
  AppIcon? icon,
  Widget? illustration,
  MascotExpression? guide,
  bool primaryStays = false,
  SheetTone tone = SheetTone.info,
  bool destructiveSecondary = false,
  bool outlinedSecondary = false,
}) => showModalBottomSheet<SheetAction>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  sheetAnimationStyle: sheetAnimation(context),
  builder: (_) => ActionSheet(
    icon: icon,
    illustration: illustration,
    guide: guide,
    primaryStays: primaryStays,
    title: title,
    body: body,
    primaryLabel: primaryLabel,
    secondaryLabel: secondaryLabel,
    tone: tone,
    destructiveSecondary: destructiveSecondary,
    outlinedSecondary: outlinedSecondary,
  ),
);

class ActionSheet extends StatefulWidget {
  const ActionSheet({
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.secondaryLabel,
    this.icon,
    this.illustration,
    this.guide,
    this.primaryStays = false,
    this.tone = SheetTone.info,
    this.destructiveSecondary = false,
    this.outlinedSecondary = false,
    super.key,
  });

  /// In a badge over the title; none is a sheet of text alone.
  final AppIcon? icon;

  /// Over the title, in place of the [icon].
  final Widget? illustration;

  /// The guide over the title, asking with this face.
  final MascotExpression? guide;

  /// The primary action is staying, which the [guide] is glad of.
  final bool primaryStays;
  final String title;
  final String body;
  final String primaryLabel;
  final String secondaryLabel;
  final SheetTone tone;
  final bool destructiveSecondary;

  /// As big as the primary button, for when both ways are real choices.
  final bool outlinedSecondary;

  @override
  State<ActionSheet> createState() => _ActionSheetState();
}

class _ActionSheetState extends State<ActionSheet> {
  static const _badgeSize = 48.0;
  static const _iconSize = 22.0;
  static const _guideSize = 96.0;

  Timer? _glad;

  @override
  void dispose() {
    _glad?.cancel();
    super.dispose();
  }

  void _primary() {
    if (_glad != null) return;
    if (widget.guide == null ||
        !widget.primaryStays ||
        AppMotion.reduceMotion(context)) {
      return _choose(SheetAction.primary);
    }
    setState(() {
      _glad = Timer(AppMotion.guideGlad, () => _choose(SheetAction.primary));
    });
  }

  /// Once: a sheet already on its way down would close the page under it.
  void _choose(SheetAction action) {
    _glad?.cancel();
    if (ModalRoute.of(context)?.isCurrent ?? true) {
      Navigator.of(context).pop(action);
    }
  }

  Widget _guide(MascotExpression asking) => ExcludeSemantics(
    child: Mascot(
      expression: _glad == null ? asking : MascotExpression.happy,
      // Goes on into the glad face, so the arm never jumps mid-wave.
      waving: asking == MascotExpression.farewell,
      waveOnce: true,
      size: _guideSize,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final icon = widget.icon;
    final illustration = switch (widget.guide) {
      final guide? => _guide(guide),
      null => widget.illustration,
    };
    final outlinedSecondary = widget.outlinedSecondary;
    final ToneColors badge = switch (widget.tone) {
      SheetTone.info => colors.info,
      SheetTone.warning => colors.error,
    };
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (illustration != null) ...[
            Center(child: illustration),
            const SizedBox(height: AppSpacing.md),
          ] else if (icon != null) ...[
            Center(
              child: Container(
                width: _badgeSize,
                height: _badgeSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badge.surface,
                  shape: BoxShape.circle,
                ),
                child: AppIconView(icon, size: _iconSize, color: badge.text),
              ),
            ),
            const SizedBox(height: AppSpacing.md + AppSpacing.xxs),
          ],
          Semantics(
            header: true,
            child: Text(
              widget.title,
              textAlign: TextAlign.center,
              style: context.texts.title,
            ),
          ),
          const SizedBox(height: AppSpacing.sm - AppSpacing.xxs),
          Text(
            widget.body,
            textAlign: TextAlign.center,
            style: context.texts.body.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: widget.primaryLabel,
            size: AppButtonSize.large,
            onPressed: _primary,
          ),
          SizedBox(height: outlinedSecondary ? AppSpacing.md : AppSpacing.xs),
          AppButton(
            label: widget.secondaryLabel,
            size: outlinedSecondary
                ? AppButtonSize.large
                : AppButtonSize.regular,
            variant: widget.destructiveSecondary
                ? AppButtonVariant.destructive
                : outlinedSecondary
                ? AppButtonVariant.secondary
                : AppButtonVariant.text,
            onPressed: () => _choose(SheetAction.secondary),
          ),
        ],
      ),
    );
  }
}
