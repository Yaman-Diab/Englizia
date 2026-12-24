import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_preview.dart';
import 'package:englizia/features/lessons/presentation/preview/cubit/lesson_preview_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Where a lesson's preview link lands (N-8). It opens the lesson's own
/// screens over itself as soon as the server has it, and holds the preview
/// open while they are; back on it, the lesson can be opened again as last
/// saved. An account that may not preview, a lesson that isn't there and a
/// phone signed out each say so here.
// ASSUMPTION(design): the design draws the refusal and the lesson not there;
// the page signed out and the one back from the lesson are the app's
// (docs/STATUS.md D-160).
class LessonPreviewPage extends StatelessWidget {
  const LessonPreviewPage({
    required this.onOpen,
    required this.onSignIn,
    required this.onOtherAccount,
    required this.onLeave,
    super.key,
  });

  /// Opens the lesson's screens over this page.
  final ValueChanged<LessonPreview> onOpen;

  /// To sign in, signed out.
  final VoidCallback onSignIn;

  /// To leave the account in use for the panel's.
  final VoidCallback onOtherAccount;

  /// Out of the preview, into the app.
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LessonPreviewCubit>();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onLeave();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: IconButton(
                  tooltip: 'common_close'.tr(),
                  onPressed: onLeave,
                  icon: AppIconView(
                    AppIcon.cross,
                    size: AppSizes.iconMd,
                    color: context.colors.textSecondary,
                  ),
                ),
              ),
              Expanded(
                child: BlocConsumer<LessonPreviewCubit, LessonPreviewState>(
                  listenWhen: (before, now) =>
                      now.view == PreviewView.opened &&
                      before.preview != now.preview,
                  listener: (_, state) => onOpen(state.preview!),
                  builder: (context, state) => switch (state.view) {
                    PreviewView.opening => const AppStateView.loading(),
                    PreviewView.failed => AppStateView.error(
                      message: state.failure.messageOrUnknown,
                      onRetry: cubit.open,
                    ),
                    PreviewView.signedOut => _Notice(
                      icon: AppIcon.person,
                      message: 'lesson_preview_signed_out'.tr(),
                      action: 'lesson_preview_sign_in'.tr(),
                      onAction: onSignIn,
                    ),
                    PreviewView.refused => _Notice(
                      icon: AppIcon.lock,
                      message: 'lesson_preview_refused'.tr(),
                      action: 'lesson_preview_other_account'.tr(),
                      onAction: onOtherAccount,
                    ),
                    PreviewView.missing => _Notice(
                      icon: AppIcon.pageSearch,
                      message: 'lesson_preview_missing'.tr(),
                      action: 'lesson_preview_leave'.tr(),
                      onAction: onLeave,
                    ),
                    PreviewView.opened => _Notice(
                      icon: AppIcon.eye,
                      message: 'lesson_preview_ended'.tr(),
                      action: 'lesson_preview_again'.tr(),
                      onAction: cubit.open,
                      other: 'lesson_preview_leave'.tr(),
                      onOther: onLeave,
                    ),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A word on the preview, with what can be done about it: an icon never
/// alone, its words always with it.
class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.message,
    required this.action,
    required this.onAction,
    this.other,
    this.onOther,
  });

  final AppIcon icon;
  final String message;
  final String action;
  final VoidCallback onAction;
  final String? other;
  final VoidCallback? onOther;

  static const _badge = 72.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: SingleChildScrollView(
        padding: context.contentPadding(
          const EdgeInsetsDirectional.all(AppSpacing.xl),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: _badge,
                height: _badge,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.info.surface,
                  shape: BoxShape.circle,
                ),
                child: AppIconView(
                  icon,
                  size: AppSizes.iconLg,
                  color: colors.info.fill,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: context.texts.title.copyWith(color: colors.textPrimary),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            AppButton(
              label: action,
              size: AppButtonSize.large,
              onPressed: onAction,
            ),
            if (other case final other?) ...[
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: other,
                variant: AppButtonVariant.secondary,
                onPressed: onOther,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
