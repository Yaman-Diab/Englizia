import 'package:englizia/core/session/account_suspension.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const guest = AuthTokens(
    accessToken: 'a',
    refreshToken: 'r',
    kind: AccountKind.guest,
    userId: 'guest-1',
  );

  late AppSessionController session;
  late AccountSuspension suspension;
  late int changes;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'app.has_launched': true});
    session = AppSessionController(
      tokens: FakeTokenStorage(guest),
      settings: SettingsStorageService(await SharedPreferences.getInstance()),
    );
    await session.bootstrap();
    changes = 0;
    suspension = AccountSuspension(session)..addListener(() => changes++);
    addTearDown(suspension.dispose);
  });

  test('raised once, and its requests are refused meanwhile', () {
    expect(suspension.raised, isFalse);
    expect(suspension.refuses, isFalse);

    suspension
      ..raise()
      ..raise();

    expect(suspension.raised, isTrue);
    expect(suspension.refuses, isTrue);
    expect(changes, 1);
  });

  group('asking again', () {
    test('an answer lifts it', () async {
      suspension.raise();
      late bool refusedWhileAsking;

      final answer = await suspension.askAgain(() async {
        refusedWhileAsking = suspension.refuses;
        return true;
      });

      expect(refusedWhileAsking, isFalse, reason: 'the request must go out');
      expect(answer, SuspensionCheck.lifted);
      expect(suspension.raised, isFalse);
    });

    test('refused again, it stays', () async {
      suspension.raise();

      final answer = await suspension.askAgain(() async {
        suspension.raise();
        return false;
      });

      expect(answer, SuspensionCheck.suspended);
      expect(suspension.raised, isTrue);
      expect(suspension.refuses, isTrue);
      expect(changes, 1, reason: 'the screen never left');
    });

    test('no answer says nothing of the account', () async {
      suspension.raise();

      expect(
        await suspension.askAgain(() async => false),
        SuspensionCheck.unreachable,
      );
      expect(suspension.raised, isTrue);
    });

    test('a request that throws leaves it as it was', () async {
      suspension.raise();

      await expectLater(
        suspension.askAgain(() async => throw StateError('broken')),
        throwsStateError,
      );
      expect(suspension.raised, isTrue);
      expect(suspension.refuses, isTrue);
    });

    test('with nothing raised there is nothing to ask', () async {
      var asked = 0;
      expect(
        await suspension.askAgain(() async {
          asked++;
          return true;
        }),
        SuspensionCheck.lifted,
      );
      expect(asked, 0);
    });
  });

  test('another account, or none, is never the suspended one', () async {
    suspension.raise();
    await session.signOut();
    expect(suspension.raised, isFalse);

    await session.signIn(guest);
    suspension.raise();
    await session.signIn(
      const AuthTokens(accessToken: 'm', refreshToken: 'r', userId: 'member'),
    );
    expect(suspension.raised, isFalse);
  });
}
