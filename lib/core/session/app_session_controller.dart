import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/core/storage/token_storage.dart';
import 'package:flutter/foundation.dart';

/// Who is using the app (ADR 10).
enum SessionStatus {
  /// Not read from storage yet: the splash screen shows.
  unknown,

  /// No account on this phone: welcome, onboarding and sign-in.
  signedOut,

  /// An anonymous guest account: the app works, but the progress can only
  /// be reached from this phone until the learner creates an account.
  guest,

  /// A full account.
  member,
}

/// Who is using the app. GoRouter listens to it (`refreshListenable`), so
/// every status change re-runs the route guard.
class AppSessionController extends ChangeNotifier {
  AppSessionController({
    required TokenStorage tokens,
    required SettingsStorageService settings,
  }) : _tokens = tokens,
       _settings = settings;

  final TokenStorage _tokens;
  final SettingsStorageService _settings;

  static const _leavingLimit = Duration(seconds: 5);

  final _leavingTasks = <Future<void> Function()>[];
  final _clearingTasks = <Future<void> Function()>[];
  final _guestTasks = <Future<void> Function(String? userId)>[];
  SessionStatus _status = SessionStatus.unknown;
  String? _userId;
  bool _expiring = false;
  bool _needsSetup = false;

  SessionStatus get status => _status;

  /// The account in use has joined no track (one made by signing in, which
  /// skipped onboarding): the app has nothing to show it, and the router
  /// keeps it in onboarding's steps until it has one. Known only once home
  /// has asked the server, so it starts false at every open.
  bool get needsSetup => _needsSetup;

  /// Home found the account with no track.
  void requireSetup() {
    if (_needsSetup || !hasSession) return;
    _needsSetup = true;
    notifyListeners();
  }

  /// The account has its track now.
  void setUp() {
    if (!_needsSetup) return;
    _needsSetup = false;
    notifyListeners();
  }

  /// The account in use (`user.id`); null with none, or for tokens kept
  /// before the id was.
  String? get userId => _userId;

  /// A guest or member account is in use.
  bool get hasSession =>
      _status == SessionStatus.guest || _status == SessionStatus.member;

  /// Restores the session at startup. Never throws: any failure falls back
  /// to signed out so the app always leaves the splash screen.
  Future<void> bootstrap() async {
    try {
      // iOS keeps Keychain items after uninstall; a fresh install must not
      // inherit the previous user's session.
      if (!_settings.hasLaunchedBefore) {
        await _tokens.clear();
        await _settings.markLaunched();
      }
      final tokens = await _tokens.read();
      _userId = tokens?.userId;
      _setStatus(_statusOf(tokens));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Session bootstrap failed');
      _setStatus(SessionStatus.signedOut);
    }
  }

  /// Starts a session with [tokens]: a guest's or a member's, as they say.
  /// False when the phone could not save them: the session still works, but
  /// only until the app closes.
  Future<bool> signIn(AuthTokens tokens) async {
    final saved = await _tokens.write(tokens);
    await _clearAccountData();
    _userId = tokens.userId;
    _needsSetup = false;
    _setStatus(_statusOf(tokens));
    return saved;
  }

  /// The guest's account became a full one (ADR 10). It is the same account, so
  /// what the phone keeps for it stays, answers not sent yet above all.
  Future<bool> upgrade(AuthTokens tokens) async {
    final saved = await _tokens.write(tokens);
    _userId = tokens.userId ?? _userId;
    _setStatus(_statusOf(tokens));
    return saved;
  }

  /// Adds what else to forget when the account's data is cleared: what a
  /// feature keeps outside the preferences, as the downloaded lessons.
  void onClearing(Future<void> Function() task) => _clearingTasks.add(task);

  /// Never fails its caller: starting or ending a session must go on.
  Future<void> _clearAccountData() async {
    await _settings.clearAccountData();
    for (final task in _clearingTasks) {
      try {
        await task();
      } catch (error, stackTrace) {
        AppLogger.error(error, stackTrace, 'Clearing account data failed');
      }
    }
  }

  /// Adds what to forget of a guest who signs out (B-09): the server deletes
  /// the account and all of it, so what the phone kept for it can never go.
  void onGuestLeft(Future<void> Function(String? userId) task) =>
      _guestTasks.add(task);

  /// Adds work to finish while the session's token still works: sending what
  /// the phone kept, which leaving would otherwise lose.
  void onLeaving(Future<void> Function() task) => _leavingTasks.add(task);

  /// Called before the server logout. Waits [_leavingLimit] at most, as signing
  /// out must not hang on a bad connection.
  Future<void> finishBeforeLeaving() async {
    try {
      await Future.wait([
        for (final task in _leavingTasks) task(),
      ]).timeout(_leavingLimit);
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Work before leaving unfinished');
    }
  }

  /// Local sign-out. The auth feature calls the server logout first
  /// (best effort), then this. A guest who signs out loses the account; a
  /// session that ended keeps what the phone kept for it, for its next sign-in.
  Future<void> signOut() async {
    final guestLeaving = _status == SessionStatus.guest && !_expiring;
    final leaving = _userId;
    await _tokens.clear();
    await _clearAccountData();
    if (guestLeaving) {
      for (final task in _guestTasks) {
        try {
          await task(leaving);
        } catch (error, stackTrace) {
          AppLogger.error(error, stackTrace, 'Forgetting a guest failed');
        }
      }
    }
    _userId = null;
    _needsSetup = false;
    _setStatus(SessionStatus.signedOut);
  }

  static SessionStatus _statusOf(AuthTokens? tokens) => switch (tokens?.kind) {
    null => SessionStatus.signedOut,
    AccountKind.guest => SessionStatus.guest,
    AccountKind.member => SessionStatus.member,
  };

  /// Called when the server rejects the refresh token. Parallel failing
  /// requests collapse into a single sign-out.
  Future<void> expire() async {
    if (_expiring || !hasSession) return;
    _expiring = true;
    try {
      AppLogger.info('Session expired');
      await signOut();
    } finally {
      _expiring = false;
    }
  }

  void _setStatus(SessionStatus status) {
    if (_status == status) return;
    _status = status;
    notifyListeners();
  }
}
