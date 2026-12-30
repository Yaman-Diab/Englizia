import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/notifications/notification_permission.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/core/settings/settings_cubit.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';
import 'package:englizia/features/me/data/models/profile_model.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/me/cubit/me_cubit.dart';
import 'package:englizia/features/me/presentation/owner_proof/cubit/owner_proof_cubit.dart';
import 'package:englizia/features/me/presentation/settings/cubit/preferences_cubit.dart';
import 'package:englizia/features/me/presentation/settings/pages/account_pages.dart';
import 'package:englizia/features/me/presentation/settings/pages/settings_page.dart';
import 'package:englizia/features/me/presentation/sign_in_methods/cubit/sign_in_methods_cubit.dart';
import 'package:englizia/features/settings/domain/entities/support_links.dart';
import 'package:englizia/features/settings/domain/entities/version_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_accounts.dart';
import '../../helpers/fake_lesson_repository.dart';
import '../../helpers/fake_profile_repository.dart';
import '../../helpers/fake_settings_repository.dart';
import '../../helpers/fake_track_repository.dart';
import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

const _wrong = ValidationFailure(
  fieldCodes: {
    'currentPassword': ['wrong'],
    'password': ['wrong'],
  },
);

void main() {
  setUpAll(initLocalizationForTests);

  final today = DateTime(2026, 11, 5, 10);
  late FakeProfileRepository profiles;
  late FakeLessonRepository lessons;
  late FakeNotificationPermission permission;
  late FakeSettingsRepository settings;
  final store = Uri.parse('https://play.google.com/store/apps/details?id=x');

  setUp(() {
    profiles = FakeProfileRepository(mockProfile(now: today));
    lessons = FakeLessonRepository();
    permission = FakeNotificationPermission(access: NotificationAccess.granted);
    // The versions the splash kept, with the store page.
    settings = FakeSettingsRepository()..kept = VersionPolicy(updateUrl: store);
  });

  PreferencesCubit cubit() {
    final subject = PreferencesCubit(profiles, settings, lessons, permission);
    addTearDown(subject.close);
    return subject;
  }

  group('the cubit', () {
    test(
      'the preferences, the panel\'s goals and the phone\'s permission',
      () async {
        final subject = cubit();
        await subject.start();

        expect(subject.state.load, LoadStatus.ready);
        expect(subject.state.preferences?.dailyGoalMinutes, 10);
        expect(subject.state.goals?.options, hasLength(4));
        expect(subject.state.notificationsOn, isTrue);
        expect(subject.state.phoneBlocks, isFalse);
      },
    );

    test('a change shows at once; one refused goes back', () async {
      final subject = cubit();
      await subject.start();

      expect(await subject.setGoal(20), isNull);
      expect(profiles.saved.last.dailyGoalMinutes, 20);

      profiles.writeFailure = const NetworkFailure();
      expect(await subject.setReminder(7, 30), isA<NetworkFailure>());
      expect(subject.state.preferences?.reminderHour, 20);
    });

    test(
      'notifications: all or none, and the phone has the last word',
      () async {
        permission = FakeNotificationPermission(
          answer: NotificationAccess.denied,
        );
        profiles.preferences = const Preferences(
          dailyGoalMinutes: 10,
          notifications: false,
        );
        final subject = cubit();
        await subject.start();
        expect(subject.state.phoneBlocks, isFalse, reason: 'never asked');

        await subject.setNotifications(on: true);
        expect(permission.prompts, 1);
        expect(subject.state.phoneBlocks, isTrue);
        expect(subject.state.notificationsOn, isFalse);
        expect(profiles.saved, isEmpty);

        permission.access = NotificationAccess.granted;
        await subject.recheck();
        await subject.setNotifications(on: true);
        expect(profiles.saved.single.notifications, isTrue);
        expect(subject.state.notificationsOn, isTrue);

        await subject.setNotifications(on: false);
        expect(profiles.saved.last.notifications, isFalse);
      },
    );

    test('the video\'s quality stays on this phone', () async {
      final subject = cubit();
      await subject.start();
      await subject.setVideoQuality(VideoQuality.low);
      expect(lessons.videoQuality, VideoQuality.low);
      expect(profiles.saved, isEmpty);
    });

    test('the password says what went wrong', () async {
      final subject = cubit();
      expect(await subject.changePassword('old', 'new password'), isNull);
      expect(profiles.passwords.single, ('old', 'new password'));

      profiles.passwordFailure = _wrong;
      expect(await subject.changePassword('x', 'new password'), _wrong);
      expect(subject.state.saving, isFalse);
    });

    test('the share link is the kept store page, with no request', () async {
      final subject = cubit();
      await subject.start();
      expect(subject.state.shareLink, store);

      settings = FakeSettingsRepository();
      final none = cubit();
      await none.start();
      expect(none.state.shareLink, isNull);
    });

    test('support\'s email, when the panel has one', () async {
      final none = cubit();
      await none.start();
      expect(none.state.supportEmail, isNull);

      settings.links = const Ok(SupportLinks(email: 'support@example.com'));
      final subject = cubit();
      await subject.start();
      expect(subject.state.supportEmail, 'support@example.com');
    });

    test('vibration can be turned off for the whole app', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsCubit(
        SettingsStorageService(await SharedPreferences.getInstance()),
      );
      addTearDown(settings.close);
      expect(AppHaptics.enabled, isTrue);

      await settings.setVibration(on: false);
      expect(AppHaptics.enabled, isFalse);
      expect(settings.state.vibration, isFalse);
      await settings.setVibration(on: true);
    });

    test('the cloud\'s yes is taken back where it was given', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = SettingsStorageService(
        await SharedPreferences.getInstance(),
      );
      expect(SettingsCubit(storage).state.cloudSpeech, isNull);

      await storage.setCloudSpeechConsent(on: true);
      final settings = SettingsCubit(storage);
      addTearDown(settings.close);
      expect(settings.state.cloudSpeech, isTrue);

      await settings.setCloudSpeech(on: false);
      expect(storage.cloudSpeechConsent, isFalse);
    });
  });

  group('the page', () {
    late List<String> did;

    Future<PreferencesCubit> pump(
      WidgetTester tester, {
      bool guest = false,
      bool trial = false,
      bool downloads = true,
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      did = [];
      SharedPreferences.setMockInitialValues({});
      final storage = SettingsStorageService(
        await SharedPreferences.getInstance(),
      );
      final me = MeCubit(
        profiles,
        FakeTrackRepository(levels: [Ok(mockEmarLevels())]),
        isGuest: () => guest,
        isTrial: () => trial,
        now: () => today,
      );
      final preferences = cubit();
      final device = SettingsCubit(storage);
      final accounts = FakeAccountRepository();
      final ways = SignInMethodsCubit(profiles, accounts, settings);
      final proofs = OwnerProofCubit(accounts, settings);
      addTearDown(me.close);
      addTearDown(device.close);
      addTearDown(ways.close);
      addTearDown(proofs.close);
      await tester.pumpLocalized(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: me),
            BlocProvider.value(value: preferences),
            BlocProvider.value(value: device),
            BlocProvider.value(value: ways),
            BlocProvider.value(value: proofs),
          ],
          child: SettingsPage(
            actions: SettingsActions(
              onBack: () => did.add('back'),
              onWhatsApp: (_) => did.add('whatsapp'),
              onEmail: (address) => did.add('email $address'),
              onPrivacy: () => did.add('privacy'),
              onTerms: () => did.add('terms'),
              onShare: (link, origin) {
                did.add('share $link');
                expect(origin.isEmpty, isFalse);
              },
              onSignOut: () async => did.add('out'),
              onCreateAccount: () => did.add('account'),
              onVerifyEmail: () async => did.add('verify'),
              onPassword: () async {
                did.add('password');
                return true;
              },
              onSignInMethods: () async => did.add('ways'),
              onTelegram: () async => false,
              onDelete: () => did.add('delete'),
              onLicenses: () => did.add('licenses'),
              onDownloads: downloads ? () => did.add('downloads') : null,
              version: '1.0.0',
            ),
          ),
        ),
        locale: locale,
        size: size,
        themeMode: themeMode,
      );
      await me.start();
      await preferences.start();
      await ways.start();
      await settle(tester);
      return preferences;
    }

    testWidgets('one switch for notifications, no reading size', (
      tester,
    ) async {
      // Tall enough for every row.
      await pump(tester, size: const Size(375, 2200));

      expect(find.text('settings_notifications_allow'.tr()), findsOneWidget);
      expect(find.byType(Switch), findsNWidgets(3));
      expect(find.text('settings_version'.tr(args: ['1.0.0'])), findsOneWidget);
      expect(find.text('settings_terms'.tr()), findsOneWidget);
    });

    testWidgets('the licences the stores ask for, from the support group', (
      tester,
    ) async {
      await pump(tester);
      final licenses = find.text('settings_licenses'.tr());
      await tester.scrollUntilVisible(licenses, 300);
      await tester.ensureVisible(licenses);
      await settle(tester);
      await tester.tap(licenses);
      expect(did, ['licenses']);
    });

    testWidgets('a trial account is offered no account, and shows no email', (
      tester,
    ) async {
      await pump(tester, trial: true);

      expect(find.text('settings_name'.tr()), findsOneWidget);
      expect(find.text('me_create_account'.tr()), findsNothing);
      expect(find.text('settings_email'.tr()), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a guest deletes its account from here too', (tester) async {
      await pump(tester, guest: true);

      final delete = find.text('settings_delete'.tr());
      await tester.scrollUntilVisible(delete, 300);
      await tester.ensureVisible(delete);
      await settle(tester);
      await tester.tap(delete);
      expect(did, ['delete']);
    });

    testWidgets('the goal from its sheet, saved at once', (tester) async {
      final subject = await pump(tester);

      await tester.tap(find.text('settings_goal'.tr()));
      await settle(tester);
      await tester.tap(find.text('onboarding_goal_per_day'.plural(15)));
      await settle(tester);

      expect(subject.state.preferences?.dailyGoalMinutes, 15);
      expect(find.text('settings_goal_value'.tr(args: ['15'])), findsOneWidget);
    });

    testWidgets('the phone refused: the band opens its settings', (
      tester,
    ) async {
      permission = FakeNotificationPermission();
      await pump(tester);

      expect(find.text('settings_notifications_off'.tr()), findsOneWidget);
      await tester.tap(find.text('settings_open_phone'.tr()));
      expect(permission.settingsOpened, 1);
    });

    testWidgets('«شارك التطبيق» sends the store page, from its row', (
      tester,
    ) async {
      await pump(tester);
      final share = find.text('settings_share'.tr());
      await tester.scrollUntilVisible(share, 300);
      await tester.ensureVisible(share);
      await settle(tester);
      await tester.tap(share);
      expect(did, ['share $store']);
    });

    testWidgets('no store page, no row', (tester) async {
      settings = FakeSettingsRepository();
      await pump(tester);
      await tester.scrollUntilVisible(
        find.text('settings_version'.tr(args: ['1.0.0'])),
        300,
      );
      expect(find.text('settings_share'.tr()), findsNothing);
    });

    testWidgets('«راسلنا عبر البريد» writes to the panel\'s address', (
      tester,
    ) async {
      settings.links = const Ok(SupportLinks(email: 'support@example.com'));
      await pump(tester);
      final email = find.text('settings_support_email'.tr());
      await tester.scrollUntilVisible(email, 300);
      await tester.ensureVisible(email);
      await settle(tester);
      await tester.tap(email);
      expect(did, ['email support@example.com']);
    });

    testWidgets('the account’s number is there to give support, copied by a '
        'press', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      await pump(tester);
      final row = find.text('settings_account_number'.tr());
      await tester.scrollUntilVisible(row, 300);
      await tester.ensureVisible(row);
      await settle(tester);
      await tester.tap(row);
      await tester.pump();

      expect(copied, mockProfile().accountNumber);
      expect(copied, isNotNull);
    });

    testWidgets('no address in the panel, no row', (tester) async {
      await pump(tester);
      await tester.scrollUntilVisible(
        find.text('settings_version'.tr(args: ['1.0.0'])),
        300,
      );
      expect(find.text('settings_support_email'.tr()), findsNothing);
    });

    testWidgets('the downloaded lessons, only when the panel offers them', (
      tester,
    ) async {
      await pump(tester);
      final row = find.text('downloads_settings_row'.tr());
      await tester.scrollUntilVisible(row, 300);
      await tester.ensureVisible(row);
      await settle(tester);
      await tester.tap(row);
      expect(did, ['downloads']);

      await pump(tester, downloads: false);
      await tester.scrollUntilVisible(
        find.text('settings_version'.tr(args: ['1.0.0'])),
        300,
      );
      expect(find.text('downloads_settings_row'.tr()), findsNothing);
    });

    testWidgets('«وسائل الدخول» opens its page, and the ways are read again '
        'after it', (tester) async {
      await pump(tester);
      final reads = profiles.waysReads;

      await tester.tap(find.text('settings_sign_in'.tr()));
      await settle(tester);
      expect(did, ['ways']);
      expect(profiles.waysReads, reads + 1);
    });

    testWidgets('an account with Google alone adds a password, not changes '
        'one', (tester) async {
      profiles.ways = const AccountWays(
        methods: {SignInMethod.google},
        email: 'user@example.com',
      );
      await pump(tester);

      expect(find.text('settings_change'.tr()), findsNothing);
      expect(find.text('ways_add_password'.tr()), findsOneWidget);
    });

    testWidgets('an account made with Telegram has no email and is no guest: '
        'no «إنشاء حساب», no password to add', (tester) async {
      profiles
        ..profile = ProfileModel({
          ...mockProfileJson(now: today),
          'email': null,
        }).toEntity()
        ..ways = const AccountWays(methods: {SignInMethod.telegram});
      await pump(tester);

      expect(find.text('me_create_account'.tr()), findsNothing);
      expect(find.text('settings_email'.tr()), findsNothing);
      expect(find.text('ways_add_password'.tr()), findsNothing);
      expect(find.text('settings_sign_in'.tr()), findsOneWidget);
    });

    testWidgets('a saved password is said', (tester) async {
      await pump(tester);

      await tester.tap(find.text('settings_password'.tr()));
      await settle(tester);
      expect(did, ['password']);
      expect(find.text('settings_password_saved'.tr()), findsOneWidget);
    });

    testLayouts('it fits', (tester, layout) async {
      for (final guest in [false, true]) {
        await pump(
          tester,
          guest: guest,
          locale: layout.locale,
          size: layout.size,
          themeMode: layout.themeMode,
        );
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -2000),
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('the account\'s pages', () {
    Future<PreferencesCubit> host(WidgetTester tester, Widget page) async {
      final subject = cubit();
      await tester.pumpLocalized(
        BlocProvider.value(value: subject, child: page),
      );
      return subject;
    }

    testWidgets('«حفظ» waits for both passwords; a wrong one is said', (
      tester,
    ) async {
      var saved = 0;
      await host(tester, PasswordPage(onBack: () {}, onSaved: () => saved++));
      final fields = find.byType(TextField);
      final save = find.widgetWithText(FilledButton, 'common_save'.tr());

      await tester.enterText(fields.last, 'short');
      await tester.pump();
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      profiles.passwordFailure = _wrong;
      await tester.enterText(fields.first, 'old');
      await tester.enterText(fields.last, 'long enough');
      await tester.pump();
      await tester.tap(save);
      await settle(tester);
      expect(find.text('settings_password_wrong'.tr()), findsOneWidget);

      profiles.passwordFailure = null;
      await tester.tap(save);
      await settle(tester);
      expect(saved, 1);
    });

    testWidgets('the server\'s own code for a wrong current password is said '
        'under the field too', (tester) async {
      await host(tester, PasswordPage(onBack: () {}, onSaved: () {}));
      final fields = find.byType(TextField);

      profiles.passwordFailure = const ValidationFailure(
        code: ApiErrorCodes.currentPasswordInvalid,
      );
      await tester.enterText(fields.first, 'old');
      await tester.enterText(fields.last, 'long enough');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'common_save'.tr()));
      await settle(tester);

      expect(find.text('settings_password_wrong'.tr()), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}
