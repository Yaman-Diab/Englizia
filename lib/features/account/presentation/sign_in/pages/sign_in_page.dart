import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/entrance.dart';
import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/core/design_system/motion/smooth_size.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_text_field.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/design_system/widgets/notice_card.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/entities/social_provider.dart';
import 'package:englizia/features/account/presentation/sign_in/cubit/sign_in_cubit.dart';
import 'package:englizia/features/account/presentation/sign_in/widgets/social_sign_in.dart';
import 'package:englizia/features/account/presentation/widgets/auth_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Sign-in (requirements v3.0 §5.1, design "Login v2"): Google (and Apple
/// on iOS) first as equal ways, the last one used badged, then email and
/// password. While a field is in use the providers and the line under the
/// title fold away and the guide shrinks; it covers its eyes over the
/// password and peeks when it is shown. A refused try keeps the email,
/// clears the password and shakes it; too many tries count the server's
/// wait down on the button. While Google signs in its button waits and the
/// rest dims. Only the ways the panel has on are offered; where it has the
/// code by email on, the email takes a code first (N-33), the password a
/// link away.
class SignInPage extends StatefulWidget {
  const SignInPage({
    required this.onSignedIn,
    required this.onCodeSent,
    required this.onApple,
    required this.onTelegram,
    required this.onForgotPassword,
    required this.onCreateAccount,
    required this.onBack,
    this.onTrialCode,
    this.onSuspended,
    this.lastProvider,
    super.key,
  });

  /// Signed in: the session, not started yet, the provider it came from
  /// (null for the email's), and whether it is this phone's guest account
  /// upgraded (its progress stays).
  final void Function(
    AuthTokens session,
    SocialProvider? provider,
    bool keptGuest,
  )
  onSignedIn;

  /// A code was sent to the email: opens «أدخل الرمز».
  final void Function(String email, EmailCodeSent sent) onCodeSent;

  /// Apple's sign-in isn't built yet (STATUS D-031).
  final VoidCallback onApple;

  /// Opens Telegram's screens (N-33).
  final VoidCallback onTelegram;

  /// Opens password recovery with the email typed so far.
  final ValueChanged<String> onForgotPassword;
  final VoidCallback onCreateAccount;
  final VoidCallback onBack;

  /// Opens «رمز التجربة», for a teacher's trial code (N-4a); with none,
  /// no link.
  final VoidCallback? onTrialCode;

  /// The account was suspended from the panel: opens the screen that says
  /// so, with the ways to reach support. With none, the band says it.
  final VoidCallback? onSuspended;

  /// The provider used last on this phone, badged «آخر دخول لك».
  final SocialProvider? lastProvider;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  late final _email = TextEditingController(
    text: context.read<SignInCubit>().state.email,
  );
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _passwordHidden = true;

  static const _mascotSize = 80.0;

  /// The rest of the screen while a provider signs in (design).
  static const _dimmed = .38;

  @override
  void initState() {
    super.initState();
    for (final node in [_emailFocus, _passwordFocus]) {
      node.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    context.read<SignInCubit>().submit();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<SignInCubit, SignInState>(
          listenWhen: (before, now) =>
              now.session != null && before.session == null,
          listener: (_, state) {
            TextInput.finishAutofillContext();
            widget.onSignedIn(
              state.session!,
              state.signedInWith,
              state.keptGuest,
            );
          },
        ),
        // A refused try: the password is cleared and typed again.
        BlocListener<SignInCubit, SignInState>(
          listenWhen: (before, now) => now.codeOpens != before.codeOpens,
          listener: (_, state) =>
              widget.onCodeSent(state.email.trim(), state.codeSent!),
        ),
        BlocListener<SignInCubit, SignInState>(
          listenWhen: (before, now) => now.wrongTries != before.wrongTries,
          listener: (_, _) {
            _password.clear();
            _passwordFocus.requestFocus();
          },
        ),
        BlocListener<SignInCubit, SignInState>(
          listenWhen: (before, now) =>
              now.lockedUntil != null && before.lockedUntil == null,
          listener: (_, _) => _password.clear(),
        ),
        BlocListener<SignInCubit, SignInState>(
          listenWhen: (before, now) =>
              now.failure != null && now.failure != before.failure,
          listener: (context, state) {
            if (state.failure case ForbiddenFailure(
              code: ApiErrorCodes.accountDisabled,
            )) {
              if (widget.onSuspended case final open?) return open();
            }
            showFailureSnackBar(
              context,
              state.failure,
              // An account that can't be joined or is disabled stays so, and
              // a way the panel turned off.
              onRetry: switch (state.failure) {
                ConflictFailure() ||
                ForbiddenFailure() ||
                ValidationFailure(code: ApiErrorCodes.signInMethodOff) => null,
                _ => context.read<SignInCubit>().retry,
              },
            );
          },
        ),
      ],
      child: BlocBuilder<SignInCubit, SignInState>(builder: _build),
    );
  }

  Widget _build(BuildContext context, SignInState state) {
    final cubit = context.read<SignInCubit>();
    final focused = _emailFocus.hasFocus || _passwordFocus.hasFocus;
    final typed = state.email.isNotEmpty || state.password.isNotEmpty;
    // The error card points at the providers, so they come back with it.
    final compact = focused || typed && !state.wrongCredentials;
    final apple = Theme.of(context).platform == TargetPlatform.iOS;
    final providers = [
      if (apple && state.ways.apple) SocialProvider.apple,
      if (state.ways.google) SocialProvider.google,
      if (state.ways.telegram) SocialProvider.telegram,
    ];
    final emailProblem = state.emailProblem?.message;
    final link = TextButton.styleFrom(textStyle: context.texts.body);
    final expression = switch (state) {
      SignInState(wrongCredentials: true) ||
      SignInState(locked: true) ||
      SignInState(failure: _?) => MascotExpression.understand,
      _ when _passwordFocus.hasFocus =>
        _passwordHidden ? MascotExpression.cover : MascotExpression.peek,
      _ => MascotExpression.welcome,
    };
    final duration = AppMotion.resolve(context, AppMotion.fast);
    final withProvider = state.signingInWith != null;

    return PopScope(
      canPop: !state.busy,
      child: AuthScaffold(
        onBack: state.busy ? null : widget.onBack,
        footer: AuthFooter(
          keyboardOpen: MediaQuery.viewInsetsOf(context).bottom > 0,
          // With neither way of the email on, there is nothing to send.
          submit: !state.ways.email
              ? const SizedBox.shrink()
              : AppButton(
                  label: switch (state) {
                    SignInState(byCode: true) => 'sign_in_send_code'.tr(),
                    SignInState(locked: true) => 'sign_in_retry_after'.tr(
                      namedArgs: {'time': formatWait(state.waitLeft)},
                    ),
                    _ => 'sign_in_submit'.tr(),
                  },
                  size: AppButtonSize.large,
                  isLoading: state.sending,
                  onPressed: state.canSubmit ? _submit : null,
                ),
          switchLead: 'sign_in_no_account'.tr(),
          switchAction: 'account_guest_create'.tr(),
          onSwitch: state.busy ? null : widget.onCreateAccount,
          link: widget.onTrialCode == null ? null : 'sign_in_trial_code'.tr(),
          onLink: state.busy ? null : widget.onTrialCode,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthHeader(
              title: 'sign_in_title'.tr(),
              subtitle: 'sign_in_subtitle'.tr(),
              expression: expression,
              waving: expression == MascotExpression.welcome && !compact,
              compact: compact,
              mascotSize: _mascotSize,
            ),
            // Folded, not removed: the providers keep their place in the
            // tree, so they unfold without replaying their entrance.
            if (providers.isNotEmpty)
              TweenAnimationBuilder<double>(
                tween: Tween(end: compact ? 0 : 1),
                duration: duration,
                curve: AppMotion.out,
                builder: (context, open, child) => ClipRect(
                  child: Align(
                    alignment: AlignmentDirectional.topCenter,
                    heightFactor: open,
                    child: Opacity(opacity: open, child: child),
                  ),
                ),
                child: ExcludeFocus(
                  excluding: compact,
                  child: ExcludeSemantics(
                    excluding: compact,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: AppSpacing.xl,
                      ),
                      child: Entrance(
                        motion: EntranceMotion.up,
                        delay: FormEntrance.field(0),
                        child: SocialSignIn(
                          providers: providers,
                          lastProvider: widget.lastProvider,
                          signingInWith: state.signingInWith,
                          onProvider: state.busy || compact
                              ? null
                              : (provider) => switch (provider) {
                                  SocialProvider.google =>
                                    cubit.signInWithGoogle(),
                                  SocialProvider.apple => widget.onApple(),
                                  SocialProvider.telegram =>
                                    widget.onTelegram(),
                                },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            SmoothSize(
              duration: AppMotion.fast,
              curve: AppMotion.out,
              alignment: AlignmentDirectional.topCenter,
              child: switch (state) {
                SignInState(locked: true, :final lockedOut, :final wait) =>
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      top: AppSpacing.lg,
                    ),
                    // The server's wait as it said it; the button counts it.
                    child: NoticeCard(
                      icon: AppIcon.clock,
                      title: lockedOut
                          ? 'sign_in_locked_out'.tr(
                              namedArgs: {
                                'time': waitInWords(wait ?? state.waitLeft),
                              },
                            )
                          : 'sign_in_too_many'.tr(
                              namedArgs: {
                                'time': waitInWords(wait ?? state.waitLeft),
                              },
                            ),
                    ),
                  ),
                SignInState(wrongCredentials: true) => Padding(
                  padding: const EdgeInsetsDirectional.only(top: AppSpacing.lg),
                  child: NoticeCard(
                    icon: AppIcon.errorCircle,
                    error: true,
                    title: 'sign_in_wrong'.tr(),
                    detail: apple
                        ? 'sign_in_wrong_hint_both'.tr()
                        : 'sign_in_wrong_hint_google'.tr(),
                  ),
                ),
                _ => const SizedBox(width: double.infinity),
              },
            ),
            if (state.ways.email) ...[
              const SizedBox(height: AppSpacing.xl),
              AnimatedOpacity(
                opacity: withProvider ? _dimmed : 1,
                duration: duration,
                curve: AppMotion.out,
                // A field taking the focus would fold the waiting button
                // away.
                child: IgnorePointer(
                  ignoring: withProvider,
                  child: AutofillGroup(
                    onDisposeAction: AutofillContextAction.cancel,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Entrance(
                          motion: EntranceMotion.up,
                          delay: FormEntrance.field(1),
                          child: AppTextField(
                            label: 'account_field_email'.tr(),
                            icon: AppIcon.mail,
                            controller: _email,
                            focusNode: _emailFocus,
                            readOnly: state.busy,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: state.byCode
                                ? TextInputAction.send
                                : TextInputAction.next,
                            textDirection: TextDirection.ltr,
                            autofillHints: const [AutofillHints.email],
                            message: emailProblem == null
                                ? null
                                : FieldMessage(
                                    emailProblem,
                                    FieldMessageTone.error,
                                  ),
                            onChanged: cubit.emailChanged,
                            onSubmitted: (_) => !state.byCode
                                ? _passwordFocus.requestFocus()
                                : state.canSubmit
                                ? _submit()
                                : FocusScope.of(context).unfocus(),
                          ),
                        ),
                        // A code needs no password: the field folds away.
                        SmoothSize(
                          duration: AppMotion.fast,
                          curve: AppMotion.out,
                          alignment: AlignmentDirectional.topCenter,
                          child: state.byCode
                              ? const SizedBox(width: double.infinity)
                              : Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    top: AppSpacing.lg + AppSpacing.xxs,
                                  ),
                                  child: Entrance(
                                    motion: EntranceMotion.up,
                                    delay: FormEntrance.field(2),
                                    child: _passwordField(state, cubit),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Entrance(
                motion: EntranceMotion.up,
                delay: FormEntrance.field(3),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (state.byCode && state.canUsePassword)
                      TextButton(
                        onPressed: state.busy
                            ? null
                            : () => cubit.useCode(false),
                        style: link,
                        child: Text('sign_in_with_password'.tr()),
                      ),
                    // ASSUMPTION(design): the way back to a code; the design
                    // draws only «ادخل بكلمة المرور» (STATUS D-153).
                    if (!state.byCode && state.canUseCode)
                      TextButton(
                        onPressed: state.busy
                            ? null
                            : () => cubit.useCode(true),
                        style: link,
                        child: Text('sign_in_with_code'.tr()),
                      ),
                    if (!state.byCode)
                      TextButton(
                        onPressed: state.busy
                            ? null
                            : () => widget.onForgotPassword(state.email.trim()),
                        // The only way forward while locked: drawn stronger.
                        style: TextButton.styleFrom(
                          textStyle: state.locked
                              ? context.texts.bodyStrong
                              : context.texts.body,
                        ),
                        child: Text('sign_in_forgot'.tr()),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _passwordField(SignInState state, SignInCubit cubit) => AppTextField(
    label: 'account_field_password'.tr(),
    icon: AppIcon.lock,
    controller: _password,
    focusNode: _passwordFocus,
    readOnly: state.busy,
    obscurable: true,
    keyboardType: TextInputType.visiblePassword,
    textInputAction: TextInputAction.done,
    textDirection: TextDirection.ltr,
    autofillHints: const [AutofillHints.password],
    shakeTrigger: state.wrongTries,
    onChanged: cubit.passwordChanged,
    onObscuredChanged: (hidden) => setState(() => _passwordHidden = hidden),
    onSubmitted: (_) =>
        state.canSubmit ? _submit() : FocusScope.of(context).unfocus(),
  );
}
