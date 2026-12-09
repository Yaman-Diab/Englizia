import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Why the server refused the code, each said under its field (the
/// designer's batch 3, row 9).
enum TrialCodeProblem {
  /// No such code: «الرمز غير صحيح».
  invalid,

  /// Bound to another phone: the teacher asks the admin to free it.
  inUse,

  /// Its 14 days are over.
  expired,
}

final class TrialCodeState extends Equatable {
  const TrialCodeState({
    this.code = '',
    this.name = '',
    this.sending = false,
    this.problem,
    this.refusals = 0,
    this.failure,
    this.session,
  });

  final String code;
  final String name;
  final bool sending;

  /// The last code sent was refused, until it is changed.
  final TrialCodeProblem? problem;

  /// Counts refused codes; a change shakes the field.
  final int refusals;

  /// Why the last try failed otherwise (connection, server), with a retry.
  final Failure? failure;

  /// The signed-in session, handed to the router. Null until then.
  final AuthTokens? session;

  bool get canSubmit => code.trim().isNotEmpty && !sending && session == null;

  TrialCodeState copyWith({
    String? code,
    String? name,
    bool? sending,
    TrialCodeProblem? Function()? problem,
    int? refusals,
    Failure? Function()? failure,
    AuthTokens? session,
  }) => TrialCodeState(
    code: code ?? this.code,
    name: name ?? this.name,
    sending: sending ?? this.sending,
    problem: problem != null ? problem() : this.problem,
    refusals: refusals ?? this.refusals,
    failure: failure != null ? failure() : this.failure,
    session: session ?? this.session,
  );

  @override
  List<Object?> get props => [
    code,
    name,
    sending,
    problem,
    refusals,
    failure,
    session,
  ];
}

/// «رمز التجربة» (N-4a; the designer's batch 3, row 9): a teacher's printed
/// code and an optional name sign in to the trial account, which then goes
/// through onboarding and the placement test like any new account. A name
/// left empty is [defaultName] («متعلّم»).
class TrialCodeCubit extends Cubit<TrialCodeState> {
  TrialCodeCubit(this._accounts, {required this.defaultName})
    : super(const TrialCodeState());

  final AccountRepository _accounts;
  final String defaultName;

  void codeChanged(String value) {
    if (state.sending || value == state.code) return;
    emit(state.copyWith(code: value, problem: () => null));
  }

  void nameChanged(String value) {
    if (!state.sending) emit(state.copyWith(name: value));
  }

  Future<void> submit() async {
    if (!state.canSubmit) return;
    emit(
      state.copyWith(sending: true, problem: () => null, failure: () => null),
    );
    final name = state.name.trim();
    final result = await _accounts.signInWithTrialCode(
      code: state.code,
      name: name.isEmpty ? defaultName : name,
    );
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(sending: false, session: value));
      case Err(:final failure):
        switch (_problemOf(failure)) {
          case final problem?:
            emit(
              state.copyWith(
                sending: false,
                problem: () => problem,
                refusals: state.refusals + 1,
              ),
            );
          case null:
            emit(state.copyWith(sending: false, failure: () => failure));
        }
    }
  }

  static TrialCodeProblem? _problemOf(Failure failure) => switch (failure) {
    ConflictFailure() => TrialCodeProblem.inUse,
    Failure(code: ApiErrorCodes.trialCodeExpired) => TrialCodeProblem.expired,
    // A code refused, or not one at all (`validation.failed` on `code`).
    ValidationFailure() => TrialCodeProblem.invalid,
    _ => null,
  };
}
