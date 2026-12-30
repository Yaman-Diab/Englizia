import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/hero_block.dart';
import 'package:englizia/core/design_system/widgets/sea_band.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:flutter/material.dart';

/// The sea with the guide on their island, the gear, and the learner's
/// picture with its level badge over the shore.
class MeHeader extends StatelessWidget {
  const MeHeader({
    required this.profile,
    required this.guest,
    required this.drift,
    required this.onSettings,
    super.key,
  });

  final Profile profile;
  final bool guest;
  final bool drift;
  final VoidCallback onSettings;

  /// The sea under the status bar, down to where the sheet's shoulders end.
  static const _band = 190.0;
  static const _photo = 108.0;
  static const _ring = 6.0;
  static const _corner = 36.0;

  /// How much of the picture stands under the shoulders.
  static const _below = 54.0;
  static const _badge = 32.0;
  static const _guide = 112.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final track = profile.active;
    final label = track?.levelLabel ?? '';
    final broken = profile.streak?.current == 0;
    final statusBar = MediaQuery.paddingOf(context).top;
    final band = statusBar + _band;
    // The sea fills a tablet's width; what is on it keeps to the column.
    final margin = ContentWidth.marginIn(
      MediaQuery.sizeOf(context).width,
      maxWidth: AppSizes.overviewMaxWidth,
    );
    return StatusBarInk(
      onDark: true,
      child: SizedBox(
        height: band + _below,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            SheetShoulders(
              head: SeaBand(
                farm: true,
                height: band,
                islandEnd: margin + SeaBand.island,
                drift: drift,
                guideSize: _guide,
                guide: guest
                    ? null
                    : Mascot(
                        expression: broken
                            ? MascotExpression.encourage
                            : MascotExpression.welcome,
                        waving: !broken,
                        size: _guide,
                        sparkles: false,
                      ),
              ),
            ),
            PositionedDirectional(
              top: statusBar + AppSpacing.sm,
              end: margin + AppSpacing.lg,
              child: HeroRoundButton(
                icon: Icons.settings_outlined,
                label: 'me_settings'.tr(),
                onPressed: onSettings,
                solid: true,
              ),
            ),
            PositionedDirectional(
              bottom: 0,
              start: margin + AppSpacing.lg,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: _photo,
                      height: _photo,
                      padding: const EdgeInsets.all(_ring),
                      decoration: BoxDecoration(
                        color: colors.background,
                        borderRadius: BorderRadius.circular(_corner),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: heroGradient(colors.primary),
                          borderRadius: BorderRadius.circular(_corner - _ring),
                        ),
                        child: Center(
                          child: MediaQuery.withNoTextScaling(
                            child: Text(
                              profile.name.trim().characters.firstOrNull ?? '',
                              style: texts.display.copyWith(
                                color: colors.onPrimaryStrong,
                                fontSize: 46,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (label.isNotEmpty)
                    PositionedDirectional(
                      bottom: -AppSpacing.xs,
                      end: -AppSpacing.sm,
                      child: Semantics(
                        label: track!.isSchool
                            ? track.levelName
                            : 'me_level_semantics'.tr(args: [label]),
                        excludeSemantics: true,
                        child: Container(
                          height: _badge,
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.textPrimary,
                            borderRadius: BorderRadius.circular(_badge / 2),
                            border: Border.all(
                              color: colors.background,
                              width: 3,
                            ),
                          ),
                          child: Text(
                            label,
                            style: texts.captionStrong.copyWith(
                              color: colors.background,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
