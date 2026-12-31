import 'dart:async';
import 'dart:convert';

import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';

/// `system/config`, what the panel sets for every learner: asked for once by
/// all who read it, kept on the phone for when the server can't be reached,
/// and asked again behind the screens once it is old (FR-A1-04, NFR-10).
final class SystemConfig {
  SystemConfig(
    this._client, {
    SettingsStorageService? storage,
    DateTime Function()? now,
  }) : _storage = storage,
       _now = now ?? DateTime.now;

  /// A change in the panel reaches an app that stays open after this long.
  static const _goodFor = Duration(minutes: 10);

  final ApiClient _client;
  final SettingsStorageService? _storage;
  final DateTime Function() _now;

  Map<String, Object?>? _answer;
  DateTime? _answeredAt;
  Future<Map<String, Object?>>? _asking;

  /// The server's answer of this run, else a new one, else the last this phone
  /// had. [fresh] asks now, whatever is known. Throws only with none at all.
  Future<Map<String, Object?>> read({bool fresh = false}) async {
    if (_answer case final answer? when !fresh) {
      if (_now().difference(_answeredAt!) > _goodFor) {
        unawaited(_ask().then<void>((_) {}, onError: (_) {}));
      }
      return answer;
    }
    try {
      return await _ask();
    } on Exception {
      final last = known;
      if (last == null) rethrow;
      return last;
    }
  }

  /// The last answer this phone had, with nothing asked; null with none.
  Map<String, Object?>? get known => _answer ?? _kept();

  Future<Map<String, Object?>> _ask() =>
      _asking ??= _fetch().whenComplete(() => _asking = null);

  Future<Map<String, Object?>> _fetch() async {
    final answer = asJsonMap(
      await _client.get(
        ApiEndpoints.systemConfig,
        options: ApiClient.publicOptions,
      ),
    );
    _answer = answer;
    _answeredAt = _now();
    try {
      await _storage?.setSystemConfig(jsonEncode(answer));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping the settings failed');
    }
    return answer;
  }

  Map<String, Object?>? _kept() {
    final json = _storage?.systemConfig;
    if (json == null) return null;
    try {
      return asJsonMap(jsonDecode(json));
    } on FormatException {
      return null;
    }
  }
}
