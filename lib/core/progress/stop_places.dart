import 'dart:convert';

import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:equatable/equatable.dart';

/// Where the learner stopped in something left half done.
final class StopPlace extends Equatable {
  const StopPlace({
    this.step = 0,
    this.right = 0,
    this.won = 0,
    this.seconds = 0,
    this.lines = const [],
  });

  /// The screen, or the sentence, to open at.
  final int step;

  /// Questions right at the first try, and the stars won, up to it.
  final int right;
  final int won;

  /// The time spent up to it.
  final int seconds;

  /// What the learner said in a written conversation, in order.
  final List<String> lines;

  @override
  List<Object?> get props => [step, right, won, seconds, lines];
}

/// The places left half done on this phone, for this account (FR-A23-01). One
/// left in an older version of its content is no place in the new one.
final class StopPlaces {
  const StopPlaces(this._settings);

  final SettingsStorageService _settings;

  /// The oldest are forgotten past this many.
  static const _most = 40;

  Map<String, Object?> _all() {
    final json = _settings.stopPlaces;
    if (json == null) return {};
    try {
      return asJsonMap(jsonDecode(json));
    } on FormatException {
      return {};
    }
  }

  StopPlace? of(String id, {required String version}) {
    final place = _all().readMap(id);
    if (place == null || place['version'] != version) return null;
    return StopPlace(
      step: place.readInt('step') ?? 0,
      right: place.readInt('right') ?? 0,
      won: place.readInt('won') ?? 0,
      seconds: place.readInt('seconds') ?? 0,
      lines: [
        for (final line in place.readList('lines') ?? const <Object?>[])
          if (line is String) line,
      ],
    );
  }

  Future<void> keep(String id, StopPlace place, {required String version}) {
    final all = _all()..remove(id);
    all[id] = {
      'version': version,
      'step': place.step,
      'right': place.right,
      'won': place.won,
      'seconds': place.seconds,
      'lines': place.lines,
    };
    while (all.length > _most) {
      all.remove(all.keys.first);
    }
    return _write(all);
  }

  Future<void> forget(String id) async {
    final all = _all();
    if (all.containsKey(id)) await _write(all..remove(id));
  }

  Future<void> _write(Map<String, Object?> all) async {
    try {
      await _settings.setStopPlaces(jsonEncode(all));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping a stopping place failed');
    }
  }
}
