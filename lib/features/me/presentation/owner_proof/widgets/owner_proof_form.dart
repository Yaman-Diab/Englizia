import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_text_field.dart';
import 'package:englizia/core/design_system/widgets/code_boxes.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/notice_card.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sheets.dart';
import 'package:englizia/features/me/presentation/owner_proof/cubit/owner_proof_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// «أكّد أنك صاحب الحساب» as a sheet before a change to the account
/// (the backend's note N-13): true once [onConfirm] took the proof. Needs an
/// `OwnerProofCubit` above [context].
Future<bool?> showOwnerProofSheet(
  BuildContext context, {
  required Future<Failure?> Function(AccountProof proof) onConfirm,
  required Future<bool?> Function() onTelegram,
  String? Function(Failure failure)? messageOf,
}) {
  // Each change is confirmed anew.
  final proofs = context.read<OwnerProofCubit>()..reset();
  return showMeSheet<bool>(
    context,
    (sheet) => BlocProvider.value(
      value: proofs,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MeSheetHeading(title: 'owner_title'.tr()),
          const SizedBox(height: AppSpacing.md),
          OwnerProofPanel(
            action: 'owner_confirm'.tr(),
            onTelegram: onTelegram,
            messageOf: messageOf,
            onConfirm: (proof) async {
              final failure = await onConfirm(proof);
              if (failure == null && sheet.mounted) {
                Navigator.of(sheet).pop(true);
              }
              return failure;
            },
          ),
        ],
      ),
    ),
  );
}

/// The ways the account confirms with, from its own (design 12.07, batch 6
/// row 4): the password typed, Google signed in to again, a code sent to the
/// email, Telegram's number shared again; «أو» between them, and [action]
/// under them. Once Google or Telegram proves it, the others close. A
/// refusal [onConfirm] answers is said under its field, or above [action]:
/// a band would hide behind a sheet.
class OwnerProofPanel extends StatefulWidget {
  const OwnerProofPanel({
    required this.action,
    required this.onConfirm,
    required this.onTelegram,
    this.messageOf,
    this.destructive = false,
    this.page = false,
    super.key,
  });

  final String action;

  /// Sends the change with the proof: its failure, or null once taken.
  final Future<Failure?> Function(AccountProof proof) onConfirm;

  /// Opens Telegram's screens; true once the number was shared there.
  final Future<bool?> Function() onTelegram;

  /// The change's own words for a refusal, where they differ from the
  /// app's.
  final String? Function(Failure failure)? messageOf;

  /// [action] loses something: in the error color.
  final bool destructive;

  /// Fills a page: the ways scroll, and [action] stays at the bottom.
  final bool page;

  @override
  State<OwnerProofPanel> createState() => _OwnerProofPanelState();
}

class _OwnerProofPanelState extends State<OwnerProofPanel> {
  final _password = TextEditingController();
  final _code = TextEditingController();
  OwnerProofProblem? _problem;
  String? _error;
  var _sending = false;

  AccountProof? get _proof => context.read<OwnerProofCubit>().proof(
    password: _password.text,
    code: _code.text,
  );

  Future<void> _confirm() async {
    final proof = _proof;
    if (proof == null || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final failure = await widget.onConfirm(proof);
    if (!mounted) return;
    setState(() => _sending = false);
    if (failure == null) return;
    context.read<OwnerProofCubit>().refused(failure);
    final problem = OwnerProofCubit.problemOf(failure, proof);
    setState(() {
      _problem = problem;
      if (problem == OwnerProofProblem.code) _code.clear();
      if (problem == null) {
        _error = widget.messageOf?.call(failure) ?? failure.localizedMessage;
      }
    });
  }

  void _changed() => setState(() {
    _problem = null;
    _error = null;
  });

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final state = context.watch<OwnerProofCubit>().state;
    final ready = state.any && !state.busy && !_sending && _proof != null;
    final form = _Form(
      password: _password,
      code: _code,
      problem: _problem,
      locked: _sending,
      onTelegram: widget.onTelegram,
      onChanged: _changed,
      onFailure: (failure) {
        if (mounted) setState(() => _error = failure.localizedMessage);
      },
    );
    final button = widget.destructive
        ? FilledButton(
            onPressed: ready ? _confirm : null,
            style: FilledButton.styleFrom(
              backgroundColor: colors.error.fill,
              foregroundColor: colors.surface,
              minimumSize: const Size.fromHeight(AppSizes.minTapTarget + 8),
            ),
            child: Text(widget.action),
          )
        : AppButton(
            label: widget.action,
            isLoading: _sending,
            onPressed: ready ? _confirm : null,
          );
    final error = _error;
    final footer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          NoticeCard(icon: AppIcon.errorCircle, title: error, error: true),
          const SizedBox(height: AppSpacing.md),
        ],
        button,
      ],
    );
    if (!widget.page) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          form,
          const SizedBox(height: AppSpacing.lg + 4),
          footer,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: context.contentPadding(
              const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl - AppSpacing.xs,
                AppSpacing.xl,
                AppSpacing.xl - AppSpacing.xs,
                AppSpacing.sm,
              ),
            ),
            child: form,
          ),
        ),
        Padding(
          padding: context.contentPadding(
            const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xl - AppSpacing.xs,
              AppSpacing.sm,
              AppSpacing.xl - AppSpacing.xs,
              AppSpacing.lg,
            ),
          ),
          child: footer,
        ),
      ],
    );
  }
}

class _Form extends StatelessWidget {
  const _Form({
    required this.password,
    required this.code,
    required this.problem,
    required this.locked,
    required this.onTelegram,
    required this.onChanged,
    required this.onFailure,
  });

  final TextEditingController password;
  final TextEditingController code;
  final OwnerProofProblem? problem;
  final bool locked;
  final Future<bool?> Function() onTelegram;
  final VoidCallback onChanged;

  /// Google's sheet or the code failed: said with the panel's refusals.
  final ValueChanged<Failure> onFailure;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<OwnerProofCubit>().state;
    final cubit = context.read<OwnerProofCubit>();
    // An account the app has no way to confirm for: one that signs in with
    // Apple alone, until Apple's sign-in is built.
    if (!state.any) {
      return Text(
        'settings_delete_unavailable'.tr(),
        style: context.texts.body,
      );
    }
    final closed = locked || state.busy || state.proved != null;
    final parts = <Widget>[
      if (state.password)
        AppTextField(
          label: 'settings_delete_type'.tr(),
          icon: AppIcon.lock,
          controller: password,
          obscurable: true,
          readOnly: closed,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.visiblePassword,
          autofillHints: const [AutofillHints.password],
          message: problem == OwnerProofProblem.password
              ? FieldMessage(
                  'settings_password_wrong'.tr(),
                  FieldMessageTone.error,
                )
              : null,
          onChanged: (_) => onChanged(),
        ),
      if (state.google)
        AppButton(
          label: 'settings_delete_with'.tr(args: ['settings_google'.tr()]),
          variant: AppButtonVariant.secondary,
          isLoading: state.googling,
          isDone: state.proved == SignInMethod.google,
          onPressed: closed
              ? null
              : () async {
                  onChanged();
                  final failure = await cubit.proveWithGoogle();
                  if (failure != null) onFailure(failure);
                },
        ),
      if (state.emailCode)
        _Code(
          state: state,
          code: code,
          wrong: problem == OwnerProofProblem.code,
          locked: closed,
          onChanged: onChanged,
          onFailure: onFailure,
        ),
      if (state.telegram)
        AppButton(
          label: 'owner_telegram'.tr(),
          variant: AppButtonVariant.secondary,
          isDone: state.proved == SignInMethod.telegram,
          onPressed: closed
              ? null
              : () async {
                  onChanged();
                  if (await onTelegram() ?? false) cubit.telegramShared();
                },
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!state.password) ...[
          Text(
            'settings_delete_reauth'.tr(),
            style: context.texts.bodyStrong.copyWith(
              fontSize: 14,
              height: 22 / 14,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        for (final (index, part) in parts.indexed) ...[
          // Any one way confirms: the account's own choice.
          if (index > 0)
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                vertical: AppSpacing.md,
              ),
              child: Text(
                'sign_in_or'.tr(),
                textAlign: TextAlign.center,
                style: context.texts.body.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ),
          part,
        ],
      ],
    );
  }
}

/// «أرسل رمزًا إلى بريدي», then the code's six boxes and «أعد الإرسال».
class _Code extends StatelessWidget {
  const _Code({
    required this.state,
    required this.code,
    required this.wrong,
    required this.locked,
    required this.onChanged,
    required this.onFailure,
  });

  final OwnerProofState state;
  final TextEditingController code;
  final bool wrong;
  final bool locked;
  final VoidCallback onChanged;
  final ValueChanged<Failure> onFailure;

  Future<void> _send(BuildContext context) async {
    onChanged();
    final failure = await context.read<OwnerProofCubit>().sendCode();
    if (failure != null) onFailure(failure);
  }

  @override
  Widget build(BuildContext context) {
    if (state.codeSent == null) {
      return AppButton(
        label: 'owner_send_code'.tr(),
        variant: AppButtonVariant.secondary,
        isLoading: state.sending,
        onPressed: locked ? null : () => _send(context),
      );
    }
    final left = state.resendLeft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          // The address reads left to right inside the sentence.
          'email_code_sent_to'.tr(
            namedArgs: {'email': '\u2066${state.ways.email ?? ''}\u2069'},
          ),
          style: context.texts.body.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        CodeBoxes(
          controller: code,
          label: 'email_code_field'.tr(),
          length: OwnerProofCubit.codeLength,
          readOnly: locked,
          message: wrong
              ? FieldMessage('email_code_wrong'.tr(), FieldMessageTone.error)
              : null,
          onChanged: (_) => onChanged(),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: state.canResend && !locked ? () => _send(context) : null,
            child: Text(
              left > Duration.zero
                  ? 'check_email_resend_after'.tr(
                      namedArgs: {'time': formatWait(left)},
                    )
                  : 'check_email_resend'.tr(),
            ),
          ),
        ),
      ],
    );
  }
}
