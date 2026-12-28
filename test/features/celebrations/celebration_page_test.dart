import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/sound_player.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/features/celebrations/domain/entities/celebration.dart';
import 'package:englizia/features/celebrations/presentation/celebration/motion/celebration_timeline.dart';
import 'package:englizia/features/celebrations/presentation/celebration/pages/celebration_page.dart';
import 'package:englizia/features/celebrations/presentation/celebration/widgets/celebration_subject.dart';
import 'package:englizia/features/celebrations/presentation/celebration/widgets/celebration_week.dart';
import 'package:englizia/features/me/domain/entities/medals.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

StudyWeek _week(List<int?> minutes, int today, {int? frozen}) => StudyWeek(
  goalMinutes: 10,
  today: today,
  days: [
    for (final (i, m) in minutes.indexed)
      StudyDay(
        date: DateTime(2026, 12, 26 + i),
        minutes: m,
        frozen: i == frozen,
      ),
  ],
);

final _streak = StreakGrew(
  from: 29,
  to: 30,
  week: _week([12, 11, 15, 4, null, null, null], 3),
);
final _freeze = StreakFrozen(
  days: 12,
  left: 1,
  max: 2,
  week: _week([12, 11, null, 0, null, null, null], 3, frozen: 2),
);
const _medal = MedalWon(
  line: MedalLine(kind: MedalKind.lessons, value: 25, steps: [1, 10, 25, 50]),
  step: 25,
);

void main() {
  late FakeSoundPlayer sounds;

  setUpAll(initLocalizationForTests);
  setUp(() => sl.registerSingleton<SoundPlayer>(sounds = FakeSoundPlayer()));
  tearDown(sl.reset);

  Future<List<int>> open(
    WidgetTester tester,
    List<Celebration> celebrations, {
    LayoutCase? layout,
    bool reduceMotion = false,
    double textScale = 1,
  }) async {
    final done = <int>[];
    await tester.pumpLocalized(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reduceMotion,
            textScaler: TextScaler.linear(textScale),
          ),
          child: CelebrationPage(
            celebrations: celebrations,
            onDone: () => done.add(1),
          ),
        ),
      ),
      locale: layout?.locale ?? const Locale('ar'),
      size: layout?.size ?? defaultViewport,
      themeMode: layout?.themeMode ?? ThemeMode.light,
    );
    return done;
  }

  /// Through every beat, so a frame that can't be drawn fails here.
  Future<void> playOut(WidgetTester tester) async {
    for (var ms = 0; ms <= Beat.end + 200; ms += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (name, moment) in [
    ('streak', _streak),
    ('freeze', _freeze),
    ('medal', _medal),
  ]) {
    testLayouts('the $name plays to its end', (tester, layout) async {
      await open(tester, [moment], layout: layout);
      await playOut(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(AppButton).hitTestable(), findsOneWidget);
      final button = tester.getRect(find.byType(AppButton));
      expect(button.bottom, lessThanOrEqualTo(layout.size.height));
    });
  }

  testWidgets('large text scrolls instead of breaking', (tester) async {
    await open(
      tester,
      [_freeze],
      layout: (
        locale: const Locale('en'),
        size: narrowViewport,
        themeMode: ThemeMode.light,
      ),
      textScale: 2,
    );
    await playOut(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each kind is heard as it leaps, lands and is played with', (
    tester,
  ) async {
    for (final (moment, heard) in [
      (
        _streak as Celebration,
        [
          AppSound.streakRise,
          AppSound.streakLit,
          AppSound.weekCoin,
          AppSound.streakPoke,
        ],
      ),
      (
        _freeze,
        [
          AppSound.freezeRise,
          AppSound.freezeSet,
          AppSound.weekCoin,
          AppSound.freezePoke,
        ],
      ),
      // A medal has no week, so no coin.
      (_medal, [AppSound.medalRise, AppSound.medalWon, AppSound.medalPoke]),
    ]) {
      sounds.played.clear();
      await open(tester, [moment]);
      await playOut(tester);
      await tester.tap(find.byType(CelebrationSubject));
      await tester.pump(const Duration(milliseconds: 200));
      expect(sounds.played, heard);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a touch hurries it to its end, without the rise', (
    tester,
  ) async {
    await open(tester, [_streak]);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(sounds.played, [AppSound.streakLit]);
    expect(find.byType(AppButton).hitTestable(), findsOneWidget);
    expect(
      tester.widget<CelebrationSubject>(find.byType(CelebrationSubject)).ms,
      Beat.end,
    );
  });

  testWidgets('one follows the other, then it is done once', (tester) async {
    final done = await open(tester, [_streak, _medal]);
    await playOut(tester);
    await tester.tap(find.byType(AppButton));
    // A second tap as it leaves changes nothing.
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    await tester.pump(Beat.leave + const Duration(milliseconds: 20));
    await tester.pump();
    await tester.pump();
    expect(done, isEmpty);
    expect(find.text('ميدالية جديدة!'), findsOneWidget);

    await playOut(tester);
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    await tester.pump(Beat.leave + const Duration(milliseconds: 20));
    await tester.pump();
    await tester.pump();
    expect(done, [1]);
  });

  testWidgets('under reduce motion it stands at its end, and stays still', (
    tester,
  ) async {
    final done = await open(tester, [_medal], reduceMotion: true);
    await tester.pumpAndSettle();
    expect(sounds.played, [AppSound.medalWon]);
    await tester.tap(find.byType(CelebrationSubject));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();
    expect(done, [1]);
  });

  testWidgets('a screen reader hears it in one sentence', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester, [_freeze], reduceMotion: true);
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(
        RegExp(
          '12 يومًا متتاليًا.*التجميد أيامك.*بقي تجميد واحد من 2',
          dotAll: true,
        ),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  test('a whole week is one with every day kept, a frozen one too', () {
    final full = _week([12, 11, null, 14, 12, 10, 3], 6, frozen: 2);
    expect(CelebrationWeek.whole(full, 6), isTrue);
    expect(CelebrationWeek.whole(full, -1), isFalse);
    expect(CelebrationWeek.whole(_week(const [], 0), 0), isFalse);
  });
}
