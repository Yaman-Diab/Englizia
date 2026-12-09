import 'package:englizia/core/router/app_redirect.dart';
import 'package:englizia/core/router/route_policy.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const policies = {
    '/splash': RoutePolicy.public,
    '/about': RoutePolicy.public,
    '/welcome': RoutePolicy.signedOutOnly,
    '/onboarding/goal': RoutePolicy.signedOutOnly,
    '/onboarding/audience': RoutePolicy.setup,
    '/onboarding/save-progress': RoutePolicy.signedOutOnly,
    '/sign-in': RoutePolicy.withoutAccount,
    '/': RoutePolicy.requiresSession,
  };

  String? resolve(
    SessionStatus status,
    String location, {
    LaunchStatus launch = LaunchStatus.ready,
    bool needsSetup = false,
    bool suspended = false,
    bool trialEnded = false,
  }) => AppRedirect(
    status: () => status,
    launch: () => launch,
    policyFor: (pattern) => policies[pattern] ?? RoutePolicy.requiresSession,
    needsSetup: () => needsSetup,
    suspended: () => suspended,
    trialEnded: () => trialEnded,
    splashLocation: '/splash',
    homeLocation: '/',
    signedOutLocation: '/welcome',
    setupLocation: '/onboarding/audience',
    suspendedLocation: '/account-suspended',
    trialEndedLocation: '/sign-in/trial-code',
  ).resolve(location: location, routePattern: location);

  group('a guest suspended from the panel', () {
    String? kept(String location) =>
        resolve(SessionStatus.guest, location, suspended: true);

    test('opens nothing of the app but the screen that says so', () {
      expect(kept('/'), '/account-suspended');
      expect(kept('/settings'), '/account-suspended');
      expect(kept('/sign-in'), '/account-suspended');
      expect(kept('/splash'), '/account-suspended');
      expect(kept('/account-suspended'), isNull);
    });

    test('public routes stay open to it', () {
      expect(kept('/about'), isNull);
    });

    test('still waits on the splash for the opening', () {
      expect(
        resolve(
          SessionStatus.guest,
          '/',
          suspended: true,
          launch: LaunchStatus.starting,
        ),
        '/splash',
      );
    });

    test('nobody else is held by it', () {
      expect(resolve(SessionStatus.member, '/', suspended: true), isNull);
      expect(
        resolve(SessionStatus.signedOut, '/', suspended: true),
        '/welcome',
      );
      expect(resolve(SessionStatus.guest, '/'), isNull);
    });
  });

  group('an account that has joined no track', () {
    String? setup(String location) =>
        resolve(SessionStatus.member, location, needsSetup: true);

    test('is kept out of the app, in onboarding’s steps', () {
      expect(setup('/'), '/onboarding/audience');
      expect(setup('/settings'), '/onboarding/audience');
      expect(setup('/onboarding/audience'), isNull);
    });

    test('has no welcome, sign-in or "save progress" to see', () {
      expect(setup('/welcome'), '/onboarding/audience');
      expect(setup('/sign-in'), '/onboarding/audience');
      expect(setup('/onboarding/save-progress'), '/onboarding/audience');
    });

    test('public routes stay open to it', () {
      expect(setup('/about'), isNull);
    });

    test('the steps are open to a learner with no account, as before', () {
      expect(resolve(SessionStatus.signedOut, '/onboarding/audience'), isNull);
      expect(
        resolve(SessionStatus.signedOut, '/', needsSetup: true),
        '/welcome',
        reason: 'no session, nothing to set up',
      );
    });

    test('an account with its track has no steps to go back to', () {
      expect(resolve(SessionStatus.member, '/onboarding/audience'), '/');
      expect(resolve(SessionStatus.guest, '/onboarding/audience'), '/');
    });
  });

  test('holds everyone on the splash until the session is known', () {
    expect(resolve(SessionStatus.unknown, '/splash'), isNull);
    expect(resolve(SessionStatus.unknown, '/'), '/splash');
  });

  test('a public route does not wait, so a link that opened it is kept', () {
    expect(resolve(SessionStatus.unknown, '/about'), isNull);
    expect(resolve(SessionStatus.signedOut, '/about'), isNull);
  });

  test('leaves the splash for home with an account, else welcome', () {
    expect(resolve(SessionStatus.member, '/splash'), '/');
    expect(resolve(SessionStatus.guest, '/splash'), '/');
    expect(resolve(SessionStatus.signedOut, '/splash'), '/welcome');
  });

  test('the app needs a guest or member account', () {
    expect(resolve(SessionStatus.signedOut, '/'), '/welcome');
    expect(resolve(SessionStatus.guest, '/'), isNull);
    expect(resolve(SessionStatus.member, '/'), isNull);
  });

  test('welcome and onboarding are for those without any account', () {
    expect(resolve(SessionStatus.signedOut, '/onboarding/goal'), isNull);
    expect(resolve(SessionStatus.guest, '/onboarding/goal'), '/');
    expect(resolve(SessionStatus.member, '/welcome'), '/');
  });

  test('a guest may still sign in or create an account; a member not', () {
    expect(resolve(SessionStatus.signedOut, '/sign-in'), isNull);
    expect(resolve(SessionStatus.guest, '/sign-in'), isNull);
    expect(resolve(SessionStatus.member, '/sign-in'), '/');
  });

  test('public routes are open to all', () {
    for (final status in [
      SessionStatus.signedOut,
      SessionStatus.guest,
      SessionStatus.member,
    ]) {
      expect(resolve(status, '/about'), isNull);
    }
  });

  test('unlisted routes need a session', () {
    expect(resolve(SessionStatus.signedOut, '/unknown'), '/welcome');
    expect(resolve(SessionStatus.guest, '/unknown'), isNull);
  });

  test('the opening holds the app on the splash, as an unknown session', () {
    const starting = LaunchStatus.starting;
    expect(resolve(SessionStatus.member, '/splash', launch: starting), isNull);
    expect(resolve(SessionStatus.member, '/', launch: starting), '/splash');
    expect(
      resolve(SessionStatus.signedOut, '/about', launch: starting),
      isNull,
    );
  });

  test('an app too old to run stays on the splash, public routes too', () {
    const update = LaunchStatus.updateRequired;
    for (final status in SessionStatus.values) {
      expect(resolve(status, '/splash', launch: update), isNull);
      expect(resolve(status, '/', launch: update), '/splash');
      expect(resolve(status, '/about', launch: update), '/splash');
      expect(resolve(status, '/welcome', launch: update), '/splash');
    }
  });

  test('an ended trial goes back to its code, not to welcome', () {
    expect(
      resolve(SessionStatus.signedOut, '/', trialEnded: true),
      '/sign-in/trial-code',
    );
    expect(resolve(SessionStatus.signedOut, '/'), '/welcome');
    expect(
      resolve(SessionStatus.signedOut, '/welcome', trialEnded: true),
      isNull,
    );
  });
}
