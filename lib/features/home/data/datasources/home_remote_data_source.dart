import 'dart:convert';

import 'package:englizia/core/config/system_config.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/api_status_codes.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/progress/learner_day.dart';
import 'package:englizia/core/progress/level_features.dart';
import 'package:englizia/features/home/data/datasources/home_mock_scenarios.dart';
import 'package:englizia/features/home/data/models/home_model.dart';
import 'package:englizia/features/home/data/models/server_home.dart';
import 'package:englizia/features/lessons/data/datasources/level_maps.dart';
import 'package:englizia/features/lessons/data/datasources/panel_config.dart';
import 'package:englizia/features/lessons/data/models/server_unit.dart';
import 'package:englizia/features/me/data/datasources/profile_remote_data_source.dart';
import 'package:englizia/features/tracks/data/datasources/enrollments_reader.dart';
import 'package:flutter/services.dart';

abstract interface class HomeRemoteDataSource {
  Future<HomeModel> getHome();
}

final class HomeRemoteDataSourceImpl implements HomeRemoteDataSource {
  HomeRemoteDataSourceImpl(
    this._client, {
    LearnerDay? day,
    SystemConfig? config,
    LevelFeatures? features,
    LevelMaps? maps,
  }) : _day = day,
       _features = features,
       _maps = maps,
       _panel = PanelConfig(config ?? SystemConfig(_client));

  final ApiClient _client;
  final PanelConfig _panel;
  final LevelFeatures? _features;

  /// The levels the learner has been through on this phone.
  final LevelMaps? _maps;

  /// The server's last word of the day and the streak, from any reply.
  final LearnerDay? _day;

  /// The summary home last showed, with the account's turn it was of and
  /// how much the server had said of the day by then.
  ({Map<String, Object?> json, int epoch, int said})? _summary;

  /// The server has no call for home: it is put together from the account,
  /// the joined tracks, the active track's map, today with its week and
  /// what is due for review (docs/api/home.md). Today, the week and the
  /// streak aren't asked for when a reply has said them since home last
  /// showed them ([_followed]).
  @override
  Future<HomeModel> getHome() async {
    final enrollments = await EnrollmentsReader(_client).all();
    final active = EnrollmentsReader.activeOf(enrollments);
    final trackId = active?.readString('trackId');
    if (active == null || trackId == null) {
      // An account made by signing in has no plan yet: there is no home to
      // draw, and it is led to onboarding's steps (ADR 23).
      throw const ApiException(
        statusCode: ApiStatusCodes.notFound,
        code: ApiErrorCodes.noTrackJoined,
      );
    }
    final aiOn = _panel.conversationsOn();
    final riskHours = _panel.streakRiskHours();
    final followed = _followed();
    final [me, map, review, summary, profile] = await Future.wait([
      _client.get(ApiEndpoints.me),
      _client.get(ApiEndpoints.levelMap(trackId), conditional: true),
      _aside(ApiEndpoints.reviewToday),
      if (followed != null)
        Future<Object?>.value(followed)
      else
        _aside(ApiEndpoints.progressSummary),
      _aside(ApiEndpoints.profile),
    ]);
    final level = asJsonMap(map);
    await _maps?.keep(level);
    final past = _maps?.before(level) ?? const [];
    for (final map in [...past, level]) {
      tellFeatures(_features, map);
    }
    if (_day case final day? when summary != null) {
      _summary = (json: asJsonMap(summary), epoch: day.epoch, said: day.said);
    }
    return HomeModel(
      homeFromServer(
        me: asJsonMap(me),
        enrollments: enrollments,
        map: level,
        past: past,
        placement: (active.readBool('placementPending') ?? false)
            ? await _placement(trackId)
            : null,
        review: review == null ? null : asJsonMap(review),
        summary: summary == null ? null : asJsonMap(summary),
        profile: profile == null ? null : asJsonMap(profile),
        aiOn: await aiOn,
        streakRiskHours: await riskHours,
      ),
    );
  }

  /// The last summary, moved on to the day and the streak a reply has
  /// said since: what the phone sent moved them, and the server answered
  /// with where they stand. Null when nothing was said since (another
  /// phone may have moved them), or when the reply can't stand for a
  /// summary: it is asked.
  Map<String, Object?>? _followed() {
    final day = _day;
    final last = _summary;
    final today = day?.today;
    if (day == null ||
        last == null ||
        today == null ||
        last.epoch != day.epoch ||
        last.said == day.said) {
      return null;
    }
    return summaryAfter(last.json, today: today, streak: day.streak);
  }

  /// A part home shows without: the day's review, today with the week and
  /// the streak, the count of every lesson done.
  Future<Object?> _aside(String path) async {
    try {
      return await _client.get(path);
    } on ApiException {
      return null;
    } on NetworkException {
      return null;
    }
  }

  /// The test's state, for its card. Home shows without it.
  Future<Map<String, Object?>?> _placement(String trackId) async {
    try {
      return asJsonMap(
        await _client.get(ApiEndpoints.placement, query: {'trackId': trackId}),
      );
    } on ApiException {
      return null;
    } on NetworkException {
      return null;
    }
  }
}

/// The mock server, with what the dev page and the cubit's clock reach.
abstract interface class HomeMockControls implements HomeRemoteDataSource {
  HomeMockScenario get scenario;
  set scenario(HomeMockScenario value);

  DateTime now();
}

/// Mock mode (`env/mock.json`): the bundled home of the active enrollment,
/// its week moved to this one, played as the design's [scenario]. It acts as
/// the server would: a lesson completed on the phone becomes done, its
/// minutes count today, the streak grows when the goal is reached, and a unit
/// finished opens the next. Deleted once the endpoint is confirmed.
final class HomeFakeDataSource implements HomeMockControls {
  HomeFakeDataSource(
    this._bundle, {
    required Future<String?> Function() activeEnrollmentId,
    required bool Function(String lessonId) completedOnPhone,
    this.kids = false,
    this.latency = const Duration(milliseconds: 600),
    DateTime Function()? now,
  }) : _activeEnrollmentId = activeEnrollmentId,
       _completedOnPhone = completedOnPhone,
       _now = now ?? DateTime.now;

  static const generalAsset = 'assets/mock/home/home_general.json';
  static const emarAsset = 'assets/mock/home/home_emar.json';
  static const kidsAsset = 'assets/mock/home/home_kids.json';

  /// How long the [HomeMockScenario.slow] load takes.
  static const slowLatency = Duration(seconds: 6);

  final AssetBundle _bundle;
  final Future<String?> Function() _activeEnrollmentId;
  final bool Function(String lessonId) _completedOnPhone;
  final bool kids;
  final Duration latency;
  final DateTime Function() _now;

  /// Each asset's home as the mock server holds it now.
  final _homes = <String, Map<String, Object?>>{};

  /// The lessons already counted, so one done twice counts once.
  final _counted = <String, Set<String>>{};
  var _calls = 0;
  var _scenario = HomeMockScenario.general;

  @override
  HomeMockScenario get scenario => _scenario;

  /// Starts [value] afresh, for every track.
  @override
  set scenario(HomeMockScenario value) {
    _scenario = value;
    _homes.clear();
    _counted.clear();
    _calls = 0;
  }

  /// The scenario's clock: the evening for [HomeMockScenario.atRisk].
  @override
  DateTime now() {
    final now = _now();
    return _scenario == HomeMockScenario.atRisk
        ? DateTime(now.year, now.month, now.day, 19, 30)
        : now;
  }

  @override
  Future<HomeModel> getHome() async {
    await Future<void>.delayed(
      _scenario == HomeMockScenario.slow ? slowLatency : latency,
    );
    _calls++;
    switch (_scenario) {
      case HomeMockScenario.offline || HomeMockScenario.offlineEmpty:
        throw const NetworkException('connectionError');
      case HomeMockScenario.refreshFails when _calls > 1:
        throw const ApiException(statusCode: 500);
      default:
        break;
    }
    final asset = await _assetOf();
    final home = _homes[asset] ??= applyScenario(
      await _load(asset),
      _scenario,
      now(),
    );
    _serve(home, _counted.putIfAbsent(asset, () => {}));
    return HomeModel(copyJson(home));
  }

  Future<String> _assetOf() async {
    if (kids) return kidsAsset;
    return switch (await _activeEnrollmentId()) {
      'enr_emar' => emarAsset,
      'enr_kids' => kidsAsset,
      _ => generalAsset,
    };
  }

  Future<Map<String, Object?>> _load(String asset) async {
    final body = jsonDecode(await _bundle.loadString(asset));
    return ProfileFakeDataSource.moveToToday(
      asJsonMap(ApiClient.unwrap(body)),
      now(),
    );
  }

  /// What the server would have done with the lessons completed since.
  void _serve(Map<String, Object?> home, Set<String> counted) {
    final units = [
      for (final item in home.readList('units') ?? const <Object?>[])
        asJsonMap(item),
    ];
    final current = units.indexWhere((unit) => unit['status'] == 'current');
    if (current < 0) return;
    final lessons = [
      for (final item
          in units[current].readList('lessons') ?? const <Object?>[])
        asJsonMap(item),
    ];
    for (final lesson in lessons) {
      final id = lesson.readString('id');
      if (id == null || lesson['done'] == true) continue;
      if (counted.contains(id) || !_completedOnPhone(id)) continue;
      counted.add(id);
      lesson['done'] = true;
      lesson.remove('resume');
      _count(home, lesson.readInt('minutes') ?? 0);
      final cards = home.readMap('cards');
      if (cards?.readMap('levelCheck')?.readString('lessonId') == id) {
        cards!.remove('levelCheck');
      }
    }
    if (lessons.isEmpty || lessons.any((lesson) => lesson['done'] != true)) {
      return;
    }
    if (current + 1 < units.length) {
      moveCurrentUnit(home, current + 1);
    } else {
      moveCurrentUnit(home, units.length);
      (home['level']! as Map<String, Object?>)['completed'] = true;
    }
  }

  /// One more lesson done today: its minutes, and the streak if the goal is
  /// reached by them.
  void _count(Map<String, Object?> home, int minutes) {
    if (home.readMap('learner') case final learner?) {
      learner['lessonsDone'] = (learner.readInt('lessonsDone') ?? 0) + 1;
    }
    final week = home.readMap('week');
    final days = week?.readList('days');
    final today = week?.readInt('today');
    final goal = week?.readInt('goalMinutes') ?? 0;
    if (days == null || today == null || today >= days.length) return;
    final day = asJsonMap(days[today]);
    final before = day.readInt('minutes') ?? 0;
    day['minutes'] = before + minutes;
    final streak = home.readMap('streak');
    if (streak == null || before >= goal || before + minutes < goal) return;
    final current = (streak.readInt('current') ?? 0) + 1;
    streak['current'] = current;
    if ((streak.readInt('longest') ?? 0) < current) streak['longest'] = current;
  }
}
