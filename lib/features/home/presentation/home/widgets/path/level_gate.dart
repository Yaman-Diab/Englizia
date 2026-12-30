import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/presentation/home/path/unit_path_geometry.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/level_complete_card.dart';
import 'package:englizia/features/home/presentation/home/widgets/home_texts.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/trail_painter.dart';
import 'package:flutter/material.dart';

/// Where the level's path ends (ADR 34): the way on to the next level, locked
/// until this one's units are done. A track's last level ends at a flag.
class LevelGate extends StatelessWidget {
  const LevelGate({
    required this.home,
    required this.width,
    required this.onStart,
    super.key,
  });

  final HomeSnapshot home;
  final double width;
  final VoidCallback onStart;

  static const _way = 48.0;
  static const _mark = 56.0;
  static const _widest = 340.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final land = LandPalette.of(context);
    final level = home.level;
    final next = level.next;
    final done = level.completed;
    final (icon, tone) = done
        ? (AppIcon.check, colors.success)
        : next == null
        ? (AppIcon.unitFlag, null)
        : (AppIcon.lock, null);
    final title = done
        ? LevelCompleteCard.titleOf(home)
        : next == null
        ? 'home_gate_last'.tr(args: [level.label])
        : nextLevelText(home, next);
    final line = next == null
        ? null
        : done
        ? nextLevelText(home, next)
        : 'home_gate_locked'.tr(args: [level.label]);
    return Column(
      children: [
        CustomPaint(
          size: Size(width, _way),
          painter: TrailPainter(
            geometry: UnitPathGeometry.compute(
              width: width,
              stops: 0,
              current: null,
            ),
            drawn: const [],
            trail: land.trail,
            dashes: land.dashes,
            direction: Directionality.of(context),
            reached: done,
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.lg,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _widest),
            child: RaisedCard(
              raised: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MergeSemantics(
                    child: Column(
                      children: [
                        Container(
                          width: _mark,
                          height: _mark,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: tone?.surface ?? colors.soft,
                            shape: BoxShape.circle,
                          ),
                          child: AppIconView(
                            icon,
                            color: tone?.text ?? colors.textSecondary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: texts.title.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        if (line != null)
                          Text(
                            line,
                            textAlign: TextAlign.center,
                            style: texts.body.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (done && next != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      label: 'home_gate_go'.tr(args: [next.label]),
                      size: AppButtonSize.large,
                      onPressed: onStart,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
