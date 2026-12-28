import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/celebrations/data/repositories/told_medals_impl.dart';
import 'package:englizia/features/celebrations/domain/entities/celebration.dart';
import 'package:englizia/features/celebrations/domain/repositories/told_medals.dart';
import 'package:englizia/features/celebrations/domain/services/celebrations.dart';
import 'package:englizia/features/me/domain/entities/medals.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_profile_repository.dart';
import '../../helpers/fake_settings_repository.dart';

class _Told implements ToldMedals {
  @override
  Map<String, int>? told;

  @override
  Future<void> keep(Map<String, int> told) async => this.told = told;
}

Profile _profile({required int lessons}) => Profile(
  name: 'Sara',
  tracks: const [],
  lessonsDone: lessons,
  learningDays: 1,
);

MedalLine _lessons(int value) =>
    MedalLine(kind: MedalKind.lessons, value: value, steps: const [1, 10, 25]);

void main() {
  final steps = testSettings.medals.lessons;

  List<MedalWon> found(
    int now, {
    Map<String, int>? told,
    int? before,
    bool kids = false,
  }) => Celebrations.newMedals(
    [_lessons(now)],
    told: told,
    before: before == null ? null : [_lessons(before)],
    kids: kids,
  );

  group('a medal is new', () {
    test('past what the profile had, the first time', () {
      expect(found(10, before: 9).single.step, 10);
      expect(found(1, before: 0).single.step, 1);
      expect(found(12, before: 11), isEmpty);
    });

    test('past what was told, whatever the profile had', () {
      expect(found(10, told: {'lessons': 1}, before: 10).single.step, 10);
      expect(found(10, told: {'lessons': 10}, before: 9), isEmpty);
    });

    test('never when nothing is known of before', () {
      expect(found(30), isEmpty);
    });

    test('once for two steps passed together, the higher', () {
      expect(found(25, before: 9).map((m) => m.step), [25]);
    });

    test('for a child apart from a grown-up', () {
      expect(
        found(10, told: {'lessons': 10}, before: 9, kids: true).single.step,
        10,
      );
    });
  });

  test('a lesson’s end tells the streak, then the medal, once', () async {
    final told = _Told();
    final profiles = FakeProfileRepository(_profile(lessons: steps.first))
      ..kept = _profile(lessons: steps.first - 1);
    final celebrations = Celebrations(profiles, FakeSettingsRepository(), told)
      ..lessonEnded(kids: false, streak: (from: 4, to: 5));

    final moments = await celebrations.take();
    expect(moments, [
      isA<StreakGrew>().having((s) => (s.from, s.to), 'days', (4, 5)),
      isA<MedalWon>().having((m) => m.step, 'step', steps.first),
    ]);
    expect(told.told, containsPair('lessons', steps.first));
    expect(await celebrations.take(), isEmpty);

    celebrations.lessonEnded(kids: false);
    expect(await celebrations.take(), isEmpty);
  });

  test('without the server, the streak is still told and no medal is '
      'forgotten', () async {
    final told = _Told();
    final profiles = FakeProfileRepository(_profile(lessons: 10))
      ..kept = _profile(lessons: 0)
      ..failure = const NetworkFailure();
    final celebrations = Celebrations(profiles, FakeSettingsRepository(), told)
      ..lessonEnded(kids: false, streak: (from: 0, to: 1));

    expect(await celebrations.take(), [isA<StreakGrew>()]);
    expect(told.told, isNull);
  });

  testWidgets('a slow server doesn’t hold the learner', (tester) async {
    final celebrations = Celebrations(
      _SlowProfiles(_profile(lessons: 10)),
      FakeSettingsRepository(),
      _Told(),
    )..lessonEnded(kids: true);
    List<Celebration>? moments;
    celebrations.take().then((found) => moments = found).ignore();

    await tester.pump(Celebrations.patience);
    expect(moments, isEmpty);
    await tester.pump(const Duration(minutes: 1));
  });

  test(
    'the phone keeps what was told, and forgets it with the account',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = SettingsStorageService(
        await SharedPreferences.getInstance(),
      );
      final told = ToldMedalsImpl(storage);
      expect(told.told, isNull);
      await told.keep({'lessons': 10});
      expect(told.told, {'lessons': 10});
      await storage.clearAccountData();
      expect(told.told, isNull);
    },
  );
}

class _SlowProfiles extends FakeProfileRepository {
  _SlowProfiles(super.profile);

  @override
  Future<Result<Profile>> getProfile() =>
      Future.delayed(const Duration(seconds: 30), super.getProfile);
}
