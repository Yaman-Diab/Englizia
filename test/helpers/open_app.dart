import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:flutter_test/flutter_test.dart';

extension OpenApp on WidgetTester {
  /// Restores the session; the splash plays its intro and lets the app on.
  Future<void> openApp() async {
    await sl<AppSessionController>().bootstrap();
    await pump();
    await pump(SplashIntro.settled);
    // The way on from the splash, and its page transition.
    await pump();
    await pump(const Duration(seconds: 1));
  }
}
