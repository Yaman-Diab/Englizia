import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_scale.dart';
import 'package:flutter/material.dart';

/// Something the day offers, in a tile of its [tone]: what it is, and the
/// word that does it. The whole tile is the button; [quiet] leaves the tone
/// to the word alone, and [onClose] puts it away.
class DayTile extends StatelessWidget {
  const DayTile({
    required this.tone,
    required this.icon,
    required this.title,
    required this.action,
    required this.onPressed,
    this.detail,
    this.semantics,
    this.quiet = false,
    this.closeLabel,
    this.onClose,
    super.key,
  }) : assert(onClose == null || closeLabel != null, 'a close needs a name');

  final ToneColors tone;
  final AppIcon icon;
  final String title;
  final String? detail;
  final String action;
  final VoidCallback onPressed;

  /// What a screen reader says; the tile's own words unless given.
  final String? semantics;
  final bool quiet;
  final String? closeLabel;
  final VoidCallback? onClose;

  static const _icon = 18.0;
  static const _radius = 20.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final detail = this.detail;
    final onClose = this.onClose;
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: quiet ? colors.soft : tone.surface,
              borderRadius: BorderRadius.circular(_radius),
            ),
          ),
        ),
        Semantics(
          container: true,
          button: true,
          label:
              semantics ?? [title, ?detail, action].join('list_separator'.tr()),
          onTap: onPressed,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPressed,
            child: PressScale(
              scale: AppMotion.scaleSmall,
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  14,
                  10,
                  onClose == null ? 14 : AppSizes.minTapTarget - 8,
                  10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: texts.captionStrong.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        style: texts.caption.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIconView(icon, color: tone.text, size: _icon),
                        const SizedBox(width: AppSpacing.xs + 1),
                        Flexible(
                          child: Text(
                            action,
                            style: texts.captionStrong.copyWith(
                              color: tone.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (onClose != null)
          PositionedDirectional(
            end: 0,
            top: 0,
            child: IconButton(
              onPressed: onClose,
              tooltip: closeLabel,
              color: colors.textSecondary,
              icon: const Icon(Icons.close_rounded, size: _icon),
            ),
          ),
      ],
    );
  }
}
