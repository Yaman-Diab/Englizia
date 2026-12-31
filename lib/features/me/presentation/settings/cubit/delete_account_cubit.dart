import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/me/domain/entities/account_deletion.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class DeleteAccountState extends Equatable {
  const DeleteAccountState({
    this.ways,
    this.reading = false,
    this.sending = false,
    this.deletion,
    this.days,
  });

  /// How the account can confirm; null until read.
  final AccountWays? ways;

  /// Reading [ways].
  final bool reading;

  /// The deletion is on its way.
  final bool sending;

  /// The server's answer: the account's sessions are over.
  final AccountDeletion? deletion;

  /// How many days it can still be taken back; null while it isn't known.
  final int? days;

  bool get busy => reading || sending;

  DeleteAccountState copyWith({
    AccountWays? Function()? ways,
    bool? reading,
    bool? sending,
    AccountDeletion? deletion,
    int? days,
  }) => DeleteAccountState(
    ways: ways != null ? ways() : this.ways,
    reading: reading ?? this.reading,
    sending: sending ?? this.sending,
    deletion: deletion ?? this.deletion,
    days: days ?? this.days,
  );

  @override
  List<Object?> get props => [ways, reading, sending, deletion, days];
}

/// «حذف الحساب» (S §19.2, the backend's note B-38): the account confirms with
/// one of the ways it signs in («أكّد أنك صاحب الحساب», `OwnerProofCubit`),
/// a guest with none, and the server answers when it will be deleted. Each
/// step answers its failure, for the page to say where it belongs.
class DeleteAccountCubit extends Cubit<DeleteAccountState> {
  DeleteAccountCubit(
    this._profiles,
    this._settings, {
    required bool Function() isGuest,
  }) : _isGuest = isGuest,
       super(const DeleteAccountState());

  final ProfileRepository _profiles;
  final SettingsRepository _settings;
  final bool Function() _isGuest;
  Future<Failure?>? _reading;

  /// For the warning's words; not known, they name no number.
  Future<void> readDays() async {
    if (await _settings.getDeletionDays() case Ok(
      :final value,
    ) when !isClosed) {
      emit(state.copyWith(days: value));
    }
  }

  /// The ways to confirm, read once; a read that failed is tried again when
  /// asked. A guest's are known with no request.
  Future<Failure?> readWays() =>
      _reading ??= _read().whenComplete(() => _reading = null);

  Future<Failure?> _read() async {
    if (state.ways != null) return null;
    if (_isGuest()) {
      emit(state.copyWith(ways: () => const AccountWays(guest: true)));
      return null;
    }
    emit(state.copyWith(reading: true));
    final result = await _profiles.getAccountWays();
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

  /// Sends the deletion with the account's [proof]; a guest's needs none.
  /// Nothing is sent without one.
  Future<Failure?> delete([AccountProof? proof]) async {
    if (state.busy || state.deletion != null) return null;
    final sent = (state.ways?.guest ?? false) ? const NoProof() : proof;
    if (sent == null) return null;
    emit(state.copyWith(sending: true));
    final result = await _profiles.deleteAccount(sent);
    if (isClosed) return null;
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(sending: false, deletion: value));
        return null;
      case Err(:final failure):
        // A way that isn't the account's means the ways changed: they are
        // read again. The page tells the proof's cubit what was refused.
        emit(
          state.copyWith(
            sending: false,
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
