import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/session/account_suspension.dart';
import 'package:englizia/features/account/presentation/suspended/cubit/suspended_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// «حسابك موقوف»: the panel suspended the account (the backend's note
/// B-37a). It says so and how to reach support; a guest, who keeps the
/// session, can ask whether the account works again, and a member, who was
/// signed out, goes back to sign-in.
///
/// ASSUMPTION(design): no screen is drawn for it; it is laid out as the
/// app's other one-message screens, from the shared parts.
class AccountSuspendedPage extends StatelessWidget {
  const AccountSuspendedPage({
    required this.onWhatsApp,
    required this.onEmail,
    required this.onLifted,
    required this.onBack,
    super.key,
  });

  final ValueChanged<String> onWhatsApp;
  final ValueChanged<String> onEmail;

  /// The account works again.
  final VoidCallback onLifted;

  /// A member's way back to sign-in. A guest has nowhere to go back to: the
  /// screen stands alone, and the phone's back leaves the app.
  final VoidCallback onBack;

  static const _badge = 96.0;
  static const _bodyMaxWidth = 300.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return BlocConsumer<SuspendedCubit, SuspendedState>(
      listenWhen: (before, now) => now.asked != before.asked,
      listener: (context, state) => switch (state.answer) {
        SuspensionCheck.lifted => onLifted(),
        SuspensionCheck.suspended => showNoticeSnackBar(
          context,
          icon: AppIcon.infoCircle,
          text: 'suspended_still'.tr(),
          tone: colors.info,
        ),
        SuspensionCheck.unreachable => showNoticeSnackBar(
          context,
          icon: AppIcon.wifiOff,
          text: 'error_network'.tr(),
          tone: colors.error,
        ),
        null => null,
      },
      builder: (context, state) {
        final whatsapp = state.whatsapp;
        final email = state.email;
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: context.contentPadding(
                        const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.xl,
                          vertical: AppSpacing.lg,
                        ),
                      ),
                      child: Column(
                        children: [
                          SizedBox.square(
                            dimension: _badge,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.error.surface,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.lock_outline_rounded,
                                size: AppSizes.iconLg,
                                color: colors.error.text,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Semantics(
                            header: true,
                            child: Text(
                              'suspended_title'.tr(),
                              textAlign: TextAlign.center,
                              style: texts.title.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: _bodyMaxWidth,
                            ),
                            child: Text(
                              whatsapp == null && email == null
                                  ? 'suspended_body'.tr()
                                  : 'suspended_body_support'.tr(),
                              textAlign: TextAlign.center,
                              style: texts.body.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: context.contentPadding(
                    const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.xl,
                      AppSpacing.sm,
                      AppSpacing.xl,
                      AppSpacing.md,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (whatsapp != null) ...[
                        AppButton(
                          label: 'settings_whatsapp'.tr(),
                          icon: Icons.chat_bubble_outline_rounded,
                          onPressed: () => onWhatsApp(whatsapp),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      if (email != null) ...[
                        AppButton(
                          label: 'settings_support_email'.tr(),
                          icon: Icons.mail_outline_rounded,
                          variant: whatsapp == null
                              ? AppButtonVariant.primary
                              : AppButtonVariant.secondary,
                          onPressed: () => onEmail(email),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      if (state.canAsk)
                        AppButton(
                          label: 'suspended_ask_again'.tr(),
                          variant: AppButtonVariant.text,
                          isLoading: state.asking,
                          onPressed: context.read<SuspendedCubit>().askAgain,
                        )
                      else
                        AppButton(
                          label: 'common_back'.tr(),
                          variant: AppButtonVariant.text,
                          onPressed: onBack,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
