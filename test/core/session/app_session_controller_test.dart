import 'dart:async';

import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fakes.dart';

late SharedPreferences _prefs;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    _prefs = await SharedPreferences.getInstance();
  });

  const tokens = AuthTokens(accessToken: 'a', refreshToken: 'r');

  Future<SettingsStorageService> settings({
    required bool launchedBefore,
  }) async {
    SharedPreferences.setMockInitialValues({
      'app.has_launched': launchedBefore,
    });
    return SettingsStorageService(await SharedPreferences.getInstance());
  }

  test('an upgrade changes the status and keeps the account data', () async {
    final saved = await settings(launchedBefore: true);
    await saved.setPlacementStatus('{}');
    final session = AppSessionController(
      tokens: FakeTokenStorage(
        const AuthTokens(
          accessToken: 'a',
          refreshToken: 'r',
          kind: AccountKind.guest,
        ),
      ),
      settings: saved,
    );
    await session.bootstrap();
    expect(session.status, SessionStatus.guest);

    await session.upgrade(tokens);

    expect(session.status, SessionStatus.member);
    expect(saved.placementStatus, '{}');
  });

  test('work before leaving runs, and a failure does not stop it', () async {
    final session = AppSessionController(
      tokens: FakeTokenStorage(),
      settings: await settings(launchedBefore: true),
    );
    var ran = 0;
    session
      ..onLeaving(() async => ran++)
      ..onLeaving(() async => throw StateError('offline'));

    await session.finishBeforeLeaving();

    expect(ran, 1);
  });

  testWidgets('work before leaving is not waited on forever', (tester) async {
    final session = AppSessionController(
      tokens: FakeTokenStorage(),
      settings: SettingsStorageService(_prefs),
    );
    var finished = false;
    session.onLeaving(() => Completer<void>().future);
    unawaited(session.finishBeforeLeaving().then((_) => finished = true));

    await tester.pump(const Duration(seconds: 6));

    expect(finished, isTrue);
  });

  test('a fresh install drops tokens left in the keystore', () async {
    final storage = FakeTokenStorage(tokens);
    final session = AppSessionController(
      tokens: storage,
      settings: await settings(launchedBefore: false),
    );

    await session.bootstrap();

    expect(session.status, SessionStatus.signedOut);
    expect(storage.clearCount, 1);
  });

  test('restores a stored session', () async {
    final session = AppSessionController(
      tokens: FakeTokenStorage(tokens),
      settings: await settings(launchedBefore: true),
    );

    await session.bootstrap();

    expect(session.status, SessionStatus.member);
  });

  test('falls back to signed out when storage fails', () async {
    final session = AppSessionController(
      tokens: FakeTokenStorage(tokens)..throwOnRead = true,
      settings: await settings(launchedBefore: true),
    );

    await session.bootstrap();

    expect(session.status, SessionStatus.signedOut);
  });

  test('a guest account restores as a guest', () async {
    final session = AppSessionController(
      tokens: FakeTokenStorage(
        const AuthTokens(
          accessToken: 'a',
          refreshToken: 'r',
          kind: AccountKind.guest,
        ),
      ),
      settings: await settings(launchedBefore: true),
    );

    await session.bootstrap();

    expect(session.status, SessionStatus.guest);
    expect(session.hasSession, isTrue);
  });

  test('an account with no track needs setting up, until it has one, or '
      'another account comes', () async {
    final session = AppSessionController(
      tokens: FakeTokenStorage(),
      settings: await settings(launchedBefore: true),
    );
    await session.bootstrap();
    var told = 0;
    session.addListener(() => told++);

    session.requireSetup();
    expect(session.needsSetup, isFalse, reason: 'no account, nothing to set');
    expect(told, 0);

    await session.signIn(tokens);
    told = 0;
    session
      ..requireSetup()
      ..requireSetup();
    expect(session.needsSetup, isTrue);
    expect(told, 1, reason: 'the router is told once');

    session.setUp();
    expect(session.needsSetup, isFalse);
    expect(told, 2);

    session.requireSetup();
    await session.signIn(tokens);
    expect(session.needsSetup, isFalse, reason: 'a new session starts clean');

    session.requireSetup();
    await session.signOut();
    expect(session.needsSetup, isFalse);
  });

  test('a sign-in that cancelled the deletion is told once', () async {
    final session = AppSessionController(
      tokens: FakeTokenStorage(),
      settings: await settings(launchedBefore: true),
    );
    await session.bootstrap();
    expect(session.takeDeletionCancelled(), isFalse);

    await session.signIn(
      const AuthTokens(
        accessToken: 'a',
        refreshToken: 'r',
        userId: 'user-1',
        deletionCancelled: true,
      ),
    );
    expect(session.takeDeletionCancelled(), isTrue);
    expect(session.takeDeletionCancelled(), isFalse, reason: 'once');

    await session.signIn(tokens);
    expect(session.takeDeletionCancelled(), isFalse);
  });

  test('signing out forgets a cancelled deletion nobody was told of', () async {
    final session = AppSessionController(
      tokens: FakeTokenStorage(),
      settings: await settings(launchedBefore: true),
    );
    await session.bootstrap();
    await session.signIn(
      const AuthTokens(
        accessToken: 'a',
        refreshToken: 'r',
        deletionCancelled: true,
      ),
    );
    await session.signOut();
    expect(session.takeDeletionCancelled(), isFalse);
  });

  test('signing in takes the status the tokens carry', () async {
    final session = AppSessionController(
      tokens: FakeTokenStorage(),
      settings: await settings(launchedBefore: true),
    );
    await session.bootstrap();
    expect(session.hasSession, isFalse);

    await session.signIn(
      const AuthTokens(
        accessToken: 'g',
        refreshToken: 'r',
        kind: AccountKind.guest,
      ),
    );
    expect(session.status, SessionStatus.guest);

    await session.signIn(tokens);
    expect(session.status, SessionStatus.member);

    await session.signOut();
    expect(session.status, SessionStatus.signedOut);
  });

  group('whose session it is', () {
    const ahmad = AuthTokens(
      accessToken: 'a',
      refreshToken: 'r',
      userId: 'user-ahmad',
    );
    const guest = AuthTokens(
      accessToken: 'g',
      refreshToken: 'r',
      kind: AccountKind.guest,
      userId: 'user-guest',
    );

    test('the account\u2019s id follows the session', () async {
      final store = FakeTokenStorage(ahmad);
      final session = AppSessionController(
        tokens: store,
        settings: await settings(launchedBefore: true),
      );

      await session.bootstrap();
      expect(session.userId, 'user-ahmad');

      await session.signOut();
      expect(session.userId, isNull);

      await session.signIn(guest);
      expect(session.userId, 'user-guest');

      await session.upgrade(guest.asMember());
      expect(session.userId, 'user-guest', reason: 'the same account');
    });

    test(
      'a guest who signs out is forgotten; one whose session ended is not',
      () async {
        final session = AppSessionController(
          tokens: FakeTokenStorage(),
          settings: await settings(launchedBefore: true),
        );
        final forgotten = <String?>[];
        session.onGuestLeft((userId) async => forgotten.add(userId));

        await session.signIn(guest);
        await session.expire();
        expect(forgotten, isEmpty);

        await session.signIn(guest);
        await session.signOut();
        expect(forgotten, ['user-guest']);

        await session.signIn(ahmad);
        await session.signOut();
        expect(forgotten, ['user-guest'], reason: 'a member is kept');
      },
    );
  });

  test('parallel expiries sign out once and notify listeners', () async {
    final storage = FakeTokenStorage(tokens);
    final session = AppSessionController(
      tokens: storage,
      settings: await settings(launchedBefore: true),
    );
    await session.bootstrap();
    var notifications = 0;
    session.addListener(() => notifications++);

    await Future.wait([session.expire(), session.expire(), session.expire()]);

    expect(session.status, SessionStatus.signedOut);
    expect(storage.clearCount, 1);
    expect(notifications, 1);
  });

  group('what belongs to the account', () {
    test('starting or ending a session forgets the placement status', () async {
      final saved = await settings(launchedBefore: true);
      final session = AppSessionController(
        tokens: FakeTokenStorage(),
        settings: saved,
      );

      await saved.setPlacementStatus('{}');
      await session.signIn(
        const AuthTokens(accessToken: 'a', refreshToken: 'r'),
      );
      expect(saved.placementStatus, isNull);

      await saved.setPlacementStatus('{}');
      await session.signOut();
      expect(saved.placementStatus, isNull);
    });

    const ali = AuthTokens(accessToken: 'a', refreshToken: 'r', userId: 'ali');
    const sara = AuthTokens(
      accessToken: 'b',
      refreshToken: 's',
      userId: 'sara',
    );

    test('a session that ended keeps the account’s data for its next '
        'sign-in; another account clears it', () async {
      final saved = await settings(launchedBefore: true);
      final session = AppSessionController(
        tokens: FakeTokenStorage(),
        settings: saved,
      );
      await session.signIn(ali);
      await saved.setWordBankOutbox('[1]');

      await session.expire();

      expect(session.status, SessionStatus.signedOut);
      expect(saved.wordBankOutbox, '[1]', reason: 'nothing could be sent');

      await session.signIn(ali);
      expect(saved.wordBankOutbox, '[1]', reason: 'the same account');

      await session.expire();
      await session.signIn(sara);
      expect(saved.wordBankOutbox, isNull, reason: 'another account');
    });

    test('kept through a restart: the owner is remembered', () async {
      final saved = await settings(launchedBefore: true);
      final first = AppSessionController(
        tokens: FakeTokenStorage(),
        settings: saved,
      );
      await first.signIn(ali);
      await saved.setWordBankOutbox('[1]');
      await first.expire();

      final reopened = AppSessionController(
        tokens: FakeTokenStorage(),
        settings: saved,
      );
      await reopened.bootstrap();
      await reopened.signIn(ali);

      expect(saved.wordBankOutbox, '[1]');
    });

    test('the same account signing in again over its own session keeps its '
        'data', () async {
      final saved = await settings(launchedBefore: true);
      final session = AppSessionController(
        tokens: FakeTokenStorage(),
        settings: saved,
      );
      await session.signIn(ali);
      await saved.setWordBankOutbox('[1]');

      await session.signIn(ali);

      expect(saved.wordBankOutbox, '[1]');
    });

    test('another account over a session: the one leaving sends what it '
        'can first, and a guest is forgotten', () async {
      final saved = await settings(launchedBefore: true);
      final session = AppSessionController(
        tokens: FakeTokenStorage(),
        settings: saved,
      );
      final order = <String>[];
      session
        ..onLeaving(() async {
          order.add('sent, with ${saved.wordBankOutbox}');
        })
        ..onGuestLeft((userId) async => order.add('forgot $userId'));
      await session.signIn(
        const AuthTokens(
          accessToken: 'g',
          refreshToken: 'g',
          kind: AccountKind.guest,
          userId: 'guest',
        ),
      );
      await saved.setWordBankOutbox('[1]');

      await session.signIn(ali);

      expect(order, ['sent, with [1]', 'forgot guest']);
      expect(saved.wordBankOutbox, isNull);
      expect(session.userId, 'ali');
    });

    test('a chosen sign-out clears it, and no owner is left', () async {
      final saved = await settings(launchedBefore: true);
      final session = AppSessionController(
        tokens: FakeTokenStorage(),
        settings: saved,
      );
      await session.signIn(ali);
      await saved.setWordBankOutbox('[1]');

      await session.signOut();

      expect(saved.wordBankOutbox, isNull);
      expect(saved.accountDataOwner, isNull);
    });
  });

  group("a trial code's account (N-4a)", () {
    const trial = AuthTokens(
      accessToken: 't',
      refreshToken: 'r',
      kind: AccountKind.trial,
      userId: 'trial-1',
    );

    Future<AppSessionController> signedIn() async {
      final session = AppSessionController(
        tokens: FakeTokenStorage(),
        settings: await settings(launchedBefore: true),
      );
      await session.signIn(trial);
      return session;
    }

    test('opens the app as a member does', () async {
      final session = await signedIn();
      expect(session.status, SessionStatus.member);
      expect(session.isTrial, isTrue);
    });

    test('known again when the app reopens', () async {
      final session = AppSessionController(
        tokens: FakeTokenStorage(trial),
        settings: await settings(launchedBefore: true),
      );
      await session.bootstrap();
      expect(session.isTrial, isTrue);
    });

    test('ended by the server, it goes back to its code', () async {
      final session = await signedIn();
      await session.expire();
      expect(session.status, SessionStatus.signedOut);
      expect(session.isTrial, isFalse);
      expect(session.trialEnded, isTrue);

      await session.signIn(tokens);
      expect(session.trialEnded, isFalse);
    });

    test('signed out by the learner, or a member ended, is not', () async {
      final session = await signedIn();
      await session.signOut();
      expect(session.trialEnded, isFalse);

      await session.signIn(tokens);
      await session.expire();
      expect(session.trialEnded, isFalse);
    });
  });
}
