import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/home/data/datasources/home_remote_data_source.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/lessons/data/datasources/level_maps.dart';
import 'package:englizia/features/lessons/data/datasources/unit_remote_data_source.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_http_adapter.dart';

Object? _body(String name) =>
    jsonDecode(File('test/fixtures/api/$name.json').readAsStringSync());

/// The dev server's map of A1, with A2 after it.
Map<String, Object?> _a1() =>
    asJsonMap(ApiClient.unwrap(_body('app_map_with_next_level')));

const _track = '01a1f24f-ea3e-7693-b3a7-a60061ac9a53';
const _a1Id = '01a1f24f-ea3e-7f94-9d61-e30272387f0a';
const _a2Id = '01a1f24f-ebef-7519-a415-a3b0ad9a3450';

/// The level [id] of the same track, in the same shape, with a unit of its
/// own.
Map<String, Object?> _level(String id, {String? next, String track = _track}) {
  final map = _a1();
  final unit = asJsonMap((map['units']! as List).first);
  return {
    ...map,
    'trackId': track,
    'level': {...asJsonMap(map['level']), 'id': id, 'nameAr': id},
    'nextLevel': next == null ? null : {'id': next, 'nameAr': next},
    'units': [
      {...unit, 'id': 'unit_$id'},
    ],
  };
}

void main() {
  late SettingsStorageService settings;
  late LevelMaps maps;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsStorageService(await SharedPreferences.getInstance());
    maps = LevelMaps(settings);
  });

  List<String?> before(Map<String, Object?> map) => [
    for (final kept in maps.before(map))
      kept.readMap('level')?.readString('id'),
  ];

  test('the levels before today’s, the first one first', () async {
    await maps.keep(_a1());
    await maps.keep(_level(_a2Id, next: 'b1'));
    final b1 = _level('b1', next: 'b2');
    await maps.keep(b1);

    expect(before(b1), [_a1Id, _a2Id]);
    expect(before(_level(_a2Id)), [_a1Id]);
    expect(before(_a1()), isEmpty);
  });

  test(
    'a level is before today’s only when it leads to it, in one track',
    () async {
      await maps.keep(_a1());
      // Moved to a level that A1 doesn't lead to.
      expect(before(_level('b1')), isEmpty);
      expect(before(_level(_a2Id, track: 'other')), isEmpty);
    },
  );

  test('two levels that name each other don’t go round for ever', () async {
    await maps.keep(_level('x', next: 'y'));
    await maps.keep(_level('y', next: 'x'));
    expect(before(_level('x', next: 'y')), ['y']);
  });

  test('all they hold is open', () async {
    await maps.keep(_a1());
    final kept = maps.before(_level(_a2Id)).single;
    final states = [
      for (final unit in kept.readList('units')!) ...[
        asJsonMap(unit)['state'],
        for (final lesson in asJsonMap(unit).readList('lessons')!)
          asJsonMap(lesson)['state'],
      ],
    ];
    expect(states, isNot(contains('locked')));
    // As the server sent it, for when it is today's again.
    expect(settings.levelMaps, contains('"locked"'));
  });

  test(
    'they are there after the app is closed, and go with the account',
    () async {
      await maps.keep(_a1());
      maps = LevelMaps(settings);
      expect(before(_level(_a2Id)), [_a1Id]);

      await settings.clearAccountData();
      maps = LevelMaps(settings);
      expect(before(_level(_a2Id)), isEmpty);
    },
  );

  test('signing out leaves nothing of them to the next account', () async {
    await maps.keep(_a1());
    await settings.clearAccountData();
    expect(before(_level(_a2Id)), isEmpty);
  });

  test('what can’t be read is no level', () async {
    await settings.setLevelMaps('{');
    expect(before(_level(_a2Id)), isEmpty);
    await maps.keep(_a1());
    expect(before(_level(_a2Id)), [_a1Id]);
  });

  test('a child’s map isn’t kept, and only so many are', () async {
    await maps.keep({..._a1(), 'kidsMode': true});
    expect(settings.levelMaps, isNull);
    for (var i = 0; i < 15; i++) {
      await maps.keep(_level('l$i', next: 'l${i + 1}'));
    }
    expect(before(_level('l15')), [for (var i = 3; i < 15; i++) 'l$i']);
  });

  group('from the server', () {
    late Map<String, FakeResponse> answers;
    late ApiClient client;

    FakeResponse map(Map<String, Object?> data) => FakeResponse(
      200,
      body: {...asJsonMap(_body('app_map_with_next_level')), 'data': data},
    );

    setUp(() {
      answers = {
        '/api/v1/app/enrollments': FakeResponse(
          200,
          body: _body('app_enrollments_one'),
        ),
        '/api/v1/app/me': FakeResponse(200, body: _body('app_me_guest')),
        '/api/v1/app/enrollments/$_track/map': map(_a1()),
      };
      client = ApiClient(
        Dio(BaseOptions(baseUrl: 'https://api.test'))
          ..httpClientAdapter = FakeHttpAdapter(
            (request) =>
                answers[request.path] ??
                const FakeResponse(
                  404,
                  body: {
                    'statusCode': 404,
                    'error': {'code': 'route.not_found'},
                  },
                ),
          ),
      );
    });

    Future<HomeSnapshot> home() async => (await HomeRemoteDataSourceImpl(
      client,
      maps: maps,
    ).getHome()).toEntity();

    test('the level left is over the new one, its units open', () async {
      final first = await home();
      expect(first.past, isEmpty);
      expect(first.level.next?.label, 'A2');

      answers['/api/v1/app/enrollments/$_track/map'] = map(
        _level(_a2Id, next: 'b1'),
      );
      final next = await home();
      expect(next.level.id, _a2Id);
      expect(next.units.single.id, 'unit_$_a2Id');
      final past = next.past.single;
      expect(past.level, first.level.ref);
      expect(past.units.map((unit) => unit.id), first.units.map((u) => u.id));
      expect(past.units.map((unit) => unit.status).toSet(), {
        UnitLessonStatus.open,
      });
      expect(past.units.last.lessons, isNotEmpty);
      expect(past.units.last.lockedBy, isNull);
      expect(past.done, isFalse);

      // Its lessons done on the phone make it done.
      final done = next.withPhone((_) => const LessonOnPhone(done: true));
      expect(done.past.single.done, isTrue);
    });

    test('a unit of a level left opens, and one of no level doesn’t', () async {
      final left = (await home()).units.last;
      answers['/api/v1/app/enrollments/$_track/map'] = map(_level(_a2Id));
      await home();

      final units = UnitRemoteDataSourceImpl(client, maps: maps);
      final unit = (await units.getUnit(left.id)).toEntity();
      expect(unit.id, left.id);
      expect(unit.title, left.title);
      expect(
        unit.lessons.map((lesson) => lesson.id),
        left.lessons.map((lesson) => lesson.id),
      );
      await expectLater(units.getUnit('no_unit'), throwsA(isA<ApiException>()));
    });
  });
}
