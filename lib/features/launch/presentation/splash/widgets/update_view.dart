import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/question_scene.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:englizia/features/launch/presentation/splash/cubit/splash_state.dart';
import 'package:englizia/features/launch/presentation/splash/widgets/store_link_field.dart';
import 'package:flutter/material.dart';

/// A version too old to run (App Update 01 and 02, ADR 19): the guide says so
/// from the lessons' hills, and the one way on is the store, or its link when
/// no store opened.
// ASSUMPTION(design): App Update is drawn in the look before ADR 33.
class UpdateView extends StatelessWidget {
  const UpdateView({required this.state, required this.onUpdate, super.key});

  final SplashState state;
  final VoidCallback onUpdate;

  /// The guide with what it says close over it; what is left is the name's,
  /// with room for it.
  static const _scene = 340.0;
  static const _nameRoom = 96.0;

  @override
  Widget build(BuildContext context) {
    return StatusBarInk(
      onDark: Theme.of(context).brightness == Brightness.dark,
      child: SceneBackdrop(
        on: true,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: context.contentPadding(
                    const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xl,
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final over = box.maxHeight - _scene;
                      return Column(
                        children: [
                          if (over >= _nameRoom)
                            SizedBox(height: over, child: const _Name()),
                          const Expanded(child: _Says()),
                        ],
                      );
                    },
                  ),
                ),
              ),
              SceneFoot(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.storeFailed) ...[
                      StoreLinkField(link: state.storePage),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    AppButton(
                      label: 'update_required_action'.tr(),
                      size: AppButtonSize.large,
                      onPressed: onUpdate,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Name extends StatelessWidget {
  const _Name();

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      'app_wordmark'.tr(),
      textDirection: TextDirection.ltr,
      style: context.texts.display.copyWith(color: context.colors.primary.text),
    ),
  );
}

class _Says extends StatelessWidget {
  const _Says();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return QuestionScene(
      face: MascotExpression.happy,
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'update_required_title'.tr(),
                textAlign: TextAlign.center,
                style: texts.title.copyWith(color: colors.textPrimary),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'update_required_body'.tr(),
              textAlign: TextAlign.center,
              style: texts.body.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
