import 'dart:convert';

import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/token_response.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/me/data/models/profile_model.dart';
import 'package:englizia/features/me/data/models/server_week.dart';
import 'package:flutter/services.dart';

/// Days in a study week: Saturday to Friday.
const _weekLength = 7;

abstract interface class ProfileRemoteDataSource {
  Future<ProfileModel> getProfile();

  Future<void> rename(String name);

  Future<void> switchTrack(String trackId);

  Future<void> changeLevel(String trackId, String levelId);

  /// The goal and the reminder, as the account has them.
  Future<Map<String, Object?>> getPreferences();

  /// The goal and the reminder; the notifications' switch stays on the phone.
  Future<void> savePreferences(Map<String, Object?> request);

  /// The server ends the account's sessions and answers with one for this
  /// phone (`TokenResponse`), or none.
  Future<AuthTokens?> changePassword({
    required String current,
    required String next,
    String? deviceId,
    String? platform,
  });

  Future<void> deleteAccount(String? password);
}

final class ProfileRemoteDataSourceImpl implements ProfileRemoteDataSource {
  const ProfileRemoteDataSourceImpl(this._client, {this.now = DateTime.now});

  final ApiClient _client;

  /// The phone's clock, for which of the week's days is today.
  final DateTime Function() now;

  /// The server's week and streak are put in the app's own shape; the
  /// profile says no day of its own, so today is the phone's.
  @override
  Future<ProfileModel> getProfile() async {
    final json = asJsonMap(await _client.get(ApiEndpoints.profile));
    final today = now();
    String two(int value) => value.toString().padLeft(2, '0');
    final week = weekFromServer(
      json.readMap('week'),
      today: '${today.year}-${two(today.month)}-${two(today.day)}',
    );
    final streak = streakFromServer(json.readMap('streak'));
    return ProfileModel({...json, 'week': ?week, 'streak': ?streak});
  }

  /// `PUT /api/v1/app/me` takes the whole account's settings, so the time
  /// zone and language are sent back as they are.
  @override
  Future<void> rename(String name) async {
    final me = asJsonMap(await _client.get(ApiEndpoints.me));
    await _client.put(
      ApiEndpoints.me,
      data: {
        'displayName': name,
        'timeZone': me.readString('timeZone'),
        'uiLanguage': me['uiLanguage'],
      },
    );
  }

  @override
  Future<void> switchTrack(String trackId) =>
      _client.put(ApiEndpoints.activeEnrollment(trackId));

  @override
  Future<void> changeLevel(String trackId, String levelId) => _client.put(
    ApiEndpoints.enrollmentLevel(trackId),
    data: {'levelId': levelId},
  );

  /// `UserDto`'s `dailyGoalMinutes` and `reminderTime` ("HH:mm:ss").
  @override
  Future<Map<String, Object?>> getPreferences() async =>
      asJsonMap(await _client.get(ApiEndpoints.me));

  /// `UpdateLearningRequest`: the reminder as "HH:mm:ss".
  @override
  Future<void> savePreferences(Map<String, Object?> request) => _client.put(
    ApiEndpoints.learning,
    data: {
      'dailyGoalMinutes': request['dailyGoalMinutes'],
      'reminderTime': switch (request['reminderTime']) {
        final String time => '$time:00',
        _ => null,
      },
    },
  );

  @override
  Future<AuthTokens?> changePassword({
    required String current,
    required String next,
    String? deviceId,
    String? platform,
  }) async {
    final body = await _client.post(
      ApiEndpoints.changePassword,
      data: {
        'currentPassword': current,
        'newPassword': next,
        'deviceId': deviceId,
        'platform': platform,
      },
    );
    try {
      return TokenResponse.parse(body, now: DateTime.now());
    } on FormatException {
      return null;
    }
  }

  // ASSUMPTION(api): `DELETE /api/v1/app/me`, docs/api/me.md.
  @override
  Future<void> deleteAccount(String? password) =>
      _client.delete(ApiEndpoints.me, data: {'password': ?password});
}

/// Mock mode (`env/mock.json`): the bundled profile, its days moved to this
/// week, a child's with `env/mock_kids.json`. Changes stay in memory. Deleted
/// once the endpoints are confirmed.
final class ProfileFakeDataSource implements ProfileRemoteDataSource {
  ProfileFakeDataSource(
    this._bundle, {
    this.kids = false,
    DateTime Function()? now,
    this.latency = const Duration(milliseconds: 500),
  }) : _now = now ?? DateTime.now;

  static const asset = 'assets/mock/me/profile.json';
  static const kidsAsset = 'assets/mock/me/profile_kids.json';

  final AssetBundle _bundle;
  final bool kids;
  final DateTime Function() _now;
  final Duration latency;
  Map<String, Object?>? _profile;

  Future<Map<String, Object?>> _load() async {
    if (_profile case final profile?) return profile;
    final body = jsonDecode(await _bundle.loadString(kids ? kidsAsset : asset));
    return _profile = moveToToday(asJsonMap(ApiClient.unwrap(body)), _now());
  }

  /// The week runs from Saturday to Friday and holds [now]: its days are
  /// this week's, and each keeps the minutes the bundled JSON has at the same
  /// distance from its «today». Days the JSON doesn't have come with no
  /// minutes. The next test is still days off.
  static Map<String, Object?> moveToToday(
    Map<String, Object?> json,
    DateTime now,
  ) {
    final today = DateTime(now.year, now.month, now.day);
    String day(int offset) =>
        today.add(Duration(days: offset)).toIso8601String().substring(0, 10);
    final week = json.readMap('week');
    final placement = json.readMap('placement');
    final days = week?.readList('days') ?? const <Object?>[];
    final oldToday = week?.readInt('today') ?? 0;
    // Saturday is 0 and Friday 6: the week's first day is Saturday.
    final todayIndex = (today.weekday + 1) % _weekLength;
    return {
      ...json,
      if (week != null)
        'week': {
          ...week,
          'today': todayIndex,
          'days': [
            for (var index = 0; index < _weekLength; index++)
              {
                ...?_bundledDay(days, index - todayIndex + oldToday),
                'date': day(index - todayIndex),
              },
          ],
        },
      if (placement != null)
        'placement': {
          ...placement,
          'takenAt': day(-(placement.readInt('takenDaysAgo') ?? 18)),
          'retestAt': day(placement.readInt('retestInDays') ?? 12),
        },
    };
  }

  /// The bundled day at [index] of its week, or null past its ends.
  static Map<String, Object?>? _bundledDay(List<Object?> days, int index) =>
      index >= 0 && index < days.length ? asJsonMap(days[index]) : null;

  @override
  Future<ProfileModel> getProfile() async {
    await Future<void>.delayed(latency);
    return ProfileModel(await _load());
  }

  @override
  Future<void> rename(String name) async {
    await Future<void>.delayed(latency);
    _profile = {...await _load(), 'name': name};
  }

  @override
  Future<void> switchTrack(String trackId) async {
    await Future<void>.delayed(latency);
    final profile = await _load();
    _profile = {
      ...profile,
      'tracks': [
        for (final item in profile.readList('tracks') ?? const <Object?>[])
          {
            ...asJsonMap(item),
            'active': asJsonMap(item).readString('trackId') == trackId,
          },
      ],
    };
  }

  /// The grade's names come from the mock's own `mockLevels`.
  @override
  Future<void> changeLevel(String trackId, String levelId) async {
    await Future<void>.delayed(latency);
    final profile = await _load();
    final level = profile.readMap('mockLevels')?.readMap(levelId) ?? const {};
    _profile = {
      ...profile,
      'tracks': [
        for (final item in profile.readList('tracks') ?? const <Object?>[])
          if (asJsonMap(item).readString('trackId') == trackId)
            {...asJsonMap(item), ...level, 'levelId': levelId, 'unit': 1}
          else
            item,
      ],
    };
  }

  Map<String, Object?> _preferences = const {
    'dailyGoalMinutes': 10,
    'notifications': true,
    'reminderTime': '20:00',
  };

  @override
  Future<Map<String, Object?>> getPreferences() async {
    await Future<void>.delayed(latency);
    return _preferences;
  }

  @override
  Future<void> savePreferences(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    _preferences = request;
  }

  /// The mock's password is `password`, so a wrong one can be seen.
  @override
  Future<AuthTokens?> changePassword({
    required String current,
    required String next,
    String? deviceId,
    String? platform,
  }) async {
    await Future<void>.delayed(latency);
    if (current != mockPassword) {
      throw const ApiException(
        statusCode: 400,
        code: ApiErrorCodes.currentPasswordInvalid,
      );
    }
    // The mock's session carries on; the server's is replaced.
    return null;
  }

  @override
  Future<void> deleteAccount(String? password) async {
    await Future<void>.delayed(latency);
    if (password != null && password != mockPassword) {
      throw _wrong('password');
    }
  }

  static const mockPassword = 'password';

  /// ASSUMPTION(api): the deletion's wrong password is a validation error
  /// on its field (docs/api/me.md).
  static ApiException _wrong(String field) => ApiException(
    statusCode: 400,
    code: ApiErrorCodes.validationFailed,
    fieldCodes: {
      field: const ['wrong'],
    },
  );
}
