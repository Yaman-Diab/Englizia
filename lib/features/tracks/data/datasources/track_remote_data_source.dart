import 'dart:convert';

import 'package:englizia/core/config/system_config.dart';
import 'package:englizia/core/l10n/localized_text.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/server_unit.dart';
import 'package:englizia/features/tracks/data/datasources/enrollments_reader.dart';
import 'package:englizia/features/tracks/data/models/track_model.dart';
import 'package:englizia/features/tracks/data/models/track_unit_model.dart';
import 'package:englizia/features/tracks/domain/entities/track_join.dart';
import 'package:englizia/features/tracks/domain/entities/track_unit.dart';
import 'package:flutter/services.dart';

abstract interface class TrackRemoteDataSource {
  /// The tracks each onboarding audience leads to, from `system/config`,
  /// which needs no session: onboarding runs before the account exists.
  Future<List<TrackModel>> getOnboardingTracks();

  /// Every published track, for a learner with a session.
  Future<List<TrackModel>> getCatalog();

  /// The units of the level the learner is in, which must be [levelId] when
  /// it is given.
  Future<List<TrackUnitModel>> getUnits(String? levelId);

  Future<void> join(TrackJoin request);

  /// Makes a joined track the active one.
  Future<void> makeActive(String trackId);
}

final class TrackRemoteDataSourceImpl implements TrackRemoteDataSource {
  TrackRemoteDataSourceImpl(this._client, {SystemConfig? config})
    : _config = config ?? SystemConfig(_client);

  final ApiClient _client;
  final SystemConfig _config;

  @override
  Future<List<TrackModel>> getOnboardingTracks() async =>
      parseOnboarding(await _config.read());

  @override
  Future<List<TrackModel>> getCatalog() async =>
      parseCatalog(await _client.get(ApiEndpoints.tracks));

  /// The server has no call for a level's units: they are the active
  /// track's map's (the backend's answers of 2026-11-23, tracks.md 3).
  @override
  Future<List<TrackUnitModel>> getUnits(String? levelId) async {
    final trackId = await EnrollmentsReader(_client).activeTrackId();
    if (trackId == null) return const [];
    final map = asJsonMap(
      await _client.get(ApiEndpoints.levelMap(trackId), conditional: true),
    );
    if (levelId != null && map.readMap('level')?.readString('id') != levelId) {
      return const [];
    }
    return [
      for (final (i, unit) in mapUnits(map).indexed)
        if (unit.readString('id') case final id?)
          TrackUnitModel(
            TrackUnit(
              id: id,
              order: i + 1,
              // The server's unit has one name in two languages, and no
              // title of the book's beside it.
              title: '',
              topic: switch (unit.readString('titleAr')) {
                final ar? => LocalizedText(
                  ar: ar,
                  en: unit.readString('titleEn') ?? ar,
                ),
                null => null,
              },
            ),
          ),
    ];
  }

  /// `JoinTrackRequest`. A field the track doesn't take is null.
  @override
  Future<void> join(TrackJoin request) => _client.post(
    ApiEndpoints.enrollments,
    data: {
      'trackId': request.trackId,
      'start': request.start?.name,
      'levelId': request.levelId,
      'child': switch (request.child) {
        (:final name, :final age) => {'name': name, 'age': age},
        null => null,
      },
    },
  );

  @override
  Future<void> makeActive(String trackId) =>
      _client.put(ApiEndpoints.activeEnrollment(trackId));
}

/// Mock mode (`env/mock.json`): example responses in the server's shape,
/// read from the bundled assets the tests also use. Units are deleted once
/// their endpoint exists (docs/STATUS.md).
final class TrackFakeDataSource implements TrackRemoteDataSource {
  const TrackFakeDataSource(
    this._bundle, {
    this.latency = const Duration(milliseconds: 400),
  });

  /// `system/config`, shared with the settings' mock.
  static const configAsset = 'assets/mock/settings/system_config.json';
  static const catalogAsset = 'assets/mock/tracks/catalog.json';

  /// Units of the levels that have their own example; any other level
  /// gets [defaultUnitsAsset].
  static const levelsWithUnits = {'lvl_gen_prea1', 'lvl_emar_07'};
  static String unitsAsset(String levelId) => levelsWithUnits.contains(levelId)
      ? 'assets/mock/tracks/units_$levelId.json'
      : defaultUnitsAsset;
  static const defaultUnitsAsset = 'assets/mock/tracks/units_default.json';

  final AssetBundle _bundle;

  /// Lets loading states show in demos as they would on a real network.
  final Duration latency;

  Future<Object?> _read(String asset) async {
    await Future<void>.delayed(latency);
    return ApiClient.unwrap(jsonDecode(await _bundle.loadString(asset)));
  }

  @override
  Future<List<TrackModel>> getOnboardingTracks() async =>
      parseOnboarding(await _read(configAsset));

  @override
  Future<List<TrackModel>> getCatalog() async =>
      parseCatalog(await _read(catalogAsset));

  @override
  Future<List<TrackUnitModel>> getUnits(String? levelId) async =>
      parseUnits(await _read(unitsAsset(levelId ?? '')));

  /// The bundled profile and home stay as they are.
  @override
  Future<void> join(TrackJoin request) => Future<void>.delayed(latency);

  @override
  Future<void> makeActive(String trackId) => Future<void>.delayed(latency);
}

/// `SystemConfigDto.onboarding`: the tracks by audience, in that order.
/// An audience the app doesn't know leaves its tracks unsuggested.
List<TrackModel> parseOnboarding(Object? data) {
  final groups = asJsonMap(data).readList('onboarding');
  if (groups == null) {
    throw FormatException('Expected the onboarding tracks, got $data');
  }
  final tracks = <TrackModel>[];
  for (final item in groups) {
    final group = asJsonMap(item);
    final audience = TrackModel.audienceOf(group.readString('audience'));
    for (final track in group.readList('tracks') ?? const []) {
      tracks.add(
        TrackModel.fromJson(
          asJsonMap(track),
          order: tracks.length,
          audience: audience,
        ),
      );
    }
  }
  return tracks;
}

/// `ListDataOfTrackCatalogItemDto`: the tracks under `items`.
List<TrackModel> parseCatalog(Object? data) =>
    switch (asJsonMap(data).readList('items')) {
      final items? => [
        for (final (index, item) in items.indexed)
          TrackModel.fromJson(asJsonMap(item), order: index),
      ],
      null => throw FormatException('Expected a list of tracks, got $data'),
    };

List<TrackUnitModel> parseUnits(Object? data) => switch (data) {
  final List<Object?> items => [
    for (final item in items) TrackUnitModel.fromJson(asJsonMap(item)),
  ],
  _ => throw FormatException('Expected a list of units, got $data'),
};
