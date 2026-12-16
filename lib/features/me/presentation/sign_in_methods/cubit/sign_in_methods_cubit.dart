import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class SignInMethodsState extends Equatable {
  const SignInMethodsState({
    this.ways,
    this.signInWays = SignInWays.fallback,
    this.loading = false,
    this.failure,
    this.googling = false,
    this.changes = 0,
  });

  /// The account's ways; null until read.
  final AccountWays? ways;

  /// The ways the panel has on: one is offered to link only while it is.
  final SignInWays signInWays;
  final bool loading;

  /// Why [ways] couldn't be read.
  final Failure? failure;

  /// Google's sheet is open, for the account to link.
  final bool googling;

  /// Each change the server took: it emailed an alert.
  final int changes;

  /// A way can be linked: on in the panel and not linked yet.
  bool canLink(SignInMethod way) => switch (way) {
    SignInMethod.google => signInWays.google && !(ways?.google ?? true),
    SignInMethod.telegram => signInWays.telegram && !(ways?.telegram ?? true),
    // Apple's sign-in isn't built (STATUS D-031); the password is added.
    _ => false,
  };

  /// A way can be unlinked: linked, and not the last.
  bool canUnlink(SignInMethod way) => switch (ways) {
    final ways? when ways.methods.contains(way) => !ways.isLast(way),
    _ => false,
  };

  /// «أضف كلمة مرور»: an account with an email and no password.
  bool get canAddPassword => switch (ways) {
    final ways? => !ways.password && ways.email != null,
    null => false,
  };

  SignInMethodsState copyWith({
    AccountWays? ways,
    SignInWays? signInWays,
    bool? loading,
    Failure? Function()? failure,
    bool? googling,
    int? changes,
  }) => SignInMethodsState(
    ways: ways ?? this.ways,
    signInWays: signInWays ?? this.signInWays,
    loading: loading ?? this.loading,
    failure: failure != null ? failure() : this.failure,
    googling: googling ?? this.googling,
    changes: changes ?? this.changes,
  );

  @override
  List<Object?> get props => [
    ways,
    signInWays,
    loading,
    failure,
    googling,
    changes,
  ];
}

/// «وسائل الدخول» (design 12.04, the backend's notes N-13 and N-33): the
/// account's ways, linked and unlinked, and a first password added. Each
/// change is confirmed by the account's owner (`OwnerProofCubit`) and
/// answers its failure, for the page to say where it belongs. The way to
/// link is proved first: Google signed in to, Telegram's number shared; its
/// proof is kept here, never in the state.
class SignInMethodsCubit extends Cubit<SignInMethodsState> {
  SignInMethodsCubit(this._profiles, this._accounts, this._settings)
    : super(const SignInMethodsState());

  final ProfileRepository _profiles;
  final AccountRepository _accounts;
  final SettingsRepository _settings;

  String? _google;
  TelegramProof? _telegram;

  Future<void> start() async {
    if (state.loading) return;
    emit(state.copyWith(loading: true, failure: () => null));
    final (ways, signInWays) = await (
      _profiles.getAccountWays(),
      _settings.getSignInWays(),
    ).wait;
    if (isClosed) return;
    final read = state.copyWith(
      loading: false,
      signInWays: switch (signInWays) {
        Ok(:final value) => value,
        Err() => null,
      },
    );
    emit(switch (ways) {
      Ok(:final value) => read.copyWith(ways: value),
      Err(:final failure) => read.copyWith(failure: () => failure),
    });
  }

  /// Signs in to the Google account to link: true once picked. Closing its
  /// sheet picks none, with no failure.
  Future<(bool, Failure?)> pickGoogle() async {
    if (state.googling) return (false, null);
    emit(state.copyWith(googling: true));
    final result = await _accounts.freshGoogleToken();
    if (isClosed) return (false, null);
    emit(state.copyWith(googling: false));
    switch (result) {
      case Ok(:final value):
        _google = value;
        return (value != null, null);
      case Err(:final failure):
        return (false, failure);
    }
  }

  /// Telegram's screens came back with the number to link shared.
  bool telegramShared() => (_telegram = _accounts.takeTelegramProof()) != null;

  Future<Failure?> linkGoogle(AccountProof confirm) async {
    final token = _google;
    if (token == null) return null;
    return _change(() => _profiles.linkGoogle(token, confirm), () {
      _google = null;
    });
  }

  Future<Failure?> linkTelegram(AccountProof confirm) async {
    final proof = _telegram;
    if (proof == null) return null;
    return _change(() => _profiles.linkTelegram(proof, confirm), () {
      _telegram = null;
    });
  }

  Future<Failure?> unlink(SignInMethod way, AccountProof confirm) =>
      _change(() => _profiles.unlink(way, confirm));

  Future<Failure?> addPassword(String password, AccountProof confirm) =>
      _change(() => _profiles.addPassword(password, confirm));

  Future<Failure?> _change(
    Future<Result<AccountWays>> Function() change, [
    void Function()? done,
  ]) async {
    final result = await change();
    if (isClosed) return null;
    switch (result) {
      case Ok(:final value):
        done?.call();
        emit(state.copyWith(ways: value, changes: state.changes + 1));
        return null;
      case Err(:final failure):
        return failure;
    }
  }
}
