import 'package:englizia/core/session/app_session_controller.dart';
import 'package:flutter/foundation.dart';

/// What asking the server again found.
enum SuspensionCheck {
  /// The account works again.
  lifted,

  /// Still suspended.
  suspended,

  /// The server couldn't be asked.
  unreachable,
}

/// The guest account in use was suspended from the panel: the server refuses
/// its refresh with `403 auth.account_disabled` and keeps its refresh token
/// good, as that token is the guest's only way back once the account is
/// restored (the backend's note B-37a). The `AuthInterceptor` raises it and
/// the router keeps the app on the suspended screen while it is. Kept for
/// this run alone: the next open asks the server anew.
final class AccountSuspension extends ChangeNotifier {
  AccountSuspension(this._session) {
    _session.addListener(_onSession);
  }

  final AppSessionController _session;
  bool _raised = false;
  bool _asking = false;
  bool _refusedAgain = false;

  bool get raised => _raised;

  /// The account's requests end without reaching the server: while it is
  /// suspended, but for the one that asks again.
  bool get refuses => _raised && !_asking;

  void raise() {
    if (_asking) _refusedAgain = true;
    if (_raised) return;
    _raised = true;
    notifyListeners();
  }

  void lift() {
    if (!_raised) return;
    _raised = false;
    notifyListeners();
  }

  /// Sends [request], one that needs the account, to learn whether the
  /// server still refuses it; true when it was answered.
  Future<SuspensionCheck> askAgain(Future<bool> Function() request) async {
    if (!_raised) return SuspensionCheck.lifted;
    if (_asking) return SuspensionCheck.suspended;
    _asking = true;
    _refusedAgain = false;
    var answered = false;
    try {
      answered = await request();
    } finally {
      _asking = false;
    }
    if (_refusedAgain) return SuspensionCheck.suspended;
    if (!answered) return SuspensionCheck.unreachable;
    lift();
    return SuspensionCheck.lifted;
  }

  /// Another account, or none, is never the suspended one.
  void _onSession() {
    if (_session.status != SessionStatus.guest) lift();
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    super.dispose();
  }
}
