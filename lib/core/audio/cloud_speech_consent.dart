import 'package:englizia/core/audio/speech_target.dart';

/// The learner's own yes before the cloud hears any try (privacy policy 3.4,
/// D-188): asked once an account, on the sheet of
/// `showCloudSpeechConsentSheet`, and changed in the settings.
abstract interface class CloudSpeechConsent {
  /// True when the cloud would hear [target] and the learner hasn't answered.
  Future<bool> needed(SpeechTarget? target);

  Future<void> answer({required bool yes});
}

/// Never asks: the mock, and tests that have no cloud.
final class NoCloudSpeechConsent implements CloudSpeechConsent {
  const NoCloudSpeechConsent();

  @override
  Future<bool> needed(SpeechTarget? target) async => false;

  @override
  Future<void> answer({required bool yes}) async {}
}
