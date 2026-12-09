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

  /// A full account, or a trial code's (`AppSessionController.isTrial`),
  /// which opens the same app.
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
  bool _deletionCancelled = false;
  bool _trial = false;
  bool _trialEnded = false;

  SessionStatus get status => _status;

  /// The account in use is a trial code's (N-4a): a member to the app, with
  /// no offer of an account, as it is never upgraded.
  bool get isTrial => _trial;

  /// The server ended this run's trial session (its 14 days, or its phone
  /// freed): the app goes back to the code's screen, not sign-in. Kept for
  /// the run only, until the next sign-in.
  bool get trialEnded => _trialEnded;

  /// True once after a sign-in that cancelled the account's deletion (the
  /// backend's note B-38), for the app to say so; asking forgets it.
  bool takeDeletionCancelled() {
    final cancelled = _deletionCancelled;
    _deletionCancelled = false;
    return cancelled;
  }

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
      _trial = tokens?.kind == AccountKind.trial;
      // A session from before the owner was kept.
      if (tokens?.userId case final id?
          when _settings.accountDataOwner == null) {
        await _settings.setAccountDataOwner(id);
      }
      _setStatus(_statusOf(tokens));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Session bootstrap failed');
      _setStatus(SessionStatus.signedOut);
    }
  }

  /// Starts a session with [tokens]: a guest's or a member's, as they say.
  /// False when the phone could not save them: the session still works, but
  /// only until the app closes.
  ///
  /// What the phone keeps is one account's. The same account coming back (a
  /// session that ended, a link that signs it in again) finds it all. Another
  /// account clears it, after the one leaving has sent what it could while
  /// its token still works.
  Future<bool> signIn(AuthTokens tokens) async {
    final owner = _userId ?? _settings.accountDataOwner;
    final same = tokens.userId != null && tokens.userId == owner;
    final guestLeaving = !same && _status == SessionStatus.guest;
    final leaving = _userId;
    if (!same && hasSession) await finishBeforeLeaving();
    final saved = await _tokens.write(tokens);
    if (!same) {
      await _clearAccountData();
      if (guestLeaving) await _forgetGuest(leaving);
    }
    await _settings.setAccountDataOwner(tokens.userId);
    _userId = tokens.userId;
    _needsSetup = false;
    _deletionCancelled = tokens.deletionCancelled;
    _trial = tokens.kind == AccountKind.trial;
    _trialEnded = false;
    _setStatus(_statusOf(tokens));
    return saved;
  }

  Future<void> _forgetGuest(String? userId) async {
    for (final task in _guestTasks) {
      try {
        await task(userId);
      } catch (error, stackTrace) {
        AppLogger.error(error, stackTrace, 'Forgetting a guest failed');
      }
    }
  }

  /// The guest's account became a full one (ADR 10). It is the same account, so
  /// what the phone keeps for it stays, answers not sent yet above all.
  Future<bool> upgrade(AuthTokens tokens) async {
    final saved = await _tokens.write(tokens);
    _userId = tokens.userId ?? _userId;
    _trial = false;
    await _settings.setAccountDataOwner(_userId);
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
  /// session that ended ([expire]) keeps what the phone kept for it, unsent
  /// work above all, for its next sign-in: nothing could be sent first, as
  /// its token is already dead.
  Future<void> signOut() async {
    final guestLeaving = _status == SessionStatus.guest && !_expiring;
    final leaving = _userId;
    await _tokens.clear();
    if (!_expiring) {
      await _clearAccountData();
      await _settings.setAccountDataOwner(null);
    }
    if (guestLeaving) await _forgetGuest(leaving);
    _userId = null;
    _needsSetup = false;
    _deletionCancelled = false;
    _trialEnded = _trial && _expiring;
    _trial = false;
    _setStatus(SessionStatus.signedOut);
  }

  static SessionStatus _statusOf(AuthTokens? tokens) => switch (tokens?.kind) {
    null => SessionStatus.signedOut,
    AccountKind.guest => SessionStatus.guest,
    AccountKind.member || AccountKind.trial => SessionStatus.member,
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
