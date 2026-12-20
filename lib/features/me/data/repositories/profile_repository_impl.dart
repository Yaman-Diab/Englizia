import 'dart:convert';

import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/result/guard.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/core/storage/token_storage.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/me/data/datasources/profile_remote_data_source.dart';
import 'package:englizia/features/me/data/models/account_deletion_model.dart';
import 'package:englizia/features/me/data/models/account_ways_model.dart';
import 'package:englizia/features/me/data/models/profile_model.dart';
import 'package:englizia/features/me/domain/entities/account_deletion.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';

final class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(
    this._remote, {
    required SettingsStorageService settings,
    required TokenStorage tokens,
    this.devicePlatform,
    this.onPreferencesSaved,
  }) : _settings = settings,
       _tokens = tokens;

  final ProfileRemoteDataSource _remote;
  final SettingsStorageService _settings;
  final TokenStorage _tokens;

  /// The server's `DevicePlatform` for this phone, or null when it has none.
  final String? devicePlatform;

  /// Hears the preferences the server took, for the phone's reminders.
  final void Function(Preferences preferences)? onPreferencesSaved;

  @override
  Profile? get keptProfile {
    final saved = _settings.profile;
    if (saved == null) return null;
    try {
      return ProfileModel(asJsonMap(jsonDecode(saved))).toEntity();
    } on FormatException catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Kept profile unreadable');
      return null;
    }
  }

  @override
  Future<Result<Profile>> getProfile() => guard(() async {
    final model = await _remote.getProfile();
    final profile = model.toEntity();
    try {
      await _settings.setProfile(jsonEncode(model.json));
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Keeping the profile failed');
    }
    return profile;
  });

  @override
  Future<Result<void>> rename(String name) => guard(() => _remote.rename(name));

  @override
  Future<Result<void>> switchTrack(String trackId) =>
      _leavingMap(() => _remote.switchTrack(trackId));

  @override
  Future<Result<void>> changeLevel(String trackId, String levelId) =>
      _leavingMap(() => _remote.changeLevel(trackId, levelId));

  /// The home kept on the phone is the map of the track and level left: it
  /// goes once the server has changed them, so none shows the old map under
  /// the new name, with no connection or after a read that failed.
  Future<Result<void>> _leavingMap(Future<void> Function() change) =>
      guard(() async {
        await change();
        try {
          await _settings.removeHome();
        } catch (error, stackTrace) {
          AppLogger.error(error, stackTrace, 'Dropping the kept home failed');
        }
      });

  /// `/app/me` read once for those who ask at the same time (the settings
  /// read the preferences and the ways together).
  Future<Map<String, Object?>>? _readingMe;

  Future<Map<String, Object?>> _me() => _readingMe ??= _remote
      .getPreferences()
      .whenComplete(() => _readingMe = null);

  @override
  Future<Result<Preferences>> getPreferences() => guard(() async {
    final preferences = ProfileModel.preferences(await _me());
    if (preferences == null) {
      throw const FormatException('Preferences without a goal');
    }
    return preferences;
  });

  @override
  Future<Result<void>> savePreferences(Preferences preferences) =>
      guard(() async {
        await _remote.savePreferences(
          ProfileModel.preferencesToJson(preferences),
        );
        onPreferencesSaved?.call(preferences);
      });

  @override
  Future<Result<void>> changePassword({
    required String current,
    required String next,
  }) => guard(() async {
    final tokens = await _remote.changePassword(
      current: current,
      next: next,
      deviceId: _settings.deviceId,
      platform: devicePlatform,
    );
    // The server ends the account's sessions, this phone's own included, and
    // answers with the one to carry on with.
    if (tokens == null) return;
    await _tokens.write(tokens);
    if (tokens.deviceId case final id? when id != _settings.deviceId) {
      await _settings.setDeviceId(id);
    }
  });

  @override
  Future<Result<AccountWays>> getAccountWays() =>
      guard(() async => AccountWaysModel.fromUser(await _me()));

  @override
  Future<Result<AccountWays>> linkGoogle(
    String idToken,
    AccountProof confirm,
  ) => _ways(
    () => _remote.linkSignInMethod(
      AccountWaysModel.provider(SignInMethod.google),
      {'idToken': idToken, 'confirm': AccountProofModel.toJson(confirm)},
    ),
  );

  @override
  Future<Result<AccountWays>> linkTelegram(
    TelegramProof telegram,
    AccountProof confirm,
  ) => _ways(
    () => _remote.linkSignInMethod(
      AccountWaysModel.provider(SignInMethod.telegram),
      {'secret': telegram.secret, 'confirm': AccountProofModel.toJson(confirm)},
    ),
  );

  @override
  Future<Result<AccountWays>> unlink(SignInMethod way, AccountProof confirm) =>
      _ways(
        () => _remote.unlinkSignInMethod(AccountWaysModel.provider(way), {
          'confirm': AccountProofModel.toJson(confirm),
        }),
      );

  @override
  Future<Result<AccountWays>> addPassword(
    String password,
    AccountProof confirm,
  ) => _ways(
    () => _remote.addPassword({
      'newPassword': password,
      'confirm': AccountProofModel.toJson(confirm),
    }),
  );

  /// Each change answers with the `UserDto` as it is after it.
  Future<Result<AccountWays>> _ways(
    Future<Map<String, Object?>> Function() change,
  ) => guard(() async => AccountWaysModel.fromUser(await change()));

  @override
  Future<Result<AccountDeletion>> deleteAccount(AccountProof proof) => guard(
    () async => AccountDeletionModel.fromJson(
      await _remote.deleteAccount(AccountDeletionModel.request(proof)),
    ),
  );

  @override
  bool firstViewOn(DateTime day) {
    final key = DateTime(
      day.year,
      day.month,
      day.day,
    ).toIso8601String().substring(0, 10);
    if (_settings.meSeenDay == key) return false;
    _settings.setMeSeenDay(key).catchError((Object error) {
      AppLogger.error(error, StackTrace.current, 'Keeping the day failed');
    });
    return true;
  }
}
