import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/audio/mic_cubit.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/action_sheet.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:flutter/material.dart';

/// Before the cloud hears the first try of an account, the learner's own yes
/// (privacy policy 3.4, D-188). Nothing is asked while the panel keeps the
/// phone's engine, for a child, a guest or a trial. Closed without an
/// answer, the phone hears this try and the sheet comes back next time.
// ASSUMPTION(design): no screen draws it; it follows the microphone sheet.
Future<void> askCloudSpeechIfNeeded(
  BuildContext context,
  MicCubit mic,
  SpeechTarget? target,
) async {
  if (!await mic.needsCloudConsent(target) || !context.mounted) return;
  final yes = await showCloudSpeechConsentSheet(context);
  if (yes != null) await mic.answerCloudConsent(yes: yes);
}

/// True on «موافق», false on «لا، يكفي الهاتف», null when closed.
Future<bool?> showCloudSpeechConsentSheet(BuildContext context) =>
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: sheetAnimation(context),
      builder: (_) => const _CloudSpeechSheet(),
    );

class _CloudSpeechSheet extends StatelessWidget {
  const _CloudSpeechSheet();

  static const _circle = 72.0;
  static const _iconSize = 36.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return SingleChildScrollView(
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
          Center(
            child: Container(
              width: _circle,
              height: _circle,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.primary.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.cloud_outlined,
                size: _iconSize,
                color: colors.primary.fill,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg + AppSpacing.xs),
          Semantics(
            header: true,
            child: Text(
              'cloud_speech_title'.tr(),
              textAlign: TextAlign.center,
              style: texts.title,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final line in [
            'cloud_speech_what'.tr(),
            'cloud_speech_kept'.tr(),
            'cloud_speech_change'.tr(),
          ]) ...[
            Text(line, style: texts.body.copyWith(color: colors.textSecondary)),
            const SizedBox(height: AppSpacing.sm),
          ],
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: 'cloud_speech_yes'.tr(),
            size: AppButtonSize.large,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'cloud_speech_no'.tr(),
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}
