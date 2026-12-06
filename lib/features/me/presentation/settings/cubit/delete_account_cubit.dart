import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/me/domain/entities/account_deletion.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class DeleteAccountState extends Equatable {
  const DeleteAccountState({
    this.ways,
    this.reading = false,
    this.proving = false,
    this.proved = false,
    this.sending = false,
    this.deletion,
  });

  /// How the account can confirm; null until read.
  final DeletionWays? ways;

  /// Reading [ways].
  final bool reading;

  /// Google's sheet is open.
  final bool proving;

  /// Google was signed in to again: its token waits for «احذف حسابي».
  final bool proved;

  /// The deletion is on its way.
  final bool sending;

  /// The server's answer: the account's sessions are over.
  final AccountDeletion? deletion;

  bool get busy => reading || proving || sending;

  DeleteAccountState copyWith({
    DeletionWays? Function()? ways,
    bool? reading,
    bool? proving,
    bool? proved,
    bool? sending,
    AccountDeletion? deletion,
  }) => DeleteAccountState(
    ways: ways != null ? ways() : this.ways,
    reading: reading ?? this.reading,
    proving: proving ?? this.proving,
    proved: proved ?? this.proved,
    sending: sending ?? this.sending,
    deletion: deletion ?? this.deletion,
  );

  @override
  List<Object?> get props => [
    ways,
    reading,
    proving,
    proved,
    sending,
    deletion,
  ];
}

/// «حذف الحساب» (S §19.2, the backend's note B-38): the account confirms with
/// one of the ways it signs in, a guest with none, and the server answers
/// when it will be deleted. Each step answers its failure, for the page to
/// say where it belongs.
class DeleteAccountCubit extends Cubit<DeleteAccountState> {
  DeleteAccountCubit(
    this._profiles,
    this._accounts, {
    required bool Function() isGuest,
  }) : _isGuest = isGuest,
       super(const DeleteAccountState());

  final ProfileRepository _profiles;
  final AccountRepository _accounts;
  final bool Function() _isGuest;

  /// Google's token, never in the state: a state may be logged.
  String? _googleToken;
  Future<Failure?>? _reading;

  /// The ways to confirm, read once; a read that failed is tried again when
  /// asked. A guest's are known with no request.
  Future<Failure?> readWays() =>
      _reading ??= _read().whenComplete(() => _reading = null);

  Future<Failure?> _read() async {
    if (state.ways != null) return null;
    if (_isGuest()) {
      emit(state.copyWith(ways: () => const DeletionWays(guest: true)));
      return null;
    }
    emit(state.copyWith(reading: true));
    final result = await _profiles.getDeletionWays();
    if (isClosed) return null;
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(reading: false, ways: () => value));
        return null;
      case Err(:final failure):
        emit(state.copyWith(reading: false));
        return failure;
    }
  }

  /// Signs in to Google again. Closing its sheet is no failure, and proves
  /// nothing.
  Future<Failure?> proveWithGoogle() async {
    if (state.busy) return null;
    emit(state.copyWith(proving: true));
    final result = await _accounts.freshGoogleToken();
    if (isClosed) return null;
    switch (result) {
      case Ok(:final value):
        _googleToken = value;
        emit(state.copyWith(proving: false, proved: value != null));
        return null;
      case Err(:final failure):
        emit(state.copyWith(proving: false));
        return failure;
    }
  }

  /// Sends the deletion with one proof: Google's when it was signed in to
  /// again, else [password]; a guest's needs none. Nothing is sent without
  /// one.
  Future<Failure?> delete({String? password}) async {
    if (state.busy || state.deletion != null) return null;
    final DeletionProof proof;
    if (state.ways?.guest ?? false) {
      proof = const NoProof();
    } else if (_googleToken case final token?) {
      proof = GoogleProof(token);
    } else if (password != null && password.isNotEmpty) {
      proof = PasswordProof(password);
    } else {
      return null;
    }
    emit(state.copyWith(sending: true));
    final result = await _profiles.deleteAccount(proof);
    if (isClosed) return null;
    switch (result) {
      case Ok(:final value):
        _googleToken = null;
        emit(state.copyWith(sending: false, deletion: value));
        return null;
      case Err(:final failure):
        // A token the server refused is of no more use; and a way that
        // isn't the account's means the ways changed: they are read again.
        final refused =
            failure.code == ApiErrorCodes.reauthInvalid ||
            failure.code == ApiErrorCodes.reauthRequired;
        if (refused) _googleToken = null;
        emit(
          state.copyWith(
            sending: false,
            proved: refused ? false : null,
            ways: failure.code == ApiErrorCodes.reauthRequired
                ? () => null
                : null,
          ),
        );
        if (failure.code == ApiErrorCodes.reauthRequired) {
          await readWays();
        }
        return failure;
    }
  }
}
