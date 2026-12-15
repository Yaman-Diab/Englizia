import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/account/presentation/email_code/email_code_sender.dart';
import 'package:englizia/features/account/presentation/sign_up/cubit/sign_up_state.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'sign_up_state.dart';

/// Email sign-up (requirements v3.0 §4.3, design "Create Account"): checks
/// each field when it is left or sent and creates the account. Its session
/// is handed on (`SignUpState.session`), not started here. Where the panel
/// has the code by email on, there is no password: the name and email send
/// a code, and «أدخل الرمز» makes the account (N-33, design batch 6).
class SignUpCubit extends Cubit<SignUpState> {
  SignUpCubit(
    this._accounts,
    this._settings, {
    this.upgradesGuest = false,
    this.answers,
  }) : _codes = EmailCodeSender(_accounts),
       super(const SignUpState());

  final AccountRepository _accounts;
  final SettingsRepository _settings;
  final EmailCodeSender _codes;

  /// A guest is signing up: the guest account itself becomes the member
  /// account, so its progress stays (ADR 10).
  final bool upgradesGuest;

  /// A new learner's onboarding answers, for the new account.
  final OnboardingPath? answers;

  /// Server field names (`RegisterRequest`) to the form's.
  static const _serverFields = {
    'displayName': SignUpField.name,
    'email': SignUpField.email,
    'password': SignUpField.password,
  };

  /// Reads whether the panel has the code by email on; until then, and
  /// when it can't be read, the password's form.
  Future<void> start() async {
    final result = await _settings.getSignInWays();
    if (isClosed) return;
    final ways = switch (result) {
      Ok(:final value) => value,
      Err() => SignInWays.fallback,
    };
    emit(state.copyWith(byCode: ways.emailCode));
  }

  void changed(SignUpField field, String value) {
    if (state.sending || state.valueOf(field) == value) return;
    final email = field == SignUpField.email;
    final edited = state.copyWith(
      checked: {...state.checked}..remove(field),
      refused: {...state.refused}..remove(field),
      emailTaken: email ? false : null,
      emailRefusal: email ? () => null : null,
    );
    emit(switch (field) {
      SignUpField.name => edited.copyWith(name: value),
      SignUpField.email => edited.copyWith(email: value),
      SignUpField.password => edited.copyWith(password: value),
    });
  }

  /// The learner moved on from [field]: its error may show now.
  void left(SignUpField field) {
    if (state.checked.contains(field)) return;
    emit(state.copyWith(checked: {...state.checked, field}));
  }

  Future<void> submit() async {
    if (!state.canSubmit) return;
    final checkedAll = state.copyWith(
      checked: SignUpField.values.toSet(),
      failure: () => null,
    );
    final invalid = checkedAll.invalid;
    if (invalid.isNotEmpty) {
      emit(checkedAll.copyWith(shakes: _shaken(invalid)));
      return;
    }
    if (state.byCode) return _sendCode(checkedAll);
    emit(checkedAll.copyWith(sending: true, emailTaken: false));
    final result = upgradesGuest
        ? await _accounts.upgradeGuest(state.account)
        : await _accounts.createAccount(state.account, answers: answers);
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(session: value));
      case Err(failure: ConflictFailure()):
        emit(state.copyWith(sending: false, emailTaken: true));
      case Err(failure: final ValidationFailure failure)
          when _refusedBy(failure).isNotEmpty:
        final refused = _refusedBy(failure);
        emit(
          state.copyWith(
            sending: false,
            refused: refused,
            shakes: _shaken(refused),
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(sending: false, failure: () => failure));
    }
  }

  /// Sends a code to the email; «أدخل الرمز» makes the account with it.
  Future<void> _sendCode(SignUpState checked) async {
    emit(checked.copyWith(sending: true, emailRefusal: () => null));
    final result = await _codes.send(state.email.trim());
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(
          state.copyWith(
            sending: false,
            codeSent: value,
            codeOpens: state.codeOpens + 1,
          ),
        );
      case Err(:final failure) when EmailRefusal.of(failure) != null:
        emit(
          state.copyWith(
            sending: false,
            emailRefusal: () => EmailRefusal.of(failure),
            shakes: _shaken(const [SignUpField.email]),
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(sending: false, failure: () => failure));
    }
  }

  Set<SignUpField> _refusedBy(ValidationFailure failure) => {
    for (final name in {
      ...failure.fieldCodes.keys,
      ...failure.fieldErrors.keys,
    })
      ?_serverFields[name],
  };

  Map<SignUpField, int> _shaken(Iterable<SignUpField> fields) => {
    ...state.shakes,
    for (final field in fields) field: (state.shakes[field] ?? 0) + 1,
  };
}
