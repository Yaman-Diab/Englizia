import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/localized_text.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/settings/domain/entities/effective_settings.dart';
import 'package:englizia/features/settings/domain/entities/reminder_rules.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:englizia/features/settings/domain/entities/support_links.dart';
import 'package:englizia/features/settings/domain/entities/version_policy.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';

/// The contract's example (`assets/settings/effective.json`) as entities.
const testSettings = EffectiveSettings(
  reminder: ReminderSettings(
    presets: [
      ReminderPreset(slot: ReminderSlot.morning, time: ReminderTime(8, 0)),
      ReminderPreset(slot: ReminderSlot.noon, time: ReminderTime(13, 0)),
      ReminderPreset(slot: ReminderSlot.evening, time: ReminderTime(20, 0)),
    ],
    defaultSlot: ReminderSlot.evening,
    title: LocalizedText(
      ar: 'حان وقت درسك اليومي',
      en: 'Time for your daily lesson',
    ),
    body: LocalizedText(
      ar: '{minutes} دقائق فقط وتحافظ على أيامك المتتالية',
      en: 'Just {minutes} minutes keeps your streak going',
    ),
  ),
  dailyGoal: DailyGoalSettings(
    options: [
      DailyGoalOption(
        minutes: 5,
        label: LocalizedText(ar: 'مريح', en: 'Easy'),
      ),
      DailyGoalOption(
        minutes: 10,
        label: LocalizedText(ar: 'قياسي', en: 'Standard'),
      ),
      DailyGoalOption(
        minutes: 15,
        label: LocalizedText(ar: 'جاد', en: 'Serious'),
      ),
      DailyGoalOption(
        minutes: 20,
        label: LocalizedText(ar: 'مكثّف', en: 'Intensive'),
      ),
    ],
    defaultMinutes: 10,
    lessonMinutes: 10,
  ),
  medals: MedalSettings(
    streakDays: [3, 7, 14, 30, 60, 100, 200, 365],
    lessons: [1, 5, 10, 25, 50, 100, 200],
    words: [10, 25, 50, 100, 250, 500, 1000],
    points: [50, 100, 250, 500, 1000, 2500, 5000, 10000],
  ),
  challenge: ChallengeSettings(
    options: [
      ChallengeOption(
        days: 7,
        label: LocalizedText(ar: 'جيد', en: 'Good'),
      ),
      ChallengeOption(
        days: 14,
        label: LocalizedText(ar: 'رائع', en: 'Great'),
      ),
      ChallengeOption(
        days: 30,
        label: LocalizedText(ar: 'مذهل', en: 'Amazing'),
      ),
      ChallengeOption(
        days: 40,
        label: LocalizedText(ar: 'مثالي', en: 'Perfect'),
      ),
    ],
    defaultDays: 7,
    question: LocalizedText(
      ar: 'من يحدد هدفًا يستمر أكثر. كم يومًا تتحدى نفسك؟',
      en:
          'People who set a goal stick with it longer. How many days will '
          'you challenge yourself?',
    ),
  ),
);

/// Serves queued results in order, repeating the last one.
class FakeSettingsRepository implements SettingsRepository {
  FakeSettingsRepository([
    this.results = const [Ok<EffectiveSettings>(testSettings)],
    this.versions = const Ok(VersionPolicy.none),
  ]);

  final List<Result<EffectiveSettings>> results;
  Result<VersionPolicy> versions;

  /// What the phone kept from an earlier open.
  VersionPolicy? kept;

  /// Runs as the versions are asked for, as the server's answer would.
  void Function()? whenAsked;
  var calls = 0;

  @override
  Future<Result<VersionPolicy>> getVersionPolicy({
    bool keptOnly = false,
  }) async {
    if (!keptOnly) whenAsked?.call();
    return switch (keptOnly ? null : versions) {
      final Ok<VersionPolicy> fetched => fetched,
      final failed => switch (kept) {
        final kept? => Ok(kept),
        null => failed ?? const Err(UnknownFailure()),
      },
    };
  }

  @override
  Future<Result<EffectiveSettings>> getSettings() async =>
      results[(calls++).clamp(0, results.length - 1)];

  Result<SupportLinks> links = const Ok(SupportLinks.none);

  @override
  Future<Result<SupportLinks>> getSupportLinks() async => links;

  Result<ReminderRules> reminders = const Ok(ReminderRules());

  Result<Duration> downloadPeriod = const Ok(Duration(days: 30));

  @override
  Future<Result<Duration>> getDownloadPeriod() async => downloadPeriod;

  Result<int> deletionDays = const Ok(7);

  @override
  Future<Result<int>> getDeletionDays() async => deletionDays;

  @override
  Future<Result<ReminderRules>> getReminderRules() async => reminders;

  /// What the ways answer, in turn, and whether each read was fresh.
  List<Result<SignInWays>> ways = const [Ok(SignInWays.fallback)];
  final waysReads = <bool>[];

  @override
  Future<Result<SignInWays>> getSignInWays({bool fresh = false}) async {
    waysReads.add(fresh);
    return ways[(waysReads.length - 1).clamp(0, ways.length - 1)];
  }
}
