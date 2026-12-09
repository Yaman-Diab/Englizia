import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/entrance.dart';
import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/app_text_field.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/presentation/trial_code/cubit/trial_code_cubit.dart';
import 'package:englizia/features/account/presentation/widgets/auth_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// «رمز التجربة» (N-4a; the designer's batch 3, row 9, in words): the code
/// as printed on the teacher's paper, the learner's name if they want one,
/// and «ادخل». A refused code says why under its field and shakes it. An
/// ended trial comes back here, not to sign-in.
// ASSUMPTION(design): the screen isn't drawn; it is sign-in's layout, with
// the guide, a line under the title and the two fields.
class TrialCodePage extends StatefulWidget {
  const TrialCodePage({
    required this.onSignedIn,
    required this.onBack,
    this.onSuspended,
    super.key,
  });

  /// Signed in: the session, not started yet.
  final ValueChanged<AuthTokens> onSignedIn;
  final VoidCallback onBack;

  /// The account was suspended from the panel: opens the screen that says
  /// so. With none, the band says it.
  final VoidCallback? onSuspended;

  @override
  State<TrialCodePage> createState() => _TrialCodePageState();
}

class _TrialCodePageState extends State<TrialCodePage> {
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _codeFocus = FocusNode();
  final _nameFocus = FocusNode();

  static const _mascotSize = 80.0;

  @override
  void initState() {
    super.initState();
    for (final node in [_codeFocus, _nameFocus]) {
      node.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _codeFocus.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    context.read<TrialCodeCubit>().submit();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<TrialCodeCubit, TrialCodeState>(
          listenWhen: (before, now) =>
              now.session != null && before.session == null,
          listener: (_, state) => widget.onSignedIn(state.session!),
        ),
        BlocListener<TrialCodeCubit, TrialCodeState>(
          listenWhen: (before, now) => now.refusals != before.refusals,
          listener: (_, _) => _codeFocus.requestFocus(),
        ),
        BlocListener<TrialCodeCubit, TrialCodeState>(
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
              onRetry: state.failure is ForbiddenFailure
                  ? null
                  : context.read<TrialCodeCubit>().submit,
            );
          },
        ),
      ],
      child: BlocBuilder<TrialCodeCubit, TrialCodeState>(builder: _build),
    );
  }

  Widget _build(BuildContext context, TrialCodeState state) {
    final cubit = context.read<TrialCodeCubit>();
    final busy = state.sending || state.session != null;
    final compact = _codeFocus.hasFocus || _nameFocus.hasFocus;
    final problem = switch (state.problem) {
      TrialCodeProblem.invalid => 'trial_code_invalid'.tr(),
      TrialCodeProblem.inUse => 'trial_code_in_use'.tr(),
      TrialCodeProblem.expired => 'trial_code_expired'.tr(),
      null => null,
    };

    return PopScope(
      canPop: !busy,
      child: AuthScaffold(
        onBack: busy ? null : widget.onBack,
        footer: AuthFooter(
          keyboardOpen: MediaQuery.viewInsetsOf(context).bottom > 0,
          submit: AppButton(
            label: 'trial_code_submit'.tr(),
            size: AppButtonSize.large,
            isLoading: state.sending,
            onPressed: state.canSubmit ? _submit : null,
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthHeader(
              title: 'trial_code_title'.tr(),
              subtitle: 'trial_code_subtitle'.tr(),
              expression: problem != null
                  ? MascotExpression.understand
                  : MascotExpression.welcome,
              waving: problem == null && !compact,
              compact: compact,
              mascotSize: _mascotSize,
            ),
            const SizedBox(height: AppSpacing.xl),
            Entrance(
              motion: EntranceMotion.up,
              delay: FormEntrance.field(0),
              child: AppTextField(
                label: 'trial_code_field'.tr(),
                icon: AppIcon.scriptPage,
                controller: _code,
                focusNode: _codeFocus,
                readOnly: busy,
                keyboardType: TextInputType.visiblePassword,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                textDirection: TextDirection.ltr,
                shakeTrigger: state.refusals,
                message: problem == null
                    ? null
                    : FieldMessage(problem, FieldMessageTone.error),
                onChanged: cubit.codeChanged,
                onSubmitted: (_) => _nameFocus.requestFocus(),
              ),
            ),
            const SizedBox(height: AppSpacing.lg + AppSpacing.xxs),
            Entrance(
              motion: EntranceMotion.up,
              delay: FormEntrance.field(1),
              child: AppTextField(
                label: 'trial_code_name'.tr(),
                icon: AppIcon.person,
                controller: _name,
                focusNode: _nameFocus,
                readOnly: busy,
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.givenName],
                onChanged: cubit.nameChanged,
                onSubmitted: (_) => state.canSubmit
                    ? _submit()
                    : FocusScope.of(context).unfocus(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
