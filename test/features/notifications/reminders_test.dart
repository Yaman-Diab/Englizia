import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/app_locales.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/notifications/local_notifications.dart';
import 'package:englizia/core/notifications/push_message.dart';
import 'package:englizia/core/progress/learner_day.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/notifications/data/services/reminder_scheduler.dart';
import 'package:englizia/features/notifications/domain/services/reminder_plan.dart';
import 'package:englizia/features/settings/data/models/reminder_rules_model.dart';
import 'package:englizia/features/settings/domain/entities/reminder_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_profile_repository.dart';
import '../../helpers/fake_settings_repository.dart';
import '../../helpers/fakes.dart';

/// The phone's schedule, as the plugin would keep it.
class _Phone implements LocalNotifications {
  final waiting = <PushKind, List<PlannedReminder>>{};
  var replaced = 0;

  @override
  Future<void> replace(
    Set<PushKind> kinds,
    List<PlannedReminder> reminders,
  ) async {
    replaced++;
    for (final kind in kinds) {
      waiting[kind] = [
        for (final reminder in reminders)
          if (reminder.kind == kind) reminder,
      ];
    }
  }

  @override
  Future<void> start() async {}

  @override
  Future<void> nameChannels(Map<PushKind, String> names) async {}

  @override
  Stream<PushMessage> get opened => const Stream.empty();

  @override
  Future<PushMessage?> launchedBy() async => null;
}

ServerDay _day(String date, {bool met = false, int goal = 10, int xp = 0}) =>
    ServerDay(
      localDate: date,
      learningSeconds: met ? goal * 60 : 0,
      goalMinutes: goal,
      goalMet: met,
      xp: xp,
    );

void main() {
  // The panel's words and hours as the dev server sent them.
  final rules = ReminderRulesModel.fromJson(
    asJsonMap(apiFixture('app_system_config_ai')['data']),
  );
  final now = DateTime(2026, 12, 20, 15);

  group('the panel\'s rules', () {
    test('are read from system/config', () {
      expect(rules.goal?.titleAr, 'حان وقت درسك اليومي');
      expect(rules.streakHoursBefore, 3);
      expect(rules.quiet, const QuietHours(from: 22 * 60, to: 8 * 60));
    });

    test('one turned off, or a config with none, gives no reminder', () {
      final off = ReminderRulesModel.fromJson({
        'notifications': {
          'goalReminder': {'enabled': false, 'titleAr': 'a', 'bodyAr': 'b'},
        },
      });
      expect(off, const ReminderRules());
      expect(ReminderRulesModel.fromJson(const {}), const ReminderRules());
    });

    test('quiet hours may cross midnight', () {
      const night = QuietHours(from: 22 * 60, to: 8 * 60);
      expect([21 * 60, 22 * 60, 0, 8 * 60].map(night.holds), [
        false,
        true,
        true,
        false,
      ]);
    });
  });

  group('the goal\'s reminder', () {
    List<PlannedReminder> plan({
      int? hour = 20,
      ServerDay? today,
      bool english = false,
      ReminderRules? of,
      DateTime? at,
    }) => ReminderPlan.goal(
      rules: of ?? rules,
      hour: hour,
      minute: 30,
      goalMinutes: 10,
      today: today,
      english: english,
      now: at ?? now,
    );

    test('comes every day at the learner\'s time, in their language', () {
      final days = plan(today: _day('2026-12-20'));
      expect(days, hasLength(ReminderPlan.days));
      expect(days.first.at, DateTime(2026, 12, 20, 20, 30));
      expect(days.last.at, DateTime(2027, 1, 18, 20, 30));
      expect(days.first.body, '10 دقائق فقط وتحافظ على أيامك المتتالية');
      expect(
        plan(english: true).first.body,
        'Just 10 minutes keeps your streak going',
      );
    });

    test('leaves today out once its goal is reached, or its time passed', () {
      final tomorrow = DateTime(2026, 12, 21, 20, 30);
      expect(plan(today: _day('2026-12-20', met: true)).first.at, tomorrow);
      expect(plan(at: DateTime(2026, 12, 20, 21)).first.at, tomorrow);
      // Yesterday's goal says nothing of today.
      expect(
        plan(today: _day('2026-12-19', met: true)).first.at,
        DateTime(2026, 12, 20, 20, 30),
      );
    });

    test('rings inside quiet hours: the learner chose the time', () {
      expect(plan(hour: 23).first.at, DateTime(2026, 12, 20, 23, 30));
    });

    test('isn\'t planned with no time chosen, or the panel\'s off', () {
      expect(plan(hour: null), isEmpty);
      expect(plan(of: const ReminderRules()), isEmpty);
    });
  });

  group('the streak at risk', () {
    List<PlannedReminder> plan(
      ServerDay today, {
      int current = 5,
      ReminderRules? of,
      DateTime? at,
    }) => ReminderPlan.streak(
      rules: of ?? rules,
      today: today,
      current: current,
      english: false,
      now: at ?? now,
    );

    ReminderRules with_({required int hoursBefore}) => ReminderRules(
      streak: rules.streak,
      streakHoursBefore: hoursBefore,
      quiet: rules.quiet,
    );

    test('comes three hours before midnight, with its hours and days', () {
      final risk = plan(_day('2026-12-20')).single;
      expect(risk.at, DateTime(2026, 12, 20, 21));
      expect(
        risk.body,
        'بقيت 3 ساعات على نهاية اليوم. درس واحد يحافظ على 5 يومًا.',
      );
    });

    test('is tomorrow\'s once today\'s goal is reached', () {
      expect(
        plan(_day('2026-12-20', met: true)).single.at,
        DateTime(2026, 12, 21, 21),
      );
    });

    test('isn\'t planned with no streak, past its time, or in quiet hours', () {
      expect(plan(_day('2026-12-20'), current: 0), isEmpty);
      expect(plan(_day('2026-12-20'), at: DateTime(2026, 12, 20, 22)), isEmpty);
      // A day behind without its goal: the streak may be gone already.
      expect(plan(_day('2026-12-19')), isEmpty);
      // 23:00, inside 22:00 to 08:00.
      expect(plan(_day('2026-12-20'), of: with_(hoursBefore: 1)), isEmpty);
    });
  });

  group('ReminderScheduler', () {
    late _Phone phone;
    late FakeProfileRepository profiles;
    late FakeSettingsRepository settings;
    late AppSessionController session;
    late LearnerDay day;
    late CurrentLanguage language;
    late FakeTokenStorage tokens;
    late DateTime clock;
    late ReminderScheduler scheduler;

    const chosen = Preferences(
      dailyGoalMinutes: 10,
      notifications: true,
      reminderHour: 20,
    );

    Future<void> signedIn({AccountKind kind = AccountKind.member}) async {
      tokens.tokens = AuthTokens(
        accessToken: 'a',
        refreshToken: 'r',
        kind: kind,
        userId: 'u1',
      );
      await session.bootstrap();
      scheduler.start();
      await scheduler.sync();
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final storage = SettingsStorageService(
        await SharedPreferences.getInstance(),
      );
      await storage.markLaunched();
      phone = _Phone();
      profiles = FakeProfileRepository(mockProfile())..preferences = chosen;
      settings = FakeSettingsRepository()..reminders = Ok(rules);
      tokens = FakeTokenStorage();
      session = AppSessionController(tokens: tokens, settings: storage);
      day = LearnerDay();
      language = CurrentLanguage();
      clock = now;
      scheduler = ReminderScheduler(
        phone,
        profiles,
        settings,
        session,
        day,
        language,
        now: () => clock,
      );
      addTearDown(scheduler.dispose);
    });

    PlannedReminder? next(PushKind kind) => phone.waiting[kind]?.firstOrNull;

    test('plans both, and again as the day moves', () async {
      day.read(_day('2026-12-20'), streak: {'current': 4});
      await signedIn();
      expect(next(PushKind.dailyGoal)?.at, DateTime(2026, 12, 20, 20));
      expect(next(PushKind.streak)?.at, DateTime(2026, 12, 20, 21));

      day.read(_day('2026-12-20', met: true, xp: 9), streak: {'current': 5});
      await scheduler.sync();

      expect(next(PushKind.dailyGoal)?.at, DateTime(2026, 12, 21, 20));
      expect(next(PushKind.streak)?.at, DateTime(2026, 12, 21, 21));
      expect(next(PushKind.streak)?.body, contains('5'));
    });

    test('touches the phone only when the plan changes', () async {
      day.read(_day('2026-12-20'), streak: {'current': 4});
      await signedIn();
      final before = phone.replaced;

      await scheduler.sync();
      expect(phone.replaced, before);

      language.code = 'en';
      await scheduler.sync();
      expect(next(PushKind.dailyGoal)?.title, 'Time for your daily lesson');
    });

    test('the streak\'s stands until the server says the day', () async {
      await signedIn();
      expect(next(PushKind.dailyGoal), isNotNull);
      expect(phone.waiting.containsKey(PushKind.streak), isFalse);
    });

    test('follows the settings as they are saved', () async {
      day.read(_day('2026-12-20'), streak: {'current': 4});
      await signedIn();

      scheduler.preferencesSaved(
        chosen.copyWith(dailyGoalMinutes: 20, reminderHour: 17),
      );
      await scheduler.sync();
      expect(next(PushKind.dailyGoal)?.at, DateTime(2026, 12, 20, 17));
      expect(next(PushKind.dailyGoal)?.body, startsWith('20 '));

      scheduler.preferencesSaved(chosen.copyWith(notifications: false));
      await scheduler.sync();
      expect(phone.waiting.values.expand((all) => all), isEmpty);
    });

    test('an account that leaves takes its reminders with it', () async {
      day.read(_day('2026-12-20'), streak: {'current': 4});
      await signedIn();

      await session.signOut();
      await scheduler.sync();

      expect(phone.waiting.values.expand((all) => all), isEmpty);
    });

    test('a trial account has none', () async {
      day.read(_day('2026-12-20'), streak: {'current': 4});
      await signedIn(kind: AccountKind.trial);
      expect(phone.waiting.values.expand((all) => all), isEmpty);
    });

    test('with the rules unread, what is scheduled stands', () async {
      day.read(_day('2026-12-20'), streak: {'current': 4});
      await signedIn();
      final before = phone.replaced;
      settings.reminders = const Err(NetworkFailure());

      clock = DateTime(2026, 12, 21, 9);
      await scheduler.sync();

      expect(phone.replaced, before);
    });
  });
}
