import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/action_sheet.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/me/data/datasources/profile_remote_data_source.dart';
import 'package:englizia/features/me/data/models/profile_model.dart';
import 'package:englizia/features/me/data/repositories/profile_repository_impl.dart';
import 'package:englizia/features/me/domain/entities/medals.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/me/cubit/me_cubit.dart';
import 'package:englizia/features/me/presentation/me/pages/me_page.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_medals.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sheets.dart';
import 'package:englizia/features/settings/domain/entities/effective_settings.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_profile_repository.dart';
import '../../helpers/fake_settings_repository.dart';
import '../../helpers/fake_track_repository.dart';
import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

class _Remote implements ProfileRemoteDataSource {
  var offline = false;
  final renamed = <String>[];

  @override
  Future<ProfileModel> getProfile() async {
    if (offline) throw const NetworkException('connectionError');
    return ProfileModel(mockProfileJson());
  }

  @override
  Future<void> rename(String name) async => renamed.add(name);

  @override
  Future<void> switchTrack(String enrollmentId) async {}

  @override
  Future<void> changeLevel(String enrollmentId, String levelId) async {}

  @override
  Future<Map<String, Object?>> getPreferences() async => const {
    'dailyGoalMinutes': 15,
    'notifications': {
      'goalReminder': false,
      'streakRisk': false,
      'teacherReply': false,
    },
    'reminderTime': '07:30',
  };

  @override
  Future<void> savePreferences(Map<String, Object?> request) async {}

  @override
  Future<AuthTokens?> changePassword({
    required String current,
    required String next,
    String? deviceId,
    String? platform,
  }) async => null;

  @override
  Future<Map<String, Object?>> deleteAccount(
    Map<String, Object?> proof,
  ) async => const {};

  @override
  Future<Map<String, Object?>> linkSignInMethod(
    String provider,
    Map<String, Object?> request,
  ) async => const {};

  @override
  Future<Map<String, Object?>> unlinkSignInMethod(
    String provider,
    Map<String, Object?> request,
  ) async => const {};

  @override
  Future<Map<String, Object?>> addPassword(
    Map<String, Object?> request,
  ) async => const {};
}

void main() {
  setUpAll(initLocalizationForTests);

  final today = DateTime(2026, 11, 5, 10);

  MascotExpression sheetGuide(WidgetTester tester) => tester
      .widget<Mascot>(
        find.descendant(
          of: find.byType(ActionSheet),
          matching: find.byType(Mascot),
        ),
      )
      .expression;

  group('the profile', () {
    test('every part of the bundled profile reads', () {
      final profile = mockProfile(now: today);

      expect(profile.name, isNotEmpty);
      expect(profile.active?.trackId, 'trk_general');
      expect(profile.active?.unit, 3);
      expect(profile.tracks.last.isSchool, isTrue);
      expect(profile.streak?.current, 7);
      expect(profile.points?.total, 1240);
      expect(profile.week?.days, hasLength(7));
      expect(profile.week?.days[profile.week!.today].date.day, today.day);
      expect(profile.week?.goalDays, 3);
      expect(profile.week?.days.last.future, isTrue);
      expect(profile.placement?.daysLeft(today), 12);
      expect(profile.wordBank?.due, 12);

      final kid = mockProfile(kids: true, now: today);
      expect(kid.active?.audience, TrackAudience.child);
      // A child's stars are its points; the server sends no `stars`.
      expect(kid.stars, 86);
      expect(kid.stars, kid.points?.total);
    });

    test('a v0.1 profile: what the server leaves out isn\'t there', () {
      final profile = const ProfileModel({
        'name': 'Learner',
        'lessonsDone': 2,
        'learningDays': 3,
        'tracks': [
          {
            'enrollmentId': 'e',
            'trackId': 't',
            'title': 'T',
            'unit': 9,
            'units': 4,
          },
          {'title': 'broken'},
        ],
      }).toEntity();

      expect(profile.tracks, hasLength(1));
      expect(profile.active?.unit, 4, reason: 'within its units');
      expect(profile.streak, isNull);
      expect(profile.week, isNull);
      expect(profile.placement, isNull);
      expect(profile.wordsSaved, isNull);
      expect(() => const ProfileModel({}).toEntity(), throwsFormatException);
    });

    test('the placement tests taken, the last one told apart (N-42)', () {
      final profile = const ProfileModel({
        'name': 'Learner',
        'placement': {
          'level': 'A2',
          'takenAt': '2026-12-20T10:00:00Z',
          'retestAt': '2027-01-19T10:00:00Z',
        },
        'placements': [
          {'level': 'A2', 'takenAt': '2026-12-20T10:00:00Z'},
          {'level': 'A1', 'takenAt': '2026-11-02T10:00:00Z'},
          {'level': null, 'takenAt': '2026-10-02T10:00:00Z'},
        ],
      }).toEntity();

      expect(profile.placements.map((t) => t.level), ['A2', 'A1']);
      expect(profile.earlierPlacements.map((t) => t.level), ['A1']);
    });

    test('the saved words are the bank\'s own number (N-5)', () {
      Profile read(Map<String, Object?> extra) => ProfileModel({
        'name': 'Learner',
        'lessonsDone': 0,
        'learningDays': 0,
        ...extra,
      }).toEntity();

      final both = read({
        'wordsSaved': 64,
        'wordBank': {'words': 48, 'due': 12},
      });
      expect(both.wordsSaved, 48);
      expect(both.wordBank?.words, 48);
      expect(both.wordBank?.kidsWords, isNull);
      final child = read({
        'wordBank': {'words': 48, 'due': 12, 'kidsWords': 6, 'kidsDue': 0},
      });
      expect(child.wordBank?.kidsWords, 6);
      expect(read({'wordsSaved': 24}).wordsSaved, 24, reason: 'no bank');
    });

    test('kept on the phone; «أنا» moves once a day', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsStorageService(
        await SharedPreferences.getInstance(),
      );
      final remote = _Remote();
      final repository = ProfileRepositoryImpl(
        remote,
        settings: settings,
        tokens: FakeTokenStorage(),
      );

      expect(repository.keptProfile, isNull);
      expect(await repository.getProfile(), isA<Ok<Object?>>());
      remote.offline = true;
      expect(await repository.getProfile(), isA<Err<Object?>>());
      expect(repository.keptProfile?.name, mockProfile().name);

      expect(repository.firstViewOn(today), isTrue);
      expect(
        repository.firstViewOn(today.add(const Duration(hours: 2))),
        isFalse,
      );
      expect(
        repository.firstViewOn(today.add(const Duration(days: 1))),
        isTrue,
      );
    });
  });

  group('the medals', () {
    const settings = MedalSettings(
      streakDays: [3, 7, 14],
      lessons: [1, 5],
      words: [10, 25],
      points: [50],
    );

    Profile profile({int lessons = 0, int? words, int? longest, int? points}) =>
        Profile(
          name: 'Learner',
          tracks: const [],
          lessonsDone: lessons,
          learningDays: 0,
          wordsSaved: words,
          streak: longest == null
              ? null
              : Streak(current: 0, longest: longest, freezes: 0, maxFreezes: 3),
          points: points == null ? null : Points(total: points, week: 0),
        );

    test('each kind by its own number, the streak by its longest', () {
      final lines = MedalLine.of(
        profile(lessons: 5, words: 4, longest: 8, points: 60),
        settings,
      );

      expect(lines.map((l) => l.kind), MedalKind.values);
      final [streak, lessons, words, points] = lines;
      expect((streak.last, streak.next, streak.wonCount), (7, 14, 2));
      expect(streak.share, 8 / 14);
      expect((lessons.last, lessons.next, lessons.share), (5, null, 1));
      expect((words.last, words.next, words.share), (null, 10, .4));
      expect((points.last, points.next), (50, null));
    });

    test('a child\'s words are the kids\' tracks\' own', () {
      const child = Profile(
        name: 'Learner',
        tracks: [],
        lessonsDone: 0,
        learningDays: 0,
        wordsSaved: 48,
        wordBank: WordBankTally(words: 48, due: 0, kidsWords: 6),
      );
      MedalLine words({required bool kids}) => MedalLine.of(
        child,
        settings,
        kids: kids,
      ).firstWhere((l) => l.kind == MedalKind.words);

      expect(words(kids: true).value, 6);
      expect(words(kids: false).value, 48);
    });

    test('a number or a list that is missing has no line', () {
      expect(MedalLine.of(profile(lessons: 1), settings).map((l) => l.kind), [
        MedalKind.lessons,
      ]);
      expect(MedalLine.of(profile(lessons: 1), const MedalSettings()), isEmpty);
    });

    test('no settings, no medals, and the profile still shows', () async {
      final subject = MeCubit(
        FakeProfileRepository(mockProfile(now: today)),
        FakeTrackRepository(),
        isGuest: () => false,
        settings: FakeSettingsRepository(const [Err(NetworkFailure())]),
        now: () => today,
      );
      addTearDown(subject.close);
      await subject.start();

      expect(subject.state.load, LoadStatus.ready);
      expect(subject.state.medals, isEmpty);
    });
  });

  group('the cubit', () {
    late FakeProfileRepository profiles;
    late FakeTrackRepository tracks;

    setUp(() {
      profiles = FakeProfileRepository(
        mockProfile(now: today),
        firstView: true,
      );
      tracks = FakeTrackRepository(
        tracks: [Ok(mockPublishedTracks())],
        levels: [Ok(mockEmarLevels())],
      );
    });

    MeCubit cubit({bool guest = false}) {
      final subject = MeCubit(
        profiles,
        tracks,
        isGuest: () => guest,
        now: () => today,
      );
      addTearDown(subject.close);
      return subject;
    }

    test('the kept profile first, then the server\'s', () async {
      profiles.kept = mockProfile(now: today).copyWith(name: 'Kept');
      final subject = cubit(guest: true);
      final states = <MeState>[];
      final listening = subject.stream.listen(states.add);
      await subject.start();
      await Future<void>.delayed(Duration.zero);
      await listening.cancel();

      expect(states.any((s) => s.profile?.name == 'Kept'), isTrue);
      expect(subject.state.profile?.name, profiles.profile.name);
      expect(subject.state.guest, isTrue);
      expect(subject.state.firstView, isTrue);
    });

    test('nothing kept and no server: the failure', () async {
      profiles.failure = const NetworkFailure();
      final subject = cubit();
      await subject.start();
      expect(subject.state.load, LoadStatus.failure);
    });

    test('a new name shows at once; a failure puts it back', () async {
      final subject = cubit();
      await subject.start();

      expect(await subject.rename('  Sam  '), isNull);
      expect(subject.state.profile?.name, 'Sam');
      expect(profiles.names, ['Sam']);

      profiles.writeFailure = const NetworkFailure();
      expect(await subject.rename('Lee'), isA<NetworkFailure>());
      expect(subject.state.profile?.name, 'Sam');
    });

    test('another track: active at once, then told', () async {
      final subject = cubit();
      await subject.start();
      final emar = subject.state.profile!.tracks.last;

      subject.tryGate('${subject.state.gate}');
      await subject.switchTrack(emar);
      expect(subject.state.parentOpen, isFalse);

      expect(profiles.switches, [emar.trackId]);
      expect(subject.state.profile?.active?.enrollmentId, emar.enrollmentId);
      expect(subject.state.switched, emar.title);
      expect(subject.state.switches, 1);
    });

    test('another grade of the same track', () async {
      final subject = cubit();
      await subject.start();
      await subject.loadLevels();
      expect(subject.state.levels, hasLength(12));
      // A grade has its own kids mode: Emar's first opens in it, its
      // seventh doesn't, though the track's is off.
      expect(subject.state.levels!.first.kidsMode, isTrue);
      expect(subject.state.levels![6].kidsMode, isFalse);

      await subject.changeLevel(subject.state.levels!.first);
      expect(profiles.levels.single.$2, 'lvl_emar_01');
      expect(subject.state.switches, 1);
    });

    test(
      'the parent\'s number: right opens, wrong doesn\'t, both change it',
      () {
        final subject = cubit();
        final first = subject.state.gate;
        expect(first % 10, isNot(0));
        expect(first, inInclusiveRange(21, 99));

        expect(subject.tryGate('1'), isFalse);
        expect(subject.state.parentOpen, isFalse);
        final second = subject.state.gate;
        expect(second, isNot(first));

        final arabic = String.fromCharCodes(
          '$second'.codeUnits.map((unit) => unit - 0x30 + 0x660),
        );
        expect(subject.tryGate(arabic), isTrue);
        expect(subject.state.parentOpen, isTrue);
        subject.lockParent();
        expect(subject.state.parentOpen, isFalse);
      },
    );

    test('digits of any script', () {
      expect(MeCubit.normalDigits('4${String.fromCharCode(0x667)} x'), '47');
      expect(MeCubit.normalDigits(String.fromCharCode(0x6F5)), '5');
    });
  });

  group('the page', () {
    late FakeProfileRepository profiles;
    late List<String> did;

    Future<MeCubit> pump(
      WidgetTester tester, {
      bool kids = false,
      bool guest = false,
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      did = [];
      profiles = FakeProfileRepository(mockProfile(kids: kids, now: today));
      final subject = MeCubit(
        profiles,
        FakeTrackRepository(
          tracks: [Ok(mockPublishedTracks())],
          levels: [Ok(mockEmarLevels())],
        ),
        isGuest: () => guest,
        settings: FakeSettingsRepository(),
        now: () => today,
      );
      addTearDown(subject.close);
      await tester.pumpLocalized(
        BlocProvider.value(
          value: subject,
          child: Scaffold(
            body: MePage(
              actions: MeActions(
                onSettings: () => did.add('settings'),
                onWhatsApp: (number) => did.add('whatsapp $number'),
                onPractice: () => did.add('practice'),
                onCreateAccount: () => did.add('account'),
                onSignOut: () async => did.add('out'),
                onVerifyEmail: () async => did.add('verify'),
                onRetest: () => did.add('retest'),
                onJoin: (track) => did.add('join ${track.id}'),
              ),
            ),
          ),
        ),
        locale: locale,
        size: size,
        themeMode: themeMode,
      );
      await subject.start();
      await settle(tester);
      return subject;
    }

    testWidgets('who, the track, the numbers, the week and the menu', (
      tester,
    ) async {
      await pump(tester);

      expect(find.text(profiles.profile.name), findsOneWidget);
      expect(find.text('me_verified'.tr()), findsOneWidget);
      expect(find.text('الإنجليزية العامة'), findsOneWidget);
      expect(find.text('1,240'), findsOneWidget);
      expect(find.text('me_week_goal_days'.plural(3)), findsOneWidget);

      await tester.scrollUntilVisible(find.text('me_word_bank'.tr()), 300);
      await tester.tap(find.text('me_word_bank'.tr()));
      await tester.scrollUntilVisible(find.text('me_whatsapp'.tr()), 300);
      await tester.tap(find.text('me_whatsapp'.tr()));
      await tester.pump();
      expect(did, ['practice', 'whatsapp +000000000000']);
      // The legal pages are the settings' and "save progress"'s, not «أنا»'s.
      expect(find.text('settings_privacy'.tr()), findsNothing);
      expect(find.text('settings_terms'.tr()), findsNothing);
    });

    testWidgets('the name\'s sheet saves a new one', (tester) async {
      final subject = await pump(tester);

      await tester.tap(find.byTooltip('me_edit_name'.tr()));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'Sam');
      await tester.pump();
      await tester.tap(find.text('common_save'.tr()));
      await settle(tester);

      expect(subject.state.profile?.name, 'Sam');
      expect(find.text('Sam'), findsOneWidget);
    });

    testWidgets('another track from «مساراتك», then «انتقلت إلى…»', (
      tester,
    ) async {
      final subject = await pump(tester);

      await tester.tap(find.text('me_switch_track'.tr()));
      await settle(tester);
      await tester.tap(find.text('منهاج إيمار'));
      await settle(tester);

      expect(subject.state.profile?.active?.isSchool, isTrue);
      expect(
        find.text('me_switched'.tr(args: ['منهاج إيمار'])),
        findsOneWidget,
      );
      expect(find.text('me_change_grade'.tr()), findsOneWidget);
    });

    testWidgets('«أضف مسارًا»: the joined ones checked, the rest to join', (
      tester,
    ) async {
      await pump(tester);

      await tester.tap(find.text('me_switch_track'.tr()));
      await settle(tester);
      await tester.tap(find.text('me_add_track'.tr()));
      await settle(tester);
      expect(find.bySemanticsLabel('me_joined'.tr()), findsNWidgets(2));
      await tester.tap(find.text('me_join'.tr()));
      await settle(tester);
      expect(did, ['join trk_kids']);
    });

    testWidgets('signing out asks first; a guest is offered an account', (
      tester,
    ) async {
      await pump(tester, guest: true);
      expect(find.text('me_guest_note'.tr()), findsOneWidget);

      await tester.scrollUntilVisible(find.text('me_sign_out'.tr()), 300);
      await tester.tap(find.text('me_sign_out'.tr()));
      await settle(tester);
      expect(find.text('me_sign_out_guest'.tr()), findsOneWidget);
      // What is lost is said with feeling, not with a wave.
      expect(sheetGuide(tester), MascotExpression.understand);
      await tester.tap(find.text('me_create_first'.tr()));
      await settle(tester);
      expect(did, ['account']);
    });

    testWidgets('signing out: the guide wishes the learner would stay', (
      tester,
    ) async {
      await pump(tester);
      await tester.scrollUntilVisible(find.text('me_sign_out'.tr()), 300);
      await tester.tap(find.text('me_sign_out'.tr()));
      await settle(tester);
      expect(find.text('me_sign_out_member'.tr()), findsOneWidget);
      expect(sheetGuide(tester), MascotExpression.farewell);

      await tester.tap(find.text('me_sign_out_stay'.tr()));
      await settle(tester);
      await settle(tester);
      expect(find.text('me_sign_out_member'.tr()), findsNothing);
      expect(did, isEmpty);
    });

    testWidgets('kids: the parent changes the track, behind the gate', (
      tester,
    ) async {
      final subject = await pump(tester, kids: true);
      expect(find.text('me_switch_track'.tr()), findsNothing);

      subject.tryGate('${subject.state.gate}');
      await settle(tester);
      await tester.ensureVisible(find.text('me_switch_track'.tr()));
      await tester.pump();
      await tester.tap(find.text('me_switch_track'.tr()));
      await settle(tester);
      expect(find.text('me_tracks'.tr()), findsOneWidget);
      await tester.tap(find.text('me_add_track'.tr()));
      await settle(tester);
      await tester.tap(find.text('me_join'.tr()).first);
      await settle(tester);
      expect(did.single, startsWith('join '));
    });

    testWidgets('kids: the parent\'s part opens with the right number', (
      tester,
    ) async {
      final subject = await pump(tester, kids: true);
      expect(find.text('me_kid_stars'.plural(86)), findsOneWidget);
      expect(find.text('me_settings'.tr()), findsNothing);

      final wrong = subject.state.gate;
      await tester.ensureVisible(find.text('me_parent'.tr()));
      await tester.pump();
      await tester.tap(find.text('me_parent'.tr()));
      await settle(tester);
      expect(
        find.text('me_gate_question'.tr(args: [numberInWords(wrong)])),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), '1');
      await tester.pump();
      await tester.tap(find.text('common_continue'.tr()));
      await settle(tester);
      expect(subject.state.parentOpen, isFalse);
      expect(subject.state.gate, isNot(wrong));

      await tester.tap(find.text('me_parent'.tr()));
      await settle(tester);
      await tester.enterText(find.byType(TextField), '${subject.state.gate}');
      await tester.pump();
      await tester.tap(find.text('common_continue'.tr()));
      await settle(tester);
      expect(subject.state.parentOpen, isTrue);
      expect(find.text('me_settings'.tr()), findsOneWidget);
      await tester.tap(find.text('me_lock'.tr()));
      await tester.pump();
      expect(find.text('me_settings'.tr()), findsNothing);
    });

    testLayouts('«تغيير الصف»: each grade by its name, kids mode said', (
      tester,
      layout,
    ) async {
      await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      await tester.tap(find.text('me_switch_track'.tr()));
      await settle(tester);
      await tester.tap(find.text('منهاج إيمار'));
      await settle(tester);
      await tester.tap(find.text('me_change_grade'.tr()));
      await settle(tester);

      final english = layout.locale.languageCode == 'en';
      expect(find.text(english ? 'Grade 1' : 'الأول'), findsOneWidget);
      expect(find.text(english ? 'Baccalaureate' : 'البكالوريا'), findsOne);
      final longest = find.text(english ? 'Baccalaureate' : 'البكالوريا');
      expect(
        tester.renderObject<RenderParagraph>(longest).didExceedMaxLines,
        isFalse,
      );
      // Emar's first three grades.
      expect(find.text('me_kids_mode'.tr()), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the medals: the last won and the next, then all of them', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);

      await tester.scrollUntilVisible(find.text('me_medals_all'.tr()), 200);
      // The profile's 1,240 points: past 1,000, on the way to 2,500.
      expect(
        find.bySemanticsLabel(
          RegExp(
            'me_medal_won'.tr(
              args: [
                'me_medal_xp'.tr(args: ['1,000']),
              ],
            ),
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('me_medals_all'.tr()));
      await settle(tester);
      expect(find.text('me_medals_note'.tr()), findsOneWidget);
      final medals = tester.widgetList<Medal>(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(Medal),
        ),
      );
      expect(medals, hasLength(8 + 7 + 7 + 8));
      expect(
        medals.where((m) => m.kind == MedalKind.points && m.won),
        hasLength(5),
      );
      semantics.dispose();
    });

    testWidgets('a child\'s medals say stars, with no numbers to read', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      // Tall enough for all three.
      await pump(tester, kids: true, size: const Size(375, 1400));
      final stars = profiles.profile.stars;
      expect(
        find.bySemanticsLabel(
          RegExp('^${RegExp.escape('me_kid_stars'.plural(stars))}. '),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'me_medal_progress'.tr(namedArgs: {'have': '$stars', 'next': '100'}),
        ),
        findsNothing,
      );
      await tester.ensureVisible(find.text('me_medals_all'.tr()));
      await settle(tester);
      await tester.tap(find.text('me_medals_all'.tr()));
      await settle(tester);
      expect(find.text('me_medals_note_kids'.tr()), findsOneWidget);
      semantics.dispose();
    });

    for (final kids in [false, true]) {
      testLayouts('every medal fits${kids ? ', a child\'s' : ''}', (
        tester,
        layout,
      ) async {
        await pump(
          tester,
          kids: kids,
          locale: layout.locale,
          size: layout.size,
          themeMode: layout.themeMode,
        );
        await tester.scrollUntilVisible(find.text('me_medals_all'.tr()), 200);
        await settle(tester);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('me_medals_all'.tr()));
        await settle(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testLayouts('the earlier tests stand under the last one', (
      tester,
      layout,
    ) async {
      await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      final earlier = find.text('me_tests_earlier'.tr());
      await tester.scrollUntilVisible(
        earlier,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);
      expect(earlier, findsOneWidget);
      expect(find.text('A1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testLayouts('every part fits', (tester, layout) async {
      for (final kids in [false, true]) {
        await pump(
          tester,
          kids: kids,
          locale: layout.locale,
          size: layout.size,
          themeMode: layout.themeMode,
        );
        expect(tester.takeException(), isNull);
        if (!kids) {
          for (var i = 0; i < 4; i++) {
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -600),
            );
            await settle(tester);
            expect(tester.takeException(), isNull);
          }
        }
      }
    });
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}
