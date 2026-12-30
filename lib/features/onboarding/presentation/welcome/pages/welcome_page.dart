import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/entrance.dart';
import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:englizia/features/onboarding/presentation/welcome/widgets/welcome_scene.dart';
import 'package:flutter/material.dart';

/// First screen for anyone without an account (requirements v3.0 §4.2):
/// the guide on their island, the promise on a sheet, "Start" into onboarding
/// and "I already have an account" into sign-in. Navigation is the router's
/// job, passed in.
class WelcomePage extends StatelessWidget {
  const WelcomePage({required this.onStart, required this.onSignIn, super.key});

  final VoidCallback onStart;
  final VoidCallback onSignIn;

  /// The picture's share of the room over the buttons, and its least height:
  /// on a short screen the words scroll.
  static const _sceneShare = .7;
  static const _sceneLeast = 220.0;

  /// Text measure from the design, so lines break the same way.
  static const _textWidth = 330.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return Scaffold(
      body: StatusBarInk(
        onDark: true,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, room) {
                    final scene = math.max(
                      _sceneLeast,
                      room.maxHeight * _sceneShare,
                    );
                    return SingleChildScrollView(
                      child: Column(
                        children: [
                          SheetShoulders(head: WelcomeScene(height: scene)),
                          Container(
                            constraints: BoxConstraints(
                              minHeight: math.max(0, room.maxHeight - scene),
                              maxWidth: _textWidth + AppSpacing.lg * 2,
                            ),
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: AppSpacing.lg,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Entrance(
                                  motion: EntranceMotion.up,
                                  delay: HeroEntrance.title,
                                  child: Text(
                                    'welcome_title'.tr(),
                                    textAlign: TextAlign.center,
                                    style: texts.display,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Entrance(
                                  motion: EntranceMotion.up,
                                  delay: HeroEntrance.body,
                                  child: Text(
                                    'welcome_body'.tr(),
                                    textAlign: TextAlign.center,
                                    style: texts.body.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Entrance(
                motion: EntranceMotion.up,
                delay: HeroEntrance.actions,
                child: Padding(
                  padding: context.contentPadding(
                    const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.xl,
                      AppSpacing.sm,
                      AppSpacing.xl,
                      AppSpacing.md,
                    ),
                  ),
                  child: Column(
                    children: [
                      AppButton(
                        label: 'welcome_start'.tr(),
                        onPressed: onStart,
                        size: AppButtonSize.large,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppButton(
                        label: 'welcome_have_account'.tr(),
                        onPressed: onSignIn,
                        variant: AppButtonVariant.text,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
