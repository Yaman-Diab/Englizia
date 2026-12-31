import 'dart:convert';

import 'package:englizia/core/config/system_config.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/settings/data/models/effective_settings_model.dart';
import 'package:flutter/services.dart';

abstract interface class SettingsRemoteDataSource {
  Future<EffectiveSettingsModel> getSettings();

  /// `SystemConfigDto` for this phone's platform (the `X-Platform` header);
  /// [fresh] asks the server now.
  Future<Map<String, Object?>> getSystemConfig({bool fresh = false});
}

final class SettingsRemoteDataSourceImpl implements SettingsRemoteDataSource {
  const SettingsRemoteDataSourceImpl(
    this._config, {
    required AssetBundle bundled,
  }) : _bundled = bundled;

  /// The settings the app keeps for what the panel doesn't send; in every
  /// build, unlike `assets/mock/`.
  static const bundledAsset = 'assets/settings/effective.json';

  final SystemConfig _config;

  /// Where the bundled settings are read from.
  final AssetBundle _bundled;

  /// The server has no effective settings and won't (the backend, 2026-12-15):
  /// what the panel sets is in `system/config`, read into the bundled ones'
  /// place, and the rest (the challenge's question) the panel doesn't edit,
  /// so it stays the app's (docs/api/settings.md).
  @override
  Future<EffectiveSettingsModel> getSettings() async {
    final json = asJsonMap(
      ApiClient.unwrap(jsonDecode(await _bundled.loadString(bundledAsset))),
    );
    final config = await getSystemConfig();
    final motivation = json.readMap('motivation');
    if (motivation != null) {
      if (config.readInt('averageLessonMinutes') case final minutes?
          when minutes > 0) {
        motivation['averageLessonMinutes'] = minutes;
      }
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
    _retimed(json.readMap('notifications'), config.readMap('reminderTimes'));
    _reworded(
      json.readMap('notifications')?.readMap('dailyReminder'),
      config.readMap('notifications')?.readMap('goalReminder'),
    );
    return EffectiveSettingsModel.fromJson(json);
  }

  /// Puts the panel's three times ([times], `{morning, noon, evening,
  /// default}`) in the bundled ones' place in [notifications]: all of them, or
  /// none when one is missing.
  static void _retimed(
    Map<String, Object?>? notifications,
    Map<String, Object?>? times,
  ) {
    if (notifications == null || times == null) return;
    final presets = [
      for (final slot in const ['morning', 'noon', 'evening'])
        if (times.readString(slot) case final time?)
          {'slot': slot, 'time': time},
    ];
    if (presets.length < 3) return;
    notifications['reminderTimes'] = presets;
    if (times.readString('default') case final chosen?) {
      notifications['defaultReminderSlot'] = chosen;
    }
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
  Future<Map<String, Object?>> getSystemConfig({bool fresh = false}) =>
      _config.read(fresh: fresh);
}

/// Mock mode (`env/mock.json`): the contract's example from the bundled
/// asset the tests also use. Deleted once the endpoint is confirmed.
final class SettingsFakeDataSource implements SettingsRemoteDataSource {
  const SettingsFakeDataSource(
    this._bundle, {
    this.latency = const Duration(milliseconds: 400),
  });

  static const asset = SettingsRemoteDataSourceImpl.bundledAsset;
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
  Future<Map<String, Object?>> getSystemConfig({bool fresh = false}) async {
    await Future<void>.delayed(latency);
    final body = jsonDecode(await _bundle.loadString(configAsset));
    return asJsonMap(ApiClient.unwrap(body));
  }
}
