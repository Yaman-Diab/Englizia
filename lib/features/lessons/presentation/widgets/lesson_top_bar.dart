import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/hero_block.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:flutter/material.dart';

/// The blue first line of a lesson, up behind the status bar: the way out, its
/// name and kind, and what can be set. The page's own blue goes on under it
/// ([LessonGround]) and scrolls away; the line stays.
class LessonTopBar extends StatelessWidget {
  const LessonTopBar({
    required this.title,
    required this.kind,
    required this.onExit,
    this.action,
    super.key,
  });

  final String? title;

  /// Null until the lesson has loaded.
  final String? kind;
  final VoidCallback onExit;
  final Widget? action;

  static const height = 64.0;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final ink = context.colors.onPrimaryStrong;
    final title = this.title;
    final kind = this.kind;
    return StatusBarInk(
      onDark: true,
      child: ColoredBox(
        color: context.colors.primary.strong,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: height,
            child: ContentWidth.overview(
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.lg,
                ),
                child: Row(
                  children: [
                    HeroRoundButton(
                      icon: Icons.close_rounded,
                      label: 'lesson_gv_exit'.tr(),
                      onPressed: onExit,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (title != null)
                            Flexible(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: texts.bodyStrong.copyWith(color: ink),
                              ),
                            ),
                          if (kind != null)
                            Text(
                              kind,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: texts.caption.copyWith(color: ink),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    // The name stays in the middle with nothing to set.
                    action ??
                        const SizedBox.square(dimension: HeroIconBox.size),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The blue that goes on under a [LessonTopBar], a little darker at its foot.
class LessonGround extends StatelessWidget {
  const LessonGround({this.child, super.key});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final ToneColors tone = context.colors.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tone.strong, Color.lerp(tone.strong, tone.edge, _darker)!],
        ),
      ),
      child: child,
    );
  }

  static const _darker = .4;
}
