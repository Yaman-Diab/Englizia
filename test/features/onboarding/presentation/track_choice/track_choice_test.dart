import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/core/l10n/app_locales.dart';
import 'package:englizia/core/l10n/localized_text.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/onboarding/presentation/audience/cubit/audience_state.dart';
import 'package:englizia/features/onboarding/presentation/track_choice/cubit/track_choice_cubit.dart';
import 'package:englizia/features/onboarding/presentation/track_choice/pages/track_choice_page.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/fake_track_repository.dart';
import '../../../../helpers/pump_app.dart';

LearningTrack _track(String id, String title, TrackEntryMethod entry) =>
    LearningTrack(
      id: id,
      title: LocalizedText(ar: title, en: title),
      description: LocalizedText(ar: 'وصف $title', en: ''),
      order: 0,
      entryMethod: entry,
      audience: TrackAudience.self,
    );

final _general = _track(
  'general',
  'الإنجليزية العامة',
  TrackEntryMethod.placementTest,
);
final _business = _track(
  'business',
  'إنجليزية العمل',
  TrackEntryMethod.directStart,
);
final _tracks = [_general, fakeTrack('kids', TrackAudience.child), _business];

void main() {
  setUpAll(initLocalizationForTests);

  group('two tracks for one audience (FR-A2-03)', () {
    test('the audience leads to a track step, and the step to its track', () {
      final state = AudienceState(
        status: LoadStatus.ready,
        tracks: _tracks,
        selected: TrackAudience.self,
      );
      expect(
        state.path,
        const OnboardingPath.choosingTrack(TrackAudience.self),
      );
      expect(state.canContinue, isTrue);
      expect(
        onboardingNextStep(OnboardingStep.audience, path: state.path!),
        OnboardingStep.track,
      );

      final chosen = OnboardingPath.forTrack(_business, asksTrack: true);
      expect(onboardingStepsFor(chosen), [
        OnboardingStep.language,
        OnboardingStep.audience,
        OnboardingStep.track,
        OnboardingStep.reason,
        OnboardingStep.goal,
        OnboardingStep.challenge,
        OnboardingStep.reminder,
        OnboardingStep.saveProgress,
      ]);
      // The answers after it keep the step on the bar.
      expect(chosen.copyWith(dailyGoalMinutes: 10).asksTrack, isTrue);
    });

    test('one track for the audience asks nothing more', () {
      final state = AudienceState(
        status: LoadStatus.ready,
        tracks: _tracks,
        selected: TrackAudience.child,
      );
      expect(state.path?.trackId, 'kids');
      expect(state.path?.asksTrack, isFalse);
    });

    test(
      'the cubit offers only that audience\'s tracks and keeps a choice',
      () async {
        final cubit = TrackChoiceCubit(
          FakeTrackRepository(tracks: [Ok(_tracks)]),
          audience: TrackAudience.self,
          chosen: 'business',
        );
        addTearDown(cubit.close);
        await cubit.load();
        expect(cubit.state.tracks, [_general, _business]);
        expect(cubit.state.selected, _business);
      },
    );

    Future<void> pumpPage(
      WidgetTester tester, {
      ValueChanged<LearningTrack>? onContinue,
      Locale locale = AppLocales.arabic,
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      final cubit = TrackChoiceCubit(
        FakeTrackRepository(tracks: [Ok(_tracks)]),
        audience: TrackAudience.self,
      );
      addTearDown(cubit.close);
      await tester.pumpLocalized(
        BlocProvider.value(
          value: cubit,
          child: TrackChoicePage(
            path: const OnboardingPath.choosingTrack(TrackAudience.self),
            onContinue: onContinue ?? (_) {},
            onBack: () {},
          ),
        ),
        locale: locale,
        size: size,
        themeMode: themeMode,
      );
      await cubit.load();
      await tester.settleEntrance(QuestionEntrance.settled);
    }

    testLayouts('the page lays out without overflow', (tester, layout) async {
      await pumpPage(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the tracks and hands the chosen one on', (tester) async {
      LearningTrack? chosen;
      await pumpPage(tester, onContinue: (track) => chosen = track);

      expect(find.text('onboarding_track_question'.tr()), findsOneWidget);
      expect(find.text('وصف الإنجليزية العامة'), findsOneWidget);
      await tester.tap(find.text('common_continue'.tr()));
      expect(chosen, isNull);

      await tester.tap(find.text('إنجليزية العمل'));
      await tester.pump(AppMotion.fast);
      await tester.tap(find.text('common_continue'.tr()));
      expect(chosen, _business);
    });
  });
}
