import 'dart:convert';

import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/settings/data/models/effective_settings_model.dart';
import 'package:flutter/services.dart';

abstract interface class SettingsRemoteDataSource {
  Future<EffectiveSettingsModel> getSettings();

  /// `SystemConfigDto` for this phone's platform (the `X-Platform` header).
  Future<Map<String, Object?>> getSystemConfig();
}

final class SettingsRemoteDataSourceImpl implements SettingsRemoteDataSource {
  const SettingsRemoteDataSourceImpl(
    this._client, {
    required AssetBundle bundled,
  }) : _bundled = bundled;

  final ApiClient _client;

  /// Where the bundled settings are read from.
  final AssetBundle _bundled;

  /// The server has no effective settings and won't (the backend, 2026-12-15):
  /// what the panel sets is in `system/config`, read into the bundled ones'
  /// place, and the rest (a lesson's length, the challenge's question, the
  /// reminder's times) the panel doesn't edit, so it stays the app's
  /// (docs/api/settings.md).
  @override
  Future<EffectiveSettingsModel> getSettings() async {
    final json = asJsonMap(
      ApiClient.unwrap(
        jsonDecode(await _bundled.loadString(SettingsFakeDataSource.asset)),
      ),
    );
    // The bundled file turns downloads on for the mock's own lessons. The
    // server has no call for a lesson's files yet (docs/api/downloads.md), so
    // against it nothing about downloads shows.
    json.remove('downloads');
    final config = await getSystemConfig();
    final motivation = json.readMap('motivation');
    if (motivation != null) {
      _offered(
        motivation,
        config.readList('dailyGoalOptions'),
        options: 'dailyGoalOptions',
        value: 'minutes',
        byDefault: 'defaultDailyGoal',
      );
      _offered(
        motivation,
        config.readList('streakGoalOptions'),
        options: 'challengeOptions',
        value: 'days',
        byDefault: 'defaultChallenge',
      );
    }
    _reworded(
      json.readMap('notifications')?.readMap('dailyReminder'),
      config.readMap('notifications')?.readMap('goalReminder'),
    );
    return EffectiveSettingsModel.fromJson(json);
  }

  static final _place = RegExp(r'\{[^{}]*\}');

  /// Puts the panel's words for the daily reminder ([words]) in the bundled
  /// [reminder]'s place, those it has.
  static void _reworded(
    Map<String, Object?>? reminder,
    Map<String, Object?>? words,
  ) {
    if (reminder == null || words == null) return;
    for (final text in const ['title', 'body']) {
      final arabic = words.readString('${text}Ar');
      if (arabic == null || arabic.isEmpty) continue;
      final english = words.readString('${text}En');
      reminder[text] = {
        // The one place the text has is the goal's, named in Arabic there.
        'ar': arabic.replaceAll(_place, '{minutes}'),
        'en': english == null || english.isEmpty ? arabic : english,
      };
    }
  }

  /// Puts what `system/config` offers ([offered], each `{value, labelAr,
  /// isDefault}`) in the bundled [motivation]'s place: its values, its
  /// Arabic names and its default, and their English names (`labelEn`).
  /// Without one a bundled option of the same value lends its own, and any
  /// other shows the Arabic. An older config's options, with no names, only limit the
  /// bundled ones.
  static void _offered(
    Map<String, Object?> motivation,
    List<Object?>? offered, {
    required String options,
    required String value,
    required String byDefault,
  }) {
    final config = [
      for (final option in offered ?? const <Object?>[])
        if (option is Map && option[value] is int)
          option.cast<String, Object?>(),
    ];
    if (config.isEmpty) return;
    final bundled = {
      for (final option in motivation.readList(options) ?? const <Object?>[])
        if (option is Map) option[value]: option.cast<String, Object?>(),
    };
    motivation[options] = [
      for (final option in config)
        if (option.readString('labelAr') case final name?)
          {
            value: option[value],
            'label': {
              'ar': name,
              'en':
                  option.readString('labelEn') ??
                  bundled[option[value]]?.readMap('label')?['en'] ??
                  name,
            },
          }
        else
          ?bundled[option[value]],
    ];
    final chosen = config
        .where((option) => option.readBool('isDefault') ?? false)
        .firstOrNull;
    if (chosen != null) motivation[byDefault] = chosen[value];
  }

  @override
  Future<Map<String, Object?>> getSystemConfig() async => asJsonMap(
    await _client.get(
      ApiEndpoints.systemConfig,
      options: ApiClient.publicOptions,
    ),
  );
}

/// Mock mode (`env/mock.json`): the contract's example from the bundled
/// asset the tests also use. Deleted once the endpoint is confirmed.
final class SettingsFakeDataSource implements SettingsRemoteDataSource {
  const SettingsFakeDataSource(
    this._bundle, {
    this.latency = const Duration(milliseconds: 400),
  });

  static const asset = 'assets/mock/settings/effective.json';
  static const configAsset = 'assets/mock/settings/system_config.json';

  final AssetBundle _bundle;
  final Duration latency;

  @override
  Future<EffectiveSettingsModel> getSettings() async {
    await Future<void>.delayed(latency);
    final body = jsonDecode(await _bundle.loadString(asset));
    return EffectiveSettingsModel.fromJson(asJsonMap(ApiClient.unwrap(body)));
  }

  @override
  Future<Map<String, Object?>> getSystemConfig() async {
    await Future<void>.delayed(latency);
    final body = jsonDecode(await _bundle.loadString(configAsset));
    return asJsonMap(ApiClient.unwrap(body));
  }
}
