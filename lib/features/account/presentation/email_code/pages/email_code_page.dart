import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/entrance.dart';
import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/core/design_system/motion/smooth_size.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_text_field.dart';
import 'package:englizia/core/design_system/widgets/code_boxes.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:englizia/features/account/presentation/email_code/cubit/email_code_cubit.dart';
import 'package:englizia/features/account/presentation/sign_up/widgets/email_taken_card.dart';
import 'package:englizia/features/account/presentation/widgets/auth_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// «أدخل الرمز» (N-33, design batch 6, row 2): six boxes for the code sent
/// to the email, which the subtitle names; «غيّر البريد» goes back to it,
/// and «أعد الإرسال» counts the server's wait down. The line under the
/// boxes says what went wrong: a wrong code, one that ended, or too many
/// codes today. A guest's account that can't take the email offers to sign
/// in to the email's own.
class EmailCodePage extends StatefulWidget {
  const EmailCodePage({
    required this.onSignedIn,
    required this.onChangeEmail,
    super.key,
  });

  /// Signed in: the session, not started yet.
  final ValueChanged<SocialSession> onSignedIn;

  /// Back to the email, to type another.
  final VoidCallback onChangeEmail;

  @override
  State<EmailCodePage> createState() => _EmailCodePageState();
}

class _EmailCodePageState extends State<EmailCodePage> {
  final _code = TextEditingController();
  final _focus = FocusNode();

  static const _mascotSize = 80.0;

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<EmailCodeCubit, EmailCodeState>(
          listenWhen: (before, now) =>
              now.session != null && before.session == null,
          listener: (_, state) => widget.onSignedIn(state.session!),
        ),
        // The cubit clears a refused code, and a new one starts empty.
        BlocListener<EmailCodeCubit, EmailCodeState>(
          listenWhen: (before, now) =>
              now.code.isEmpty && _code.text.isNotEmpty,
          listener: (_, state) {
            _code.clear();
            if (!state.expired) _focus.requestFocus();
          },
        ),
        BlocListener<EmailCodeCubit, EmailCodeState>(
          listenWhen: (before, now) =>
              now.failure != null && now.failure != before.failure,
          listener: (context, state) => showFailureSnackBar(
            context,
            state.failure,
            // A way the panel turned off stays off.
            onRetry: switch (state.failure) {
              ValidationFailure() => null,
              _ => context.read<EmailCodeCubit>().retry,
            },
          ),
        ),
      ],
      child: BlocBuilder<EmailCodeCubit, EmailCodeState>(builder: _build),
    );
  }

  Widget _build(BuildContext context, EmailCodeState state) {
    final cubit = context.read<EmailCodeCubit>();
    final texts = context.texts;
    final colors = context.colors;
    final problem = switch (state) {
      EmailCodeState(problem: EmailCodeProblem.dailyLimit) =>
        'email_code_daily_limit'.tr(),
      EmailCodeState(expired: true) => 'email_code_expired'.tr(),
      EmailCodeState(problem: EmailCodeProblem.wrong) =>
        'email_code_wrong'.tr(),
      _ => null,
    };
    final hasAccount = state.problem == EmailCodeProblem.hasAccount;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final link = TextButton.styleFrom(
      minimumSize: const Size(0, AppSizes.minTapTarget),
      textStyle: texts.bodyStrong,
    );

    return PopScope(
      canPop: !state.busy,
      child: AuthScaffold(
        onBack: state.busy ? null : widget.onChangeEmail,
        footer: AuthFooter(
          keyboardOpen: keyboardOpen,
          // ASSUMPTION(design): the last digit checks the code; the button
          // is for a code pasted or typed again (STATUS D-153).
          submit: AppButton(
            label: 'common_continue'.tr(),
            size: AppButtonSize.large,
            isLoading: state.checking,
            onPressed: state.canCheck(EmailCodeCubit.length)
                ? cubit.check
                : null,
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthHeader(
              title: 'email_code_title'.tr(),
              // The address reads left to right inside either sentence.
              subtitle: 'email_code_sent_to'.tr(
                namedArgs: {'email': '\u2066${cubit.args.email}\u2069'},
              ),
              expression: switch (state) {
                EmailCodeState(checking: true) => MascotExpression.focused,
                EmailCodeState(problem: _?) ||
                EmailCodeState(expired: true) => MascotExpression.understand,
                _ => MascotExpression.welcome,
              },
              compact: keyboardOpen,
              mascotSize: _mascotSize,
            ),
            SmoothSize(
              duration: AppMotion.medium,
              curve: AppMotion.smoothOut,
              alignment: AlignmentDirectional.topCenter,
              child: hasAccount
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: AppSpacing.lg + AppSpacing.xs,
                      ),
                      child: EmailTakenCard(onSignIn: cubit.signInInstead),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            const SizedBox(height: AppSpacing.xl),
            Entrance(
              motion: EntranceMotion.up,
              delay: FormEntrance.field(0),
              child: CodeBoxes(
                controller: _code,
                focusNode: _focus,
                label: 'email_code_field'.tr(),
                length: EmailCodeCubit.length,
                autofocus: true,
                readOnly: state.busy || state.expired || hasAccount,
                shakeTrigger: state.shakes,
                message: problem == null
                    ? null
                    : FieldMessage(problem, FieldMessageTone.error),
                onChanged: cubit.codeChanged,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Entrance(
              motion: EntranceMotion.up,
              delay: FormEntrance.field(1),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton(
                    onPressed: state.busy ? null : widget.onChangeEmail,
                    style: link,
                    child: Text('email_code_change_email'.tr()),
                  ),
                  TextButton(
                    onPressed: state.canResend ? cubit.resend : null,
                    style: link.copyWith(
                      foregroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.disabled)
                            ? colors.textSecondary
                            : colors.primary.text,
                      ),
                    ),
                    child: Text(
                      state.resendLeft > Duration.zero
                          ? 'check_email_resend_after'.tr(
                              namedArgs: {'time': formatWait(state.resendLeft)},
                            )
                          : 'check_email_resend'.tr(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
