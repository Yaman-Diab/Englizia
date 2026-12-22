import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/onboarding/presentation/join_track/cubit/join_track_cubit.dart';
import 'package:englizia/features/onboarding/presentation/join_track/pages/join_track_page.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:englizia/features/tracks/domain/entities/track_join.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/fake_home_repository.dart';
import '../../../../helpers/fake_track_repository.dart';
import '../../../../helpers/pump_app.dart';

/// Joining another track (S §19.1), once its questions are answered.
void main() {
  setUpAll(initLocalizationForTests);

  late FakeTrackRepository tracks;
  late FakeHomeRepository home;

  setUp(() {
    tracks = FakeTrackRepository();
    home = FakeHomeRepository(null);
  });

  JoinTrackCubit cubit() {
    final subject = JoinTrackCubit(tracks, home);
    addTearDown(subject.close);
    return subject;
  }

  OnboardingPath path(TrackEntryMethod method, {TrackAudience? audience}) =>
      OnboardingPath.joining(fakeTrack('t1', audience, entryMethod: method));

  group('JoinTrackCubit', () {
    test('each kind of track takes only its own answers', () async {
      final subject = cubit();
      final placement = path(TrackEntryMethod.placementTest);
      await subject.join(placement);
      await subject.join(placement.copyWith(placementTest: true));
      await subject.join(
        path(TrackEntryMethod.gradeSelection).copyWith(grade: fakeGrade(7)),
      );
      await subject.join(
        path(
          TrackEntryMethod.directStart,
          audience: TrackAudience.child,
        ).copyWith(childName: 'Layan', childAge: 6),
      );

      expect(tracks.joined, const [
        TrackJoin(trackId: 't1', start: TrackStart.beginner),
        TrackJoin(trackId: 't1', start: TrackStart.placement),
        TrackJoin(trackId: 't1', levelId: 'g7'),
        TrackJoin(trackId: 't1', child: (name: 'Layan', age: 6)),
      ]);
    });

    test('is ready once home was read for the new track, or failed', () async {
      final subject = cubit();
      await subject.join(path(TrackEntryMethod.directStart));
      expect(home.fetches, 1);
      expect(subject.state, const JoinTrackState(load: LoadStatus.ready));
    });

    test('a refusal is kept, with home left alone; again joins', () async {
      tracks.joinResults = const [Err(NetworkFailure()), Ok(null)];
      final subject = cubit();
      final direct = path(TrackEntryMethod.directStart);

      await subject.join(direct);
      expect(subject.state.failure, const NetworkFailure());
      expect(home.fetches, 0);

      await subject.join(direct);
      expect(subject.state.load, LoadStatus.ready);
    });
  });

  group('JoinTrackPage', () {
    Future<(JoinTrackCubit, List<String>)> pump(
      WidgetTester tester, {
      LayoutCase? layout,
    }) async {
      final subject = cubit();
      final calls = <String>[];
      await tester.pumpLocalized(
        BlocProvider.value(
          value: subject,
          child: JoinTrackPage(
            path: path(TrackEntryMethod.directStart),
            onJoined: () => calls.add('joined'),
            onBack: () => calls.add('back'),
          ),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        size: layout?.size ?? const Size(375, 812),
        themeMode: layout?.themeMode ?? ThemeMode.light,
      );
      return (subject, calls);
    }

    testWidgets('there is no way back while it joins', (tester) async {
      final (subject, calls) = await pump(tester);
      expect(find.byType(BackButton), findsNothing);
      await subject.join(path(TrackEntryMethod.directStart));
      await tester.pump();
      expect(calls, ['joined']);
    });

    testLayouts('a failure offers again, and back', (tester, layout) async {
      tracks.joinResults = const [Err(NetworkFailure()), Ok(null)];
      final (subject, calls) = await pump(tester, layout: layout);
      await subject.join(path(TrackEntryMethod.directStart));
      await tester.pump();

      await tester.tap(find.byType(BackButton));
      await tester.tap(find.text('common_retry'.tr()));
      await tester.pump();
      await tester.pump();
      expect(calls, ['back', 'joined']);
    });
  });
}
