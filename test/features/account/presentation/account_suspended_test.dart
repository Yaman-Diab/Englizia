import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/account_suspension.dart';
import 'package:englizia/features/account/presentation/suspended/cubit/suspended_cubit.dart';
import 'package:englizia/features/account/presentation/suspended/pages/account_suspended_page.dart';
import 'package:englizia/features/settings/domain/entities/support_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_settings_repository.dart';
import '../../../helpers/pump_app.dart';

void main() {
  setUpAll(initLocalizationForTests);

  const both = SupportLinks(
    whatsapp: '+963 900 000 000',
    email: 'support@example.com',
  );

  late FakeSettingsRepository settings;
  late List<SuspensionCheck> answers;
  late int asks;

  setUp(() {
    settings = FakeSettingsRepository()..links = const Ok(both);
    answers = [SuspensionCheck.suspended];
    asks = 0;
  });

  Future<SuspensionCheck> ask() async =>
      answers[(asks++).clamp(0, answers.length - 1)];

  SuspendedCubit cubit({bool guest = true}) {
    final subject = SuspendedCubit(settings, askAgain: guest ? ask : null);
    addTearDown(subject.close);
    return subject;
  }

  group('the cubit', () {
    test('support\'s contacts, as the panel has them', () async {
      final subject = cubit();
      expect(subject.state.canAsk, isTrue);
      await subject.start();
      expect(subject.state.whatsapp, '+963 900 000 000');
      expect(subject.state.email, 'support@example.com');
    });

    test('none read: the screen still says the account is suspended', () async {
      settings.links = const Err(NetworkFailure());
      final subject = cubit();
      await subject.start();
      expect(subject.state.whatsapp, isNull);
      expect(subject.state.email, isNull);
    });

    test('a guest asks again, each answer told apart', () async {
      answers = [SuspensionCheck.suspended, SuspensionCheck.lifted];
      final subject = cubit();

      await subject.askAgain();
      expect(subject.state.answer, SuspensionCheck.suspended);
      expect(subject.state.asked, 1);
      expect(subject.state.asking, isFalse);

      await subject.askAgain();
      expect(subject.state.answer, SuspensionCheck.lifted);
      expect(subject.state.asked, 2);
    });

    test('one question at a time', () async {
      final gate = Completer<void>();
      final subject = SuspendedCubit(
        settings,
        askAgain: () async {
          asks++;
          await gate.future;
          return SuspensionCheck.suspended;
        },
      );
      addTearDown(subject.close);

      final first = subject.askAgain();
      await subject.askAgain();
      expect(subject.state.asking, isTrue);
      gate.complete();
      await first;
      expect(asks, 1);
    });

    test('a member, signed out, has nothing to ask with', () async {
      final subject = cubit(guest: false);
      expect(subject.state.canAsk, isFalse);
      await subject.askAgain();
      expect(asks, 0);
      expect(subject.state.asked, 0);
    });
  });

  group('the page', () {
    late List<String> did;

    Future<SuspendedCubit> pump(
      WidgetTester tester, {
      bool guest = true,
      LayoutCase? layout,
    }) async {
      did = [];
      final subject = cubit(guest: guest);
      await tester.pumpLocalized(
        BlocProvider.value(
          value: subject,
          child: AccountSuspendedPage(
            onWhatsApp: (number) => did.add('whatsapp $number'),
            onEmail: (address) => did.add('email $address'),
            onLifted: () => did.add('lifted'),
            onBack: () => did.add('back'),
          ),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        size: layout?.size ?? defaultViewport,
        themeMode: layout?.themeMode ?? ThemeMode.light,
      );
      await subject.start();
      // The state arrives after one pump, and shows with the next.
      await tester.pump();
      await tester.pump();
      return subject;
    }

    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(AppMotion.slow * 2);
    }

    testLayouts('a guest\'s lays out without overflow', (tester, layout) async {
      await pump(tester, layout: layout);
      expect(tester.takeException(), isNull);
      expect(find.text('suspended_title'.tr()), findsOneWidget);
    });

    testLayouts('a member\'s lays out without overflow', (
      tester,
      layout,
    ) async {
      await pump(tester, guest: false, layout: layout);
      expect(tester.takeException(), isNull);
    });

    testWidgets('says so, with both ways to reach support', (tester) async {
      await pump(tester);

      expect(find.text('suspended_body_support'.tr()), findsOneWidget);
      await tester.tap(find.text('settings_whatsapp'.tr()));
      await tester.tap(find.text('settings_support_email'.tr()));
      expect(did, ['whatsapp +963 900 000 000', 'email support@example.com']);
    });

    testWidgets('no contact in the panel: no button, and no promise of one', (
      tester,
    ) async {
      settings.links = const Ok(SupportLinks.none);
      await pump(tester);

      expect(find.text('suspended_body'.tr()), findsOneWidget);
      expect(find.text('settings_whatsapp'.tr()), findsNothing);
      expect(find.text('settings_support_email'.tr()), findsNothing);
      expect(find.byType(AppButton), findsOneWidget);
    });

    testWidgets('the email alone is the main button', (tester) async {
      settings.links = const Ok(SupportLinks(email: 'support@example.com'));
      await pump(tester);

      final email = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'settings_support_email'.tr()),
      );
      expect(email.variant, AppButtonVariant.primary);
    });

    testWidgets('a guest asks again: still suspended is said', (tester) async {
      await pump(tester);

      await tester.tap(find.text('suspended_ask_again'.tr()));
      await settle(tester);

      expect(asks, 1);
      expect(find.text('suspended_still'.tr()), findsOneWidget);
      expect(did, isEmpty);
    });

    testWidgets('no connection is not called a suspension', (tester) async {
      answers = [SuspensionCheck.unreachable];
      await pump(tester);

      await tester.tap(find.text('suspended_ask_again'.tr()));
      await settle(tester);

      expect(find.text('error_network'.tr()), findsOneWidget);
      expect(find.text('suspended_still'.tr()), findsNothing);
    });

    testWidgets('restored: the app opens again', (tester) async {
      answers = [SuspensionCheck.lifted];
      await pump(tester);

      await tester.tap(find.text('suspended_ask_again'.tr()));
      await settle(tester);

      expect(did, ['lifted']);
    });

    testWidgets('a guest has no way back; a member goes back to sign-in', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('common_back'.tr()), findsNothing);

      await pump(tester, guest: false);
      expect(find.text('suspended_ask_again'.tr()), findsNothing);
      await tester.tap(find.text('common_back'.tr()));
      expect(did, ['back']);
    });
  });
}
