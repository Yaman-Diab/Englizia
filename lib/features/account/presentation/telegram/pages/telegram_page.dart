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
import 'package:englizia/core/design_system/widgets/app_spinner.dart';
import 'package:englizia/core/design_system/widgets/app_text_field.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/design_system/widgets/notice_card.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:englizia/features/account/presentation/telegram/cubit/telegram_cubit.dart';
import 'package:englizia/features/account/presentation/widgets/auth_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Telegram's four screens (N-33, design batch 6, row 3): «رقم هاتفك» with
/// the country's code first; «بانتظار تلغرام» while the bot waits for
/// «📱 شارك رقمي», with the request's code, the time left and the bot again;
/// «الرقم مختلف» when another number was shared; «انتهت المدة». Coming back
/// to the app asks at once. Back from a later screen returns to the number.
class TelegramPage extends StatefulWidget {
  const TelegramPage({
    required this.onOpenBot,
    required this.onBack,
    this.onSignedIn,
    this.onProved,
    super.key,
  });

  /// Signed in: the session, not started yet.
  final ValueChanged<SocialSession>? onSignedIn;

  /// A request to link or confirm was shared.
  final VoidCallback? onProved;

  /// Opens the bot's link, in Telegram or else the browser.
  final ValueChanged<Uri> onOpenBot;
  final VoidCallback onBack;

  @override
  State<TelegramPage> createState() => _TelegramPageState();
}

class _TelegramPageState extends State<TelegramPage> {
  late final _code = TextEditingController(
    text: context.read<TelegramCubit>().state.countryCode,
  );
  final _number = TextEditingController();
  final _numberFocus = FocusNode();
  late final AppLifecycleListener _lifecycle;

  static const _mascotSize = 80.0;
  static const _codeWidth = 124.0;

  @override
  void initState() {
    super.initState();
    // Back from Telegram: the number may be shared already.
    _lifecycle = AppLifecycleListener(
      onResume: () => context.read<TelegramCubit>().check(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _code.dispose();
    _number.dispose();
    _numberFocus.dispose();
    super.dispose();
  }

  void _start() {
    FocusScope.of(context).unfocus();
    context.read<TelegramCubit>().start();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<TelegramCubit, TelegramState>(
          listenWhen: (before, now) =>
              now.session != null && before.session == null,
          listener: (_, state) => widget.onSignedIn?.call(state.session!),
        ),
        BlocListener<TelegramCubit, TelegramState>(
          listenWhen: (before, now) => now.proved && !before.proved,
          listener: (_, _) => widget.onProved?.call(),
        ),
        BlocListener<TelegramCubit, TelegramState>(
          listenWhen: (before, now) => now.opens != before.opens,
          listener: (_, state) => widget.onOpenBot(state.request!.link),
        ),
        BlocListener<TelegramCubit, TelegramState>(
          listenWhen: (before, now) =>
              now.failure != null && now.failure != before.failure,
          listener: (context, state) => showFailureSnackBar(
            context,
            state.failure,
            onRetry: context.read<TelegramCubit>().start,
          ),
        ),
      ],
      child: BlocBuilder<TelegramCubit, TelegramState>(builder: _build),
    );
  }

  Widget _build(BuildContext context, TelegramState state) {
    final cubit = context.read<TelegramCubit>();
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final phone = state.step == TelegramStep.phone;
    final (title, subtitle) = switch (state.step) {
      TelegramStep.phone => (
        'telegram_phone_title'.tr(),
        'telegram_phone_subtitle'.tr(),
      ),
      TelegramStep.waiting => (
        'telegram_waiting_title'.tr(),
        'telegram_waiting_subtitle'.tr(),
      ),
      TelegramStep.mismatch => (
        'telegram_mismatch_title'.tr(),
        'telegram_mismatch_subtitle'.tr(),
      ),
      TelegramStep.expired => (
        'telegram_expired_title'.tr(),
        'telegram_expired_subtitle'.tr(),
      ),
    };
    final (label, onPressed) = switch (state.step) {
      TelegramStep.phone => (
        'telegram_open'.tr(),
        state.canStart ? _start : null,
      ),
      TelegramStep.waiting => (
        'telegram_open_again'.tr(),
        () => widget.onOpenBot(state.request!.link),
      ),
      TelegramStep.mismatch => ('telegram_start_over'.tr(), cubit.startOver),
      TelegramStep.expired => ('telegram_try_again'.tr(), cubit.tryAgain),
    };

    return PopScope(
      canPop: phone && !state.busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !phone) cubit.startOver();
      },
      child: AuthScaffold(
        onBack: state.busy
            ? null
            : phone
            ? widget.onBack
            : cubit.startOver,
        footer: AuthFooter(
          keyboardOpen: keyboardOpen,
          submit: AppButton(
            label: label,
            size: AppButtonSize.large,
            variant: state.step == TelegramStep.waiting
                ? AppButtonVariant.secondary
                : AppButtonVariant.primary,
            isLoading: state.busy,
            onPressed: state.busy ? null : onPressed,
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthHeader(
              title: title,
              subtitle: subtitle,
              expression: switch (state.step) {
                TelegramStep.phone when state.phoneProblem != null =>
                  MascotExpression.understand,
                TelegramStep.phone => MascotExpression.welcome,
                TelegramStep.waiting => MascotExpression.focused,
                TelegramStep.mismatch ||
                TelegramStep.expired => MascotExpression.understand,
              },
              compact: keyboardOpen,
              mascotSize: _mascotSize,
            ),
            const SizedBox(height: AppSpacing.xl),
            SmoothSize(
              duration: AppMotion.medium,
              curve: AppMotion.smoothOut,
              alignment: AlignmentDirectional.topCenter,
              child: switch (state.step) {
                TelegramStep.phone => _phone(state, cubit),
                TelegramStep.waiting => _waiting(state),
                _ => const SizedBox(width: double.infinity),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _phone(TelegramState state, TelegramCubit cubit) {
    final problem = switch (state.phoneProblem) {
      TelegramPhoneProblem.invalid => 'telegram_phone_invalid'.tr(),
      TelegramPhoneProblem.dailyLimit => 'telegram_daily_limit'.tr(),
      null => null,
    };
    final ambient = Directionality.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.hasAccount) ...[
          NoticeCard(
            icon: AppIcon.personCheck,
            primary: true,
            title: 'telegram_has_account'.tr(),
            trailing: cubit.args.aim == TelegramAim.account
                ? TextButton(
                    onPressed: cubit.signInInstead,
                    child: Text('account_email_taken_sign_in'.tr()),
                  )
                : null,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        Entrance(
          motion: EntranceMotion.up,
          delay: FormEntrance.field(0),
          // A number reads left to right, its country's code first, in
          // either language; each field keeps the language's own label.
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _codeWidth,
                  child: Directionality(
                    textDirection: ambient,
                    child: AppTextField(
                      label: 'telegram_field_code'.tr(),
                      icon: AppIcon.globe,
                      controller: _code,
                      readOnly: state.busy,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      textDirection: TextDirection.ltr,
                      maxLength: 4,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp('[+0-9]')),
                      ],
                      onChanged: cubit.countryCodeChanged,
                      onSubmitted: (_) => _numberFocus.requestFocus(),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Directionality(
                    textDirection: ambient,
                    child: AppTextField(
                      label: 'telegram_field_number'.tr(),
                      icon: AppIcon.phone,
                      controller: _number,
                      focusNode: _numberFocus,
                      readOnly: state.busy,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.go,
                      textDirection: TextDirection.ltr,
                      autofillHints: const [
                        AutofillHints.telephoneNumberNational,
                      ],
                      maxLength: 15,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp('[0-9 ]')),
                      ],
                      onChanged: cubit.numberChanged,
                      onSubmitted: (_) => state.canStart
                          ? _start()
                          : FocusScope.of(context).unfocus(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (problem != null) ...[
          const SizedBox(height: AppSpacing.sm),
          FieldMessageLine(
            message: FieldMessage(problem, FieldMessageTone.error),
            duration: AppMotion.resolve(context, AppMotion.quick),
          ),
        ],
      ],
    );
  }

  Widget _waiting(TelegramState state) {
    final colors = context.colors;
    final texts = context.texts;
    // Not a live region: the time left would be read out each second.
    return Semantics(
      container: true,
      child: Column(
        children: [
          AppSpinner(
            size: AppSizes.iconLg,
            color: colors.primaryStrong,
            semanticLabel: 'telegram_waiting_title'.tr(),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (state.request case final request? when request.code.isNotEmpty)
            Text(
              'telegram_code'.tr(namedArgs: {'code': request.code}),
              textAlign: TextAlign.center,
              style: texts.caption.copyWith(color: colors.textSecondary),
            ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'telegram_time_left'.tr(
              namedArgs: {'time': formatWait(state.timeLeft)},
            ),
            textAlign: TextAlign.center,
            style: texts.captionStrong.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}
