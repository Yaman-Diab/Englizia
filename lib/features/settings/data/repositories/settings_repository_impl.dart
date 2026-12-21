import 'dart:convert';

import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/result/guard.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/settings/data/datasources/settings_remote_data_source.dart';
import 'package:englizia/features/settings/data/models/effective_settings_model.dart';
import 'package:englizia/features/settings/data/models/reminder_rules_model.dart';
import 'package:englizia/features/settings/data/models/sign_in_ways_model.dart';
import 'package:englizia/features/settings/data/models/support_links_model.dart';
import 'package:englizia/features/settings/data/models/version_policy_model.dart';
import 'package:englizia/features/settings/domain/entities/effective_settings.dart';
import 'package:englizia/features/settings/domain/entities/reminder_rules.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:englizia/features/settings/domain/entities/support_links.dart';
import 'package:englizia/features/settings/domain/entities/version_policy.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';

final class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl(this._remote, this._storage);

  final SettingsRemoteDataSource _remote;
  final SettingsStorageService _storage;
  EffectiveSettingsModel? _loaded;
  Map<String, Object?>? _config;

  /// `system/config`, kept for the session once it came.
  Future<Map<String, Object?>> _systemConfig() async =>
      _config ??= await _remote.getSystemConfig();

  /// A response is kept for the session, so each screen that reads a setting
  /// does not fetch it again; a failure is retried by the next call.
  Future<Result<EffectiveSettingsModel>> _settings() async {
    if (_loaded case final settings?) return Ok(settings);
    final result = await guard(_remote.getSettings);
    if (result case Ok(:final value)) _loaded = value;
    return result;
  }

  @override
  Future<Result<EffectiveSettings>> getSettings() async {
    final settings = await _settings();
    if (settings case Err(:final failure)) return Err(failure);
    final result = await guard(() async => _loaded!.entity);
    // An incomplete response is fetched again by the next call.
    if (result is Err) _loaded = null;
    return result;
  }

  @override
  Future<Result<VersionPolicy>> getVersionPolicy({
    bool keptOnly = false,
  }) async {
    if (keptOnly) {
      return switch (_kept()) {
        final kept? => Ok(kept),
        null => const Err(UnknownFailure()),
      };
    }
    _config = null;
    switch (await guard(_systemConfig)) {
      case Ok(:final value):
        final policy = VersionPolicyModel.fromJson(value).entity;
        await _keep(policy);
        return Ok(policy);
      case Err(:final failure):
        final kept = _kept();
        return kept == null ? Err(failure) : Ok(kept);
    }
  }

  @override
  Future<Result<SupportLinks>> getSupportLinks() =>
      guard(() async => SupportLinksModel.fromJson(await _systemConfig()));

  @override
  Future<Result<ReminderRules>> getReminderRules() =>
      guard(() async => ReminderRulesModel.fromJson(await _systemConfig()));

  @override
  Future<Result<Duration>> getDownloadPeriod() => guard(() async {
    final days = (await _systemConfig()).readInt('videoDownloadDays');
    if (days == null || days <= 0) {
      throw const FormatException('No videoDownloadDays');
    }
    return Duration(days: days);
  });

  @override
  Future<Result<SignInWays>> getSignInWays({bool fresh = false}) {
    if (fresh) _config = null;
    return guard(() async => SignInWaysModel.fromJson(await _systemConfig()));
  }

  Future<void> _keep(VersionPolicy policy) async {
    try {
      await _storage.setVersionPolicy(
        jsonEncode(VersionPolicyModel(policy).toJson()),
      );
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping the versions failed');
    }
  }

  VersionPolicy? _kept() {
    final json = _storage.versionPolicy;
    if (json == null) return null;
    try {
      return VersionPolicyModel.fromJson(asJsonMap(jsonDecode(json))).entity;
    } on FormatException {
      return null;
    }
  }
}
