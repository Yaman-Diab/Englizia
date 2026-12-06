import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_text_field.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/features/account/domain/entities/new_account.dart';
import 'package:englizia/features/me/domain/entities/account_deletion.dart';
import 'package:englizia/features/me/presentation/settings/cubit/delete_account_cubit.dart';
import 'package:englizia/features/me/presentation/settings/cubit/preferences_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// A wrong current password is said under its field; anything else in the
/// band. The server answers with its own code, or names [field].
bool _wrongPassword(Failure failure, String field) =>
    failure is ValidationFailure &&
    (failure.code == ApiErrorCodes.currentPasswordInvalid ||
        failure.firstCodeFor(field) != null);

/// «كلمة المرور»: the current one, the new one with its rule in sight, and
/// «حفظ» once both are there.
class PasswordPage extends StatefulWidget {
  const PasswordPage({required this.onBack, required this.onSaved, super.key});

  final VoidCallback onBack;

  /// Back to the settings, which say it was saved.
  final VoidCallback onSaved;

  @override
  State<PasswordPage> createState() => _PasswordPageState();
}

class _PasswordPageState extends State<PasswordPage> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  var _wrong = false;

  bool get _ruleMet => AccountRules.isPassword(_next.text);

  bool get _ready => _ruleMet && _current.text.isNotEmpty;

  Future<void> _save() async {
    if (!_ready) return;
    final failure = await context.read<PreferencesCubit>().changePassword(
      _current.text,
      _next.text,
    );
    if (!mounted) return;
    if (failure == null) return widget.onSaved();
    if (_wrongPassword(failure, 'currentPassword')) {
      setState(() => _wrong = true);
    } else {
      showFailureSnackBar(context, failure);
    }
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saving = context.select((PreferencesCubit c) => c.state.saving);
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'common_back'.tr(),
          onPressed: widget.onBack,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Text('settings_password'.tr()),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.xl - AppSpacing.xs,
            AppSpacing.lg + 4,
            AppSpacing.xl - AppSpacing.xs,
            AppSpacing.lg,
          ),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  label: 'settings_current_password'.tr(),
                  icon: AppIcon.lock,
                  controller: _current,
                  obscurable: true,
                  readOnly: saving,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.password],
                  message: _wrong
                      ? FieldMessage(
                          'settings_password_wrong'.tr(),
                          FieldMessageTone.error,
                        )
                      : null,
                  onChanged: (_) => setState(() => _wrong = false),
                ),
                const SizedBox(height: AppSpacing.lg + 4),
                AppTextField(
                  label: 'settings_new_password'.tr(),
                  icon: AppIcon.lock,
                  controller: _next,
                  obscurable: true,
                  readOnly: saving,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  message: FieldMessage(
                    'account_password_rule'.plural(
                      AccountRules.passwordMinLength,
                    ),
                    _ruleMet ? FieldMessageTone.success : FieldMessageTone.hint,
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _save(),
                ),
                const Spacer(),
                AppButton(
                  label: 'common_save'.tr(),
                  isLoading: saving,
                  onPressed: _ready ? _save : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// «حذف الحساب» (designs 12.06 and 12.07, worded by the backend's note
/// B-38): what will go and when, then one of the account's own ways to
/// confirm. A guest has none to confirm with, and is deleted at once.
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({
    required this.onBack,
    required this.onDeleted,
    super.key,
  });

  final VoidCallback onBack;

  /// The server took the deletion: the account's sessions are over.
  final ValueChanged<AccountDeletion> onDeleted;

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

enum _Step { warn, confirm }

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final _password = TextEditingController();
  var _step = _Step.warn;
  var _wrong = false;

  /// A guest goes from the warning straight to the deletion.
  Future<void> _continue() async {
    final cubit = context.read<DeleteAccountCubit>();
    final failure = await cubit.readWays();
    if (!mounted) return;
    if (failure != null) return showFailureSnackBar(context, failure);
    if (cubit.state.ways?.guest ?? false) return _delete();
    setState(() => _step = _Step.confirm);
  }

  Future<void> _delete() async {
    final cubit = context.read<DeleteAccountCubit>();
    final failure = await cubit.delete(password: _password.text);
    if (!mounted) return;
    if (cubit.state.deletion case final deletion?) {
      return widget.onDeleted(deletion);
    }
    if (failure == null) return;
    if (failure.code == ApiErrorCodes.currentPasswordInvalid) {
      setState(() => _wrong = true);
    } else {
      showFailureSnackBar(context, failure);
    }
  }

  Future<void> _prove() async {
    final failure = await context.read<DeleteAccountCubit>().proveWithGoogle();
    if (mounted) showFailureSnackBar(context, failure);
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final state = context.watch<DeleteAccountCubit>().state;
    // The ways were read again and none is left to show: back to the start.
    final step = state.ways == null ? _Step.warn : _step;
    return PopScope(
      canPop: step == _Step.warn && !state.sending,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && step == _Step.confirm && !state.sending) {
          setState(() => _step = _Step.warn);
        }
      },
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'common_back'.tr(),
            onPressed: state.sending
                ? null
                : step == _Step.warn
                ? widget.onBack
                : () => setState(() => _step = _Step.warn),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(
            step == _Step.warn
                ? 'settings_delete'.tr()
                : 'settings_delete_confirm'.tr(),
          ),
        ),
        body: SafeArea(
          child: switch (step) {
            _Step.warn => _warning(context, state),
            _Step.confirm => _confirming(context, state),
          },
        ),
      ),
    );
  }

  Widget _warning(BuildContext context, DeleteAccountState state) {
    final colors = context.colors;
    final texts = context.texts;
    final guest = state.ways?.guest ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xl,
              28,
              AppSpacing.xl,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.error.surface,
                      shape: BoxShape.circle,
                    ),
                    child: AppIconView(
                      AppIcon.errorCircle,
                      size: 32,
                      color: colors.error.fill,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Semantics(
                  header: true,
                  child: Text(
                    'settings_delete_title'.tr(),
                    textAlign: TextAlign.center,
                    style: texts.title,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg + 4),
                Text(
                  'settings_delete_will'.tr(),
                  style: texts.bodyStrong.copyWith(
                    fontSize: 14,
                    height: 22 / 14,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final line in [
                  'settings_delete_progress'.tr(),
                  'settings_delete_words'.tr(),
                  'settings_delete_tests'.tr(),
                ])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      bottom: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: colors.textSecondary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm + 2),
                        Expanded(child: Text(line, style: texts.body)),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                // A guest's goes at once; any other waits, and signing in
                // meanwhile cancels it.
                Text(
                  guest
                      ? 'settings_delete_now'.tr()
                      : 'settings_delete_wait'.tr(),
                  style: texts.bodyStrong,
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.xl,
            AppSpacing.sm,
            AppSpacing.xl,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppButton(
                label: 'common_cancel'.tr(),
                onPressed: state.sending ? null : widget.onBack,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: guest
                    ? 'settings_delete_button'.tr()
                    : 'settings_delete_continue'.tr(),
                variant: AppButtonVariant.destructive,
                isLoading: state.reading || state.sending,
                onPressed: _continue,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _confirming(BuildContext context, DeleteAccountState state) {
    final colors = context.colors;
    final ways = state.ways ?? const DeletionWays();
    final ready = state.proved || (ways.password && _password.text.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xl - AppSpacing.xs,
              AppSpacing.xl,
              AppSpacing.xl - AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ways.password)
                  AppTextField(
                    label: 'settings_delete_type'.tr(),
                    icon: AppIcon.lock,
                    controller: _password,
                    obscurable: true,
                    readOnly: state.busy || state.proved,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.visiblePassword,
                    autofillHints: const [AutofillHints.password],
                    message: _wrong
                        ? FieldMessage(
                            'settings_password_wrong'.tr(),
                            FieldMessageTone.error,
                          )
                        : null,
                    onChanged: (_) => setState(() => _wrong = false),
                  ),
                if (ways.google) ...[
                  // Either way confirms: the account's own choice.
                  if (ways.password)
                    Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        vertical: AppSpacing.md,
                      ),
                      child: Text(
                        'sign_in_or'.tr(),
                        textAlign: TextAlign.center,
                        style: context.texts.body.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    )
                  else ...[
                    Text(
                      'settings_delete_reauth'.tr(),
                      style: context.texts.bodyStrong.copyWith(
                        fontSize: 14,
                        height: 22 / 14,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  AppButton(
                    label: 'settings_delete_with'.tr(
                      args: ['settings_google'.tr()],
                    ),
                    variant: AppButtonVariant.secondary,
                    isLoading: state.proving,
                    isDone: state.proved,
                    onPressed: state.proved || state.busy ? null : _prove,
                  ),
                ] else if (!ways.password)
                  // An account the app has no way to confirm for: one that
                  // signs in with Apple alone, until Apple sign-in is built.
                  Text(
                    'settings_delete_unavailable'.tr(),
                    style: context.texts.body,
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.xl - AppSpacing.xs,
            AppSpacing.sm,
            AppSpacing.xl - AppSpacing.xs,
            AppSpacing.lg,
          ),
          child: FilledButton(
            onPressed: ready && !state.busy ? _delete : null,
            style: FilledButton.styleFrom(
              backgroundColor: colors.error.fill,
              foregroundColor: colors.surface,
              minimumSize: const Size.fromHeight(AppSizes.minTapTarget + 8),
            ),
            child: Text('settings_delete_button'.tr()),
          ),
        ),
      ],
    );
  }
}

/// After «حذف الحساب», with the session over: when the account goes, by the
/// phone's clock, and that signing in before then keeps it; with no
/// [deletesAt], a guest's, that it is gone.
class AccountDeletedPage extends StatelessWidget {
  const AccountDeletedPage({required this.onStart, this.deletesAt, super.key});

  final DateTime? deletesAt;

  /// «العودة إلى البداية».
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final day = deletesAt?.toLocal();
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: Mascot(
                    expression: MascotExpression.understand,
                    size: 160,
                    sparkles: false,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    day == null
                        ? 'settings_delete_done'.tr()
                        : 'settings_delete_scheduled'.tr(
                            args: [formatDay(day, context.locale.languageCode)],
                          ),
                    textAlign: TextAlign.center,
                    style: texts.title,
                  ),
                ),
                if (day != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'settings_delete_scheduled_hint'.tr(),
                    textAlign: TextAlign.center,
                    style: texts.body.copyWith(color: colors.textSecondary),
                  ),
                ],
                const SizedBox(height: 28),
                AppButton(
                  label: 'settings_delete_start'.tr(),
                  onPressed: onStart,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
