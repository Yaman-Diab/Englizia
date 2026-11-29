import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/onboarding/presentation/finish_setup/cubit/finish_setup_cubit.dart';
import 'package:englizia/features/onboarding/presentation/finish_setup/pages/finish_setup_page.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/fake_accounts.dart';
import '../../../../helpers/pump_app.dart';

const _path = OnboardingPath(
  audience: TrackAudience.self,
  trackId: 'trk_general',
  dailyGoalMinutes: 10,
);

/// The end of onboarding for an account already signed in (ADR 23).
void main() {
  setUpAll(initLocalizationForTests);

  late FakeAccountRepository accounts;

  setUp(() => accounts = FakeAccountRepository());

  FinishSetupCubit cubit() {
    final subject = FinishSetupCubit(accounts);
    addTearDown(subject.close);
    return subject;
  }

  group('FinishSetupCubit', () {
    test('gives the account its answers, and is ready', () async {
      final subject = cubit();
      expect(subject.state.load, LoadStatus.loading);

      await subject.send(_path);

      expect(accounts.answersGiven, [_path]);
      expect(subject.state, const FinishSetupState(load: LoadStatus.ready));
    });

    test('a failure is kept, and trying again sends them once more', () async {
      accounts.answersResults = const [Err(NetworkFailure()), Ok(null)];
      final subject = cubit();

      await subject.send(_path);
      expect(
        subject.state,
        const FinishSetupState(
          load: LoadStatus.failure,
          failure: NetworkFailure(),
        ),
      );

      await subject.send(_path);
      expect(subject.state.load, LoadStatus.ready);
      expect(accounts.answersGiven, hasLength(2));
    });
  });

  group('FinishSetupPage', () {
    Future<(FinishSetupCubit, List<int>)> pump(
      WidgetTester tester, {
      LayoutCase? layout,
    }) async {
      final subject = cubit();
      final done = <int>[];
      await tester.pumpLocalized(
        BlocProvider.value(
          value: subject,
          child: FinishSetupPage(path: _path, onDone: () => done.add(1)),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        size: layout?.size ?? const Size(375, 812),
        themeMode: layout?.themeMode ?? ThemeMode.light,
      );
      return (subject, done);
    }

    testWidgets('once the answers are there, it goes on, once', (tester) async {
      final (subject, done) = await pump(tester);

      await subject.send(_path);
      await tester.pump();

      expect(done, hasLength(1));
    });

    testLayouts('a failure says so, and «أعد المحاولة» sends them again', (
      tester,
      layout,
    ) async {
      accounts.answersResults = const [Err(NetworkFailure()), Ok(null)];
      final (subject, done) = await pump(tester, layout: layout);
      await subject.send(_path);
      await tester.pump();

      expect(find.text('error_network'.tr()), findsOneWidget);
      expect(done, isEmpty);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('common_retry'.tr()));
      await tester.pump();
      await tester.pump();

      expect(done, hasLength(1));
      expect(accounts.answersGiven, hasLength(2));
    });
  });
}
