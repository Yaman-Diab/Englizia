import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/brand_mark.dart';
import 'package:englizia/core/design_system/widgets/account_button.dart';
import 'package:englizia/features/account/domain/entities/social_provider.dart';
import 'package:flutter/material.dart';

/// The providers as equal ways in, the last one used badged, then "or"
/// before the email form. The one signing in waits with a spinner for its
/// mark.
class SocialSignIn extends StatelessWidget {
  const SocialSignIn({
    required this.providers,
    required this.lastProvider,
    required this.onProvider,
    this.signingInWith,
    super.key,
  });

  /// The ways to offer, in order: Apple on iOS only (requirements §27),
  /// Google, then Telegram's bot, each while the panel has it on.
  final List<SocialProvider> providers;
  final SocialProvider? lastProvider;

  /// Null while signing in, by any way.
  final ValueChanged<SocialProvider>? onProvider;

  /// The provider signing in now.
  final SocialProvider? signingInWith;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    Widget button(SocialProvider provider) => AccountButton(
      isLoading: provider == signingInWith,
      label: switch (provider) {
        _ when provider == signingInWith => 'sign_in_signing_in'.tr(),
        SocialProvider.google => 'sign_in_google'.tr(),
        SocialProvider.apple => 'sign_in_apple'.tr(),
        SocialProvider.telegram => 'sign_in_telegram'.tr(),
      },
      mark: switch (provider) {
        SocialProvider.google => const BrandMarkView(BrandMark.google),
        SocialProvider.apple => const BrandMarkView(BrandMark.apple),
        SocialProvider.telegram => const BrandMarkView(BrandMark.telegram),
      },
      badge: provider == lastProvider ? 'sign_in_last_used'.tr() : null,
      onPressed: switch (onProvider) {
        final onProvider? => () => onProvider(provider),
        null => null,
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, provider) in providers.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          button(provider),
        ],
        const SizedBox(height: AppSpacing.lg),
        ExcludeSemantics(
          child: Row(
            children: [
              Expanded(child: Divider(color: colors.border)),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.md,
                ),
                child: Text(
                  'sign_in_or'.tr(),
                  style: context.texts.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
              Expanded(child: Divider(color: colors.border)),
            ],
          ),
        ),
      ],
    );
  }
}
