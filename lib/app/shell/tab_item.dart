import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:flutter/material.dart';

/// The bar under a tab's page, [height] high, its [items] side by side.
class TabsBar extends StatelessWidget {
  const TabsBar({required this.height, required this.items, super.key});

  final double height;
  final List<Widget> items;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: Border(
        top: BorderSide(color: context.colors.border, width: AppSizes.outline),
      ),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: height,
        child: ContentWidth(
          child: Row(
            children: [for (final item in items) Expanded(child: item)],
          ),
        ),
      ),
    ),
  );
}

/// One tab of the bar: its icon in a box of [tone] when it is the current
/// one, a count or a dot when something waits there, and its label.
class TabItem extends StatelessWidget {
  const TabItem({
    required this.icon,
    required this.label,
    required this.tone,
    required this.current,
    required this.onTap,
    this.badge = 0,
    this.dot = false,
    this.big = false,
    super.key,
  });

  final AppIcon icon;
  final String label;
  final ToneColors tone;
  final bool current;
  final VoidCallback onTap;
  final int badge;

  /// Something waits here, with no count to it.
  final bool dot;

  /// Kids mode's bigger icon and label.
  final bool big;

  static const _box = Size(52, 38);
  static const _bigBox = Size(68, 42);
  static const _badge = 20.0;
  static const _dot = 12.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final box = big ? _bigBox : _box;
    final ink = current ? tone.text : colors.textSecondary;
    final style = switch ((big, current)) {
      (true, true) => texts.bodyStrong,
      (true, false) => texts.body,
      (false, true) => texts.captionStrong,
      (false, false) => texts.caption,
    };
    return Semantics(
      button: true,
      onTap: onTap,
      selected: current,
      label: switch ((badge, dot)) {
        (> 0, _) => 'tab_with_badge'.tr(
          namedArgs: {'tab': label, 'count': '$badge'},
        ),
        (_, true) => 'tab_with_dot'.tr(namedArgs: {'tab': label}),
        _ => label,
      },
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: AppMotion.resolve(context, AppMotion.quick),
                  width: box.width,
                  height: box.height,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: current
                        ? tone.surface
                        : tone.surface.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: AppIconView(
                    icon,
                    size: big ? AppSizes.iconLg : AppSizes.iconMd,
                    color: ink,
                  ),
                ),
                if (dot && badge == 0)
                  PositionedDirectional(
                    end: AppSpacing.sm,
                    top: 0,
                    child: Container(
                      width: _dot,
                      height: _dot,
                      decoration: BoxDecoration(
                        color: colors.error.strong,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colors.surface,
                          width: AppSizes.outline,
                        ),
                      ),
                    ),
                  ),
                if (badge > 0)
                  PositionedDirectional(
                    end: 0,
                    top: -AppSpacing.xs,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: _badge,
                        minHeight: _badge,
                      ),
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colors.error.strong,
                        borderRadius: BorderRadius.circular(_badge / 2),
                        border: Border.all(
                          color: colors.surface,
                          width: AppSizes.outline,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$badge',
                        style: texts.captionStrong.copyWith(
                          color: colors.onPrimaryStrong,
                          fontSize: texts.caption.fontSize! * .85,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              label,
              style: style.copyWith(
                color: ink,
                fontSize: big ? 15 : null,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
