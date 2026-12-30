import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/icons/brand_mark.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/design_system/widgets/app_text_field.dart';
import 'package:englizia/core/design_system/widgets/content_app_bar.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/design_system/widgets/icon_square.dart';
import 'package:englizia/core/design_system/widgets/notice_card.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/account/domain/entities/new_account.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sheets.dart';
import 'package:englizia/features/me/presentation/owner_proof/cubit/owner_proof_cubit.dart';
import 'package:englizia/features/me/presentation/owner_proof/widgets/owner_proof_form.dart';
import 'package:englizia/features/me/presentation/settings/widgets/settings_parts.dart';
import 'package:englizia/features/me/presentation/sign_in_methods/cubit/sign_in_methods_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// A change the server took: it emailed an alert (batch 5 row 42). Needs a
/// `SignInMethodsCubit` above [context].
void showWaysChanged(BuildContext context) => showNoticeSnackBar(
  context,
  icon: AppIcon.checkCircle,
  // ASSUMPTION(design): an account with no email gets no alert; the words
  // for it (STATUS D-155).
  text: context.read<SignInMethodsCubit>().state.ways?.email != null
      ? 'ways_alert'.tr()
      : 'ways_done'.tr(),
  tone: context.colors.success,
);

/// «أضف كلمة مرور» (batch 5 row 43), in the design's order: the owner
/// confirms, then types the new password. True once the server took it.
/// Needs a `SignInMethodsCubit` and an `OwnerProofCubit` above [context].
Future<bool> confirmAndAddPassword(
  BuildContext context, {
  required Future<bool?> Function() onTelegram,
}) async {
  final cubit = context.read<SignInMethodsCubit>();
  final ways = cubit.state.ways;
  if (ways == null) return false;
  AccountProof? confirmed;
  context.read<OwnerProofCubit>().use(ways);
  final proved = await showOwnerProofSheet(
    context,
    onConfirm: (proof) async {
      confirmed = proof;
      return null;
    },
    onTelegram: onTelegram,
  );
  final proof = confirmed;
  if (!(proved ?? false) || proof == null || !context.mounted) return false;
  final added = await showMeSheet<bool>(
    context,
    (_) => BlocProvider.value(
      value: cubit,
      child: _AddPasswordSheet(proof: proof),
    ),
  );
  return added ?? false;
}

/// «وسائل الدخول» (design 12.04 as batch 5's rows 41–43 and batch 6's row 4
/// describe it; no screen was drawn): the email and password, Google, Apple,
/// Telegram and the email's code, each linked with «افصل» or not with
/// «اربط». Every change asks «أكّد أنك صاحب الحساب» first, and the server
/// emails an alert after it.
class SignInMethodsPage extends StatefulWidget {
  const SignInMethodsPage({
    required this.onBack,
    required this.onTelegram,
    super.key,
  });

  final VoidCallback onBack;

  /// Telegram's screens for [aim]; true once the number was shared there.
  final Future<bool?> Function(TelegramAim aim) onTelegram;

  @override
  State<SignInMethodsPage> createState() => _SignInMethodsPageState();
}

class _SignInMethodsPageState extends State<SignInMethodsPage> {
  SignInMethodsCubit get _cubit => context.read<SignInMethodsCubit>();

  /// «أكّد أنك صاحب الحساب», then [change] with its proof.
  Future<void> _confirm(
    Future<Failure?> Function(AccountProof proof) change,
  ) async {
    final ways = _cubit.state.ways;
    if (ways == null) return;
    context.read<OwnerProofCubit>().use(ways);
    final done = await showOwnerProofSheet(
      context,
      onConfirm: change,
      onTelegram: () => widget.onTelegram(TelegramAim.confirm),
      messageOf: _messageOf,
    );
    if (done ?? false) _changed();
  }

  void _changed() {
    if (mounted) showWaysChanged(context);
  }

  /// Linking a way another learner has is said as the design words it.
  static String? _messageOf(Failure failure) =>
      failure.code == ApiErrorCodes.externalLoginConflict
      ? 'ways_taken'.tr()
      : null;

  Future<void> _linkGoogle() async {
    final (picked, failure) = await _cubit.pickGoogle();
    if (!mounted) return;
    showFailureSnackBar(context, failure);
    if (picked) await _confirm(_cubit.linkGoogle);
  }

  Future<void> _linkTelegram() async {
    final shared = await widget.onTelegram(TelegramAim.link);
    if (!mounted || !(shared ?? false) || !_cubit.telegramShared()) return;
    await _confirm(_cubit.linkTelegram);
  }

  Future<void> _unlink(SignInMethod way) =>
      _confirm((proof) => _cubit.unlink(way, proof));

  Future<void> _addPassword() async {
    final added = await confirmAndAddPassword(
      context,
      onTelegram: () => widget.onTelegram(TelegramAim.confirm),
    );
    if (added) _changed();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SignInMethodsCubit>().state;
    final ways = state.ways;
    return Scaffold(
      backgroundColor: context.colors.soft,
      appBar: ContentAppBar(
        title: 'settings_sign_in'.tr(),
        onBack: widget.onBack,
      ),
      body: SafeArea(
        child: switch ((ways, state.failure)) {
          (final ways?, _) => _ways(context, state, ways),
          (null, final failure?) => AppStateView.error(
            message: failure.localizedMessage,
            onRetry: _cubit.start,
          ),
          _ => const AppStateView.loading(),
        },
      ),
    );
  }

  Widget _ways(
    BuildContext context,
    SignInMethodsState state,
    AccountWays ways,
  ) {
    final busy = state.googling;
    // The last way in can't go: its «افصل» is off, and the line says why.
    final last = switch (ways.methods.toList()) {
      [SignInMethod.google || SignInMethod.apple || SignInMethod.telegram] =>
        true,
      _ => false,
    };
    final rows = <Widget>[
      if (ways.password || state.canAddPassword)
        _WayRow(
          mark: const _Mark.icon(AppIcon.lock),
          label: 'settings_sign_in_email'.tr(),
          detail: ways.email,
          status: ways.password ? _Status.added : null,
          action: ways.password
              ? null
              : _Action('ways_add_password'.tr(), _addPassword),
        ),
      if (ways.google || state.canLink(SignInMethod.google))
        _WayRow(
          mark: const _Mark.brand(BrandMark.google),
          label: 'settings_google'.tr(),
          status: ways.google ? _Status.linked : null,
          action: _linkAction(state, SignInMethod.google, busy),
        ),
      // Apple's sign-in isn't built (STATUS D-031): a linked Apple can go.
      if (ways.apple)
        _WayRow(
          mark: const _Mark.brand(BrandMark.apple),
          label: 'settings_apple'.tr(),
          status: _Status.linked,
          action: _linkAction(state, SignInMethod.apple, busy),
        ),
      // No number: the server doesn't send it to the app.
      if (ways.telegram || state.canLink(SignInMethod.telegram))
        _WayRow(
          mark: const _Mark.brand(BrandMark.telegram),
          label: 'settings_telegram'.tr(),
          status: ways.telegram ? _Status.linked : null,
          action: _linkAction(state, SignInMethod.telegram, busy),
        ),
      // The confirmed email itself: nothing to link or unlink.
      if (ways.emailCode)
        _WayRow(
          mark: const _Mark.icon(AppIcon.mail),
          label: 'settings_email_code'.tr(),
          detail: ways.email,
          status: _Status.added,
        ),
    ];
    return ListView(
      padding: context.contentPadding(
        const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.xl - AppSpacing.xs,
          AppSpacing.sm,
          AppSpacing.xl - AppSpacing.xs,
          AppSpacing.xl,
        ),
      ),
      children: [
        SettingsGroup(
          title: 'ways_title'.tr(),
          rows: rows,
          above: last
              ? null
              : Text(
                  'ways_lead'.tr(),
                  style: context.texts.body.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
        ),
        if (last)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xs,
              AppSpacing.sm + 2,
              AppSpacing.xs,
              0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIconView(
                  AppIcon.infoCircle,
                  size: 18,
                  color: context.colors.textSecondary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'ways_last'.tr(),
                    style: context.texts.caption.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  _Action? _linkAction(SignInMethodsState state, SignInMethod way, bool busy) {
    final ways = state.ways!;
    if (ways.methods.contains(way)) {
      return _Action(
        'ways_unlink'.tr(),
        state.canUnlink(way) ? () => _unlink(way) : null,
      );
    }
    final link = switch (way) {
      SignInMethod.google => _linkGoogle,
      SignInMethod.telegram => _linkTelegram,
      _ => null,
    };
    return _Action('ways_link'.tr(), busy ? null : link);
  }
}

/// A row's button: «اربط», «افصل», «أضف كلمة مرور»; off with no [onPressed].
final class _Action {
  const _Action(this.label, this.onPressed);

  final String label;
  final VoidCallback? onPressed;
}

/// A provider is «مربوط»; the password and the email's code «مضاف».
enum _Status { linked, added }

/// A way's mark: the provider's, or an icon for the app's own ways.
final class _Mark {
  const _Mark.brand(BrandMark this.brand) : icon = null;

  const _Mark.icon(AppIcon this.icon) : brand = null;

  final BrandMark? brand;
  final AppIcon? icon;
}

class _WayRow extends StatelessWidget {
  const _WayRow({
    required this.mark,
    required this.label,
    this.status,
    this.detail,
    this.action,
  });

  final _Mark mark;
  final String label;

  /// The email, which reads left to right.
  final String? detail;

  /// Said with an icon, not by color alone; none while not linked.
  final _Status? status;
  final _Action? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final action = this.action;
    final detail = this.detail;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            switch (mark) {
              _Mark(:final icon?) => IconSquare.app(
                icon,
                tile: colors.tiles.navy,
              ),
              _Mark(:final brand) => SizedBox.square(
                dimension: IconSquare.side,
                child: Center(
                  child: SizedBox.square(
                    dimension: AppSizes.iconMd,
                    child: brand == null ? null : BrandMarkView(brand),
                  ),
                ),
              ),
            },
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: texts.bodyStrong.copyWith(
                      fontSize: 15,
                      height: 24 / 15,
                      color: colors.textPrimary,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: texts.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  if (status case final status?)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIconView(
                          AppIcon.checkCircle,
                          size: 14,
                          color: colors.success.fill,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          switch (status) {
                            _Status.linked => 'ways_linked'.tr(),
                            _Status.added => 'ways_added'.tr(),
                          },
                          style: texts.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            if (action != null) ...[
              const SizedBox(width: AppSpacing.sm),
              TextButton(
                onPressed: action.onPressed,
                child: Text(action.label),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// «أضف كلمة مرور» once the owner confirmed: «كلمة المرور الجديدة» and
/// «أكّدها», the rule in sight. True once the server took it.
class _AddPasswordSheet extends StatefulWidget {
  const _AddPasswordSheet({required this.proof});

  final AccountProof proof;

  @override
  State<_AddPasswordSheet> createState() => _AddPasswordSheetState();
}

class _AddPasswordSheetState extends State<_AddPasswordSheet> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  var _saving = false;
  String? _error;

  bool get _ruleMet => AccountRules.isPassword(_password.text);

  bool get _same => _again.text == _password.text;

  bool get _ready => _ruleMet && _same && !_saving;

  Future<void> _save() async {
    if (!_ready) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final failure = await context.read<SignInMethodsCubit>().addPassword(
      _password.text,
      widget.proof,
    );
    if (!mounted) return;
    if (failure == null) return Navigator.of(context).pop(true);
    setState(() {
      _saving = false;
      _error = failure.localizedMessage;
    });
  }

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MeSheetHeading(title: 'ways_add_password'.tr()),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'settings_new_password'.tr(),
            icon: AppIcon.lock,
            controller: _password,
            obscurable: true,
            readOnly: _saving,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.visiblePassword,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            message: FieldMessage(
              'account_password_rule'.plural(AccountRules.passwordMinLength),
              _ruleMet ? FieldMessageTone.success : FieldMessageTone.hint,
            ),
            onChanged: (_) => setState(() => _error = null),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            label: 'ways_password_again'.tr(),
            icon: AppIcon.lock,
            controller: _again,
            obscurable: true,
            readOnly: _saving,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.visiblePassword,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            message: _again.text.isNotEmpty && !_same
                ? FieldMessage(
                    'ways_password_differs'.tr(),
                    FieldMessageTone.error,
                  )
                : null,
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: AppSpacing.lg + 4),
          if (error != null) ...[
            NoticeCard(icon: AppIcon.errorCircle, title: error, error: true),
            const SizedBox(height: AppSpacing.md),
          ],
          AppButton(
            label: 'common_save'.tr(),
            isLoading: _saving,
            onPressed: _ready ? _save : null,
          ),
        ],
      ),
    );
  }
}
