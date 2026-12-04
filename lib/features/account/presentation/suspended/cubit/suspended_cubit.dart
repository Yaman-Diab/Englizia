import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/account_suspension.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class SuspendedState extends Equatable {
  const SuspendedState({
    this.whatsapp,
    this.email,
    this.canAsk = false,
    this.asking = false,
    this.answer,
    this.asked = 0,
  });

  /// Support's WhatsApp number and email; null hides its button.
  final String? whatsapp;
  final String? email;

  /// A guest still holds its session, so the server can be asked again; a
  /// member was signed out, and signs in to find out.
  final bool canAsk;
  final bool asking;

  /// What asking again found, the [asked]th time.
  final SuspensionCheck? answer;
  final int asked;

  SuspendedState copyWith({
    String? whatsapp,
    String? email,
    bool? asking,
    SuspensionCheck? answer,
    int? asked,
  }) => SuspendedState(
    whatsapp: whatsapp ?? this.whatsapp,
    email: email ?? this.email,
    canAsk: canAsk,
    asking: asking ?? this.asking,
    answer: answer ?? this.answer,
    asked: asked ?? this.asked,
  );

  @override
  List<Object?> get props => [whatsapp, email, canAsk, asking, answer, asked];
}

/// «حسابك موقوف»: how to reach support, and for a guest, whether the account
/// works again (the backend's note B-37a).
class SuspendedCubit extends Cubit<SuspendedState> {
  SuspendedCubit(this._settings, {Future<SuspensionCheck> Function()? askAgain})
    : _askAgain = askAgain,
      super(SuspendedState(canAsk: askAgain != null));

  final SettingsRepository _settings;
  final Future<SuspensionCheck> Function()? _askAgain;

  /// Support's contacts are the panel's, read without the account.
  Future<void> start() async {
    final links = await _settings.getSupportLinks();
    if (isClosed) return;
    if (links case Ok(:final value)) {
      emit(state.copyWith(whatsapp: value.whatsapp, email: value.email));
    }
  }

  Future<void> askAgain() async {
    final ask = _askAgain;
    if (ask == null || state.asking) return;
    emit(state.copyWith(asking: true));
    final answer = await ask();
    if (isClosed) return;
    emit(state.copyWith(asking: false, answer: answer, asked: state.asked + 1));
  }
}
