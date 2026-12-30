import 'dart:io';

import 'package:englizia/app/router/app_routes.dart';
import 'package:englizia/app/router/route_policies.dart';
import 'package:englizia/core/router/route_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every step of onboarding says who may open it', () {
    // Unlisted, a step needs a session and sends a new learner back to the
    // welcome. The placement test alone is taken with one.
    const withSession = {
      AppRoutes.onboardingPlacement,
      AppRoutes.placementQuestions,
      AppRoutes.placementResult,
    };
    final steps = RegExp(r"'(/onboarding/[^']+)'")
        .allMatches(File('lib/app/router/app_routes.dart').readAsStringSync())
        .map((match) => match.group(1)!)
        .toSet();

    expect(steps, contains(AppRoutes.onboardingTrack));
    expect(
      steps.difference(withSession).difference(routePolicies.keys.toSet()),
      isEmpty,
    );
  });

  test('choosing a track is open while setting up', () {
    expect(routePolicies[AppRoutes.onboardingTrack], RoutePolicy.setup);
  });
}
