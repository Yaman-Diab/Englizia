import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/entrance.dart';
import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/core/design_system/motion/hop_once.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/entities/level_end.dart';
import 'package:flutter/material.dart';

/// «أكملت المستوى» (N-14; the designer's batch 2, row 12): over home once the
/// islands have shown the last unit done. The learner moved on: «أكملت A1!
/// أنت الآن في A2» and «ابدأ A2»; nothing published after it: «والمستوى
/// التالي قريبًا» and back to the map; a grade: «انتقل إلى الصف الثامن» as a
/// choice, or «ابقَ في الصف السابع». The level's progress stays.
// ASSUMPTION(design): the screen isn't drawn (its words are the row's
// examples): the guide in a graduation cap on a success circle, the title,
// the buttons at the foot, on the hero's entrance.
class LevelCompletePage extends StatefulWidget {
  const LevelCompletePage({
    required this.end,
    required this.onDone,
    this.onShown,
    super.key,
  });

  final LevelEnd end;

  /// Closes the screen with the learner's choice; null for none.
  final ValueChanged<LevelEndChoice?> onDone;

  /// Once, as it opens: its sound.
  final VoidCallback? onShown;

  /// The level as the screen names it: a grade by its name.
  static String nameOf(HomeLevelRef level, LevelEndKind kind) =>
      kind == LevelEndKind.grade && level.name.isNotEmpty
      ? level.name
      : level.label;

  @override
  State<LevelCompletePage> createState() => _LevelCompletePageState();
}

class _LevelCompletePageState extends State<LevelCompletePage> {
  static const _circle = 200.0;
  static const _guide = 150.0;
  static const _hop = 16.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onShown?.call();
      AppHaptics.mediumImpact();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final end = widget.end;
    final done = LevelCompletePage.nameOf(end.done, end.kind);
    final next = switch (end.next) {
      final level? => LevelCompletePage.nameOf(level, end.kind),
      null => null,
    };
    final title = switch (end.kind) {
      LevelEndKind.moved when next != null => 'level_end_moved'.tr(
        namedArgs: {'done': done, 'next': next},
      ),
      LevelEndKind.grade => 'home_grade_done'.tr(args: [done]),
      _ => 'level_end_soon'.tr(args: [done]),
    };
    final actions = <Widget>[
      if (end.kind == LevelEndKind.moved && next != null)
        AppButton(
          label: 'home_start_level'.tr(args: [next]),
          size: AppButtonSize.large,
          onPressed: () => widget.onDone(null),
        )
      else if (end.kind == LevelEndKind.grade && next != null) ...[
        AppButton(
          label: 'level_end_next_grade'.tr(args: [next]),
          size: AppButtonSize.large,
          onPressed: () => widget.onDone(LevelEndChoice.nextGrade),
        ),
        AppButton(
          label: 'level_end_stay'.tr(args: [done]),
          size: AppButtonSize.large,
          variant: AppButtonVariant.secondary,
          onPressed: () => widget.onDone(null),
        ),
      ] else
        AppButton(
          label: 'level_end_to_map'.tr(),
          size: AppButtonSize.large,
          onPressed: () => widget.onDone(null),
        ),
    ];

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: context.contentPadding(
              const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.lg,
              ),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: box.maxHeight - AppSpacing.lg * 2,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.xxl),
                      Entrance(
                        motion: EntranceMotion.pop,
                        delay: HeroEntrance.badge,
                        child: Center(
                          child: Container(
                            width: _circle,
                            height: _circle,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colors.success.surface,
                              shape: BoxShape.circle,
                            ),
                            child: const ExcludeSemantics(
                              child: HopOnce(
                                delay: HeroEntrance.mascot,
                                height: _hop,
                                child: Mascot(
                                  expression: MascotExpression.ecstatic,
                                  prop: MascotProp.gradCap,
                                  size: _guide,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Entrance(
                        motion: EntranceMotion.up,
                        delay: HeroEntrance.title,
                        child: Semantics(
                          header: true,
                          liveRegion: true,
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: texts.title.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Entrance(
                    motion: EntranceMotion.up,
                    delay: HeroEntrance.actions,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.sm,
                      children: actions,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
