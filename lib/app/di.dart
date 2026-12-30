import 'package:englizia/app/shell/practice_due.dart';
import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/features/account/account_injection.dart';
import 'package:englizia/features/celebrations/celebrations_injection.dart';
import 'package:englizia/features/downloads/downloads_injection.dart';
import 'package:englizia/features/home/home_injection.dart';
import 'package:englizia/features/launch/launch_injection.dart';
import 'package:englizia/features/lessons/lessons_injection.dart';
import 'package:englizia/features/me/me_injection.dart';
import 'package:englizia/features/notifications/notifications_injection.dart';
import 'package:englizia/features/onboarding/onboarding_injection.dart';
import 'package:englizia/features/placement/placement_injection.dart';
import 'package:englizia/features/practice/practice_injection.dart';
import 'package:englizia/features/settings/settings_injection.dart';
import 'package:englizia/features/talk/talk_injection.dart';
import 'package:englizia/features/tracks/tracks_injection.dart';

/// DI composition root. `main()` and `test/di/di_test.dart` call this same
/// function, so a missing registration fails a test, not a device.
Future<void> configureDependencies() async {
  await setupCoreDependencies(sl);
  // Each feature adds one line here.
  registerTracksDependencies(sl);
  registerPlacementDependencies(sl);
  registerLessonDependencies(sl);
  registerSettingsDependencies(sl);
  registerAccountDependencies(sl);
  registerOnboardingDependencies(sl);
  registerPracticeDependencies(sl);
  registerTalkDependencies(sl);
  registerMeDependencies(sl);
  registerCelebrationsDependencies(sl);
  registerHomeDependencies(sl);
  registerLaunchDependencies(sl);
  registerNotificationsDependencies(sl);
  registerDownloadsDependencies(sl);
  final due = PracticeDue();
  sl.registerSingleton(due);
  // One account's count.
  sl<AppSessionController>().onClearing(() async => due.value = 0);
}
