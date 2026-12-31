import 'dart:convert';

import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/models/server_unit.dart';

/// The last map of each level the learner was in on this phone. The server
/// gives the map of today's level alone, and still opens and counts a lesson
/// of one before it, so this is how the path goes back to them, until it
/// lists them itself (docs/STATUS.md D-194).
final class LevelMaps {
  LevelMaps(this._settings);

  final SettingsStorageService _settings;

  /// The phone's own bound, over every track.
  static const _most = 12;

  /// What [_kept] read, and what it was read from: another account's sign-in
  /// clears the storage, and with it this.
  Map<String, Object?> _maps = const {};
  String? _from;

  Map<String, Object?> get _kept {
    final saved = _settings.levelMaps;
    if (saved == null) return const {};
    if (saved == _from) return _maps;
    _from = saved;
    try {
      return _maps = asJsonMap(jsonDecode(saved));
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Kept level maps unreadable');
      return _maps = const {};
    }
  }

  /// Keeps [map], as the server just sent it, for when its level is behind.
  /// A child's home has one level: none is kept.
  Future<void> keep(Map<String, Object?> map) async {
    final id = map.readMap('level')?.readString('id');
    if (id == null || (map.readBool('kidsMode') ?? false)) return;
    final kept = _kept;
    if (jsonEncode(kept[id]) == jsonEncode(map)) return;
    // Newest last; the oldest go first.
    final all = {...kept}
      ..remove(id)
      ..[id] = map;
    final over = all.length - _most;
    if (over > 0) all.keys.take(over).toList().forEach(all.remove);
    try {
      await _settings.setLevelMaps(jsonEncode(all));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping a level map failed');
    }
  }

  /// The levels before [map]'s, the first one first: each names the one after
  /// it. All they hold is open.
  List<Map<String, Object?>> before(Map<String, Object?> map) {
    final track = map.readString('trackId');
    final chain = <Map<String, Object?>>[];
    final seen = <String>{};
    var id = map.readMap('level')?.readString('id');
    while (id != null) {
      seen.add(id);
      final found = _kept.values
          .whereType<Map<String, Object?>>()
          .where(
            (kept) =>
                kept.readString('trackId') == track &&
                kept.readMap('nextLevel')?.readString('id') == id,
          )
          .firstOrNull;
      id = found?.readMap('level')?.readString('id');
      if (found == null || seen.contains(id)) break;
      chain.insert(0, _opened(found));
    }
    return chain;
  }

  /// The kept map that has the unit [unitId], or null.
  Map<String, Object?>? holding(String unitId) {
    for (final kept in _kept.values.whereType<Map<String, Object?>>()) {
      if (mapUnits(kept).any((unit) => unit.readString('id') == unitId)) {
        return _opened(kept);
      }
    }
    return null;
  }

  static Map<String, Object?> _opened(Map<String, Object?> map) {
    Map<String, Object?> open(Map<String, Object?> item) => {
      ...item,
      if (item.readString('state') == 'locked') 'state': 'unlocked',
    };
    return {
      ...map,
      'units': [
        for (final unit in mapUnits(map))
          {
            ...open(unit),
            'lessons': [
              for (final lesson in unit.readList('lessons') ?? const [])
                if (lesson is Map) open(lesson.cast()),
            ],
          },
      ],
    };
  }
}
