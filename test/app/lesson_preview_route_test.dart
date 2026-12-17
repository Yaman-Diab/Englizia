import 'dart:async';

import 'package:englizia/app/router/app_router.dart';
import 'package:englizia/app/router/app_routes.dart';
import 'package:englizia/app/router/lesson_paths.dart';
import 'package:englizia/app/router/route_policies.dart';
import 'package:englizia/core/router/app_redirect.dart';
import 'package:englizia/core/router/stream_refresh.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_preview.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// A lesson's preview link (N-8) by the app's own route policies.
void main() {
  String? resolve(SessionStatus status, {bool needsSetup = false}) =>
      AppRedirect(
        status: () => status,
        policyFor: policyFor,
        needsSetup: () => needsSetup,
        splashLocation: AppRoutes.splash,
        homeLocation: AppRoutes.home,
        signedOutLocation: AppRoutes.welcome,
        setupLocation: AppRoutes.onboardingAudience,
      ).resolve(
        location: AppRoutes.lessonPreviewOf('demo-gen-a1-u03-l02'),
        routePattern: AppRoutes.lessonPreview,
      );

  test('opens on any phone: the page says what it needs', () {
    for (final status in [
      SessionStatus.signedOut,
      SessionStatus.guest,
      SessionStatus.member,
    ]) {
      expect(resolve(status), isNull, reason: '$status');
    }
  });

  test('a panel account, with no track joined, isn’t sent to onboarding', () {
    expect(resolve(SessionStatus.member, needsSetup: true), isNull);
  });

  testWidgets('a panel account, with no track joined, opens the lesson over '
      'the link, and is back in onboarding once it closes', (tester) async {
    final previews = StreamController<LessonPreview?>.broadcast();
    addTearDown(previews.close);
    LessonPreview? previewing;
    final redirect = AppRedirect(
      status: () => SessionStatus.member,
      policyFor: policyFor,
      needsSetup: () => heldForSetup(true, previewing: previewing),
      splashLocation: AppRoutes.splash,
      homeLocation: AppRoutes.home,
      signedOutLocation: AppRoutes.welcome,
      setupLocation: AppRoutes.onboardingAudience,
    );
    GoRoute page(String path) =>
        GoRoute(path: path, builder: (_, _) => Text(path));
    final router = GoRouter(
      initialLocation: AppRoutes.lessonPreviewOf('demo-gen-a1-u03-l02'),
      redirect: redirect.call,
      refreshListenable: StreamRefresh(previews.stream),
      routes: [
        page(AppRoutes.home),
        page(AppRoutes.onboardingAudience),
        page(AppRoutes.lessonPreview),
        page(AppRoutes.lessonGrammar),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    previews.add(
      previewing = LessonPreview(
        lesson: const Lesson(id: 'l1', version: 0, exercises: []),
        kind: LessonKind.grammarVideo,
        savedAt: DateTime(2026, 12, 17),
      ),
    );
    unawaited(router.push(lessonPath(id: 'l1', kind: LessonKind.grammarVideo)));
    await tester.pumpAndSettle();
    expect(find.text(AppRoutes.lessonGrammar), findsOneWidget);

    router.go(AppRoutes.home);
    await tester.pumpAndSettle();
    previews.add(previewing = null);
    await tester.pumpAndSettle();
    expect(find.text(AppRoutes.onboardingAudience), findsOneWidget);
  });

  test('its id is one part of the path', () {
    expect(AppRoutes.lessonPreviewOf('gen-a2/u03'), '/open/gen-a2%2Fu03');
  });
}
