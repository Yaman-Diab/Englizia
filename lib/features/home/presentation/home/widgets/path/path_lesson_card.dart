import 'dart:math' as math;

import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/press_down.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/stone.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/stone_card.dart';
import 'package:flutter/material.dart';

/// What a stop's card says.
typedef PathCardWords = ({
  String kicker,
  String title,
  String meta,

  /// «يُفتح بعد «…»», in the button's place.
  String? lock,

  /// The button's word, or null with [lock].
  String? action,
});

/// A stop's details, opened under it by a tap: the current lesson's in the
/// strong blue, any other's plain.
class PathLessonCard extends StatelessWidget {
  const PathLessonCard({
    required this.words,
    required this.strong,
    required this.tailStart,
    required this.onAction,
    super.key,
  });

  final PathCardWords words;
  final bool strong;

  /// Its stop's middle, from the card's start edge.
  final double tailStart;
  final VoidCallback onAction;

  static const width = 327.0;
  static const _radius = AppRadius.xl;
  static const _tail = 22.0;
  static const _tailRise = 8.0;
  static const _edge = 5.0;
  static const _button = 48.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final fill = strong ? colors.primaryStrong : colors.surface;
    final ink = strong ? colors.onPrimaryStrong : colors.textPrimary;
    final faint = strong
        ? colors.onPrimaryStrong.withValues(alpha: .85)
        : colors.textSecondary;
    final border = strong
        ? BorderSide.none
        : BorderSide(color: colors.border, width: 2);
    final lock = words.lock;
    final action = words.action;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: words.title,
      child: LayoutBuilder(
        builder: (context, box) {
          final share = 2 * tailStart / math.max(1, box.maxWidth) - 1;
          return CardPop(
            origin: Alignment(rtl ? -share : share, -1),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  margin: const EdgeInsetsDirectional.only(bottom: _edge),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(_radius),
                    border: Border.fromBorderSide(border),
                    boxShadow: [
                      BoxShadow(
                        color: strong ? stoneLip(context, fill) : colors.border,
                        offset: const Offset(0, _edge),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        words.kicker,
                        style: texts.caption.copyWith(color: faint),
                      ),
                      Text(
                        words.title,
                        style: texts.title.copyWith(color: ink),
                      ),
                      Text(
                        words.meta,
                        style: texts.caption.copyWith(color: faint),
                      ),
                      if (lock != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            AppIconView(AppIcon.lock, color: ink, size: 16),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                lock,
                                style: texts.captionStrong.copyWith(color: ink),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (action != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        _actionButton(context, action),
                      ],
                    ],
                  ),
                ),
                PositionedDirectional(
                  start: tailStart - _tail / 2,
                  top: -_tailRise,
                  child: IgnorePointer(
                    child: Transform.rotate(
                      angle: math.pi / 4,
                      child: Container(
                        width: _tail,
                        height: _tail,
                        decoration: BoxDecoration(
                          color: fill,
                          border: Border(top: border, left: border),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// White on the strong blue, blue on a plain card.
  Widget _actionButton(BuildContext context, String action) {
    final colors = context.colors;
    final fill = strong ? colors.onPrimaryStrong : colors.primaryStrong;
    final ink = strong ? colors.primaryStrong : colors.onPrimaryStrong;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onAction,
        child: PressDown(
          edge: strong
              ? fill.withValues(alpha: .55)
              : stoneLip(context, colors.primaryStrong),
          radius: AppRadius.lg,
          child: Container(
            constraints: const BoxConstraints(minHeight: _button),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.sm,
              horizontal: AppSpacing.lg,
            ),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Text(
              action,
              textAlign: TextAlign.center,
              style: context.texts.button.copyWith(color: ink),
            ),
          ),
        ),
      ),
    );
  }
}
