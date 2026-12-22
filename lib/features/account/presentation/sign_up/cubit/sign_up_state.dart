import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/entities/new_account.dart';
import 'package:englizia/features/account/presentation/email_code/email_code_sender.dart';
import 'package:equatable/equatable.dart';

/// The form's fields, in focus order.
enum SignUpField { name, email, password }

final class SignUpState extends Equatable {
  const SignUpState({
    this.byCode = false,
    this.name = '',
    this.email = '',
    this.password = '',
    this.checked = const {},
    this.refused = const {},
    this.shakes = const {},
    this.sending = false,
    this.session,
    this.emailTaken = false,
    this.failure,
    this.codeSent,
    this.codeOpens = 0,
    this.emailRefusal,
  });

  /// The account is made with a code sent to the email, with no password
  /// (N-33): the panel has the code by email on.
  final bool byCode;

  final String name;
  final String email;
  final String password;

  /// Fields whose errors may show: left once, or sent. Editing a field takes
  /// it out again, so its error never shows while typing (S §4.3).
  final Set<SignUpField> checked;

  /// Fields the server refused, wrong until edited.
  final Set<SignUpField> refused;

  /// How many times each field was refused on send; a change shakes it.
  final Map<SignUpField, int> shakes;

  final bool sending;

  /// The new account's session, handed to the next screen, which starts it
  /// (onboarding's "preparing"). Null until the account exists.
  final AuthTokens? session;

  bool get created => session != null;

  /// The email already has an account: offer to sign in instead.
  final bool emailTaken;

  /// Why the last send failed (connection, server), shown with a retry.
  final Failure? failure;

  /// The code just sent to [email], for «أدخل الرمز», opened each time
  /// [codeOpens] grows.
  final EmailCodeSent? codeSent;
  final int codeOpens;

  /// Why the email can't take a code; null once edited.
  final EmailRefusal? emailRefusal;

  /// The form's fields: no password for a code.
  List<SignUpField> get fields =>
      byCode ? const [SignUpField.name, SignUpField.email] : SignUpField.values;

  bool get filled =>
      name.trim().isNotEmpty &&
      email.trim().isNotEmpty &&
      (byCode || password.isNotEmpty);

  bool get canSubmit => filled && !sending;

  /// The fields that would stop a send, in focus order.
  List<SignUpField> get invalid => [
    if (!AccountRules.isName(name) || refused.contains(SignUpField.name))
      SignUpField.name,
    if (!AccountRules.isEmail(email) || refused.contains(SignUpField.email))
      SignUpField.email,
    if (!byCode &&
        (!AccountRules.isPassword(password) ||
            refused.contains(SignUpField.password)))
      SignUpField.password,
  ];

  /// Whether [field] shows its error now.
  bool showsError(SignUpField field) =>
      field == SignUpField.email && emailRefusal != null ||
      refused.contains(field) ||
      checked.contains(field) &&
          valueOf(field).isNotEmpty &&
          invalid.contains(field);

  String valueOf(SignUpField field) => switch (field) {
    SignUpField.name => name,
    SignUpField.email => email,
    SignUpField.password => password,
  };

  NewAccount get account =>
      NewAccount(name: name, email: email, password: password);

  SignUpState copyWith({
    bool? byCode,
    String? name,
    String? email,
    String? password,
    Set<SignUpField>? checked,
    Set<SignUpField>? refused,
    Map<SignUpField, int>? shakes,
    bool? sending,
    AuthTokens? session,
    bool? emailTaken,
    Failure? Function()? failure,
    EmailCodeSent? codeSent,
    int? codeOpens,
    EmailRefusal? Function()? emailRefusal,
  }) => SignUpState(
    byCode: byCode ?? this.byCode,
    name: name ?? this.name,
    email: email ?? this.email,
    password: password ?? this.password,
    checked: checked ?? this.checked,
    refused: refused ?? this.refused,
    shakes: shakes ?? this.shakes,
    sending: sending ?? this.sending,
    session: session ?? this.session,
    emailTaken: emailTaken ?? this.emailTaken,
    failure: failure != null ? failure() : this.failure,
    codeSent: codeSent ?? this.codeSent,
    codeOpens: codeOpens ?? this.codeOpens,
    emailRefusal: emailRefusal != null ? emailRefusal() : this.emailRefusal,
  );

  @override
  List<Object?> get props => [
    byCode,
    name,
    email,
    password,
    checked,
    refused,
    shakes,
    sending,
    session,
    emailTaken,
    failure,
    codeSent,
    codeOpens,
    emailRefusal,
  ];
}
